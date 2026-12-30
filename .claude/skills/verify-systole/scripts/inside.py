"""A stand-in for the servers behind Spotify's own lyrics: the access point, both token servers and the lyrics.
The access point does the whole exchange of keys, signs with a key it makes up at the start, and talks under the Shannon cipher.
It is written from librespot's protocol, so it proves what Systole does with these messages, not what Spotify sends."""
import hashlib, hmac, json, random, secrets, socket, struct, threading

PRIME = int("ffffffffffffffffc90fdaa22168c234c4c6628b80dc1cd129024e088a67cc74020bbea63b139b22514a08798e3404ddef9519b3cd3a431b302b0a6df25f14374fe1356d6d51c245e485b576625e7ec6f44c42e9a63a3620ffffffffffffffff", 16)
MASK = 0xFFFFFFFF


# ---- Protobuf, as little as this needs.

def varint(n):
    out = bytearray()
    while n > 127:
        out.append(n & 127 | 128)
        n >>= 7
    return bytes(out + bytes([n]))


def field(n, value):
    if isinstance(value, int):
        return varint(n << 3) + varint(value)
    value = value.encode() if isinstance(value, str) else value
    return varint(n << 3 | 2) + varint(len(value)) + value


def read(data):
    """The fields of one level, by number."""
    out, at = {}, 0

    def number():
        nonlocal at
        n = shift = 0
        while True:
            b = data[at]
            at += 1
            n |= (b & 127) << shift
            shift += 7
            if b < 128:
                return n

    while at < len(data):
        key = number()
        value = number()
        if key & 7 == 2:
            value, at = data[at:at + value], at + value
        out[key >> 3] = value
    return out


# ---- The cipher.

def turn(x, n):
    return (x << n | x >> 32 - n) & MASK


def f1(x):
    w = x ^ (turn(x, 5) | turn(x, 7))
    return w ^ (turn(w, 19) | turn(w, 22))


def f2(x):
    w = x ^ (turn(x, 7) | turn(x, 22))
    return w ^ (turn(w, 5) | turn(w, 19))


class Shannon:
    START = 0x6996C53A

    def __init__(self, key):
        self.r, self.konst = [1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987], self.START
        self.load(key)
        self.saved = self.r[:]

    def cycle(self):
        r = self.r
        t = f1(r[12] ^ r[13] ^ self.konst) ^ turn(r[0], 1)
        r[:] = r[1:] + [t]
        u = f2(r[2] ^ r[15])
        r[0] ^= u
        self.stream = u ^ r[8] ^ r[12]

    def load(self, key):
        for i in range(0, len(key), 4):
            self.r[13] ^= int.from_bytes(key[i:i + 4], "little")
            self.cycle()
        self.r[13] ^= len(key)
        self.cycle()
        self.crc = self.r[:]
        for _ in range(16):
            self.cycle()
        self.r = [a ^ b for a, b in zip(self.r, self.crc)]
        self.konst = self.r[0]

    def packet(self, n):
        self.r, self.konst = self.saved[:], self.START
        self.load(struct.pack(">I", n))
        self.plain, self.used = b"", 0

    def run(self, data, sealing):
        out = bytearray()
        for b in data:
            if self.used % 4 == 0:
                self.cycle()
                self.word = 0
            at = 8 * (self.used % 4)
            other = b ^ (self.stream >> at & 255)
            out.append(other)
            self.word |= (b if sealing else other) << at
            self.used += 1
            if self.used % 4 == 0:
                self.sum()
        return bytes(out)

    def sum(self):
        c = self.crc
        c[:] = c[1:] + [c[0] ^ c[2] ^ c[15] ^ self.word]
        self.r[13] ^= self.word

    def seal(self):
        left = -self.used % 4 * 8
        if left:
            self.sum()
        self.cycle()
        self.r[13] ^= self.START ^ left << 3
        self.r = [a ^ b for a, b in zip(self.r, self.crc)]
        for _ in range(17):
            self.cycle()
        return struct.pack("<I", self.stream)


# ---- A key of its own, so that none is written down here.

SMALL = [p for p in range(3, 4000, 2) if all(p % d for d in range(3, int(p ** 0.5) + 1, 2))]


def prime(bits):
    while True:
        n = secrets.randbits(bits) | 3 << bits - 2 | 1
        if any(n % p == 0 for p in SMALL) or n % 65537 == 1:
            continue
        d, s = n - 1, 0
        while d % 2 == 0:
            d, s = d // 2, s + 1

        def passes(a):
            x = pow(a, d, n)
            return x in (1, n - 1) or any((x := x * x % n) == n - 1 for _ in range(s - 1))
        if all(passes(random.randrange(2, n - 1)) for _ in range(12)):
            return n


class Inside:
    LINES = ["Tune one begins", "A line from Spotify itself", "♪", "Nobody else was asked", "And in time it goes on", "Till the tune is over"]

    def __init__(self):
        p, q = prime(1024), prime(1024)
        self.modulus, self.private = p * q, pow(65537, -1, (p - 1) * (q - 1))
        self.key = f"{self.modulus:0512x}"
        # How it answers today: yes, refused (the access point), ended (the kept sign-in), failing or none (the lyrics).
        self.how = "yes"
        self.puzzled = False
        # What it was asked, without a token in it.
        self.log = []
        self.door = socket.create_server(("127.0.0.1", 0))
        self.port = self.door.getsockname()[1]
        threading.Thread(target=self.serve, daemon=True).start()

    def serve(self):
        while True:
            line, _ = self.door.accept()
            threading.Thread(target=self.meet, args=(line,), daemon=True).start()

    def meet(self, line):
        def hear(n):
            out = b""
            while len(out) < n:
                more = line.recv(n - len(out))
                if not more:
                    raise ConnectionError
                out += more
            return out

        with line:
            try:
                head = hear(6)
                hello = hear(int.from_bytes(head[2:], "big") - 6)
                theirs = int.from_bytes(read(read(read(hello)[50])[10])[10], "big")
                secret = secrets.randbits(760)
                public = pow(2, secret, PRIME).to_bytes(96, "big")
                name = bytes.fromhex("3021300906052b0e03021a05000414") + hashlib.sha1(public).digest()
                block = int.from_bytes(b"\0\1" + b"\xff" * (256 - 3 - len(name)) + b"\0" + name, "big")
                signature = pow(block, self.private, self.modulus).to_bytes(256, "big")
                answer = field(10, field(10, field(10, field(10, public) + field(20, 0) + field(30, signature))))
                answer = struct.pack(">I", 4 + len(answer)) + answer
                line.sendall(answer)
                shared = pow(theirs, secret, PRIME)
                shared = shared.to_bytes((shared.bit_length() + 7) // 8, "big")
                heard = head + hello + answer
                data = b"".join(hmac.new(shared, heard + bytes([i]), "sha1").digest() for i in range(1, 6))
                proof = hear(int.from_bytes(hear(4), "big") - 4)
                if read(read(read(proof)[10])[10])[10] != hmac.new(data[:20], heard, "sha1").digest():
                    return self.log.append("access point: a wrong proof")
                receiver, sender = Shannon(data[20:52]), Shannon(data[52:84])
                receiver.packet(0)
                kind, high, low = receiver.run(hear(3), False)
                login = receiver.run(hear(high * 256 + low), False)
                if hear(4) != receiver.seal():
                    return self.log.append("access point: a wrong seal")
                who = read(read(login)[10])
                good = kind == 0xAB and who[20] == 3 and who[30] == b"browser-token"
                self.log.append(f"access point: {'the token of the browser' if good else 'something else'}")
                if good and self.how != "refused":
                    kind, body = 0xAC, field(10, "someone") + field(20, 0) + field(30, 1) + field(40, b"kept-credential")
                else:
                    kind, body = 0xAD, field(10, 12)
                sender.packet(0)
                packet = sender.run(bytes([kind]) + struct.pack(">H", len(body)) + body, True)
                line.sendall(packet + sender.seal())
            except (ConnectionError, KeyError, IndexError) as e:
                self.log.append(f"access point: {type(e).__name__}")

    def answer(self, path, headers, body):
        """The status, the kind and the bytes for one request, or None when it is about something else."""
        proto = "application/x-protobuf"
        if path == "/v1/clienttoken":
            asked = read(body)
            self.log.append("client token" + (" with a solution" if asked[1] == 2 else ""))
            if not self.puzzled:
                self.puzzled = True
                return 200, proto, field(1, 2) + field(3, field(1, "state") + field(2, field(1, 3) + field(4, field(1, 12) + field(2, "abcdef"))))
            if asked[1] == 2:
                suffix = bytes.fromhex(read(read(read(asked[3])[2])[4])[1].decode())
                if int.from_bytes(hashlib.sha1(bytes.fromhex("abcdef") + suffix).digest(), "big") % 4096:
                    return 400, proto, b""
            return 200, proto, field(1, 1) + field(2, field(1, "client-token") + field(2, 3600) + field(3, 3600))
        if path == "/v3/login":
            kept = read(read(body)[100])
            good = kept == {1: b"someone", 2: b"kept-credential"} and headers.get("Client-Token") == "client-token"
            self.log.append("login" if good else "login with something else")
            if not good or self.how == "ended":
                return 200, proto, field(2, 1)
            return 200, proto, field(1, field(1, "someone") + field(2, "lyrics-token") + field(4, 3600))
        if path.startswith("/color-lyrics/v2/track/"):
            good = headers.get("Authorization") == "Bearer lyrics-token"
            self.log.append(f"lyrics {path.rsplit('/', 1)[1].lstrip('0')}" + ("" if good else " with another token"))
            if not good:
                return 401, "text/plain", b""
            if self.how == "failing":
                return 503, "text/plain", b""
            if self.how == "none":
                return 404, "text/plain", b""
            lines = [dict(startTimeMs=str(1000 + i * 3000), words=words, syllables=[], endTimeMs="0") for i, words in enumerate(self.LINES)]
            return 200, "application/json", json.dumps(dict(lyrics=dict(syncType="LINE_SYNCED", lines=lines, providerDisplayName="Invented"))).encode()
        return None

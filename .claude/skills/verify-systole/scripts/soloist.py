#!/usr/bin/python3 -I
"""A stand-in for Soloist, Spotify's player. It speaks the messages of https://developer.spotify.com/documentation/soloist
and plays nothing, unless asked for `sound`. Systole starts it like the real one. Lines in <data folder>/../phone.txt are what somebody does on a phone:
  follow N    a playlist of N songs starts there
  queue       the player tells its next ten songs, as it does by itself
  near        the song that plays has 3 seconds left
  finish      it ends, and the next one starts
  pair        somebody picks Systole as the device, after a setup with a new key
  relink      it ends, and the next one starts as another release with the same name
  sound       with --tones: a program of its own plays the tones, so quietly that it can hardly be heard
  still       it makes no sound for now, as the real player in a pause, until `sound` again
  hush        that stops
  mix ID      Spotify's playlist with this ID starts there
  queue-song  somebody puts Phone Song 777 in the player's own queue
  radio HOW   how the next radios go: yes, refused, silent, or late (it starts 7 seconds after it was asked for)
The address of a radio, spotify:station:..., isn't in Spotify's documentation. What happens here is what others report of the real player:
it opens with another song than the one it is about, and tells 49 more.
"""
import base64, hashlib, json, os, re, signal, socket, struct, subprocess, sys, threading, time

data = sys.argv[sys.argv.index("--data-dir") + 1]
home = os.path.dirname(data)
log = open(home + "/soloist.log", "a", buffering=1)
os.makedirs(data, exist_ok=True)
unpaired = home + "/unpaired"
if sys.argv[1] == "setup-api-key":
    # The key comes on stdin. A new one has to be paired.
    good = sys.stdin.readline().startswith("spak_")
    print("setup-api-key", "good" if good else "bad", file=log)
    if good:
        open(unpaired, "w").close()
    sys.exit(0 if good else 1)
sounding = []


def hush():
    while sounding:
        sounding.pop().kill()


def leave(*_):
    hush()
    os._exit(0)


signal.signal(signal.SIGTERM, leave)
door = socket.socket()
door.bind(("127.0.0.1", 0))
door.listen(4)
with open(data + "/ws.tmp", "w") as f:
    f.write(str(door.getsockname()[1]))
os.rename(data + "/ws.tmp", data + "/ws.port")

LENGTH = 200000
now = dict(uri="", status="idle", pos=0, at=time.time())
queued, ahead, lines = [], [], []
radio = "yes"
place = dict(uri="", name="")


def song(n):
    return "spotify:track:%022d" % n


def entity(uri):
    n = int(uri[-6:]) % 900000
    part = lambda kind, name: dict(entity=dict(uri=f"spotify:{kind}:{n:022d}", entity_type=kind, decorations=dict(identity=dict(name=name))))
    return dict(uri=uri, entity_type="track", decorations=dict(identity=dict(name=f"Phone Song {n}"), creators=[part("artist", f"Phone Artist {n % 7}")], parent=part("album", "Phone Album"), playback=dict(duration_ms=LENGTH)))


def position():
    on = now["status"] == "playing"
    return dict(position_ms=int(now["pos"] + ((time.time() - now["at"]) * 1000 if on else 0)), timestamp_ms=int(time.time() * 1000), speed=1.0 if on else 0.0)


class Line:
    def __init__(self, conn):
        self.conn, self.lock = conn, threading.Lock()

    def send(self, message):
        body = json.dumps(message).encode()
        size = len(body)
        head = bytes([size]) if size < 126 else b"\x7e" + struct.pack(">H", size) if size < 65536 else b"\x7f" + struct.pack(">Q", size)
        with self.lock:
            self.conn.sendall(b"\x81" + head + body)

    def sign_in(self):
        there = not os.path.exists(unpaired)
        self.send(dict(type="auth_state", logged_in=there, is_active=there, device_name="Systole"))
        if there:
            self.state()

    def state(self):
        idle = now["status"] == "idle"
        self.send(dict(type="playback_state", status=now["status"], item=dict(uri="", decorations={}) if idle else entity(now["uri"]), context=dict(uri=place["uri"], entity_type="", decorations=dict(identity=dict(name=place["name"])) if place["name"] else {}), position=position(), is_active=True, options=dict(shuffle=False, repeat="off")))

    def queue(self, most):
        every = [dict(source="queue", item=entity(u)) for u in queued] + [dict(source="context", item=entity(u)) for u in ahead]
        self.send(dict(type="queue_changed", previous=[], upcoming=every[:most] if most else every))

    def start(self, uri):
        now.update(uri=uri, status="playing", pos=0, at=time.time())
        self.send(dict(type="track_changed", item=entity(uri)))
        self.state()
        # What plays next is told on its own a moment later, ten songs at most.
        threading.Timer(0.3, self.queue, [10]).start()

    def next(self, release=False):
        if queued or ahead:
            uri = queued.pop(0) if queued else ahead.pop(0)
            self.start(song(int(uri[-6:]) + 900000) if release else uri)
        else:
            now.update(status="idle")
            self.state()

    def station(self, uri):
        # What the person put in the player's queue stays. Each radio has songs of its own, by the last digits of what it is about.
        first = 5000 + int(re.sub(r"\D", "", uri)[-3:] or 0) * 100
        place.update(uri=uri, name="")
        ahead[:] = [song(first + 1 + i) for i in range(49)]
        self.start(song(first))

    def serve(self):
        key = re.search(r"Sec-WebSocket-Key: (\S+)", self.conn.recv(8192).decode(), re.I).group(1)
        yes = base64.b64encode(hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
        self.conn.sendall(f"HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: {yes}\r\n\r\n".encode())
        lines.append(self)
        self.sign_in()
        read = self.conn.makefile("rb")
        while True:
            head = read.read(2)
            if len(head) < 2 or head[0] & 15 == 8:
                return
            size = head[1] & 127
            size = struct.unpack(">H", read.read(2))[0] if size == 126 else struct.unpack(">Q", read.read(8))[0] if size == 127 else size
            mask = read.read(4) if head[1] & 128 else bytes(4)
            body = bytes(b ^ mask[i % 4] for i, b in enumerate(read.read(size)))
            if head[0] & 15 == 1:
                self.obey(json.loads(body))

    def obey(self, asked):
        what = asked.get("command")
        print(what, asked.get("uri", asked.get("position_ms", asked.get("volume", asked.get("limit", "")))), file=log)
        if what == "get_state":
            return self.state()
        if what == "get_queue":
            return self.queue(asked.get("limit", 0))
        about = asked.get("uri", "")
        if what == "play" and about.startswith("spotify:station:") and radio != "yes":
            if radio == "refused":
                return self.send(dict(type="error", message="invalid uri"))
            self.send(dict(type="command_result", command=what))
            if radio == "late":
                threading.Timer(7, self.station, [about]).start()
            return
        self.send(dict(type="command_result", command=what))
        if what == "play" and about.startswith("spotify:station:"):
            self.station(about)
        elif what == "play" and asked.get("uri"):
            place.update(uri=about, name="")
            if about.startswith("spotify:playlist:"):
                queued.clear()
                ahead[:] = [song(2001 + i) for i in range(29)]
                return self.start(song(2000))
            queued.clear()
            ahead.clear()
            self.start(asked["uri"])
        elif what in ("play", "pause"):
            now.update(pos=position()["position_ms"], at=time.time(), status="playing" if what == "play" else "paused")
            self.state()
        elif what == "seek":
            now.update(pos=asked["position_ms"], at=time.time())
            self.state()
        elif what == "skip_next":
            self.next()
        elif what == "skip_prev":
            self.start(now["uri"])
        elif what == "add_to_queue":
            queued.append(asked["uri"])
            self.queue(10)


def phone():
    global radio
    done = 0
    while True:
        time.sleep(0.02)
        try:
            told = open(home + "/phone.txt").read().splitlines()
        except OSError:
            continue
        for words in told[done:]:
            word, _, n = words.partition(" ")
            # The app may still be on its way to the first connection.
            while not lines:
                time.sleep(0.02)
            line = lines[-1]
            if word == "follow":
                place.update(uri="", name="")
                queued.clear()
                ahead[:] = [song(1001 + i) for i in range(int(n))]
                line.start(song(1000))
            elif word == "mix":
                place.update(uri="spotify:playlist:" + n, name="")
                queued.clear()
                ahead[:] = [song(2001 + i) for i in range(29)]
                line.start(song(2000))
            elif word == "queue-song":
                queued.append(song(777))
                line.queue(10)
            elif word == "radio":
                radio = n
            elif word == "pair":
                os.remove(unpaired)
                line.sign_in()
            elif word == "queue":
                line.queue(10)
            elif word == "near":
                now.update(pos=LENGTH - 3000, at=time.time())
                line.state()
            elif word in ("finish", "relink"):
                line.next(word == "relink")
            elif word == "still":
                sounding[-1].send_signal(signal.SIGSTOP)
            elif word == "sound":
                if sounding:
                    sounding[-1].send_signal(signal.SIGCONT)
                else:
                    sounding.append(subprocess.Popen(["/usr/bin/afplay", "-v", "0.02", home + "/tones.wav"]))
            elif word == "hush":
                hush()
        done = len(told)


threading.Thread(target=phone, daemon=True).start()
while True:
    conn, _ = door.accept()
    threading.Thread(target=Line(conn).serve, daemon=True).start()

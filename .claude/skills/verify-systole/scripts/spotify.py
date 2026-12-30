"""A stand-in for Spotify's web pages: the sign-in and as much of the Web API as Systole needs for playlists and likes.
verify.py starts it on a port of this Mac with `--spotify`. It keeps three playlists and some likes in memory, and does what it is asked."""
import io, json, re, struct, tarfile, threading, time, zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

from inside import Inside


def uri(n):
    return f"spotify:track:{n:022d}"


def number(u):
    return int(u.rsplit(":", 1)[1])


def song(n):
    artist = dict(id=f"artist{n % 4}", name=f"Band {n % 4}")
    return dict(uri=uri(n), id=uri(n)[14:], name=f"Tune {n}", type="track", duration_ms=200000, artists=[artist], album=dict(id=f"album{n}", name=f"Album {n}", images=[]))



def soloist():
    """The player as Spotify packs it, with the stand-in in it."""
    out, data = io.BytesIO(), Path(__file__).with_name("soloist.py").read_bytes()
    with tarfile.open(fileobj=out, mode="w:gz") as t:
        about = tarfile.TarInfo("soloist")
        about.size, about.mode = len(data), 0o755
        t.addfile(about, io.BytesIO(data))
    return out.getvalue()


# Playlists that Spotify made, by the kind of ID they have. The names come from oEmbed, which needs no sign-in.
WEEKLY, DAILY, RADAR = "37i9dQZEVXcVerify00001", "37i9dQZF1E3Verify00002", "37i9dQZEVXbVerify00003"
CHART, EDITORIAL, GONE = "37i9dQZEVXbMDoHDwVN2tF", "37i9dQZF1DXcBWIGoYBM5M", "37i9dQZF1E9Verify00009"
MIXES = {WEEKLY: "Discover Weekly", DAILY: "Daily Mix 1", RADAR: "Release Radar", CHART: "Top 50 - Global", EDITORIAL: "Today's Top Hits"}


def cover(name):
    """A square in a colour of its own."""
    shade = bytes(60 + b % 160 for b in zlib.crc32(name.encode()).to_bytes(4, "big")[:3])
    part = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", 64, 64, 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress((b"\0" + shade * 64) * 64)) + part(b"IEND", b"")


class Spotify:
    def __init__(self):
        self.lock = threading.RLock()
        self.lists = {"drive": ["Night drive", "me", [1, 2, 3, 4, 5, 6]], "friday": ["Friday", "me", [20, 21, 22]], "theirs": ["From a friend", "friend", [30]]}
        self.versions = dict.fromkeys(self.lists, 1)
        self.liked = [2, 40, 41]
        self.log = []
        # What was played lately: a song and the address of what it was played from. "plays" in a script changes it.
        self.recent = []
        # How oEmbed answers: yes, slow, or failing. And what it was asked for.
        self.oembed, self.named = "yes", []
        # Who is signed in, or nobody once Spotify has ended the sign-in.
        self.who = "me"
        # The servers behind Spotify's own lyrics, with an access point on a port of its own.
        self.inside = Inside()
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), self.handler())
        self.server.daemon_threads = True
        self.address = f"http://127.0.0.1:{self.server.server_address[1]}"
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def changed(self, name):
        self.versions[name] += 1
        return dict(snapshot_id=f"{name}-{self.versions[name]}")

    def about(self, name):
        title, owner, songs = self.lists[name]
        return dict(id=name, name=title, description="", public=False, collaborative=False, images=[], owner=dict(id=owner, display_name=owner), snapshot_id=f"{name}-{self.versions[name]}", items=dict(total=len(songs)))

    def page(self, all, query):
        first, most = int(query.get("offset", ["0"])[0]), int(query.get("limit", ["20"])[0])
        return dict(items=all[first:first + most], total=len(all), offset=first, next="more" if first + most < len(all) else None)

    def answer(self, how, path, query, body):
        """The status and the JSON for one request."""
        if path == "/api/token":
            if "code=lyrics" in body:
                return 200, dict(access_token="browser-token", refresh_token="unused", expires_in=3600, scope="streaming")
            if not self.who:
                return 400, dict(error="invalid_grant")
            if "grant_type=refresh_token" in body or "code=yes" in body:
                scopes = "user-modify-playback-state ugc-image-upload"
                return 200, dict(access_token="invented", refresh_token="invented-too", expires_in=3600, scope=scopes)
            return 400, dict(error="invalid_grant")
        path = path.removeprefix("/v1")
        found = re.fullmatch(r"/playlists/(\w+)(/items)?", path)
        if found and found[1] in self.lists:
            name, songs = found[1], self.lists[found[1]][2]
            if not found[2]:
                return 200, self.about(name)
            if how == "GET":
                return 200, self.page([dict(added_at="2026-12-01T10:00:00Z", item=song(n)) for n in songs], query)
            asked = json.loads(body)
            if how == "DELETE":
                gone = {number(x["uri"]) for x in asked["items"]}
                songs[:] = [n for n in songs if n not in gone]
            elif how == "POST":
                at = asked.get("position", len(songs))
                if at > len(songs):
                    return 400, dict(error=dict(message="Index out of bounds"))
                songs[at:at] = [number(u) for u in asked["uris"]]
            elif how == "PUT":
                start, before, n = asked["range_start"], asked["insert_before"], asked.get("range_length", 1)
                run = songs[start:start + n]
                songs[:] = songs[:before] + run + songs[before:start] + songs[start + n:] if before < start else songs[:start] + songs[start + n:before] + run + songs[before:]
            return 200, self.changed(name)
        if path.startswith("/playlists/37i9"):
            # Spotify keeps its own from personal apps.
            return 404, dict(error=dict(status=404, message="Resource not found"))
        if path == "/me":
            return 200, dict(id=self.who, display_name=self.who)
        if path == "/me/playlists":
            return 200, self.page([self.about(n) for n in self.lists], query)
        if path == "/me/tracks":
            return 200, self.page([dict(added_at="2026-12-01T10:00:00Z", track=song(n)) for n in self.liked], query)
        if path == "/me/player/recently-played":
            return 200, dict(items=[dict(track=song(n), context=dict(uri=where) if where else None) for n, where in self.recent])
        if path.startswith("/me/library"):
            asked = [number(u) for u in query["uris"][0].split(",") if u.startswith("spotify:track:")]
            if path.endswith("/contains"):
                return 200, [n in self.liked for n in asked]
            self.liked[:] = [n for n in self.liked if n not in asked]
            if how == "PUT":
                self.liked[:0] = asked[::-1]
            return 200, {}
        return 200, dict(items=[], total=0, next=None)

    def handler(self):
        spotify = self

        class Handler(BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"

            def serve(self):
                body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
                asked = urlparse(self.path)
                with spotify.lock:
                    lyrics = spotify.inside.answer(asked.path, self.headers, body)
                if lyrics:
                    return self.give(*lyrics)
                body = body.decode()
                if asked.path == "/soloist.tgz":
                    return self.give(200, "application/gzip", soloist())
                if asked.path.endswith(".png"):
                    return self.give(200, "image/png", cover(asked.path))
                if asked.path == "/oembed":
                    return self.name(parse_qs(asked.query)["url"][0])
                with spotify.lock:
                    status, json_ = spotify.answer(self.command, asked.path, parse_qs(asked.query), body)
                    if self.command != "GET" and asked.path != "/api/token":
                        spotify.log.append(f"{self.command} {asked.path}{'?' + asked.query if asked.query else ''} {body}".strip())
                self.give(status, "application/json", json.dumps(json_).encode())

            def name(self, page):
                id = page.rsplit("/", 1)[1]
                spotify.named.append(id + (" with a token" if self.headers.get("Authorization") else ""))
                if spotify.oembed == "slow":
                    time.sleep(6)
                if spotify.oembed == "failing":
                    return self.give(504, "text/plain", b"upstream request timeout")
                if id not in MIXES:
                    return self.give(404, "text/plain", b"")
                kind = "charts-images" if id == CHART else "mix"
                self.give(200, "application/json", json.dumps(dict(title=MIXES[id], type="rich", thumbnail_url=f"{spotify.address}/{kind}/{id}.png")).encode())

            def give(self, status, kind, data):
                self.send_response(status)
                self.send_header("Content-Type", kind)
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)

            do_GET = do_PUT = do_POST = do_DELETE = serve

            def log_message(self, *a):
                pass

        return Handler

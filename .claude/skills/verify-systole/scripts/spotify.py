"""A stand-in for Spotify's web pages: the sign-in and as much of the Web API as Systole needs for playlists and likes.
verify.py starts it on a port of this Mac with `--spotify`. It keeps three playlists and some likes in memory, and does what it is asked."""
import io, json, re, tarfile, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse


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


class Spotify:
    def __init__(self):
        self.lock = threading.RLock()
        self.lists = {"drive": ["Night drive", "me", [1, 2, 3, 4, 5, 6]], "friday": ["Friday", "me", [20, 21, 22]], "theirs": ["From a friend", "friend", [30]]}
        self.versions = dict.fromkeys(self.lists, 1)
        self.liked = [2, 40, 41]
        self.log = []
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
        if path == "/me":
            return 200, dict(id="me", display_name="me")
        if path == "/me/playlists":
            return 200, self.page([self.about(n) for n in self.lists], query)
        if path == "/me/tracks":
            return 200, self.page([dict(added_at="2026-12-01T10:00:00Z", track=song(n)) for n in self.liked], query)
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
                body = self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode()
                asked = urlparse(self.path)
                if asked.path == "/soloist.tgz":
                    return self.give(200, "application/gzip", soloist())
                with spotify.lock:
                    status, json_ = spotify.answer(self.command, asked.path, parse_qs(asked.query), body)
                    if self.command != "GET" and asked.path != "/api/token":
                        spotify.log.append(f"{self.command} {asked.path}{'?' + asked.query if asked.query else ''} {body}".strip())
                self.give(status, "application/json", json.dumps(json_).encode())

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

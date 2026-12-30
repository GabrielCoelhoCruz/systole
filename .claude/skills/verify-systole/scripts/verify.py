#!/usr/bin/env python3
"""Drives a test copy of Systole. See ../SKILL.md.

  verify.py build                     builds the copy from this checkout (again only when a source file changed)
  verify.py doctor                    says whether the copy is worth driving, and changes nothing
  verify.py drive NAME [--soloist] [--spotify [--new]] [--tones] [--home EARLIER_NAME]   reads commands from stdin; proof goes to .verify/evidence/NAME
  verify.py demo SCENE                a picture of the demo: home, forgotten, likes, artist, podcasts, top, lyrics or tiny
  verify.py clean                     removes the copy and what it left on this Mac, and keeps the proof
"""
import hashlib, http.server, json, math, os, plistlib, re, select, shutil, struct, subprocess, sys, threading, time, urllib.error, urllib.parse, urllib.request, wave
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import spotify as web_pages
from spotify import Spotify

ROOT = HERE.parents[3]
WORK = ROOT / ".verify"
APP = WORK / "Systole Verify.app"
PROGRAM = APP / "Contents/MacOS/systole"
# The id decides which sign-in, settings and files are used, so it is never the one of an app somebody uses. Each checkout has its own.
ID = "local.systole.verify-" + hashlib.sha256(str(ROOT).encode()).hexdigest()[:8]


def run(*args, **more):
    return subprocess.run([str(a) for a in args], check=True, **more)


def stamp():
    seen = hashlib.sha256()
    for f in sorted([*ROOT.glob("*.blood"), *ROOT.glob("*.c"), *ROOT.glob("*.m"), ROOT / "package.lock", HERE / "drive.m"]):
        if f.is_file() and not f.name.endswith("_tests.blood"):
            seen.update(f.name.encode() + f.read_bytes())
    return seen.hexdigest()


def made():
    """What was built, by its bytes. Without drive.dylib the copy would take the focus, make sound and use the network."""
    return "".join(hashlib.sha256(f.read_bytes()).hexdigest() for f in (PROGRAM, WORK / "drive.dylib", APP / "Contents/Info.plist"))


def built():
    try:
        return (WORK / "stamp").read_text() == stamp() + made()
    except OSError:
        return False


def build():
    if built():
        return print("already built from these sources")
    shutil.rmtree(APP, ignore_errors=True)
    PROGRAM.parent.mkdir(parents=True)
    run("blood", "build", "systole.main", "-o", PROGRAM, cwd=ROOT)
    run("clang", "-dynamiclib", "-fobjc-arc", "-framework", "AppKit", "-framework", "AVFoundation", "-framework", "CoreMedia", "-framework", "MediaPlayer", "-framework", "Security", HERE / "drive.m", "-o", WORK / "drive.dylib")
    about = dict(CFBundleExecutable="systole", CFBundleIdentifier=ID, CFBundleName="Systole Verify", CFBundlePackageType="APPL", LSMinimumSystemVersion="15.0", NSHighResolutionCapable=True, NSAppTransportSecurity=dict(NSAllowsLocalNetworking=True))
    with open(APP / "Contents/Info.plist", "wb") as f:
        plistlib.dump(about, f)
    # Signed for this Mac only, without the hardened runtime, which would refuse drive.dylib.
    run("codesign", "--force", "--sign", "-", APP, stderr=subprocess.DEVNULL)
    (WORK / "stamp").write_text(stamp() + made())
    print("built", ID)


def ours():
    """The copy and its stand-in for Soloist, by the whole command. Something else that only names the folder doesn't count."""
    soloist = re.compile(r"\S*/[Pp]ython[0-9.]* -I " + re.escape(str(WORK / "homes")) + "/[^/]+/Library/Application Support/Systole " + re.escape(ID) + "/soloist -n Systole .*")
    def is_ours(command):
        return command == str(PROGRAM) or soloist.fullmatch(command)

    out = subprocess.run(["ps", "-axo", "pid=,command="], capture_output=True, text=True).stdout
    return [(int(pid), command) for pid, _, command in (line.strip().partition(" ") for line in out.splitlines()) if is_ours(command)]


def doctor():
    bad = []
    version = subprocess.run(["blood", "--version"], capture_output=True, text=True).stdout.split()
    wanted = "0.0.26"
    print("blood", version[1] if len(version) > 1 else "missing", "(the project asks for " + wanted + ")")
    if len(version) < 2 or version[1] != wanted:
        bad.append("another Blood version")
    if not built():
        bad.append("no copy built from these sources: verify.py build")
    elif plistlib.loads((APP / "Contents/Info.plist").read_bytes())["CFBundleIdentifier"] != ID:
        bad.append("the copy has another id")
    else:
        print("copy", ID, "is up to date")
    for pid, command in ours():
        bad.append(f"still running from an earlier drive: {pid} {command[:90]}")
    print("\n".join("NOT READY: " + b for b in bad) or "ready to drive")
    return 1 if bad else 0


SONGS = [("Harbour Lights", "Vela Norte", 30), ("Paper Boats", "Oslo Parade", 30), ("Copper Sky", "Mira Quade", 30), ("Night Bus", "Ada Vermelho", 30), ("Low Tide", "Hollow Coast", 30), ("Short One", "Tin Cathedral", 3), (None, None, 30)]


def make_songs(folder, tones, files):
    """Silent FLAC files with tags, and one without any, named 1.flac to 7.flac."""
    ready = WORK / "songs"
    if not ready.exists():
        fresh = WORK / "songs.new"
        shutil.rmtree(fresh, ignore_errors=True)
        fresh.mkdir(parents=True)
        for n, (title, artist, seconds) in enumerate(SONGS, 1):
            with wave.open(str(fresh / "a.wav"), "wb") as w:
                w.setparams((1, 2, 8000, 0, "NONE", ""))
                w.writeframes(bytes(16000 * seconds))
            run("afconvert", "-f", "flac", "-d", "flac", fresh / "a.wav", fresh / f"{n}.flac")
            if title:
                # Tags go in a block of their own, right after the first one, which is 4 + 34 bytes behind "fLaC".
                words = [b"TITLE=" + title.encode(), b"ARTIST=" + artist.encode()]
                tags = struct.pack("<I", 6) + b"verify" + struct.pack("<I", len(words)) + b"".join(struct.pack("<I", len(x)) + x for x in words)
                data = bytearray((fresh / f"{n}.flac").read_bytes())
                last = data[4] & 128
                data[4] &= 127
                (fresh / f"{n}.flac").write_bytes(bytes(data[:42]) + bytes([last | 4]) + len(tags).to_bytes(3, "big") + tags + bytes(data[42:]))
        (fresh / "a.wav").unlink()
        fresh.rename(ready)
    for f in ready.iterdir():
        shutil.copy(f, folder)
    if tones:
        # Copper Sky gets something to hear: 125 Hz and 1 kHz, equally strong, and a drum twice a second. The copy itself stays silent.
        rate, wave_file = 44100, folder / "tones.wav"
        both = [0.1 * math.sin(2 * math.pi * 125 * t / rate) + 0.1 * math.sin(2 * math.pi * 1000 * t / rate) + 0.5 * math.exp(-(t % (rate // 2)) / 2500) * math.sin(2 * math.pi * 50 * t / rate) for t in range(rate)]
        with wave.open(str(wave_file), "wb") as w:
            w.setparams((1, 2, rate, 0, "NONE", ""))
            w.writeframes(b"".join(struct.pack("<h", int(x * 32767)) for x in both) * 30)
        run("afconvert", "-f", "flac", "-d", "flac", wave_file, folder / "fresh.flac")
        old, new = (folder / "3.flac").read_bytes(), (folder / "fresh.flac").read_bytes()
        # The tags of the silent one, put in as in the loop above.
        size = int.from_bytes(old[43:46], "big")
        fresh = bytearray(new)
        last = fresh[4] & 128
        fresh[4] &= 127
        (folder / "3.flac").write_bytes(bytes(fresh[:42]) + bytes([last | 4]) + old[43:46 + size] + bytes(fresh[42:]))
        (folder / "fresh.flac").unlink()
        wave_file.rename(files / "tones.wav")


class Lyrics(http.server.BaseHTTPRequestHandler):
    """Stands in for lrclib.net: Harbour Lights has timed lyrics, no other song has."""
    ASKED = []
    LINES = ["The harbour lights are coming on", "One for every boat still gone", "", "I count them twice, I count them slow, and leave the last one burning low", "Hold the line, hold the line", "Till the water gives you back", "Harbour lights, harbour lights", "Paint a road across the black", "Morning comes and none too soon", "Every boat beneath the moon"]

    def do_GET(self):
        title = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query).get("track_name", [""])[0]
        self.ASKED.append(title)
        # Some have lines about the song, which are no lines of it.
        timed = "[ti:Harbour Lights]\n" + "\n".join(f"[00:{2 + i * 3:02}.00] {line}" for i, line in enumerate(self.LINES))
        body = json.dumps([dict(duration=30, syncedLyrics=timed)] if title == "Harbour Lights" else []).encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


def is_name(name):
    """Names become folders that are emptied, so nothing that could lead out of .verify gets through."""
    return re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]*", name) is not None


def surroundings(home):
    return dict(os.environ, HOME=str(home), CFFIXED_USER_HOME=str(home), SYSTOLE_VERIFY="1", DYLD_INSERT_LIBRARIES=str(WORK / "drive.dylib"))


def demo(scene):
    if not is_name(scene) or doctor():
        return 1
    home, picture = WORK / "homes" / "demo", WORK / "evidence" / f"demo-{scene}.png"
    for d in (home / "Library", picture.parent):
        d.mkdir(parents=True, exist_ok=True)
    picture.unlink(missing_ok=True)
    # The demo takes its own picture and quits.
    app = subprocess.Popen([PROGRAM, "--demo", scene, picture], cwd=ROOT, env=surroundings(home), stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        app.wait(30)
    finally:
        app.kill()
    print("picture in" if picture.exists() else "FAILED no picture at", picture)
    return 0 if picture.exists() else 1


def drive(name, soloist, kept, web, tones, new):
    if not is_name(name) or kept is not None and not is_name(kept):
        print("a name has only letters, digits, - and _")
        return 2
    if kept and not (WORK / "homes" / kept / "passed").exists():
        print(f"there is no home of a drive named {kept} that passed. Run that one first.")
        return 1
    if doctor():
        return 1
    proof = WORK / "evidence" / name
    shutil.rmtree(proof, ignore_errors=True)
    proof.mkdir(parents=True)
    home = WORK / "homes" / (kept or name)
    # Settings are the user's on this Mac, whatever the home, so each home keeps its own beside it.
    settings = home / "settings.plist"
    subprocess.run(["defaults", "delete", ID], capture_output=True)
    if kept:
        run("defaults", "import", ID, settings)
        (home / "passed").unlink()
    else:
        shutil.rmtree(home, ignore_errors=True)
        # Off, as in a new copy of the app.
        run("defaults", "write", ID, "lyrics", "-int", "0")
    files = home / "Library/Application Support" / ("Systole " + ID)
    for d in (files, home / "Music", home / "Library/Preferences", home / "Library/Caches"):
        d.mkdir(parents=True, exist_ok=True)
    if not kept:
        make_songs(home / "Music", tones, files)
    subprocess.run(["defaults", "delete", ID, "soloistKey"], capture_output=True)
    if soloist:
        shutil.copy(HERE / "soloist.py", files / "soloist")
        os.chmod(files / "soloist", 0o755)
        run("defaults", "write", ID, "soloistKey", "-int", "1")
    # Spotify's pages are a stand-in on this Mac, and the copy is signed in there. Its keychain is one in drive.m.
    spotify = Spotify() if web else None
    for key in ("spotifyApi", "spotifyAccounts", "spotifyPages", "spotifyClient", "spotifyInside", "spotifyPoint", "spotifyPointKey", "spotifyLyrics"):
        subprocess.run(["defaults", "delete", ID, key], capture_output=True)
    around = surroundings(home)
    if web:
        run("defaults", "write", ID, "spotifyApi", spotify.address + "/v1")
        run("defaults", "write", ID, "spotifyAccounts", spotify.address)
        run("defaults", "write", ID, "spotifyPages", spotify.address)
        run("defaults", "write", ID, "spotifyInside", spotify.address)
        run("defaults", "write", ID, "spotifyPoint", f"http://127.0.0.1:{spotify.inside.port}")
        run("defaults", "write", ID, "spotifyPointKey", spotify.inside.key)
        around.update(SYSTOLE_VERIFY_WEB=spotify.address)
        # With `--new` nothing of Spotify is set up yet.
        if not new:
            run("defaults", "write", ID, "spotifyClient", "0123456789abcdef0123456789abcdef")
            around.update(SYSTOLE_VERIFY_SIGNED_IN="1")
    if (files / "phone.txt").exists():
        (files / "phone.txt").unlink()
    # Lines before the first command that say what Spotify has when the app starts.
    lines = sys.stdin.read().splitlines()

    def at_spotify(verb, rest):
        """What somebody did elsewhere, or how Spotify is today. False when the line is about something else."""
        known = dict(weekly=web_pages.WEEKLY, daily=web_pages.DAILY, radar=web_pages.RADAR, chart=web_pages.CHART, editorial=web_pages.EDITORIAL, gone=web_pages.GONE)
        if verb == "plays":
            # "plays weekly daily": these were played lately, the newest first.
            spotify.recent = [(50 + i, "spotify:playlist:" + known[x]) for i, x in enumerate(rest.split())]
        elif verb == "oembed":
            spotify.oembed = rest
        elif verb == "account":
            # "account other" has somebody else signed in, and "account" alone ends the sign-in.
            spotify.who = rest
        elif verb == "lyrics":
            # "lyrics yes", "refused" by the access point, "ended" for the kept sign-in, "failing" or "none".
            spotify.inside.how = rest
        else:
            return False
        return True

    script = open(proof / "transcript.txt", "w", buffering=1)

    def note(text):
        print(text)
        print(text, file=script)

    lyrics = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Lyrics)
    threading.Thread(target=lyrics.serve_forever, daemon=True).start()
    while lines and (not lines[0].strip() or lines[0].startswith("#") or web and at_spotify(*lines[0].strip().partition(" ")[::2])):
        if lines[0].strip() and not lines[0].startswith("#"):
            note("> " + lines[0].strip())
        lines.pop(0)
    app = subprocess.Popen([PROGRAM], env=dict(around, SYSTOLE_LYRICS=str(lyrics.server_port)), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(proof / "stderr.txt", "w"))
    failed = []
    left = b""

    def answer(limit=20):
        """Everything up to "done"."""
        nonlocal left
        end, out = time.time() + limit, []
        while time.time() < end:
            while b"\n" in left:
                line, left = left.split(b"\n", 1)
                if line == b"done":
                    return out
                out.append(line.decode(errors="replace"))
            if select.select([app.stdout], [], [], 0.2)[0]:
                got = os.read(app.stdout.fileno(), 65536)
                if not got:
                    return out + [f"FAILED the app ended ({app.wait()}), see stderr.txt"]
                left += got
        return out + ["FAILED no answer in time"]

    def tell(line):
        app.stdin.write(line.encode() + b"\n")
        app.stdin.flush()
        return answer()

    def told_soloist():
        """What the app told the stand-in so far. It can still be on its way up."""
        log = files / "soloist.log"
        return log.read_text().splitlines() if log.exists() else []

    def see(out):
        for o in out:
            note("  " + o)
            if o.startswith("FAILED"):
                failed.append(o)

    try:
        see(answer())
        for line in lines:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            # What comes after a line that failed starts from the wrong place.
            if app.poll() is not None or failed:
                break
            note("> " + line)
            verb, _, rest = line.partition(" ")
            if verb == "wait":
                time.sleep(float(rest))
            elif verb == "shot":
                see(tell(f"shot {proof / rest}.png"))
            elif verb == "phone":
                with open(files / "phone.txt", "a") as f:
                    print(rest, file=f)
            elif verb in ("expect", "refuse"):
                # Looks again for up to five seconds, since most of what the app does takes a moment.
                end = time.time() + 5
                while True:
                    text = "\n".join(tell("text") + tell("controls") + tell("rows") + tell("focus") + tell("menus") + tell("opened") + tell("clipboard"))
                    good = (rest in text) == (verb == "expect")
                    if good or time.time() > end:
                        break
                    time.sleep(0.2)
                see([("ok " if good else "FAILED ") + line])
            elif verb in ("plays", "oembed", "account", "lyrics"):
                see([("ok " if web and at_spotify(verb, rest) else "FAILED ") + line])
            elif verb == "inside":
                # What the servers behind Spotify's own lyrics were asked, in order. "inside N" wants that many questions.
                see(["  " + l for l in spotify.inside.log])
                if rest:
                    see([f"{'ok' if len(spotify.inside.log) == int(rest) else 'FAILED'} {line}: {len(spotify.inside.log)}"])
            elif verb == "library":
                # The songs that lrclib.net was asked for, which must be these, or none.
                see([f"{'ok' if ' | '.join(Lyrics.ASKED) == rest else 'FAILED'} {line}: it was asked for {Lyrics.ASKED}"])
            elif verb == "named":
                # What oEmbed was asked for, in order.
                see(["  " + n for n in spotify.named])
            elif verb == "ordered":
                # "ordered play spotify:station:track:1" wants this among the orders to Spotify's player. "never" is the opposite.
                end = time.time() + 5
                while True:
                    good = rest in [l.strip() for l in told_soloist()]
                    if good or time.time() > end:
                        break
                    time.sleep(0.1)
                see([("ok " if good else "FAILED ") + line])
            elif verb == "never":
                see([("FAILED " if any(l.startswith(rest) for l in told_soloist()) else "ok ") + line])
            elif verb in ("list", "likes"):
                # "list drive 1 2 3" wants these songs in Spotify's playlist, in this order. "likes 2 40" does so for the likes.
                which, _, wanted = rest.partition(" ") if verb == "list" else ("", "", rest)
                end = time.time() + 5
                while True:
                    with spotify.lock:
                        there = " ".join(map(str, spotify.lists[which][2] if which else spotify.liked))
                    if there == wanted or time.time() > end:
                        break
                    time.sleep(0.1)
                see([f"{'ok' if there == wanted else 'FAILED'} {line}: Spotify has {there}"])
            elif verb == "elsewhere":
                # Another device puts these songs in the playlist.
                which, *songs = rest.split()
                with spotify.lock:
                    spotify.lists[which][2][:] = map(int, songs)
                    spotify.changed(which)
            elif verb in ("agree", "disagree"):
                # The browser comes back from Spotify's sign-in with a yes or a no.
                page = "".join(tell("opened"))
                state, port = re.search(r"&state=(\w+)", page), re.search(r"127\.0\.0\.1%3A(\d+)%2Flogin", page)[1]
                yes = "code=lyrics" if "scope=streaming" in page else "code=yes"
                try:
                    with urllib.request.urlopen(f"http://127.0.0.1:{port}/login?{yes if verb == 'agree' else 'error=access_denied'}&state={state[1]}", timeout=5) as page:
                        see([f"ok {verb}: {page.status}"])
                except urllib.error.HTTPError as e:
                    see([f"{'ok' if verb == 'disagree' else 'FAILED'} {verb}: {e.code}"])
                except Exception as e:
                    see([f"FAILED {verb}: {e}"])
            elif verb == "asked":
                # What Spotify was asked to change so far.
                see(["  " + l for l in spotify.log])
            elif verb == "soloist":
                # What the app has told the stand-in so far.
                see(["  " + l for l in told_soloist()])
            elif verb == "told":
                # The last thing that the app told the stand-in, apart from questions.
                end = time.time() + 5
                while True:
                    orders = [l.strip() for l in told_soloist() if not l.startswith("get_")]
                    if orders[-1:] == [rest] or time.time() > end:
                        break
                    time.sleep(0.1)
                see([f"{'ok' if orders[-1:] == [rest] else 'FAILED'} {line}: the last was {orders[-1:]}"])
            elif verb == "file":
                # "file queue.plist" shows a file the app keeps, and "file queue.plist index 1" wants that value in it.
                parts = rest.split(" ", 2)
                try:
                    data = plistlib.loads((files / parts[0]).read_bytes())
                except OSError:
                    see([f"FAILED {line}: there is no such file"])
                    continue
                if len(parts) == 3:
                    good = str(data.get(parts[1])) == parts[2]
                    see([f"{'ok' if good else 'FAILED'} {line}: it has {data.get(parts[1])}"])
                else:
                    see(json.dumps(data, default=str, ensure_ascii=False, indent=1).splitlines()[:60])
            elif verb in ("remember", "same", "differs"):
                # The songs of the list on screen, in order. They stay with the home, so a later launch can compare.
                now, kept_rows = [o.split(". ", 1)[1] for o in tell("rows 200") if o.startswith("  ")], home / (rest + ".rows.json")
                if verb == "remember":
                    kept_rows.write_text(json.dumps(now))
                before = json.loads(kept_rows.read_text())
                good = verb == "remember" or (now == before) == (verb == "same")
                see([("ok " if good else "FAILED ") + line] + ["  " + x for x in now])
            else:
                see(tell(line))
    finally:
        if app.poll() is None:
            try:
                app.stdin.close()
                app.wait(10)
            except Exception:
                app.kill()
                app.wait()
                failed.append("FAILED the app didn't quit by itself")
        for pid, _ in ours():
            os.kill(pid, 15)
    if app.returncode:
        failed.append(f"FAILED the app ended with {app.returncode}")
    subprocess.run(["defaults", "export", ID, settings], capture_output=True)
    if not failed:
        (home / "passed").touch()
    note(f"{'FAILED' if failed else 'PASSED'} {name}: proof in {proof}")
    return 1 if failed else 0


def clean():
    for pid, command in ours():
        os.kill(pid, 15)
        print("stopped", pid)
    for d in (APP, WORK / "homes", WORK / "songs", WORK / "drive.dylib", WORK / "stamp"):
        shutil.rmtree(d) if d.is_dir() else d.unlink(missing_ok=True)
    subprocess.run(["defaults", "delete", ID], capture_output=True)
    real = Path.home() / "Library"
    for left in (real / "Preferences" / (ID + ".plist"), real / "Caches" / ID, real / "HTTPStorages" / ID):
        shutil.rmtree(left) if left.is_dir() else left.unlink(missing_ok=True)
    print("clean; proof stays in", WORK / "evidence")


def main(args):
    if args[:1] == ["build"]:
        build()
    elif args[:1] == ["doctor"]:
        return doctor()
    elif args[:1] == ["clean"]:
        clean()
    elif args[:1] == ["demo"] and len(args) == 2:
        return demo(args[1])
    elif args[:1] == ["drive"] and len(args) > 1 and args[-1] != "--home":
        kept = args[args.index("--home") + 1] if "--home" in args else None
        return drive(args[1], "--soloist" in args, kept, "--spotify" in args, "--tones" in args, "--new" in args)
    else:
        print(__doc__)
        return 2


sys.exit(main(sys.argv[1:]))

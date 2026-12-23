"""Tests the updater with a stand-in for GitHub: python tests/update.py <godot> <game data 0.17> <newer game data 0.99> <folder>
The two data files are made with --export-pack; the second with NAME in scripts/version.gd set to 0.99."""
import hashlib, http.server, json, os, shutil, subprocess, sys, threading, time
godot, old, new, work = sys.argv[1:5]
here = os.path.dirname(os.path.abspath(__file__))
site = os.path.join(work, "site")
os.makedirs(os.path.join(site, "latest/download"), exist_ok=True)
shutil.copy(new, os.path.join(site, "data.pck"))
open(os.path.join(site, "junk.pck"), "wb").write(b"not a pack" * 1000)
sha = lambda f: hashlib.sha256(open(os.path.join(site, f), "rb").read()).hexdigest()

class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a): super().__init__(*a, directory=site)
    def log_message(self, *a): pass
    def do_GET(self):
        case = self.path.split("/")[1]
        self.path = self.path[len(case) + 1:]
        if self.path.endswith("update.json"):
            f = "junk.pck" if case == "junk" else "data.pck"
            data = {"url": f"http://127.0.0.1:{port}/{case}/{f}", "size": os.path.getsize(os.path.join(site, f)), "sha256": sha(f)}
            if case == "wrong_sum": data["sha256"] = "0" * 64
            if case == "elsewhere": data["url"] = "http://localhost/x.pck"
            body = b"<html>" if case == "nonsense" else json.dumps({"version": "0.10" if case == "older" else "0.99", "shell": 2 if case == "shell" else 1, "data": data}).encode()
            self.send_response(200); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
        elif case == "skip":
            self.send_response(200); self.send_header("Content-Length", "99999999"); self.end_headers()
            try:
                for _ in range(40): self.wfile.write(b"x" * 1000); time.sleep(0.2)
            except OSError: pass
        else: super().do_GET()

server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
server.daemon_threads = True
port = server.server_address[1]
threading.Thread(target=server.serve_forever, daemon=True).start()

def play(case):
    r = subprocess.run([godot, "--headless", "--main-pack", old, "-s", os.path.join(here, "update.gd"), "--", case, str(port)], cwd=work, capture_output=True, text=True, timeout=50)
    lines = [l for l in r.stdout.splitlines() if l.startswith(("PASS", "FAIL"))]
    return "\n".join(lines) or f"FAIL {case} said nothing\n{r.stdout[-600:]}{r.stderr[-600:]}"

threads, out = [], {}
for case in ["good", "older", "wrong_sum", "junk", "nonsense", "elsewhere", "offline", "skip", "shell", "broken", "leftover", "installed_newer"]:
    t = threading.Thread(target=lambda c=case: out.__setitem__(c, play(c))); t.start(); threads.append(t)
    if len(threads) % 4 == 0: [t.join() for t in threads]
[t.join() for t in threads]
print("\n".join(out.values()))
sys.exit(any("FAIL" in v for v in out.values()))

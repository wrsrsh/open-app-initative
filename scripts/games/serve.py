"""Optional local-only launcher for browsers that restrict file URLs."""

import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent
PAGES = {"/": "index.html", "/index.html": "index.html",
         "/Duskvale.html": "Duskvale.html", "/Kiteyard.html": "Kiteyard.html"}


class GamePage(BaseHTTPRequestHandler):
    def do_GET(self):
        name = PAGES.get(urlsplit(self.path).path)
        if not name or not (ROOT / name).is_file():
            self.send_error(404)
            return
        page = (ROOT / name).read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(page)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(page)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8172)
    args = parser.parse_args()
    with ThreadingHTTPServer(("127.0.0.1", args.port), GamePage) as server:
        print(f"Open http://127.0.0.1:{server.server_port}/ on this device.", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()

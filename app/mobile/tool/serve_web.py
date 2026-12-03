"""Serve build/web locally the way Caddy does in production: unknown paths fall back to
index.html so deep links (/members/42) work with the path URL strategy.

    python tool/serve_web.py [port]     (from app/mobile, after `flutter build web`)
"""
import http.server
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build", "web")


class SpaHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT, **kwargs)

    def send_head(self):
        path = self.translate_path(self.path)
        if not os.path.exists(path):
            self.path = "/index.html"
        return super().send_head()

    def end_headers(self):
        # Always revalidate: a rebuilt main.dart.js must never be served from the browser cache.
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8080
    http.server.ThreadingHTTPServer(("127.0.0.1", port), SpaHandler).serve_forever()

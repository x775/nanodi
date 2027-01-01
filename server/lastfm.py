import collections
import hashlib
import ipaddress
import os
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

API_KEY = os.environ["LASTFM_API_KEY"]
SHARED_SECRET = os.environ["LASTFM_SHARED_SECRET"]
PORT = int(os.environ.get("PORT", "8417"))
LASTFM_API = "https://ws.audioscrobbler.com/2.0/"
LASTFM_AUTH = "https://www.last.fm/api/auth/"
METHODS = {"auth.getSession", "track.updateNowPlaying", "track.scrobble"}
MAXIMUM_REQUESTS_PER_MINUTE = 20
BLOCK_SECONDS = 60 * 60

# In-memory managment of addresses that send too many requests;
# block them for an hour, remove blocking after an hour. Repeat.
# TODO: This should be handled more elegantly, but works for now...
counts = collections.Counter()
counted_minute = 0
blocked = {}
lock = threading.Lock()


def allowed(address):
    global counted_minute
    now = time.monotonic()
    minute = int(now // 60)
    with lock:
        if minute != counted_minute:
            counts.clear()
            counted_minute = minute
            for expired in [a for a, until in blocked.items() if until <= now]:
                del blocked[expired]

        if blocked.get(address, 0) > now:
            return False

        counts[address] += 1
        if counts[address] > MAXIMUM_REQUESTS_PER_MINUTE:
            blocked[address] = now + BLOCK_SECONDS
            return False
        return True


def sign(params):
    text = "".join(k + params[k] for k in sorted(params) if k not in ("format", "callback"))
    return hashlib.md5((text + SHARED_SECRET).encode()).hexdigest()


class Handler(BaseHTTPRequestHandler):
    timeout = 10

    def log_message(self, format, *args):
        pass

    def address(self):
        # Caddy puts the visitor's IP in X-Forwarded-For, replacing anything
        # the visitor sent there. An IPv6 user can usually pick any address in
        # a /64, so a whole /64 counts as one address.
        ip = ipaddress.ip_address(self.headers.get("X-Forwarded-For", self.client_address[0]))
        return ip if ip.version == 4 else ipaddress.ip_network(f"{ip}/64", strict=False)

    def do_GET(self):
        if not allowed(self.address()):
            return self.send_error(429)

        url = urllib.parse.urlsplit(self.path)
        if url.path != "/auth":
            return self.send_error(404)

        callback = urllib.parse.parse_qs(url.query).get("cb", [""])[0]
        parts = urllib.parse.urlsplit(callback)

        # nanodi receives the callback on a one-off server on the user's device
        if parts.scheme != "http" or parts.hostname != "127.0.0.1":
            return self.send_error(400, "Unexpected callback")

        query = urllib.parse.urlencode({"api_key": API_KEY, "cb": callback})
        self.send_response(302)
        self.send_header("Location", f"{LASTFM_AUTH}?{query}")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_POST(self):
        if not allowed(self.address()):
            return self.send_error(429)

        if self.path != "/2.0/":
            return self.send_error(404)

        try:
            length = int(self.headers.get("Content-Length", 0))
        except ValueError:
            length = 0

        if length == 0 or length > 4096:
            return self.send_error(400)

        params = dict(urllib.parse.parse_qsl(self.rfile.read(length).decode("utf-8", "replace")))
        if params.get("method") not in METHODS:
            return self.send_error(400, "Unsupported method")

        params.pop("api_sig", None)
        params["api_key"] = API_KEY
        params["api_sig"] = sign(params)

        request = urllib.request.Request(
            LASTFM_API,
            data=urllib.parse.urlencode(params).encode(),
            headers={"User-Agent": "nanodi"},
        )
        try:
            with urllib.request.urlopen(request, timeout=15) as response:
                status, headers, body = response.status, response.headers, response.read()
        except urllib.error.HTTPError as error:
            # We return Last.fm's own errors as they are...
            status, headers, body = error.code, error.headers, error.read()
        except OSError:
            return self.send_error(502)

        self.send_response(status)
        self.send_header("Content-Type", headers.get("Content-Type", "application/json"))
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()

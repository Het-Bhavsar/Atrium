#!/usr/bin/env python3
# Copyright (c) 2026 Het Bhavsar
# SPDX-License-Identifier: Apache-2.0
"""Get the pod's live signals in your own Python. Needs nothing but Python 3.

Run it, open index.html, and switch on "Send live to". Change on_packet() to do what you like.
"""
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer


def on_packet(p):
    """One packet. p["kind"] is "light", "motion", "gyro" or "bone".

    light   p["counts"] = {"green": [...], "ir": [...], "red": [...], "ambient": [...]}  (the ones that are on)
    motion  p["mg"] = [[x, y, z], ...]
    gyro    p["dps"] = [[x, y, z], ...]  (degrees a second)
    bone    p["mg"] = [...], p["index"] = number of the first sample, p["gap"] = samples were lost before it
    always  p["rate_hz"], p["pod_ms"] (the pod's clock, first sample), p["rx_ms"] (this computer's), p["sequence"]
    """
    print(json.dumps(p), flush=True)


class Receiver(BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        for line in body.splitlines():
            on_packet(json.loads(line))
        self.send_response(204)
        self.end_headers()

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    print(f"Listening on http://127.0.0.1:{port}. Ctrl+C to stop.", file=sys.stderr)
    try:
        HTTPServer(("127.0.0.1", port), Receiver).serve_forever()
    except KeyboardInterrupt:
        pass

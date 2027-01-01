#!/usr/bin/env python3
"""Make a Docker image of the latest stable RouterOS for test-hotspot-install.py.

Usage: python3 dev/build-test-image.py   ->  local image mikrotik-test:<version>

A virtual router is upgraded with routeros-upgrade.rsc, so this also tests that script from version 7.24.7. About five minutes.
"""
import base64
import json
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

NAME, PORT, START = "mikrotik-test-image", 18096, "evilfreelancer/docker-routeros:7.24.7"
SCRIPT = (Path(__file__).resolve().parent.parent / "routeros-upgrade.rsc").read_text()


def rest(method, path, data=None):
    request = urllib.request.Request(f"http://127.0.0.1:{PORT}/rest{path}", method=method, data=None if data is None else json.dumps(data).encode(), headers={
        "Content-Type": "application/json", "Authorization": "Basic " + base64.b64encode(b"admin:").decode()})
    return json.loads(urllib.request.urlopen(request, timeout=20).read())


def main() -> int:
    subprocess.run(["docker", "run", "-d", "--platform", "linux/amd64", "--name", NAME, "--cap-add=NET_ADMIN", "--device=/dev/net/tun",
                    "-p", f"127.0.0.1:{PORT}:80", START], check=True, capture_output=True)
    try:
        sent, version, seen, limit = False, "", [], time.time() + 900
        while time.time() < limit and not any("DONE" in m or "STOP" in m for m in seen):
            time.sleep(4)
            try:
                version = rest("GET", "/system/resource")["version"].split()[0]
                if not sent:
                    rest("POST", "/execute", {"script": "/ip dns set servers=1.1.1.1"})
                    time.sleep(2)
                    rest("POST", "/execute", {"script": SCRIPT})
                    sent = True
                for entry in rest("GET", "/log"):
                    message = entry.get("message", "")
                    if message.startswith("upgrade:") and message not in seen:
                        seen.append(message)
                        print(message, flush=True)
            except OSError:
                pass  # the router restarts
        if not any("DONE" in m for m in seen):
            print("FAILED: the upgrade did not finish")
            return 1
        rest("POST", "/execute", {"script": '/execute script="/system shutdown"'})
        time.sleep(15)
        subprocess.run(["docker", "stop", "-t", "5", NAME], check=True, capture_output=True)
        subprocess.run(["docker", "commit", NAME, f"mikrotik-test:{version}"], check=True, capture_output=True)
        print(f"image ready: mikrotik-test:{version}")
        return 0
    finally:
        subprocess.run(["docker", "rm", "-f", "-v", NAME], capture_output=True)


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Look for sensitive data in the files of this public repository. Run it before each push.

Usage: python3 dev/check-public.py

Found: filled-in secrets, private keys, e-mail addresses, MAC addresses, real IP addresses, and the private words listed in
.git/private-words.txt (one per line: customers, servers). That list stays on the computer: git never publishes it.
"""
import ipaddress
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXAMPLES = {"1.2.3.4", "5.6.7.8", "1.1.1.1", "1.0.0.1", "8.8.8.8", "8.8.4.4"}
PLACEHOLDERS = {"", "CHANGE-ME"}


def findings(text: str, words: list[str]) -> list[str]:
    found = []
    for ip in re.findall(r"(?<![\d.])\d{1,3}(?:\.\d{1,3}){3}(?![\d.])", text):
        try:
            if ip not in EXAMPLES and not ipaddress.ip_address(ip).is_private:
                found.append(f"IP address {ip}")
        except ValueError:
            pass
    for mac in re.findall(r"(?<![0-9A-Za-z])(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}(?![0-9A-Za-z])", text):
        if mac.upper() != "AA-BB-CC-DD-EE-FF":
            found.append(f"MAC address {mac}")
    for mail in re.findall(r"[\w.+-]+@[\w-]+\.[\w.-]+", text):
        found.append(f"e-mail address {mail}")
    for name, value in re.findall(r'(?m)^\s*:local (\w*(?:[Ss]ecret|[Pp]assword)\w*) "([^"]*)"', text):
        if value not in PLACEHOLDERS:
            found.append(f"{name} is filled in")
    if re.search(r"-----BEGIN [A-Z ]*PRIVATE KEY", text):
        found.append("private key")
    for word in words:
        if re.search(rf"(?<!\w){re.escape(word)}(?!\w)", text, re.I):
            found.append(f"private word {word}")
    return sorted(set(found))


def main() -> int:
    listed = ROOT / ".git" / "private-words.txt"
    words = [w.strip() for w in listed.read_text().splitlines() if w.strip()] if listed.exists() else []
    if not words:
        print("WARNING: .git/private-words.txt is missing or empty, customer and server names are not checked")
    names = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], cwd=ROOT, check=True, capture_output=True, text=True)
    bad = 0
    for name in names.stdout.splitlines():
        path = ROOT / name
        if path.is_file():
            for item in findings(name + "\n" + path.read_text(errors="replace"), words):
                print(f"{name}: {item}")
                bad += 1
    print(f"{bad} problem(s): do not push" if bad else "NOTHING SENSITIVE FOUND")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())

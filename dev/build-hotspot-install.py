#!/usr/bin/env python3
"""Build hotspot-install.rsc from dev/hotspot-install.src.rsc, the pages in installation-manuelle/HotspotManagerFiles/ and the ACME script.

Usage: python3 dev/build-hotspot-install.py
"""
from pathlib import Path

from importlib import import_module

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "dev" / "hotspot-install.src.rsc"
ACME = ROOT / "dev" / "hotspot-acme-letsencrypt.rsc"
OUT = ROOT / "hotspot-install.rsc"
PAGES = ["login.html", "rlogin.html", "redirect.html", "logout.html", "status.html", "alogin.html", "error.html", "api.json"]
PLACEHOLDER = "hmservername.fr"
CHECKS = "# Checks: nothing is changed before they all pass\n"

ros_string = import_module("build-routeros-upgrade").ros_string


def page(name: str) -> str:
    """RouterOS line that writes one page, with the server name taken from $hmServer."""
    text = (ROOT / "installation-manuelle" / "HotspotManagerFiles" / name).read_bytes().decode("utf-8").replace("\r\n", "\n")
    parts = [f'"{ros_string(part)}"' for part in text.split(PLACEHOLDER)]
    return (f':set pageState [$putFile ($dir . "/{name}") ({" . $hmServer . ".join(parts)})]\n'
            f':set pagesText ($pagesText . " {name} " . $pageState . ",")\n'
            ':if ($pageState = "error") do={ :set pagesOk false }')


def code(text: str) -> str:
    """Drop comment and blank lines."""
    return "\n".join(line for line in text.splitlines() if line.strip() and not line.strip().startswith("#"))


def main() -> None:
    body = SRC.read_text(encoding="utf-8")
    for marker, value in (("#@FILES@", "\n".join(page(name) for name in PAGES)), ("#@ACME@", code(ACME.read_text(encoding="utf-8")))):
        if body.count(marker + "\n") != 1:
            raise SystemExit(f"marker {marker} not found once in {SRC.name}")
        body = body.replace(marker, value)
    header = "\n".join([
        "{",
        "# HotspotManager : installation complete du hotspot sur un routeur MikroTik, RouterOS 7.25.2 minimum",
        "# GENERE par dev/build-hotspot-install.py - ne modifier que les reglages ci-dessous",
        "# Creer d'abord le controleur et l'AP dans HotspotManager. La configuration en place est sauvegardee sur le routeur.",
        "# Peut etre relance sans risque. Messages dans le journal : \"hminstall:\" (\"acme:\" pour HTTPS)",
        "",
    ])
    # comments and indentation are kept for the settings only: a router refuses a script over 64 KB through its API
    settings, checks = body.split(CHECKS, 1)
    text = header + settings + "# La source commentee est dans dev/hotspot-install.src.rsc\n" + "\n".join(line.strip() for line in code(checks).splitlines()) + "\n}\n"
    size = len(text.encode("utf-8"))
    if size > 64000:
        raise SystemExit(f"{OUT.name}: {size} bytes, 64000 at most")
    OUT.write_text(text, encoding="utf-8")
    print(f"{OUT.name}: {size} bytes")


if __name__ == "__main__":
    main()

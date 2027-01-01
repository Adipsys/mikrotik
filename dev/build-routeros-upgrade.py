#!/usr/bin/env python3
"""Build routeros-upgrade.rsc (one file to paste or import) from dev/routeros-upgrade-step.rsc.

The task stores the script in /system script, adds a startup scheduler that runs it after each reboot,
then runs the first step. The script removes the scheduler itself on DONE or STOP.

Usage: python3 dev/build-routeros-upgrade.py   ->  writes routeros-upgrade.rsc
"""
from pathlib import Path

HERE = Path(__file__).resolve().parent
SRC = HERE / "routeros-upgrade-step.rsc"
OUT = HERE.parent / "routeros-upgrade.rsc"
POLICY = "ftp,reboot,read,write,policy,test,password,sniff,sensitive"


def ros_string(text: str) -> str:
    """Escape text for a RouterOS double-quoted string."""
    out = []
    for ch in text:
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif ch == "$":
            out.append("\\$")
        elif ch == "?":
            out.append("\\?")
        elif ch == "\n":
            out.append("\\r\\n")
        elif ch == "\r":
            continue
        elif ch == "\t":
            out.append("\\t")
        else:
            out.append(ch)
    return "".join(out)


def compact(text: str) -> str:
    """Drop comment lines, blank lines and indentation: RouterOS v7 logs the whole source when the script is added."""
    lines = (line.strip() for line in text.splitlines())
    return "\n".join(line for line in lines if line and not line.startswith("#")) + "\n"


def main() -> None:
    source = compact(SRC.read_text(encoding="utf-8"))
    task = "\n".join([
        "# Mise a jour automatique MikroTik v6 -> 6.49 -> v7 stable -> RouterBOOT (terminal, /import ou tache Cloutik)",
        "# GENERE par dev/build-routeros-upgrade.py a partir de dev/routeros-upgrade-step.rsc - ne pas modifier a la main",
        "# Installe le script upgrade-routeros et la tache de demarrage upgrade-auto, puis lance la premiere etape.",
        "# Chaque etape redemarre le routeur et la suivante part seule ; la tache est supprimee sur DONE ou STOP.",
        "# Suivi dans le journal : \"upgrade:\". A relancer apres un STOP.",
        '/system scheduler remove [find where name="upgrade-auto"]',
        '/system script remove [find where name="upgrade-routeros"]',
        f'/system script add name=upgrade-routeros policy={POLICY} dont-require-permissions=no source="{ros_string(source)}"',
        f'/system scheduler add name=upgrade-auto start-time=startup interval=0s policy={POLICY} '
        'on-event="/system script run upgrade-routeros"',
        ':log info "upgrade: script upgrade-routeros and scheduler upgrade-auto installed, first step starting"',
        "/system script run upgrade-routeros",
        "",
    ])
    OUT.write_text(task, encoding="utf-8")
    print(f"{OUT.name}: {len(task.encode())} bytes")


if __name__ == "__main__":
    main()

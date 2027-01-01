#!/usr/bin/env python3
"""Test hotspot-install.rsc and its two loaders on three throwaway MikroTik CHR (Docker). About four minutes, Internet access needed.

Usage: python3 dev/test-hotspot-install.py [RouterOS version]

Not covered, to be tested on a real router: the Let's Encrypt certificate and IP Cloud (replaced here by a local
certificate), the portal, RADIUS and CoA.
"""
import base64, difflib, functools, http.server, json, re, subprocess, sys, tempfile, threading, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSION = sys.argv[1] if len(sys.argv) > 1 else "7.25.3"
SECRET = "zzTestSecret"
FQDN = "zz.sn.mynetname.net"
HM, ACME = "example.com", "acme-v02.api.letsencrypt.org"
SETTINGS = {"hmServer": HM, "hmIp": "192.0.2.10", "radiusSecret": SECRET}
DONE, STOP = "DONE: installation completed", "network access it needs, nothing was changed"
failures = []


def replace_once(text, pairs):
    for old, new in pairs:
        assert text.count(old) == 1, f"found {text.count(old)} time(s): {old}"
        text = text.replace(old, new)
    return text


def fill(text, **values):
    for name, value in values.items():
        text, n = re.subn(rf'(?m)^:local {name} ".*"$', f':local {name} "{value}"', text, count=1)
        assert n == 1, name
    return text


script = (ROOT / "hotspot-install.rsc").read_text()
loader = (ROOT / "loaders/hotspot-install.rsc").read_text()
check_script = (ROOT / "hotspot-check.rsc").read_text()
general_loader = (ROOT / "loaders/hotspot-compliance.rsc").read_text()
block = lambda text: text[text.index("# --- Obligatoires"):text.index('\n:local walledGarden ""')]
assert block(script) == block(loader), "the settings of the loader are not those of the script"
download = lambda text: re.sub(r'(?m)^ *:global hminstallSettings \{.*$', "", text[text.index("# Telechargement et lancement"):])
assert download(loader) == download(general_loader), "the two loaders do not download the script in the same way"
# CHR has no IP Cloud and cannot get a real certificate
script = replace_once(script, (
    (":set fqdn [/ip cloud get dns-name]", f':set fqdn "{FQDN}"'), ("/ip cloud force-update", ""),
    ("[/certificate find acme-managed name=$certName]", "[/certificate find name=$certName]"),
    (":set existingDomains [:tostr [/certificate get $certificateId domain-names]]", ":set existingDomains $fqdn"),
    ("/certificate add-acme name=$certName domain-names=$fqdn", "/certificate add name=$certName common-name=$fqdn; /certificate sign $certName")))

check_script = replace_once(check_script, (
    (":local fqdn [:tostr [/ip cloud get dns-name]]", f':local fqdn "{FQDN}"'), (":local ddns [:tostr [/ip cloud get ddns-enabled]]", ':local ddns "yes"'),
    ("[/certificate find acme-managed name=$fqdn]", "[/certificate find name=$fqdn]")))


# 7.25 is not published for Docker: image made on this computer by build-test-image.py
IMAGE = f"mikrotik-test:{VERSION}"
if subprocess.run(["docker", "image", "inspect", IMAGE], capture_output=True).returncode:
    IMAGE = f"evilfreelancer/docker-routeros:{VERSION}"
    if VERSION.startswith("7.25"):
        sys.exit(f"image mikrotik-test:{VERSION} not found: run python3 dev/build-test-image.py, then give its version to this test")


class Router:
    def __init__(self, name, port):
        self.name, self.port = name, port
        subprocess.run(["docker", "run", "-d", "--platform", "linux/amd64", "--name", name, "--cap-add=NET_ADMIN", "--device=/dev/net/tun",
                        "-p", f"127.0.0.1:{port}:80", IMAGE], check=True, capture_output=True)

    def rest(self, method, path, data, timeout=58):
        request = urllib.request.Request(f"http://127.0.0.1:{self.port}/rest{path}", method=method, data=None if data is None else json.dumps(data).encode(), headers={
            "Content-Type": "application/json", "Authorization": "Basic " + base64.b64encode(b"admin:").decode()})
        return json.loads(urllib.request.urlopen(request, timeout=timeout).read())

    def run(self, code, timeout=58):
        return self.rest("POST", "/execute", {"script": code, "as-string": True}, timeout)["ret"].replace("\r", "")

    def setup(self):
        for _ in range(60):
            try:
                self.run(":put 1", 3)
                break
            except OSError:
                time.sleep(1)
        self.run("/interface bridge add name=bridge; /ip address add address=10.5.50.1/24 interface=bridge; "
                 "/ip pool add name=p ranges=10.5.50.2-10.5.50.254; /ip dhcp-server network add address=10.5.50.0/24; "
                 "/ip dhcp-server add name=dhcp1 interface=bridge address-pool=p disabled=no; /ip dns set servers=1.1.1.1; :delay 3s")

    def config(self):
        text = re.sub(r"\\\n\s*", "", self.run("/export show-sensitive"))
        # keymat-provider: added or removed by RouterOS on its own
        return [l for l in text.splitlines() if not l.startswith("#") and "keymat-provider" not in l and "qkd" not in l]

    def backups(self):
        return set(self.run(':foreach f in=[/file find where name~"before-hminstall"] do={ :put [/file get $f name] }').split())

    def log(self):
        return [entry.get("message", "") for entry in self.rest("GET", "/log", None)]

    def case(self, title, code, expect, same=True, backup=False, before="", after=""):
        old, backups, start = self.config(), self.backups(), time.time()
        logged = len(self.log())
        out = self.run(f"{before}\n:do {code.strip()} on-error={{}}\n{after}")
        # the output of /import inside a script is not always returned: read the log too
        messages = "\n".join(self.log()[logged:])
        out += messages
        new, errors = self.config(), []
        if expect not in out:
            errors.append(f"expected message not found: {expect}\n{out[-900:]}")
        if same and old != new:
            errors.append("configuration changed:\n" + "\n".join(difflib.unified_diff(old, new, n=0, lineterm="")))
        # a new backup (2 files) and the previous one are kept, the older ones are removed, the other files are not touched
        found, ours = self.backups(), {f for f in backups if re.fullmatch(r"(flash/)?before-hminstall-[0-9-]+\.(backup|rsc)", f)}
        previous = max((f.rsplit(".", 1)[0] for f in ours), default="")
        wanted = {f for f in backups if f not in ours or f.rsplit(".", 1)[0] == previous} if backup else backups
        if len(found - backups) != (2 if backup else 0) or found & backups != wanted:
            errors.append(f"backups: {sorted(found)}, before: {sorted(backups)}")
        left = self.run(':put [:len [/system script environment find where name~"hminstall"]]; :put [:len [/file find where name~"loader-"]]').split()
        if left != ["0", "0"]:
            errors.append(f"settings or file left by the loader: {left}")
        if SECRET in messages:
            errors.append("RADIUS secret written in the log")
        if errors:
            failures.append(title)
        print(f"{'FAILED' if errors else 'ok':7}{title} ({time.time() - start:.0f} s)" + "".join("\n   " + e for e in errors), flush=True)

    def remove(self):
        subprocess.run(["docker", "rm", "-f", "-v", self.name], capture_output=True)


def versions(r):
    """Minimum version, read in the same way by the script, its loaders and the check."""
    for name, text in (("script", script), ("loader", loader), ("general loader", general_loader), ("check", check_script)):
        start = text.index(":local ver [/system resource get version]")
        end = text.index(" < 72502)", start)
        read, test = text[start:end].rsplit(":if (", 1)
        for version, old in (("6.49.24 (long-term)", True), ("7.9", True), ("7.24.8 (long-term)", True), ("7.25 (stable)", True), ("7.25.1 (stable)", True),
                             ("7.25rc3 (testing)", True), ("7.25.2 (stable)", False), ("7.25.10 (stable)", False), ("7.26beta2 (testing)", False),
                             ("7.26 (stable)", False), ("7.30.1", False), ("8.0", False)):
            code = read.replace("[/system resource get version]", f'"{version}"') + f":put ({test} < 72502)"
            got = r.run("{" + code + "}").strip()
            if got != str(old).lower():
                failures.append(f"version {version}, {name}")
                print(f"FAILED {name}: {version} too old = {got}")
    print("ok     versions accepted and refused")


def nominal(r):
    r.setup()
    versions(r)
    r.case("RouterOS 7.25.1", fill(script.replace("[/system resource get version]", '"7.25.1 (stable)"'), **SETTINGS), "STOP RouterOS 7.25.2 minimum")
    r.case("installation with the loader", fill(web_loader, **SETTINGS), DONE, same=False, backup=True)
    config = "\n".join(r.config())
    for wanted in (f"secret={SECRET}", "address=192.0.2.10", "idle-timeout=none", "html-directory=HotspotManagerFiles", f"dns-name={FQDN}"):
        if wanted not in config:
            failures.append(wanted)
            print("FAILED not in the configuration:", wanted)
    # older backups to be removed, and files that only look like them
    r.run("; ".join(f'/file add name="before-hminstall-{n}" contents="zz"' for n in (
        "2020-01-01-000000.rsc", "2020-01-01-000000.backup", "2025-06-30-235959.rsc", "notes.txt", "2020-01-01-client.rsc")) + "; :delay 2s")
    assert len(r.backups()) == 7, r.backups()
    r.case("second run with the loader", fill(web_loader, **SETTINGS), DONE, backup=True)
    r.case("script filled in by hand", fill(script, **SETTINGS), DONE, backup=True)
    r.case("optional settings through the loader", fill(web_loader, **SETTINGS, macAuth="yes", radiusAuthPort="1645"), DONE, same=False, backup=True)
    config = "\n".join(r.config())
    if "authentication-port=1645" not in config or "mac-auth-mode=mac-as-username-and-password" not in config:
        failures.append("optional settings")
        print("FAILED optional settings not applied")
    r.case("backup that cannot be completed", fill(replace_once(script, ((":do { /export file=$bk } on-error={}", ""),)), **SETTINGS),
           "could not be saved, nothing was changed")
    check(r)


def check(r):
    """Health check (read only), on a router already installed by nominal()."""
    r.case("check, everything right", check_script, "ALL OK")
    for title, broken, message in (
            ("RADIUS", "/radius disable [find]", "no RADIUS server for the hotspot"), ("CoA", "/radius incoming set accept=no", "CoA is off"),
            ("fasttrack", "/ip firewall filter add chain=forward action=fasttrack-connection connection-state=established,related", "fasttrack is on"),
            ("NTP", "/system ntp client set enabled=no", "NTP client is off"),
            ("option 114", '/ip dhcp-server option set [find where code=114] value="\'https://zz/api\'"', "expected 'https://"),
            ("HTTPS", "/ip hotspot profile set [find where name=HotspotManager] login-by=http-pap", "https and http-pap needed"),
            ("api.json", '/file set [find where name="HotspotManagerFiles/api.json"] contents="zz"', "is not a captive portal file")):
        r.run(broken + "; :delay 1s")
        r.case(f"check, {title} wrong", check_script, message)
    r.case("check, number of problems", check_script, " 8 problem(s)")  # turning HTTPS off also removes the certificate
    r.run("/ip hotspot disable [find]")
    r.case("check, no active hotspot", check_script, "no active hotspot server calling HM")


def errors(r):
    r.setup()
    r.case("general mode, no hotspot", web_general, "no active HotspotManager hotspot on this router, nothing was changed")
    r.case("loader without settings", web_loader, "3 setting(s) to correct")
    r.case("real download from GitHub, without settings", loader, "setting(s) to correct")
    # routers upgraded from an old version do not always trust the built-in authorities: allowed for the download, then put back
    for value in ("untrusted", "mqtt,dns"):
        r.run(f"/certificate settings set builtin-trust-store={value}")
        r.case(f"real download, built-in authorities: {value}", loader, "setting(s) to correct")
        kept = r.run(":put [:tostr [/certificate settings get builtin-trust-store]]").strip()
        if kept != value:
            failures.append(f"trust store {value}")
            print(f"FAILED trust store not put back: {kept}")
    r.run("/certificate settings set builtin-trust-store=default")
    r.case("loader, download impossible", fill(web_loader.replace(web, web + "/missing"), **SETTINGS), "could not be downloaded, nothing was changed")
    r.case("wrong server name", fill(script, **{**SETTINGS, "hmServer": "zz-nope.example.com"}), STOP)
    r.case("wrong port for the logs", fill(web_loader, **SETTINGS, syslogPort="99999"), "syslogPort is not a port number")
    for value in ("*", "https://zz.example.com", "*.zz.example.com, zz.example.org", "zz.example.com,"):
        r.case(f"wrong walled garden: {value}", fill(web_loader, **SETTINGS, walledGarden=value), "walledGarden must be site names")
    # logs: port 514 unless another one is given, also on a router already configured
    for title, port, values, same in (("logs, default port", "514", {}, False), ("logs, port 537", "537", {"syslogPort": "537"}, False),
                                      ("logs, port 537 again", "537", {"syslogPort": "537"}, True)):
        r.case(title, fill(web_loader, **SETTINGS, sendLogs="yes", **values), DONE, same=same, backup=True)
        set_port = r.run(':put [/system logging action get [find where name="LogHM"] remote-port]').strip()
        if set_port != port:
            failures.append(title)
            print(f"FAILED logs sent to port {set_port}")


    # logs already sent to HotspotManager by an action with another name: used as it is, never a second one
    rules = lambda: r.run(':foreach l in=[/system logging find where action~"LogHM" && !disabled] do={ :put [/system logging get $l action] }').split()
    clean = '/system logging remove [find where action~"LogHM"]; /system logging action remove [find where name~"LogHM"]; :delay 1s'
    other = "/system logging action add name=LogHMzz target=remote remote={} remote-port=514; /system logging add topics=firewall action=LogHMzz; :delay 1s"
    logs = fill(web_loader, **SETTINGS, sendLogs="yes")
    for title, before, wanted in (("logs, action with another name", clean + "; " + other.format("192.0.2.10"), ["LogHMzz"]),
                                  ("logs already sent twice", clean + "; " + other.format("192.0.2.10") + "; /system logging action add name=LogHM target=remote remote=192.0.2.10; "
                                   "/system logging add topics=firewall action=LogHM", ["LogHM"]),
                                  ("logs also sent to another server", clean + "; " + other.format("192.0.2.99"), ["LogHMzz", "LogHM"])):
        out = r.run(before + '; :put "prepared"')
        assert "prepared" in out, out
        r.case(title, logs, "traffic logs sent to 192.0.2.10:514", same=False, backup=True)
        if rules() != wanted:
            failures.append(title)
            print("FAILED logging rules:", rules())
        r.case(title + ", again", logs, DONE, backup=True)
    r.run(clean)
    r.case("logs, port 537 on a clean router", fill(web_loader, **SETTINGS, sendLogs="yes", syslogPort="537"), "traffic logs sent to 192.0.2.10:537", same=False, backup=True)
    sites = lambda: r.run(":foreach w in=[/ip hotspot walled-garden find where !dynamic] do={ :put [/ip hotspot walled-garden get $w dst-host] }").split()
    old, values = sites(), {"sendLogs": "yes", "syslogPort": "537"}
    r.case("other sites open before the login", fill(web_loader, **SETTINGS, **values, walledGarden="*.zz.example.com,zz.example.org"), DONE, same=False, backup=True)
    r.case("same sites again, one more", fill(web_loader, **SETTINGS, **values, walledGarden="zz.example.org,*zztest*,*.zz.example.com"), DONE, same=False, backup=True)
    if sites() != old + ["*.zz.example.com", "zz.example.org", "*zztest*"]:
        failures.append(f"walled garden: {sites()}")
        print("FAILED walled garden:", sites())
    r.case("no site given, nothing removed", fill(web_loader, **SETTINGS, **values), DONE, backup=True)


def general(r):
    """General mode, on a router already installed by network()."""
    portal = "https://{}/hotspot.php?login_url=\\$(link-login-only)"
    r.case("general mode, nothing to change", web_general, DONE, backup=True)
    # own RADIUS, CoA, logs, DNS and login methods: never changed
    r.run('/radius set [find] secret=zzOther address=192.0.2.77; /radius incoming set accept=no; /ip dns set servers=1.0.0.1; /ip hotspot user profile set [find where default=yes] shared-users=3; '
          '/ip hotspot profile set [find where name="HotspotManager"] login-by=http-pap,https,cookie; /system logging action add name=zz target=remote remote=192.0.2.88; /system logging add topics=firewall action=zz; '
          '/ip hotspot walled-garden remove [find where !dynamic]; :delay 1s')
    r.case("general mode, own settings kept", web_general, "WARNING CoA is off", backup=True)
    # what is damaged is put right: page, HTTPS, fasttrack, clock
    r.run('/ip hotspot profile set [find where name="HotspotManager"] login-by=http-pap ssl-certificate=none dns-name=""; /ip firewall filter enable [find where action=fasttrack-connection && !dynamic]; '
          '/system ntp client set enabled=no; /file set [find where name="HotspotManagerFiles/login.html"] contents="zz"; :delay 1s')
    r.case("general mode, repair", web_general, "login.html fixed", same=False, backup=True)
    config = "\n".join(r.config())
    page = lambda name: r.run(f':put [/file get [find where name="{name}"] contents]')
    fasttrack = r.run(":put [/ip firewall filter get [find where action=fasttrack-connection && !dynamic] disabled]").strip()
    if f"dns-name={FQDN}" not in config or "https" not in config or fasttrack != "true" or "set enabled=yes" not in config or f"https://{HM}/hotspot.php" not in page("HotspotManagerFiles/login.html"):
        failures.append("general mode, repair incomplete")
        print("FAILED repair incomplete, fasttrack disabled:", fasttrack)
    # second HotspotManager hotspot with another server, and the portal of somebody else
    for i, (folder, text) in enumerate((("zzhm", portal.format("www.example.com")), ("zzother", "https://portal.example.org/")), 2):
        r.run(f'/interface bridge add name=br{i}; /ip address add address=10.5.{i}.1/24 interface=br{i}; /ip pool add name=p{i} ranges=10.5.{i}.2-10.5.{i}.9; '
              f'/ip dhcp-server network add address=10.5.{i}.0/24; /ip dhcp-server add name=dhcp{i} interface=br{i} address-pool=p{i} disabled=no; '
              f'/ip hotspot profile add name={folder} html-directory={folder} login-by=http-pap; /ip hotspot add name={folder} interface=br{i} profile={folder} disabled=no; :delay 2s; '
              f':do {{ /file remove [find where name="{folder}/login.html"] }} on-error={{}}; /file add name="{folder}/login.html" contents="{text}"; :delay 1s')
    other = page("zzother/login.html")
    r.case("general mode, two HotspotManager hotspots", web_general, "general mode, server example.com;www.example.com, 2 hotspot(s)", same=False, backup=True)
    profiles = r.run(':foreach p in=[/ip hotspot profile find] do={ :put ([/ip hotspot profile get $p name] . " " . [:tostr [/ip hotspot profile get $p login-by]]) }').splitlines()
    state = {line.split()[0]: "https" in line for line in profiles if line.strip()}
    if not (state["HotspotManager"] and state["zzhm"] and not state["zzother"] and page("zzother/login.html") == other
            and "https://www.example.com/hotspot.php" in page("zzhm/login.html") and f"https://{HM}/hotspot.php" in page("HotspotManagerFiles/login.html")):
        failures.append("general mode, two hotspots: wrong result")
        print("FAILED two hotspots:", state)
    r.case("general mode, two hotspots again", web_general, DONE, backup=True)
    r.run("/radius remove [find]")
    r.case("general mode, no RADIUS server", web_general, "FINISHED WITH 1 PROBLEM(S)", backup=True)
    r.run(f'/file set [find where name="zzhm/login.html"] contents="{portal.format("wrong_name")}"; :delay 1s')
    r.case("general mode, server name not readable", web_general, "server name not found in zzhm/login.html, nothing was changed")
    r.run("/ip hotspot disable [find where name!=zzother]")
    r.case("general mode, only the portal of somebody else", web_general, "no active HotspotManager hotspot")


def network(r):
    r.setup()
    dns = "/ip dns static add name={} address=192.0.2.1"
    clean = "/ip dns static remove [find where !dynamic]; /ip dns cache flush"
    hand = fill(script, **SETTINGS)
    r.case("HotspotManager unreachable", hand, "HotspotManager cannot be reached", before=dns.format(HM), after=clean)
    r.case("Let's Encrypt unreachable", hand, "Let's Encrypt cannot be reached", before=dns.format(ACME), after=clean)
    r.case("no DNS", hand, "no name can be resolved", before='/ip dns set servers=""; /ip dhcp-client set [find] use-peer-dns=no; /ip dns cache flush',
           after="/ip dhcp-client set [find] use-peer-dns=yes; /ip dns set servers=1.1.1.1")
    r.case("no route", hand, "Network unreachable", before="/ip dhcp-client set [find] add-default-route=no; :delay 2s",
           after="/ip dhcp-client set [find] add-default-route=yes; :delay 2s")
    r.case("wrong value for disableServices", fill(web_loader, **SETTINGS, disableServices="maybe"), "disableServices must be yes or no")
    # administration services: only a warning by default, turned off on request, WinBox and WebFig never
    services = lambda: set(r.run(":foreach s in=[/ip service find where !disabled && !dynamic] do={ :put [/ip service get $s name] }").split())
    closed, before = {"telnet", "ssh", "ftp", "api", "api-ssl"}, services()
    assert closed | {"winbox", "www"} <= before, before
    r.case("services: a warning only", hand, "services open on the router: ", same=False, backup=True)
    if services() != before:
        failures.append("services changed without being asked")
    off = fill(web_loader, **SETTINGS, disableServices="yes")
    r.run("/ip firewall filter add chain=forward action=fasttrack-connection connection-state=established,related")
    r.case("services turned off", off, "services turned off: ", same=False, backup=True)
    # fasttrack is turned off at the same time, the rule is kept
    rules = r.run(":foreach f in=[/ip firewall filter find where action=fasttrack-connection && !dynamic] do={ :put [/ip firewall filter get $f disabled] }").split()
    if rules != ["true"]:
        failures.append(f"fasttrack not turned off: {rules}")
    if services() != before - closed:
        failures.append(f"services left on: {sorted(services())}")
    r.case("services already off", off, DONE, backup=True)
    general(r)


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


routers = []
with tempfile.TemporaryDirectory() as folder:
    (Path(folder) / "hotspot-install.rsc").write_text(script)
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=folder))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        for i in range(1, 4):
            routers.append(Router(f"mikrotik-test-{i}", 18080 + i))
        host = subprocess.run(["docker", "exec", routers[0].name, "getent", "hosts", "host.docker.internal"], check=True, capture_output=True, text=True).stdout.split()[0]
        web = f"http://{host}:{server.server_port}"
        # the local version is tested, not the one online
        web_loader = replace_once(loader, (("https://raw.githubusercontent.com/Adipsys/mikrotik/stable", web), ("check-certificate=yes", "check-certificate=no")))
        web_general = replace_once(general_loader, (("https://raw.githubusercontent.com/Adipsys/mikrotik/stable", web), ("check-certificate=yes", "check-certificate=no")))
        with ThreadPoolExecutor() as pool:
            for job in [pool.submit(job, router) for job, router in zip((nominal, errors, network), routers)]:
                job.result()
    finally:
        for router in routers:
            router.remove()
print(f"\n{len(failures)} FAILURE(S): {', '.join(failures)}" if failures else "\nALL OK")
sys.exit(bool(failures))

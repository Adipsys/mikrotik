# MikroTik + HotspotManager

[Français](README.md) · **English**

How to install the **HotspotManager** captive portal on a MikroTik router, or bring an installed router back into line.

## Which script?

| Situation | Script | Result in the log |
|---|---|---|
| RouterOS before 7.25.2 | [`loaders/routeros-upgrade.rsc`](loaders/routeros-upgrade.rsc) | `upgrade: DONE` |
| New hotspot, or HotspotManager server to change | [`loaders/hotspot-install.rsc`](loaders/hotspot-install.rsc) | `hminstall: DONE` |
| HotspotManager hotspot already in service, to update | [`loaders/hotspot-compliance.rsc`](loaders/hotspot-compliance.rsc) | `hminstall: DONE` |
| Check the router without changing anything | [`hotspot-check.rsc`](hotspot-check.rsc) | `hmcheck: … ALL OK` |

The files in `loaders/` are short: they download the latest version of the script, then run it.

## 1. Before you start

- The controller and the AP are created in HotspotManager, as described in the
  [documentation](https://docs.adipsys.com/content/20/17/en/mikrotik.html) (account required).
- The router has Internet access, and the WiFi network has an IP address and a DHCP server.

## 2. Upgrade RouterOS

Only if the version is lower than 7.25.2. `/system resource print` shows it.

1. Open [`loaders/routeros-upgrade.rsc`](loaders/routeros-upgrade.rsc) and copy the whole text.
2. In WinBox, open **New Terminal** and paste.
3. Wait for `upgrade: DONE` in **Log** before going on.

The router **reboots several times** and goes on by itself: plan an interruption. It backs up its configuration before it changes
version.

## 3. Install the hotspot

1. Open [`loaders/hotspot-install.rsc`](loaders/hotspot-install.rsc) and copy the whole text into an editor.
2. Fill in the settings at the top of the text, nothing else.
3. In WinBox, open **New Terminal** and paste.
4. Wait for `hminstall: DONE` in **Log**.

> The completed text contains the RADIUS secret: do not share it.

**Required settings**

| Setting | Value |
|---|---|
| `hmServer` | Name of the HotspotManager server, without `https://`. Example: `wifi.example.com` |
| `hmIp` | IP address of this server |
| `radiusSecret` | RADIUS secret, the same as in HotspotManager |
| `sendLogs` | `yes` to send the traffic logs to HotspotManager, otherwise `no` |

<details>
<summary><b>Optional settings</b>: leave them as they are if you do not need them</summary>

| Setting | Use |
|---|---|
| `hsInterface` | Interface of the WiFi network, if it is neither `bridge` nor the one of the existing hotspot |
| `coaIp` | Address that sends the CoA messages, if it is not `hmIp` |
| `macAuth` | Authentication by MAC address: `keep` changes nothing, `yes` turns it on, `no` turns it off |
| `disableServices` | `yes` turns off telnet, ssh, ftp, api and api-ssl. WinBox and WebFig are not changed |
| `dnsServers` | DNS servers, separated by commas |
| `radiusAuthPort`, `radiusAcctPort`, `coaPort` | Ports, if they are not 1812, 1813 and 3799 |
| `syslogPort` | Port of the logs, if it is not 514 |
| `walledGarden` | Sites open before the login: `*.example.com,help.example.org` |

</details>

**What the script does**

- It checks everything first. If something is missing, it stops **without changing anything** and gives all the causes.
- It backs up the configuration on the router: files `before-hminstall-…`. They contain secrets, do not share them.
- It configures RADIUS, CoA, the portal pages, the Let's Encrypt HTTPS certificate and the automatic detection of the portal.
- It turns off fasttrack, which does not work with speed limits and quotas.
- It installs the portal pages in `HotspotManagerFiles`. If a hotspot already exists, it keeps its folder and replaces the pages in
  it: the old ones stay next to the new ones, as `.bak`.
- It does not change the firewall: it warns if a rule may block the CoA messages.

It can be run again: if everything is already right, it changes nothing.

## 4. Update a hotspot already in service

Paste [`loaders/hotspot-compliance.rsc`](loaders/hotspot-compliance.rsc) into **New Terminal**. There is nothing to fill in: the
server is read in the pages of the router.

It corrects the pages, the certificate, the automatic detection of the portal, the clock and fasttrack. It does not change RADIUS,
CoA, the logs or the DNS servers.

## 5. Check

1. Download [`hotspot-check.rsc`](https://raw.githubusercontent.com/Adipsys/mikrotik/stable/hotspot-check.rsc), drag it into **Files**
   on the router, then run `/import file-name=hotspot-check.rsc` in the terminal. It changes nothing. In **Log**, the last `hmcheck:`
   line must end with `ALL OK`. Then delete the file.
2. Connect a phone to the WiFi: the portal must open by itself, without a warning.

## Troubleshooting

The messages are in **Log**. Correct the cause, then run the same script again.

| Message | What to do |
|---|---|
| `loader: … could not be downloaded` | The router cannot reach `raw.githubusercontent.com`: check Internet and DNS, or install [without access to GitHub](#without-access-to-github) |
| `RouterOS 7.25.2 minimum` | Do [step 2](#2-upgrade-routeros) first |
| `… setting(s) to correct` | Correct the settings listed just above in the log |
| `no IP address on interface …`, `no DHCP server on interface …` | Configure the WiFi network, or correct `hsInterface` |
| `hotspot is blocked by device-mode` | Run `/system/device-mode/update mode=advanced`, then confirm on the router as it asks |
| `HotspotManager cannot be reached`, `Let's Encrypt cannot be reached` | Open HTTPS access from the router to these servers |
| `HTTPS IS NOT READY` | Read the `acme:` messages, correct, then run again |
| `identity … kept` | The name of the router is not its MAC address: it must be the NAS-ID in HotspotManager |
| `the firewall may block CoA messages` | Allow the CoA port (UDP 3799) from HotspotManager |

## Without access to GitHub

1. [Download the repository (zip)](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip) on a computer.
2. Fill in the settings at the top of `hotspot-install.rsc`, in the main folder.
3. Drag this file into **Files** on the router, then run in the terminal:

```routeros
/import file-name=hotspot-install.rsc
```

4. Then delete the file from the router: it contains the RADIUS secret.

The router must still reach HotspotManager and Let's Encrypt.

## Contents

| Location | Contents |
|---|---|
| `loaders/` | Short texts to paste, always up to date |
| `hotspot-install.rsc`, `routeros-upgrade.rsc` | Full scripts, downloaded by the loaders |
| `hotspot-check.rsc` | Read-only check |
| `installation-manuelle/` | Portal pages, for an installation without the script (not recommended). **Not needed if you use the script**: it already contains them |
| `dev/` | Sources and tests, to maintain this repository |

{
# Loader: downloads hotspot-install.rsc from the stable branch of github.com/Adipsys/mikrotik and runs it with the settings below.
# Paste this text once (Cloutik task or terminal). New versions are picked up from the stable branch.
# Needs HTTPS access to raw.githubusercontent.com. Messages: router log, prefix "loader:", then "hminstall:"
# The completed text contains the RADIUS secret: do not publish it
# ============================================================
# SETTINGS: fill in these lines, nothing else
# ============================================================

# --- Required: the script stops if one of these is missing ---
# HotspotManager server name, without https://
:local hmServer "wifi.example.com"
# HotspotManager IP address
:local hmIp ""
# RADIUS secret, the same as in HotspotManager
:local radiusSecret "CHANGE-ME"
# Send user traffic logs to HotspotManager (legal logs): yes or no
:local sendLogs "no"

# --- Optional: leave as is if you do not need them ---
# Interface of the hotspot network, with an IP address and a DHCP server
# (empty: the interface of the existing HotspotManager hotspot, or "bridge" for a new installation)
:local hsInterface ""
# IP address that sends the CoA messages, if it is not hmIp
:local coaIp ""
# Authentication by MAC address: keep (not changed), yes or no
:local macAuth "keep"
# Turn off telnet, ssh, ftp, api and api-ssl on the router: yes or no (no: only a warning). WinBox and WebFig are not changed.
# Do not use yes if the router is managed through one of these services
:local disableServices "no"
# DNS servers, for example DNS Protect: "1.2.3.4,5.6.7.8" (empty: not changed)
:local dnsServers ""
# RADIUS and CoA ports, the same as in HotspotManager
# (empty: the ports already set on the router, or 1812, 1813 and 3799 for a new installation)
:local radiusAuthPort ""
:local radiusAcctPort ""
:local coaPort ""
# Port of HotspotManager that receives the logs (empty: 514)
:local syslogPort ""
# Other sites open before the login, separated by commas, without https:// or path: "*.example.com,help.example.org" (empty: none)
# Each site is added only once. Removing a site from this list does not remove it from the router
:local walledGarden ""

# ============================================================
# Download and run
# ============================================================

:local name "hotspot-install.rsc"
:local url ("https://raw.githubusercontent.com/Adipsys/mikrotik/stable/" . $name)
:local dst ("loader-" . $name)
:local ver [/system resource get version]
:local d1 [:find $ver "."]
:local minor ""
:local pos ($d1 + 1)
:while ([:pick $ver $pos] ~ "^[0-9]\$") do={ :set minor ($minor . [:pick $ver $pos]); :set pos ($pos + 1) }
:local major [:tonum [:pick $ver 0 $d1]]
:if (($major < 7) || (($major = 7) && ([:tonum $minor] < 23))) do={
    :log error ("loader: RouterOS 7.23 minimum, this router runs " . $ver . ": run routeros-upgrade.rsc first")
    :error ("loader: RouterOS 7.23 minimum, this router runs " . $ver)
}
:do { /file remove [find where name=$dst] } on-error={}
# The certificate of GitHub is always checked. Some routers do not trust the authorities built in RouterOS (often after an
# upgrade): they are allowed for this download only, then the setting is put back.
# Built with :parse because old RouterOS versions do not know this setting and must still get the message about the version
:local trust [[:parse ":return [:tostr [/certificate settings get builtin-trust-store]]"]]
:local setTrust [:parse "/certificate settings set builtin-trust-store=\$1"]
:local trusted ($trust ~ "default|all|fetch")
:if ($trusted = false) do={
    :log info "loader: built-in certificate authorities allowed for the download"
    :if ($trust = "untrusted") do={ $setTrust "fetch" } else={ $setTrust ($trust . ",fetch") }
}
:local downloaded false
:do { /tool fetch url=$url dst-path=$dst check-certificate=yes; :set downloaded true } on-error={}
:if ($trusted = false) do={ $setTrust $trust }
:local failed false
:if ($downloaded = true) do={
    :log info ("loader: " . $name . " downloaded, running it")
    :global hminstallSettings {"hmServer"=$hmServer; "hmIp"=$hmIp; "radiusSecret"=$radiusSecret; "sendLogs"=$sendLogs; "hsInterface"=$hsInterface; "coaIp"=$coaIp; "macAuth"=$macAuth; "disableServices"=$disableServices; "dnsServers"=$dnsServers; "radiusAuthPort"=$radiusAuthPort; "radiusAcctPort"=$radiusAcctPort; "coaPort"=$coaPort; "syslogPort"=$syslogPort; "walledGarden"=$walledGarden}
    :do { /import file-name=$dst } on-error={ :set failed true }
    # normally already removed by the script: done again in case it could not start
    :set hminstallSettings
    /system script environment remove [find where name="hminstallSettings"]
}
:do { /file remove [find where name=$dst] } on-error={}
:if ($downloaded = false) do={
    :log error ("loader: " . $name . " could not be downloaded, nothing was changed: the cause is in the log just above")
    :error ("loader: " . $name . " could not be downloaded, nothing was changed")
}
:if ($failed = true) do={
    :log error ("loader: " . $name . " stopped, see the hminstall: messages above")
    :error ("loader: " . $name . " stopped, see the hminstall: messages above")
}
}

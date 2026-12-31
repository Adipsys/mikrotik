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
# DNS servers, for example DNS Protect: "1.2.3.4,5.6.7.8" (empty: not changed)
:local dnsServers ""
# RADIUS and CoA ports, the same as in HotspotManager
# (empty: the ports already set on the router, or 1812, 1813 and 3799 for a new installation)
:local radiusAuthPort ""
:local radiusAcctPort ""
:local coaPort ""

# ============================================================
# Download and run
# ============================================================

:local name "hotspot-install.rsc"
:local url ("https://raw.githubusercontent.com/Adipsys/mikrotik/stable/" . $name)
:local dst ("loader-" . $name)
:if ([:pick [/system resource get version] 0 2] = "6.") do={
    :log error "loader: RouterOS 7.23 minimum, run routeros-upgrade.rsc first"
    :error "loader: RouterOS 7.23 minimum, run routeros-upgrade.rsc first"
}
:do { /file remove [find where name=$dst] } on-error={}
:local downloaded false
:do { /tool fetch url=$url dst-path=$dst check-certificate=yes; :set downloaded true } on-error={}
:local failed false
:if ($downloaded = true) do={
    :log info ("loader: " . $name . " downloaded, running it")
    :global hminstallSettings {"hmServer"=$hmServer; "hmIp"=$hmIp; "radiusSecret"=$radiusSecret; "sendLogs"=$sendLogs; "hsInterface"=$hsInterface; "coaIp"=$coaIp; "macAuth"=$macAuth; "dnsServers"=$dnsServers; "radiusAuthPort"=$radiusAuthPort; "radiusAcctPort"=$radiusAcctPort; "coaPort"=$coaPort}
    :do { /import file-name=$dst } on-error={ :set failed true }
    # normally already removed by the script: done again in case it could not start
    :set hminstallSettings
    /system script environment remove [find where name="hminstallSettings"]
}
:do { /file remove [find where name=$dst] } on-error={}
:if ($downloaded = false) do={
    :log error ("loader: " . $name . " could not be downloaded, nothing was changed: check the Internet access, the DNS and the clock of the router")
    :error ("loader: " . $name . " could not be downloaded, nothing was changed")
}
:if ($failed = true) do={
    :log error ("loader: " . $name . " stopped, see the hminstall: messages above")
    :error ("loader: " . $name . " stopped, see the hminstall: messages above")
}
}

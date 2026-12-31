{
# Loader: downloads hotspot-install.rsc from the stable branch of github.com/Adipsys/mikrotik and runs it in general mode.
# For any router that already has an active HotspotManager hotspot, whatever its server. No setting, no secret.
# Brought into line: portal pages, HTTPS certificate, DHCP option 114, api.json, clock (NTP), fasttrack.
# Not changed: RADIUS, CoA, traffic logs, login methods, DNS servers. A new router needs hotspot-install.rsc.
# Needs HTTPS access to raw.githubusercontent.com. Messages: router log, prefix "loader:", then "hminstall:" and "acme:"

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
    :global hminstallSettings {"general"="yes"}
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

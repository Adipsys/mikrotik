{
# Loader : remet en conformite un routeur qui a deja un hotspot HotspotManager actif. Aucun reglage, aucun secret.
# Telecharge la derniere version de hotspot-install.rsc (github.com/Adipsys/mikrotik) et la lance en mode general.
# Corrige : pages du portail, certificat HTTPS, option DHCP 114, api.json, heure (NTP), fasttrack.
# Ne change pas : RADIUS, CoA, logs de trafic, serveurs DNS. Pour un routeur neuf : loaders/hotspot-install.rsc.
# Le routeur doit joindre raw.githubusercontent.com. Messages dans le journal : "loader:", puis "hminstall:" et "acme:"

# ============================================================
# Telechargement et lancement (ne rien modifier)
# ============================================================

:local name "hotspot-install.rsc"
:local url ("https://raw.githubusercontent.com/Adipsys/mikrotik/stable/" . $name)
:local dst ("loader-" . $name)
:local ver [/system resource get version]
:local d1 [:find $ver "."]
:local minor ""
:local pos ($d1 + 1)
:while ([:pick $ver $pos] ~ "^[0-9]\$") do={ :set minor ($minor . [:pick $ver $pos]); :set pos ($pos + 1) }
:local patch ""
:if ([:pick $ver $pos] = ".") do={
    :set pos ($pos + 1)
    :while ([:pick $ver $pos] ~ "^[0-9]\$") do={ :set patch ($patch . [:pick $ver $pos]); :set pos ($pos + 1) }
}
:if ([:len $patch] = 0) do={ :set patch "0" }
# 7.25.2 = 72502
:if ((([:tonum [:pick $ver 0 $d1]] * 10000) + ([:tonum $minor] * 100) + [:tonum $patch]) < 72502) do={
    :log error ("loader: RouterOS 7.25.2 minimum, this router runs " . $ver . ": run routeros-upgrade.rsc first")
    :error ("loader: RouterOS 7.25.2 minimum, this router runs " . $ver)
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

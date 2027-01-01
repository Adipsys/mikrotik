{
# HotspotManager : installation complete du hotspot sur un routeur MikroTik, RouterOS 7.25.2 minimum
# GENERE par dev/build-hotspot-install.py - ne modifier que les reglages ci-dessous
# Creer d'abord le controleur et l'AP dans HotspotManager. La configuration en place est sauvegardee sur le routeur.
# Peut etre relance sans risque. Messages dans le journal : "hminstall:" ("acme:" pour HTTPS)
# ============================================================
# REGLAGES : remplir ces lignes, rien d'autre
# ============================================================

# --- Obligatoires : le script s'arrete s'il en manque un ---
# Nom du serveur HotspotManager, sans https://
:local hmServer "wifi.example.com"
# Adresse IP de HotspotManager
:local hmIp ""
# Secret RADIUS, le meme que dans HotspotManager
:local radiusSecret "CHANGE-ME"
# Envoyer les logs de trafic a HotspotManager (obligation legale) : yes ou no
:local sendLogs "no"

# --- En option : laisser tel quel si vous n'en avez pas besoin ---
# Interface du reseau WiFi, avec une adresse IP et un serveur DHCP
# (vide : celle du hotspot HotspotManager deja en place, ou "bridge" pour une nouvelle installation)
:local hsInterface ""
# Adresse IP qui envoie les messages CoA, si ce n'est pas hmIp
:local coaIp ""
# Authentification par adresse MAC : keep (ne change rien), yes ou no
:local macAuth "keep"
# Couper telnet, ssh, ftp, api et api-ssl sur le routeur : yes ou no (no : avertit seulement). WinBox et WebFig ne changent pas.
# Ne pas mettre yes si le routeur est gere par l'un de ces services
:local disableServices "no"
# Serveurs DNS, par exemple DNS Protect : "1.2.3.4,5.6.7.8" (vide : ne change rien)
:local dnsServers ""
# Ports RADIUS et CoA, les memes que dans HotspotManager
# (vide : ceux deja en place sur le routeur, ou 1812, 1813 et 3799 pour une nouvelle installation)
:local radiusAuthPort ""
:local radiusAcctPort ""
:local coaPort ""
# Port de HotspotManager qui recoit les logs (vide : 514)
:local syslogPort ""
# Autres sites ouverts avant la connexion, separes par des virgules, sans https:// ni chemin : "*.example.com,help.example.org" (vide : aucun)
# Un site n'est ajoute qu'une fois. Le retirer de cette liste ne le retire pas du routeur
:local walledGarden ""

# Mode general, reserve a loaders/hotspot-compliance.rsc : aucun reglage. Remet en conformite les hotspots HotspotManager actifs
# (pages, HTTPS, option DHCP 114, heure, fasttrack). Ne change ni RADIUS, ni CoA, ni logs, ni DNS
:local general false

# Les reglages donnes par un loader remplacent ceux du dessus.
# Ils contiennent le secret RADIUS : effaces de la memoire du routeur des qu'ils sont lus
:global hminstallSettings
:if ([:typeof $hminstallSettings] = "array") do={
    :if ([:tostr ($hminstallSettings->"general")] = "yes") do={ :set general true }
    :if ([:typeof ($hminstallSettings->"hmServer")] != "nothing") do={ :set hmServer [:tostr ($hminstallSettings->"hmServer")] }
    :if ([:typeof ($hminstallSettings->"hmIp")] != "nothing") do={ :set hmIp [:tostr ($hminstallSettings->"hmIp")] }
    :if ([:typeof ($hminstallSettings->"radiusSecret")] != "nothing") do={ :set radiusSecret [:tostr ($hminstallSettings->"radiusSecret")] }
    :if ([:typeof ($hminstallSettings->"sendLogs")] != "nothing") do={ :set sendLogs [:tostr ($hminstallSettings->"sendLogs")] }
    :if ([:typeof ($hminstallSettings->"hsInterface")] != "nothing") do={ :set hsInterface [:tostr ($hminstallSettings->"hsInterface")] }
    :if ([:typeof ($hminstallSettings->"coaIp")] != "nothing") do={ :set coaIp [:tostr ($hminstallSettings->"coaIp")] }
    :if ([:typeof ($hminstallSettings->"macAuth")] != "nothing") do={ :set macAuth [:tostr ($hminstallSettings->"macAuth")] }
    :if ([:typeof ($hminstallSettings->"disableServices")] != "nothing") do={ :set disableServices [:tostr ($hminstallSettings->"disableServices")] }
    :if ([:typeof ($hminstallSettings->"dnsServers")] != "nothing") do={ :set dnsServers [:tostr ($hminstallSettings->"dnsServers")] }
    :if ([:typeof ($hminstallSettings->"radiusAuthPort")] != "nothing") do={ :set radiusAuthPort [:tostr ($hminstallSettings->"radiusAuthPort")] }
    :if ([:typeof ($hminstallSettings->"radiusAcctPort")] != "nothing") do={ :set radiusAcctPort [:tostr ($hminstallSettings->"radiusAcctPort")] }
    :if ([:typeof ($hminstallSettings->"coaPort")] != "nothing") do={ :set coaPort [:tostr ($hminstallSettings->"coaPort")] }
    :if ([:typeof ($hminstallSettings->"syslogPort")] != "nothing") do={ :set syslogPort [:tostr ($hminstallSettings->"syslogPort")] }
    :if ([:typeof ($hminstallSettings->"walledGarden")] != "nothing") do={ :set walledGarden [:tostr ($hminstallSettings->"walledGarden")] }
}
:set hminstallSettings
/system script environment remove [find where name="hminstallSettings"]

# ============================================================
# La source commentee est dans dev/hotspot-install.src.rsc
:local stop do={ :put ("hminstall: STOP " . $1); :log error ("hminstall: STOP " . $1); :error ("hminstall: " . $1) }
:local info do={ :put ("hminstall: " . $1); :log info ("hminstall: " . $1) }
:local warn do={ :put ("hminstall: WARNING " . $1); :log warning ("hminstall: WARNING " . $1) }
:local bad ({})
:local ipFormat "^[0-9]+\\.[0-9]+\\.[0-9]+\\.[0-9]+\$"
:if ($general = false) do={
:if (([:len $hmServer] = 0) || ($hmServer = "wifi.example.com")) do={ :set bad ($bad, "hmServer is missing (HotspotManager server name)") } else={
:if (!($hmServer ~ "^[A-Za-z0-9.-]+\\.[A-Za-z]+\$")) do={ :set bad ($bad, ("hmServer must be a server name without https:// or path, not " . $hmServer)) }
}
:if ([:len $hmIp] = 0) do={ :set bad ($bad, "hmIp is missing (HotspotManager IP address)") } else={
:if (!($hmIp ~ $ipFormat) || ([:typeof [:toip $hmIp]] != "ip")) do={ :set bad ($bad, ("hmIp is not an IP address: " . $hmIp)) }
}
:if (([:len $radiusSecret] = 0) || ($radiusSecret = "CHANGE-ME")) do={ :set bad ($bad, "radiusSecret is missing (RADIUS secret)") }
}
:if (($sendLogs != "yes") && ($sendLogs != "no")) do={ :set bad ($bad, "sendLogs must be yes or no") }
:if (($macAuth != "keep") && ($macAuth != "yes") && ($macAuth != "no")) do={ :set bad ($bad, "macAuth must be keep, yes or no") }
:if (($disableServices != "yes") && ($disableServices != "no")) do={ :set bad ($bad, "disableServices must be yes or no") }
:if ([:len $coaIp] > 0) do={
:if (!($coaIp ~ $ipFormat) || ([:typeof [:toip $coaIp]] != "ip")) do={ :set bad ($bad, ("coaIp is not an IP address: " . $coaIp)) }
}
:foreach portName,v in={"radiusAuthPort"=$radiusAuthPort; "radiusAcctPort"=$radiusAcctPort; "coaPort"=$coaPort; "syslogPort"=$syslogPort} do={
:local portOk ([:len $v] = 0)
:if ($v ~ "^[0-9]+\$") do={ :if (([:tonum $v] >= 1) && ([:tonum $v] <= 65535)) do={ :set portOk true } }
:if ($portOk = false) do={ :set bad ($bad, ($portName . " is not a port number: " . $v)) }
}
:if ([:len $walledGarden] > 0) do={
:local item "[A-Za-z0-9.*-]*[A-Za-z0-9][A-Za-z0-9][A-Za-z0-9.*-]*"
:if (!($walledGarden ~ ("^" . $item . "(," . $item . ")*\$"))) do={ :set bad ($bad, ("walledGarden must be site names separated by commas, without space, https:// or path: " . $walledGarden)) }
}
:if ([:len $bad] > 0) do={
:foreach b in=$bad do={ :put ("hminstall: - " . $b); :log error ("hminstall: - " . $b) }
$stop ([:len $bad] . " setting(s) to correct at the top of the script, nothing was changed")
}
:local ver [/system resource get version]
:local d1 [:find $ver "."]
:local minorText ""
:local pos ($d1 + 1)
:while ([:pick $ver $pos] ~ "^[0-9]\$") do={ :set minorText ($minorText . [:pick $ver $pos]); :set pos ($pos + 1) }
:local patch ""
:if ([:pick $ver $pos] = ".") do={
:set pos ($pos + 1)
:while ([:pick $ver $pos] ~ "^[0-9]\$") do={ :set patch ($patch . [:pick $ver $pos]); :set pos ($pos + 1) }
}
:if ([:len $patch] = 0) do={ :set patch "0" }
:if ((([:tonum [:pick $ver 0 $d1]] * 10000) + ([:tonum $minorText] * 100) + [:tonum $patch]) < 72502) do={ $stop ("RouterOS 7.25.2 minimum, this router runs " . $ver . ": run routeros-upgrade.rsc first") }
:if ([:len [/system scheduler find where name="upgrade-auto"]] > 0) do={ $stop "RouterOS upgrade in progress, wait for upgrade: DONE in the log" }
:local menuOk true
:do { :local c [:parse ":return [:len [/ip hotspot find]]"]; :local n [$c] } on-error={ :set menuOk false }
:if ($menuOk = false) do={ $stop "the hotspot package is missing" }
:local modeOk true
:do { :if ([:tostr [/system device-mode get hotspot]] = "false") do={ :set modeOk false } } on-error={}
:if ($modeOk = false) do={ $stop "hotspot is blocked by device-mode: run /system/device-mode/update mode=advanced and confirm on the router" }
:local macText ""
:do { :set macText [:tostr [/interface ethernet get [find where default-name="ether1"] mac-address]] } on-error={}
:if ([:len $macText] != 17) do={ $stop "MAC address of ether1 not found" }
:local mac ""
:for i from=0 to=16 do={ :local c [:pick $macText $i]; :if ($c = ":") do={ :set c "-" }; :set mac ($mac . $c) }
:local isHmHotspot do={
:local pid [/ip hotspot profile find where name=[/ip hotspot get $1 profile]]
:if ([:len $pid] != 1) do={ :return false }
:local prof [/ip hotspot profile get $pid]
:if (($prof->"name") = "HotspotManager") do={ :return true }
:if (([:tostr ($prof->"use-radius")] = "true") && ([:pick [/ip hotspot get $1 name] 0 17] = $2)) do={ :return true }
:foreach page in={"login.html"; "rlogin.html"; "redirect.html"; "status.html"; "alogin.html"; "error.html"; "logout.html"; "api.json"} do={
:local l [/file find where name=(($prof->"html-directory") . "/" . $page)]
:if ([:len $l] = 1) do={
:if ([:typeof [:find [/file get [:pick $l 0] contents] "hotspot.php"]] != "nil") do={ :return true }
}
}
:return false
}
:local targetIds ({})
:local targetDirs ({})
:local targetServers ({})
:local targetProfiles ({})
:if ($general = true) do={
:local marker "hotspot.php?login_url="
:foreach h in=[/ip hotspot find where !disabled] do={
:local pid [/ip hotspot profile find where name=[/ip hotspot get $h profile]]
:local folder [/ip hotspot profile get $pid html-directory]
:local server ""
:foreach page in={"login.html"; "redirect.html"; "rlogin.html"; "logout.html"; "alogin.html"; "error.html"; "api.json"} do={
:local l [/file find where name=($folder . "/" . $page)]
:if (([:len $server] = 0) && ([:len $l] = 1)) do={
:local text [/file get [:pick $l 0] contents]
:local end [:find $text $marker]
:if ([:typeof $end] != "nil") do={
:local start ($end - 1)
:while (($start > 0) && ([:pick $text ($start - 1)] != "/")) do={ :set start ($start - 1) }
:set server [:pick $text $start ($end - 1)]
:if (!($server ~ "^[A-Za-z0-9.-]+\\.[A-Za-z]+\$") || ([:pick $text ($start - 2) $start] != "//")) do={
$stop ("HotspotManager server name not found in " . $folder . "/" . $page . ", nothing was changed")
}
}
}
}
:if ([:len $server] > 0) do={
:set targetIds ($targetIds, $h)
:set targetDirs ($targetDirs, $folder)
:set targetServers ($targetServers, $server)
:set targetProfiles ($targetProfiles, $pid)
} else={
:if ([$isHmHotspot $h $mac] = true) do={ $warn ("hotspot " . [/ip hotspot get $h name] . " left as it is: its pages are not the ones of HotspotManager") }
}
}
:if ([:len $targetIds] = 0) do={ $stop "no active HotspotManager hotspot on this router, nothing was changed: use the installation script" }
:set hsInterface [:tostr [/ip hotspot get [:pick $targetIds 0] interface]]
:set hmServer [:pick $targetServers 0]
}
:local activeInterfaces ({})
:local hmInterfaces ({})
:foreach h in=[/ip hotspot find where !disabled] do={
:set activeInterfaces ($activeInterfaces, [:tostr [/ip hotspot get $h interface]])
:if ([$isHmHotspot $h $mac] = true) do={ :set hmInterfaces ($hmInterfaces, [:tostr [/ip hotspot get $h interface]]) }
}
:if ([:len $hsInterface] = 0) do={
:if ([:len $hmInterfaces] > 1) do={ $stop ("several HotspotManager hotspots (" . [:tostr $hmInterfaces] . "): set hsInterface to the one to check") }
:if ([:len $hmInterfaces] = 1) do={ :set hsInterface [:pick $hmInterfaces 0] } else={
:if ([:len $activeInterfaces] > 1) do={ $stop ("several hotspots (" . [:tostr $activeInterfaces] . "): set hsInterface to the one to use with HotspotManager") }
:if ([:len $activeInterfaces] = 1) do={ :set hsInterface [:pick $activeInterfaces 0] } else={ :set hsInterface "bridge" }
}
}
:if (([:len $hmInterfaces] > 0) && ([:typeof [:find $hmInterfaces $hsInterface]] = "nil")) do={
$stop ("a HotspotManager hotspot already runs on " . [:tostr $hmInterfaces] . ": this script does not add a second one on " . $hsInterface)
}
:if ([:len [/interface find where name=$hsInterface]] = 0) do={ $stop ("interface not found: " . $hsInterface) }
:local pool "none"
:if ($general = false) do={
:if ([:len [/ip address find where interface=$hsInterface && !disabled]] = 0) do={ $stop ("no IP address on interface " . $hsInterface) }
:local dhcpIds [/ip dhcp-server find where interface=$hsInterface && !disabled]
:if ([:len $dhcpIds] = 0) do={ $stop ("no DHCP server on interface " . $hsInterface) }
:set pool [:tostr [/ip dhcp-server get [:pick $dhcpIds 0] address-pool]]
:if ([:len [/ip pool find where name=$pool]] = 0) do={ :set pool "none" }
}
:local hsIds [/ip hotspot find where interface=$hsInterface]
:if ($general = true) do={ :set hsIds [:pick $targetIds 0 1] }
:if ([:len $hsIds] > 1) do={ $stop ("several hotspot servers on interface " . $hsInterface) }
:local hsId ""
:local wasActive false
:local isHm false
:local profileId ""
:local dir ""
:if ([:len $hsIds] = 1) do={
:set hsId [:pick $hsIds 0]
:if ([:tostr [/ip hotspot get $hsId disabled]] != "true") do={ :set wasActive true }
:local profileName [/ip hotspot get $hsId profile]
:set profileId [:pick [/ip hotspot profile find where name=$profileName] 0]
:set dir [/ip hotspot profile get $profileId html-directory]
:set isHm [$isHmHotspot $hsId $mac]
}
:local reach [:parse ":local r \"ok\"; :onerror e in={ /tool fetch url=(\"https://\" . \$1 . \"/\") output=none check-certificate=no duration=10s } do={ :local p [:find \$e \" (/\"]; :if ([:typeof \$p] = \"num\") do={ :set e [:pick \$e 0 \$p] }; :if ([:pick \$e 0 9] = \"failure: \") do={ :set e [:pick \$e 9 [:len \$e]] }; :set r (\"odd: \" . \$e); :if (\$e ~ \"timeout|unreachable|resolving|refused|no route\") do={ :set r (\"down: \" . \$e) } }; :return \$r"]
:local acmeHost "acme-v02.api.letsencrypt.org"
:local resolved ""
:local acmeResolved ""
:local servers ({})
:if ($general = false) do={ :set servers {$hmServer} } else={
:foreach t in=$targetServers do={ :if ([:typeof [:find $servers $t]] = "nil") do={ :set servers ($servers, $t) } }
}
:do { :set acmeResolved [:tostr [:resolve $acmeHost]] } on-error={}
:set bad ({})
:foreach t in=$servers do={
:local ip ""
:do { :set ip [:tostr [:resolve $t]] } on-error={}
:if ([:len $ip] = 0) do={ :set bad ($bad, ("name not found: " . $t . ", check hmServer")) } else={
:set resolved $ip
:local state [$reach $t]
:if ([:pick $state 0 4] = "down") do={ :set bad ($bad, ("HotspotManager cannot be reached at https://" . $t . " (" . [:pick $state 6 [:len $state]] . ")")) }
:if ([:pick $state 0 3] = "odd") do={ $warn ("unexpected answer from https://" . $t . " (" . [:pick $state 5 [:len $state]] . ")") }
}
}
:if (([:len $resolved] = 0) && ([:len $acmeResolved] = 0)) do={
:set bad {"no name can be resolved: check the Internet access and the DNS servers of the router (IP > DNS)"}
} else={
:if ([:len $acmeResolved] = 0) do={ :set bad ($bad, ("name not found: " . $acmeHost . " (HTTPS certificate), check the DNS servers of the router")) } else={
:local state [$reach $acmeHost]
:if ($state != "ok") do={ :set bad ($bad, ("Let's Encrypt cannot be reached at https://" . $acmeHost . ", needed for the HTTPS certificate (" . [:pick $state ([:find $state ":"] + 2) [:len $state]] . ")")) }
}
}
:if ([:len $bad] > 0) do={
:foreach b in=$bad do={ :put ("hminstall: - " . $b); :log error ("hminstall: - " . $b) }
$stop "the router does not have the network access it needs, nothing was changed"
}
:if ($general = true) do={ :set hmIp $resolved }
:if ($resolved != $hmIp) do={ $warn ($hmServer . " points to " . $resolved . ", not to hmIp " . $hmIp . ": check hmIp, unless this is intended") }
$info "network access: HotspotManager and Let's Encrypt can be reached"
:if ($general = true) do={ $info ("started on RouterOS " . $ver . ", general mode, server " . [:tostr $servers] . ", " . [:len $targetIds] . " hotspot(s)") } else={
$info ("started on RouterOS " . $ver . ", server " . $hmServer . " (" . $hmIp . "), interface " . $hsInterface)
}
:local problems 0
:if (([:len $hsId] > 0) && ($isHm = false)) do={ $warn ("the hotspot " . [/ip hotspot get $hsId name] . " was used by another portal: it is moved to HotspotManager, its pages are kept as .bak") }
:local stamp ""
:local now ([:tostr [/system clock get date]] . "-" . [:tostr [/system clock get time]])
:for i from=0 to=([:len $now] - 1) do={ :local c [:pick $now $i]; :if ($c ~ "^[0-9-]\$") do={ :set stamp ($stamp . $c) } }
:local bk ("before-hminstall-" . $stamp)
:if ([:len [/file find where name="flash"]] > 0) do={ :set bk ("flash/" . $bk) }
:do { /system backup save name=$bk dont-encrypt=yes } on-error={}
:do { /export file=$bk } on-error={}
:foreach ext in={".backup"; ".rsc"} do={
:local saved false
:local i 0
:while (($saved = false) && ($i < 10)) do={
:local n [/file find where name=($bk . $ext)]
:if ([:len $n] = 1) do={ :if ([:tonum [/file get [:pick $n 0] size]] > 0) do={ :set saved true } }
:if ($saved = false) do={ :delay 500ms; :set i ($i + 1) }
}
:if ($saved = false) do={ :do { /file remove [find where name~("^" . $bk . "\\.(backup|rsc)\$")] } on-error={}; $stop ("backup " . $bk . $ext . " could not be saved, nothing was changed (free space? old before-hminstall files?)") }
}
$info ("backup saved: " . $bk . ".backup / .rsc")
:local bkFiles [/file find where name~"^(flash/)?before-hminstall-[0-9-]+\\.(backup|rsc)\$"]
:local bkDate do={
:local digits "0"
:for i from=0 to=([:len $1] - 1) do={ :local c [:pick $1 $i]; :if ($c ~ "^[0-9]\$") do={ :set digits ($digits . $c) } }
:return [:tonum $digits]
}
:local bkNew [$bkDate $bk]
:local bkPrevious 0
:foreach f in=$bkFiles do={
:local d [$bkDate [/file get $f name]]
:if (($d != $bkNew) && ($d > $bkPrevious)) do={ :set bkPrevious $d }
}
:local bkRemoved 0
:foreach f in=$bkFiles do={
:local n [/file get $f name]
:local d [$bkDate $n]
:if (($d != $bkNew) && ($d != $bkPrevious)) do={
:do { /file remove $f; :set bkRemoved ($bkRemoved + 1) } on-error={ $warn ("old backup " . $n . " could not be removed") }
}
}
:if ($bkRemoved > 0) do={ $info ("old backups removed: " . $bkRemoved . " file(s), the previous one is kept") }
:if ([:tostr [/system ntp client get enabled]] != "true") do={
/system ntp client set enabled=yes
:if ([:len [/system ntp client get servers]] = 0) do={ /system ntp client set servers=pool.ntp.org }
$info "NTP client enabled"
}
:if ([:len $dnsServers] > 0) do={
:foreach c in=[/ip dhcp-client find] do={ /ip dhcp-client set $c use-peer-dns=no }
/ip dns set servers=$dnsServers
$info ("DNS servers: " . $dnsServers)
}
:if ([:len $dir] = 0) do={
:set dir "HotspotManagerFiles"
:if ([:len [/file find where name="flash"]] > 0) do={ :set dir "flash/HotspotManagerFiles" }
}
:local putFile do={
:local result "created"
:local ids [/file find where name=$1]
:if ([:len $ids] > 0) do={
:local old [/file get [:pick $ids 0] contents]
:if ($old = $2) do={ :return "ok" }
:set result "fixed"
:do { /file remove [find where name=($1 . ".bak")] } on-error={}
:do { /file add name=($1 . ".bak") contents=$old } on-error={}
:do { /file set [:pick $ids 0] contents=$2 } on-error={}
} else={
:do { /file add name=$1 contents=$2 } on-error={}
}
:local i 0
:while ($i < 10) do={
:local n [/file find where name=$1]
:if ([:len $n] = 1) do={ :if ([/file get [:pick $n 0] contents] = $2) do={ :return $result } }
:delay 500ms
:set i ($i + 1)
}
:return "error"
}
:local pageState ""
:local pagesOk true
:local pagesText ""
:if ($general = false) do={ :set targetDirs {$dir}; :set targetServers {$hmServer} }
:for t from=0 to=([:len $targetDirs] - 1) do={
:set dir [:pick $targetDirs $t]
:set hmServer [:pick $targetServers $t]
:set pagesText ""
:set pageState [$putFile ($dir . "/login.html") ("<html>\r\n\r\n<head>\r\n    <title>Hotspot WiFi</title>\r\n\r\n    <meta http-equiv=\"refresh\"\r\n        content=\"1; https://" . $hmServer . "/hotspot.php\?login_url=\$(link-login-only)&logout_url=\$(link-logout)&nasid=\$(identity)&apmac=\$(identity)&servername=\$(server-name)&userurl=\$(link-orig)&logged=\$(logged-in)&usermac=\$(mac)&err_msg=\$(error-orig)\">\r\n    <meta http-equiv=\"pragma\" content=\"no-cache\">\r\n    <meta http-equiv=\"expires\" content=\"-1\">\r\n</head>\r\n\r\n<body\r\n    onload=\"window.location='https://" . $hmServer . "/hotspot.php\?login_url=\$(link-login-only)&logout_url=\$(link-logout)&nasid=\$(identity)&apmac=\$(identity)&servername=\$(server-name)&userurl=\$(link-orig)&logged=\$(logged-in)&usermac=\$(mac)&err_msg=\$(error-orig)'\">\r\n</body>\r\n\r\n</html>")]
:set pagesText ($pagesText . " login.html " . $pageState . ",")
:if ($pageState = "error") do={ :set pagesOk false }
:set pageState [$putFile ($dir . "/rlogin.html") ("<html>\r\n\r\n<head>\r\n    <title>Hotspot WiFi</title>\r\n\r\n    <meta http-equiv=\"refresh\"\r\n        content=\"1; https://" . $hmServer . "/hotspot.php\?login_url=\$(link-login-only)&logout_url=\$(link-logout)&nasid=\$(identity)&apmac=\$(identity)&servername=\$(server-name)&userurl=\$(link-orig)&logged=\$(logged-in)&usermac=\$(mac)&err_msg=\$(error-orig)\">\r\n    <meta http-equiv=\"pragma\" content=\"no-cache\">\r\n    <meta http-equiv=\"expires\" content=\"-1\">\r\n</head>\r\n\r\n<body\r\n    onload=\"window.location='https://" . $hmServer . "/hotspot.php\?login_url=\$(link-login-only)&logout_url=\$(link-logout)&nasid=\$(identity)&apmac=\$(identity)&servername=\$(server-name)&userurl=\$(link-orig)&logged=\$(logged-in)&usermac=\$(mac)&err_msg=\$(error-orig)'\">\r\n</body>\r\n\r\n</html>")]
:set pagesText ($pagesText . " rlogin.html " . $pageState . ",")
:if ($pageState = "error") do={ :set pagesOk false }
:set pageState [$putFile ($dir . "/redirect.html") ("<html>\r\n\r\n<head>\r\n    <title>Hotspot WiFi</title>\r\n\r\n    <meta http-equiv=\"refresh\"\r\n        content=\"1; https://" . $hmServer . "/hotspot.php\?login_url=\$(link-login-only)&logout_url=\$(link-logout)&nasid=\$(identity)&apmac=\$(identity)&servername=\$(server-name)&userurl=\$(link-orig)&logged=\$(logged-in)&usermac=\$(mac)&err_msg=\$(error-orig)\">\r\n    <meta http-equiv=\"pragma\" content=\"no-cache\">\r\n    <meta http-equiv=\"expires\" content=\"-1\">\r\n</head>\r\n\r\n<body\r\n    onload=\"window.location='https://" . $hmServer . "/hotspot.php\?login_url=\$(link-login-only)&logout_url=\$(link-logout)&nasid=\$(identity)&apmac=\$(identity)&servername=\$(server-name)&userurl=\$(link-orig)&logged=\$(logged-in)&usermac=\$(mac)&err_msg=\$(error-orig)'\">\r\n</body>\r\n\r\n</html>")]
:set pagesText ($pagesText . " redirect.html " . $pageState . ",")
:if ($pageState = "error") do={ :set pagesOk false }
:set pageState [$putFile ($dir . "/logout.html") ("<html>\r\n\r\n<head>\r\n    <title>Hotspot WiFi</title>\r\n\r\n    <meta http-equiv=\"refresh\"\r\n        content=\"1; https://" . $hmServer . "/hotspot.php\?login_url=\$(link-login-only)&logout_url=\$(link-logout)&nasid=\$(identity)&apmac=\$(identity)&servername=\$(server-name)&userurl=\$(link-orig)&logged=\$(logged-in)&usermac=\$(mac)&err_msg=\$(error-orig)\">\r\n    <meta http-equiv=\"pragma\" content=\"no-cache\">\r\n    <meta http-equiv=\"expires\" content=\"-1\">\r\n</head>\r\n\r\n<body\r\n    onload=\"window.location='https://" . $hmServer . "/hotspot.php\?login_url=\$(link-login-only)&logout_url=\$(link-logout)&nasid=\$(identity)&apmac=\$(identity)&servername=\$(server-name)&userurl=\$(link-orig)&logged=\$(logged-in)&usermac=\$(mac)&err_msg=\$(error-orig)'\">\r\n</body>\r\n\r\n</html>")]
:set pagesText ($pagesText . " logout.html " . $pageState . ",")
:if ($pageState = "error") do={ :set pagesOk false }
:set pageState [$putFile ($dir . "/status.html") ("<html>\r\n\r\n<head>\r\n    <title>Hotspot WiFi</title>\r\n\r\n    <meta http-equiv=\"refresh\" content=\"1; https://" . $hmServer . "/hotspot.php/redirect\">\r\n    <meta http-equiv=\"pragma\" content=\"no-cache\">\r\n    <meta http-equiv=\"expires\" content=\"-1\">\r\n</head>\r\n\r\n<body onload=\"window.location='https://" . $hmServer . "/hotspot.php/redirect'\">\r\n</body>\r\n\r\n</html>")]
:set pagesText ($pagesText . " status.html " . $pageState . ",")
:if ($pageState = "error") do={ :set pagesOk false }
:set pageState [$putFile ($dir . "/alogin.html") ("<html>\r\n<head>\r\n<title>WiFi hotspot > redirect</title>\r\n<meta http-equiv=\"refresh\" content=\"2; url=\$(link-redirect)\">\r\n<meta http-equiv=\"Content-Type\" content=\"text/html; charset=iso-8859-1\">\r\n<meta http-equiv=\"pragma\" content=\"no-cache\">\r\n<meta http-equiv=\"expires\" content=\"-1\">\r\n<style type=\"text/css\">\r\n<!--\r\ntextarea,input,select {\r\n\tbackground-color: #FDFBFB;\r\n\tborder: 1px #BBBBBB solid;\r\n\tpadding: 2px;\r\n\tmargin: 1px;\r\n\tfont-size: 14px;\r\n\tcolor: #808080;\r\n}\r\n\r\nbody{ color: #737373; font-size: 12px; font-family: verdana; }\r\n\r\na, a:link, a:visited, a:active { color: #AAAAAA; text-decoration: none; font-size: 12px; }\r\na:hover { border-bottom: 1px dotted #c1c1c1; color: #AAAAAA; }\r\nimg {border: none;}\r\ntd { font-size: 12px; color: #7A7A7A; }\r\n\r\n-->\r\n</style>\r\n<script language=\"JavaScript\">\r\n<!--\r\n    function startClock() {\r\n        \$(if popup == 'true')\r\n        open('\$(link-status)', 'hotspot_status', 'toolbar=0,location=0,directories=0,status=0,menubars=0,resizable=1,width=290,height=200');\r\n\t\$(endif)\r\n\tlocation.href = '\$(link-redirect)';\r\n    }\r\n//-->\r\n</script>\r\n</head>\r\n<body onLoad=\"startClock()\">\r\n<table width=\"100%\" height=\"100%\">\r\n<tr>\r\n\t<td align=\"center\" valign=\"middle\">\r\n\tYou are logged in\r\n\t<br><br>\r\n\tIf nothing happens, click <a href=\"\$(link-redirect)\">here</a></td>\r\n</tr>\r\n</table>\r\n</body>\r\n</html>\r\n")]
:set pagesText ($pagesText . " alogin.html " . $pageState . ",")
:if ($pageState = "error") do={ :set pagesOk false }
:set pageState [$putFile ($dir . "/error.html") ("<html>\r\n<head>\r\n<title>Hotspot WiFi error</title>\r\n<meta http-equiv=\"Content-Type\" content=\"text/html; charset=iso-8859-1\">\r\n<meta http-equiv=\"pragma\" content=\"no-cache\">\r\n<meta http-equiv=\"expires\" content=\"-1\">\r\n<style type=\"text/css\">\r\n<!--\r\ntextarea,input,select {\r\n\tbackground-color: #FDFBFB;\r\n\tborder: 1px #BBBBBB solid;\r\n\tpadding: 2px;\r\n\tmargin: 1px;\r\n\tfont-size: 14px;\r\n\tcolor: #808080;\r\n}\r\n\r\nbody{ color: #737373; font-size: 12px; font-family: verdana; }\r\n\r\na, a:link, a:visited, a:active { color: #AAAAAA; text-decoration: none; font-size: 12px; }\r\na:hover { border-bottom: 1px dotted #c1c1c1; color: #AAAAAA; }\r\nimg {border: none;}\r\ntd { font-size: 12px; color: #7A7A7A; }\r\n\r\n-->\r\n</style>\r\n</head>\r\n<body>\r\n<table width=\"100%\" height=\"100%\">\r\n\r\n<tr>\r\n<td align=\"center\" valign=\"middle\">\r\nHotspot ERROR: \$(error)<br>\r\n<br>\r\nLogin page: <a href=\"\$(link-login)\">\$(link-login)</a>\r\n</td>\r\n</tr>\r\n</table>\r\n</body>\r\n</html>\r\n")]
:set pagesText ($pagesText . " error.html " . $pageState . ",")
:if ($pageState = "error") do={ :set pagesOk false }
:set pageState [$putFile ($dir . "/api.json") ("{\r\n\"captive\": \$(if logged-in == 'yes')false\$(else)true\$(endif),\r\n\"user-portal-url\": \"https://" . $hmServer . "/hotspot.php\?login_url=\$(link-login-only)&logout_url=\$(link-logout)&nasid=\$(identity)&apmac=\$(identity)&servername=\$(server-name)&userurl=\$(link-orig)&logged=\$(logged-in)&usermac=\$(mac)&err_msg=\$(error-orig)\",\r\n\$(if session-timeout-secs != 0)\r\n\"seconds-remaining\": \$(session-timeout-secs),\r\n\$(endif)\r\n\$(if remain-bytes-total)\r\n\"bytes-remaining\": \$(remain-bytes-total),\r\n\$(endif)\r\n\"can-extend-session\": true\r\n}")]
:set pagesText ($pagesText . " api.json " . $pageState . ",")
:if ($pageState = "error") do={ :set pagesOk false }
:if ($pagesOk = false) do={ $stop ("the portal pages could not be written in " . $dir . " (free space?)") }
$info ("portal pages in " . $dir . ":" . [:pick $pagesText 0 ([:len $pagesText] - 1)])
}
:if ($isHm = false) do={ /system identity set name=$mac }
:local ident [/system identity get name]
:if ($ident != $mac) do={ $warn ("identity " . $ident . " kept: it must be the NAS-ID in HotspotManager (base MAC " . $mac . ")") }
:if ($general = false) do={
:local radiusIps {$hmIp}
:if (([:len $coaIp] > 0) && ($coaIp != $hmIp)) do={ :set radiusIps {$hmIp; $coaIp} }
:foreach ip in=$radiusIps do={
:local authPort $radiusAuthPort
:local acctPort $radiusAcctPort
:local found ""
:foreach r in=[/radius find] do={
:local a [/radius get $r]
:if (([:len $found] = 0) && ([:tostr ($a->"address")] = $ip) && ([:typeof [:find [:tostr ($a->"service")] "hotspot"]] != "nil")) do={ :set found $r }
}
:if ([:len $found] > 0) do={
:if ([:len $authPort] = 0) do={ :set authPort [/radius get $found authentication-port] }
:if ([:len $acctPort] = 0) do={ :set acctPort [/radius get $found accounting-port] }
} else={
:if ([:len $authPort] = 0) do={ :set authPort 1812 }
:if ([:len $acctPort] = 0) do={ :set acctPort 1813 }
}
:if ([:len $found] = 0) do={
/radius add service=hotspot address=$ip secret=$radiusSecret authentication-port=$authPort accounting-port=$acctPort timeout=3s require-message-auth=no comment="HotspotManager"
$info ("RADIUS server added: " . $ip . ", ports " . $authPort . " and " . $acctPort)
} else={
/radius set $found secret=$radiusSecret authentication-port=$authPort accounting-port=$acctPort timeout=3s require-message-auth=no disabled=no
$info ("RADIUS server updated: " . $ip . ", ports " . $authPort . " and " . $acctPort)
}
}
:local hmRadius ""
:foreach r in=[/radius find where !disabled] do={ :if (([:len $hmRadius] = 0) && ([:tostr [/radius get $r address]] = $hmIp) && ([:typeof [:find [:tostr [/radius get $r service]] "hotspot"]] != "nil")) do={ :set hmRadius $r } }
:local firstRadius [:pick [/radius find] 0]
:if ($hmRadius != $firstRadius) do={ /radius move $hmRadius destination=$firstRadius; $info ("RADIUS server " . $hmIp . " moved to the first place") }
:local others ""
:foreach r in=[/radius find where !disabled] do={
:local a [:tostr [/radius get $r address]]
:if (([:typeof [:find [:tostr [/radius get $r service]] "hotspot"]] != "nil") && ($a != $hmIp) && ($a != $coaIp) && ([:tostr [/radius get $r comment]] != "HotspotManager")) do={ :set others ($others . " " . $a) }
}
:if ([:len $others] > 0) do={ $warn ("other RADIUS servers are used for hotspots:" . $others . ", disable them if they are not needed") }
:foreach r in=[/radius find where comment="HotspotManager" && !disabled] do={
:local old [:tostr [/radius get $r address]]
:if (($old != $hmIp) && ($old != $coaIp)) do={ /radius disable $r; $warn ("old RADIUS server disabled: " . $old) }
}
:if ([:len $coaPort] = 0) do={ :set coaPort [:tostr [/radius incoming get port]] }
/radius incoming set accept=yes port=$coaPort
$info ("CoA accepted on port " . $coaPort)
}
:if ($general = false) do={
/ip hotspot user profile set [find where default=yes] shared-users=unlimited
:local wgHost $hmServer
:local rest [:pick $hmServer ([:find $hmServer "."] + 1) [:len $hmServer]]
:if ([:typeof [:find $rest "."]] != "nil") do={ :set wgHost ("*." . $rest) }
:local wgFound false
:foreach w in=[/ip hotspot walled-garden find where !disabled] do={ :if ([:tostr [/ip hotspot walled-garden get $w dst-host]] = $wgHost) do={ :set wgFound true } }
:if ($wgFound = false) do={ /ip hotspot walled-garden add dst-host=$wgHost comment="HotspotManager" }
:set wgFound false
:foreach w in=[/ip hotspot walled-garden ip find where !disabled] do={ :if ([:tostr [/ip hotspot walled-garden ip get $w dst-address]] = $hmIp) do={ :set wgFound true } }
:if ($wgFound = false) do={ /ip hotspot walled-garden ip add dst-address=$hmIp action=accept comment="HotspotManager" }
$info ("walled garden: " . $wgHost . " and " . $hmIp)
:if ([:len $walledGarden] > 0) do={
:foreach site in=[:toarray $walledGarden] do={
:set wgFound false
:foreach w in=[/ip hotspot walled-garden find where !disabled] do={ :if ([:tostr [/ip hotspot walled-garden get $w dst-host]] = [:tostr $site]) do={ :set wgFound true } }
:if ($wgFound = false) do={ /ip hotspot walled-garden add dst-host=[:tostr $site] comment="HotspotManager" }
}
$info ("walled garden, other sites: " . $walledGarden)
}
}
:if (($general = false) && ($sendLogs = "yes")) do={
:if ([:len $syslogPort] = 0) do={ :set syslogPort "514" }
:local hmAction do={
:local rule [/system logging get $1]
:if ([:typeof [:find [:tostr ($rule->"topics")] "firewall"]] = "nil") do={ :return "" }
:foreach a in=[/system logging action find where target=remote] do={
:local action [/system logging action get $a]
:if ((($action->"name") = [:tostr ($rule->"action")]) && ([:tostr ($action->"remote")] = $2)) do={ :return $a }
}
:return ""
}
:local la [/system logging action find where name="LogHM"]
:if ([:len $la] = 0) do={
:foreach l in=[/system logging find where !disabled] do={
:local a [$hmAction $l $hmIp]
:if (([:len $la] = 0) && ([:len $a] > 0)) do={ :set la $a }
}
}
:local logName "LogHM"
:foreach a in=$la do={ :set logName [/system logging action get $a name] }
:if ([:len $la] = 0) do={
/system logging action add name=LogHM target=remote remote=$hmIp remote-port=[:tonum $syslogPort] remote-log-format=syslog syslog-facility=local0
} else={
/system logging action set $la target=remote remote=$hmIp remote-port=[:tonum $syslogPort] remote-log-format=syslog syslog-facility=local0
}
:local rules [/system logging find where action=$logName]
:if ([:len $rules] = 0) do={ /system logging add action=$logName topics=firewall prefix=$ident } else={ /system logging set $rules topics=firewall prefix=$ident disabled=no }
:foreach l in=[/system logging find where !disabled && action!=$logName] do={
:local a [$hmAction $l $hmIp]
:if ([:len $a] > 0) do={
:if ([:tostr [/system logging action get $a remote-port]] = $syslogPort) do={ /system logging disable $l; $info ("logs sent twice: the rule using " . [/system logging action get $a name] . " is turned off") }
}
}
:local nats [/ip firewall nat find where chain="pre-hotspot" && action=log]
:if ([:len $nats] = 0) do={ /ip firewall nat add chain=pre-hotspot action=log comment="HotspotManager" } else={ /ip firewall nat enable $nats }
$info ("traffic logs sent to " . $hmIp . ":" . $syslogPort . " (" . $logName . ")")
}
:if ($general = false) do={
:if ([:len $profileId] = 0) do={
:if ([:len [/ip hotspot profile find where name="HotspotManager"]] = 0) do={ /ip hotspot profile add name="HotspotManager" login-by=http-pap }
:set profileId [:pick [/ip hotspot profile find where name="HotspotManager"] 0]
/ip hotspot profile set $profileId html-directory=$dir login-by=http-pap
}
:local loginBy {"http-pap"}
:local hasMac false
:foreach m in=[:toarray [/ip hotspot profile get $profileId login-by]] do={
:local method [:tostr $m]
:if ($method = "https") do={ :set loginBy ($loginBy, "https") }
:if ($method = "mac") do={ :set hasMac true }
:if (($method != "http-pap") && ($method != "https") && ($method != "mac")) do={ $warn ("login method removed: " . $method) }
}
:if (($macAuth = "yes") || (($macAuth = "keep") && ($hasMac = true))) do={ :set loginBy ($loginBy, "mac"); $info "MAC authentication: on" } else={
:if ($hasMac = true) do={ $warn "MAC authentication turned off (macAuth is no)" } else={ $info "MAC authentication: off" }
}
/ip hotspot profile set $profileId login-by=$loginBy use-radius=yes radius-accounting=yes radius-interim-update=5m radius-mac-format=XX-XX-XX-XX-XX-XX
:if ($macAuth = "yes") do={ /ip hotspot profile set $profileId mac-auth-mode=mac-as-username-and-password }
:if ([:len $hsId] = 0) do={
/ip hotspot add name=$ident interface=$hsInterface address-pool=$pool idle-timeout=none profile=[/ip hotspot profile get $profileId name] disabled=no
$info ("hotspot created: " . $ident . " on " . $hsInterface . ", pool " . $pool)
} else={
:if ($isHm = false) do={ /ip hotspot set $hsId name=$ident }
/ip hotspot set $hsId disabled=no
:local hsName [/ip hotspot get $hsId name]
$info ("hotspot updated: " . $hsName)
:if ([:find ($hsName . ":") ($ident . ":")] != 0) do={ $warn ("hotspot name " . $hsName . " should be " . $ident); :set problems ($problems + 1) }
}
}
:if ($general = true) do={
:local hotspotRadius 0
:foreach r in=[/radius find where !disabled] do={ :if ([:typeof [:find [:tostr [/radius get $r service]] "hotspot"]] != "nil") do={ :set hotspotRadius ($hotspotRadius + 1) } }
:if ($hotspotRadius = 0) do={ $warn "no RADIUS server for the hotspot: use the installation script"; :set problems ($problems + 1) }
:if ([:tostr [/radius incoming get accept]] != "true") do={ $warn "CoA is off (RADIUS incoming): disconnections sent by HotspotManager do not work, use the installation script" }
$info "RADIUS, CoA, traffic logs, login methods and DNS servers are not changed in general mode"
}
:local httpsOk true
:local acmeErrors 0
:do {
:log info "acme: HotSpot ACME automatic configuration started"
:local hmMarker "hotspot.php?login_url="
:local hmServers [:toarray ""]
:local hmProfiles [:toarray ""]
:foreach hsId in=[/ip hotspot find where disabled=no] do={
:local hsName [/ip hotspot get $hsId name]
:local hsProfile [/ip hotspot get $hsId profile]
:local hsProfileIds [/ip hotspot profile find where name=$hsProfile]
:if ([:len $hsProfileIds] = 1) do={
:local hsProfileId [:pick $hsProfileIds 0]
:local loginFile ([/ip hotspot profile get $hsProfileId html-directory] . "/login.html")
:local loginIds [/file find where name=$loginFile]
:local isHm false
:if ([:len $loginIds] = 1) do={
:if ([:typeof [:find [/file get [:pick $loginIds 0] contents] $hmMarker]] != "nil") do={
:set isHm true
}
}
:if ($isHm = true) do={
:set hmServers ($hmServers, $hsId)
:if ([:typeof [:find $hmProfiles $hsProfileId]] = "nil") do={
:set hmProfiles ($hmProfiles, $hsProfileId)
}
:log info ("acme: HM hotspot server: " . $hsName . " (profile " . $hsProfile . ")")
} else={
:log info ("acme: hotspot server " . $hsName . ": " . $loginFile . " does not call HM, skipped")
}
} else={
:log warning ("acme: hotspot server " . $hsName . ": profile " . $hsProfile . " not found, skipped")
}
}
:if ([:len $hmServers] = 0) do={
:log error "acme: ACME aborted: no active HM hotspot server (login.html calling hotspot.php)"
:error "No active HM hotspot server"
}
/ip cloud set ddns-enabled=yes
/ip cloud force-update
:local fqdn ""
:local cloudRetry 0
:while (([:len $fqdn] = 0) && ($cloudRetry < 30)) do={
:delay 1s
:set fqdn [/ip cloud get dns-name]
:set cloudRetry ($cloudRetry + 1)
}
:if ([:len $fqdn] = 0) do={
:local cloudStatus [/ip cloud get status]
:log error ("acme: ACME aborted: MikroTik IP Cloud unavailable, status=" . $cloudStatus)
:error "MikroTik IP Cloud unavailable"
}
:local cloudSuffix ".sn.mynetname.net"
:local fqdnLength [:len $fqdn]
:local suffixLength [:len $cloudSuffix]
:if (($fqdnLength <= $suffixLength) || ([:pick $fqdn ($fqdnLength - $suffixLength) $fqdnLength] != $cloudSuffix)) do={
:log error ("acme: ACME aborted: invalid MikroTik IP Cloud DNS name " . $fqdn)
:error "Invalid MikroTik DDNS domain"
}
:log info ("acme: MikroTik IP Cloud DNS name: " . $fqdn)
:local certName $fqdn
:local certificateIds [/certificate find where name=$certName]
:local certificateId ""
:if ([:len $certificateIds] > 1) do={
:log error ("acme: ACME aborted: multiple certificates use the name " . $certName)
:error "Certificate name is ambiguous"
}
:if ([:len $certificateIds] = 1) do={
:set certificateId [:pick $certificateIds 0]
:local existingDomains ""
:do {
:set existingDomains [:tostr [/certificate get $certificateId domain-names]]
} on-error={}
:if ([:len [/certificate find acme-managed name=$certName]] = 0) do={
:log error ("acme: ACME aborted: certificate is not ACME-managed: " . $certName)
:error "Existing certificate is not ACME-managed"
}
:if ($existingDomains != $fqdn) do={
:log error ("acme: ACME aborted: existing ACME certificate domain mismatch: " . $existingDomains)
:error "Existing ACME certificate domain mismatch"
}
:log info ("acme: Existing ACME certificate found: " . $certName)
} else={
:log info ("acme: Creating ACME certificate for " . $fqdn)
:do {
/certificate add-acme name=$certName domain-names=$fqdn
} on-error={
:log error ("acme: ACME aborted: certificate request failed for " . $fqdn)
:error "ACME certificate request failed"
}
}
:local certificateReady false
:local certificateRetry 0
:while (($certificateReady = false) && ($certificateRetry < 180)) do={
:set certificateIds [/certificate find where name=$certName]
:if ([:len $certificateIds] = 1) do={
:set certificateId [:pick $certificateIds 0]
:local expiresAfter 0s
:do {
:set expiresAfter [/certificate get $certificateId expires-after]
} on-error={}
:if ($expiresAfter > 0s) do={
:set certificateReady true
}
}
:if ($certificateReady = false) do={
:delay 1s
}
:set certificateRetry ($certificateRetry + 1)
}
:if ($certificateReady = false) do={
:local acmeStatus ""
:if ([:len $certificateIds] = 1) do={
:do {
:set acmeStatus [/certificate get $certificateId acme-status]
} on-error={}
}
:log error ("acme: ACME failed: certificate was not issued for " . $fqdn . " status=" . $acmeStatus)
:error "ACME certificate was not issued"
}
:log info ("acme: Valid ACME certificate available: " . $certName)
:foreach profileId in=$hmProfiles do={
:local profileName [/ip hotspot profile get $profileId name]
:local oldDnsName [/ip hotspot profile get $profileId dns-name]
:local oldSslCertificate [/ip hotspot profile get $profileId ssl-certificate]
:local oldLoginBy [:toarray [/ip hotspot profile get $profileId login-by]]
:local newLoginBy $oldLoginBy
:local hasHttpPap false
:local hasHttps false
:foreach loginMethod in=$oldLoginBy do={
:if ($loginMethod = "http-pap") do={ :set hasHttpPap true }
:if ($loginMethod = "https") do={ :set hasHttps true }
}
:if ($hasHttpPap = false) do={ :set newLoginBy ($newLoginBy, "http-pap") }
:if ($hasHttps = false) do={ :set newLoginBy ($newLoginBy, "https") }
:log info ("acme: profile " . $profileName . ": existing login methods preserved: " . [:tostr $oldLoginBy])
:local profileValid true
:do {
/ip hotspot profile set $profileId dns-name=$fqdn ssl-certificate=$certName login-by=$newLoginBy
} on-error={
:set profileValid false
}
:if ($profileValid = true) do={
:local verifiedHttpPap false
:local verifiedHttps false
:foreach loginMethod in=[:toarray [/ip hotspot profile get $profileId login-by]] do={
:if ($loginMethod = "http-pap") do={ :set verifiedHttpPap true }
:if ($loginMethod = "https") do={ :set verifiedHttps true }
}
:if ([/ip hotspot profile get $profileId dns-name] != $fqdn) do={ :set profileValid false }
:if ([/ip hotspot profile get $profileId ssl-certificate] != $certName) do={ :set profileValid false }
:if (($verifiedHttpPap = false) || ($verifiedHttps = false)) do={ :set profileValid false }
}
:if ($profileValid = false) do={
:do {
/ip hotspot profile set $profileId dns-name=$oldDnsName ssl-certificate=$oldSslCertificate login-by=$oldLoginBy
} on-error={
:log error ("acme: Rollback failed: manually verify the HotSpot profile " . $profileName)
}
:log error ("acme: ACME aborted: unable to configure hotspot profile " . $profileName)
:error "HotSpot profile configuration failed"
}
:log info ("acme: HotSpot profile configured: " . $profileName)
}
:local nonFatalErrors 0
:local capportValue ("'https://" . $fqdn . "/api'")
:local capportIds [/ip dhcp-server option find where code=114]
:local capportNames [:toarray ""]
:if ([:len $capportIds] = 0) do={
:do {
/ip dhcp-server option add name="iOS-CNA" code=114 value=$capportValue
:set capportNames ($capportNames, "iOS-CNA")
:log info ("acme: DHCP option 114 iOS-CNA created: " . $capportValue)
} on-error={
:log error "acme: DHCP option 114 iOS-CNA: creation failed (name already used by another code?), add it by hand"
:set nonFatalErrors ($nonFatalErrors + 1)
}
} else={
:foreach capportId in=$capportIds do={
:local capportName [/ip dhcp-server option get $capportId name]
:local capportOld [/ip dhcp-server option get $capportId value]
:set capportNames ($capportNames, $capportName)
:if ($capportOld != $capportValue) do={
:do {
/ip dhcp-server option set $capportId value=$capportValue
:log info ("acme: DHCP option 114 " . $capportName . ": " . $capportOld . " -> " . $capportValue)
} on-error={
:log error ("acme: DHCP option 114 " . $capportName . ": update failed, still " . $capportOld)
:set nonFatalErrors ($nonFatalErrors + 1)
}
} else={
:log info ("acme: DHCP option 114 " . $capportName . " already set: " . $capportValue)
}
}
}
:if ([:len $capportNames] > 0) do={
:local capportName [:pick $capportNames 0]
:foreach hsId in=$hmServers do={
:local hsName [/ip hotspot get $hsId name]
:local hsInterface [/ip hotspot get $hsId interface]
:local bySet false
:foreach srvId in=[/ip dhcp-server find where interface=$hsInterface] do={
:local setName [:tostr [/ip dhcp-server get $srvId dhcp-option-set]]
:if (([:len $setName] > 0) && ($setName != "none")) do={
:foreach setId in=[/ip dhcp-server option sets find where name=$setName] do={
:local setOptions [:toarray [/ip dhcp-server option sets get $setId options]]
:foreach n in=$capportNames do={
:if ([:typeof [:find $setOptions $n]] != "nil") do={ :set bySet true }
}
}
}
}
:local networks 0
:foreach addressId in=[/ip address find where interface=$hsInterface and disabled=no] do={
:local address [/ip address get $addressId address]
:local ifIp [:toip [:pick $address 0 [:find $address "/"]]]
:local bestId ""
:local bestLen -1
:foreach candId in=[/ip dhcp-server network find] do={
:local candNet [/ip dhcp-server network get $candId address]
:if ($ifIp in $candNet) do={
:local candStr [:tostr $candNet]
:local candLen [:tonum [:pick $candStr ([:find $candStr "/"] + 1) [:len $candStr]]]
:if ($candLen > $bestLen) do={
:set bestId $candId
:set bestLen $candLen
}
}
}
:local bestIds [:toarray ""]
:if ($bestLen >= 0) do={ :set bestIds ($bestIds, $bestId) }
:foreach netId in=$bestIds do={
:local netKey [:tostr [/ip dhcp-server network get $netId address]]
:set networks ($networks + 1)
:local netOptions [:toarray [/ip dhcp-server network get $netId dhcp-option]]
:local sent ""
:foreach n in=$capportNames do={
:if ([:typeof [:find $netOptions $n]] != "nil") do={ :set sent $n }
}
:if ([:len $sent] > 0) do={
:log info ("acme: hotspot " . $hsName . ": DHCP network " . $netKey . " already sends option 114 " . $sent)
} else={
:if ($bySet = true) do={
:log info ("acme: hotspot " . $hsName . ": DHCP network " . $netKey . " sends option 114 through its DHCP server option set")
} else={
:do {
/ip dhcp-server network set $netId dhcp-option=($netOptions, $capportName)
:log info ("acme: hotspot " . $hsName . ": DHCP option 114 " . $capportName . " added to DHCP network " . $netKey)
} on-error={
:log error ("acme: hotspot " . $hsName . ": DHCP option 114 " . $capportName . " could not be added to DHCP network " . $netKey)
:set nonFatalErrors ($nonFatalErrors + 1)
}
}
}
}
}
:if ($networks = 0) do={
:log warning ("acme: hotspot " . $hsName . ": no DHCP network found for interface " . $hsInterface . ", add option 114 " . $capportName . " by hand")
}
}
}
:foreach profileId in=$hmProfiles do={
:local htmlDir [/ip hotspot profile get $profileId html-directory]
:local apiFile ($htmlDir . "/api.json")
:local apiIds [/file find where name=$apiFile]
:local apiText ""
:local rebuild false
:local checkQuotes false
:if ([:len $apiIds] = 0) do={
:set rebuild true
:log info ("acme: api.json: " . $apiFile . " missing, creating it")
} else={
:set apiText [/file get [:pick $apiIds 0] contents]
:if ([:typeof [:find $apiText "\"captive\""]] = "nil") do={
:local bakFile ($apiFile . ".bak")
:do {
:if ([:len [/file find where name=$bakFile]] = 0) do={
/file add name=$bakFile contents=$apiText
} else={
/file set [/file find where name=$bakFile] contents=$apiText
}
} on-error={}
:local bakIds [/file find where name=$bakFile]
:if (([:len $bakIds] = 1) && ([/file get [:pick $bakIds 0] contents] = $apiText)) do={
:set rebuild true
:log warning ("acme: api.json: " . $apiFile . " is not a captive portal file, saved as " . $bakFile . ", rebuilding it")
} else={
:log error ("acme: api.json: " . $apiFile . " is not a captive portal file and could not be saved, left as is: fix it by hand")
:set nonFatalErrors ($nonFatalErrors + 1)
}
} else={
:set checkQuotes true
}
}
:if ($rebuild = true) do={
:local portalUrl ""
:local loginIds [/file find where name=($htmlDir . "/login.html")]
:if ([:len $loginIds] = 1) do={
:local loginText [/file get [:pick $loginIds 0] contents]
:local mPos [:find $loginText $hmMarker]
:if ([:typeof $mPos] != "nil") do={
:local uStart -1
:local p [:find $loginText "http" -1]
:local guard 0
:while (([:typeof $p] != "nil") && ($p < $mPos) && ($guard < 1000)) do={
:set uStart $p
:set p [:find $loginText "http" $p]
:set guard ($guard + 1)
}
:local uEnd [:len $loginText]
:foreach c in={"\""; "'"; "<"; ">"; " "; "\r"; "\n"} do={
:local q [:find $loginText $c $mPos]
:if (([:typeof $q] != "nil") && ($q < $uEnd)) do={ :set uEnd $q }
}
:if ($uStart >= 0) do={ :set portalUrl [:pick $loginText $uStart $uEnd] }
}
}
:if ([:len $portalUrl] = 0) do={
:log error ("acme: api.json: no HM portal URL found in login.html, write " . $apiFile . " by hand")
:set nonFatalErrors ($nonFatalErrors + 1)
} else={
:if ([:pick $portalUrl 0 8] != "https://") do={
:log warning ("acme: api.json: portal URL is not https (" . [:pick $portalUrl 0 40] . "...), devices may ignore it")
}
:local apiNew ("{\n\"captive\": \$(if logged-in == 'yes')false\$(else)true\$(endif),\n\"user-portal-url\": \"" . $portalUrl . "\",\n\$(if session-timeout-secs != 0)\n\"seconds-remaining\": \$(session-timeout-secs),\n\$(endif)\n\$(if remain-bytes-total)\n\"bytes-remaining\": \$(remain-bytes-total),\n\$(endif)\n\"can-extend-session\": true\n}\n")
:do {
:if ([:len [/file find where name=$apiFile]] = 0) do={
/file add name=$apiFile contents=$apiNew
} else={
/file set [/file find where name=$apiFile] contents=$apiNew
}
} on-error={}
:local newIds [/file find where name=$apiFile]
:if (([:len $newIds] = 1) && ([/file get [:pick $newIds 0] contents] = $apiNew)) do={
:log info ("acme: api.json: " . $apiFile . " written from the HM template (portal " . [:pick $portalUrl 0 [:find $portalUrl "?"]] . ")")
} else={
:log error ("acme: api.json: could not write " . $apiFile . ", fix it by hand")
:set nonFatalErrors ($nonFatalErrors + 1)
}
}
}
:if ($checkQuotes = true) do={
:local apiId [:pick $apiIds 0]
:local apiKey "\"user-portal-url\":"
:local apiPos [:find $apiText $apiKey]
:if ([:typeof $apiPos] = "nil") do={
:log warning ("acme: api.json: no user-portal-url in " . $apiFile . ", left as is")
} else={
:local vStart ($apiPos + [:len $apiKey])
:while ([:pick $apiText $vStart] = " ") do={ :set vStart ($vStart + 1) }
:local urlCheck false
:if ([:pick $apiText $vStart] = "\"") do={
:log info ("acme: api.json: user-portal-url already quoted in " . $apiFile)
:set urlCheck true
} else={
:local vEnd [:find $apiText "\n" $vStart]
:if ([:typeof $vEnd] = "nil") do={ :set vEnd [:len $apiText] }
:if ([:pick $apiText ($vEnd - 1)] = "\r") do={ :set vEnd ($vEnd - 1) }
:if ([:pick $apiText ($vEnd - 1)] = ",") do={ :set vEnd ($vEnd - 1) }
:local apiNew ([:pick $apiText 0 $vStart] . "\"" . [:pick $apiText $vStart $vEnd] . "\"" . [:pick $apiText $vEnd [:len $apiText]])
:do { /file set $apiId contents=$apiNew } on-error={}
:if ([/file get $apiId contents] = $apiNew) do={
:log info ("acme: api.json: user-portal-url quoted in " . $apiFile)
:set apiText $apiNew
:set urlCheck true
} else={
:log error ("acme: api.json: write failed for " . $apiFile . ", fix it by hand")
:set nonFatalErrors ($nonFatalErrors + 1)
}
}
:if ($urlCheck = true) do={
:local uOpen [:find $apiText "\"" ($apiPos + [:len $apiKey] - 1)]
:local uRest [:pick $apiText ($uOpen + 1) [:len $apiText]]
:local uLen [:find $uRest "\""]
:if ([:typeof $uLen] = "nil") do={
:log error ("acme: api.json: user-portal-url has no closing quote in " . $apiFile . ", fix it by hand")
:set nonFatalErrors ($nonFatalErrors + 1)
} else={
:local url [:pick $uRest 0 $uLen]
:if ([:typeof [:find $url " "]] != "nil") do={
:local clean ""
:for k from=0 to=([:len $url] - 1) do={
:local ch [:pick $url $k]
:if ($ch != " ") do={ :set clean ($clean . $ch) }
}
:local apiNew ([:pick $apiText 0 ($uOpen + 1)] . $clean . [:pick $uRest $uLen [:len $uRest]])
:do { /file set $apiId contents=$apiNew } on-error={}
:if ([/file get $apiId contents] = $apiNew) do={
:log warning ("acme: api.json: space(s) removed from user-portal-url in " . $apiFile . " (" . [:pick $clean 0 [:find $clean "?"]] . ")")
:set url $clean
} else={
:log error ("acme: api.json: user-portal-url contains spaces and could not be fixed in " . $apiFile . ", fix it by hand")
:set nonFatalErrors ($nonFatalErrors + 1)
}
}
:if ([:pick $url 0 8] != "https://") do={
:log warning ("acme: api.json: user-portal-url is not https (" . [:pick $url 0 40] . "...), devices may ignore it")
}
}
}
}
}
}
:log info ("acme: HotSpot login URL: https://" . $fqdn . "/login")
:foreach profileId in=$hmProfiles do={
:log info ("acme: Login methods for profile " . [/ip hotspot profile get $profileId name] . ": " . [:tostr [/ip hotspot profile get $profileId login-by]])
}
:if ($nonFatalErrors = 0) do={
:log info ("acme: ACME automatic configuration completed successfully for " . $fqdn)
} else={
:log error ("acme: ACME automatic configuration completed with " . $nonFatalErrors . " error(s) for " . $fqdn . ": see the messages above")
}
:set acmeErrors $nonFatalErrors
} on-error={ :set httpsOk false }
:if ($general = false) do={ :set targetProfiles {$profileId} }
:local httpsMissing false
:foreach t in=$targetProfiles do={
:if ([:typeof [:find [:tostr [/ip hotspot profile get $t login-by]] "https"]] = "nil") do={ :set httpsMissing true; :set httpsOk false }
}
:if ($httpsOk = false) do={
:set problems ($problems + 1)
:if ($httpsMissing = true) do={
:if ($wasActive = false) do={
/ip hotspot disable [find where interface=$hsInterface]
$warn "HTTPS IS NOT READY, hotspot disabled: read the acme: messages in the log, then run this script again"
} else={
$warn "HTTPS IS NOT READY, the hotspot still runs without HTTPS: read the acme: messages in the log, then run this script again"
}
} else={
$warn "HTTPS could not be checked, previous settings kept: read the acme: messages in the log, then run this script again"
}
}
:if ($acmeErrors > 0) do={
:set problems ($problems + 1)
$warn ("automatic portal detection (DHCP option 114, api.json): " . $acmeErrors . " error(s), read the acme: messages in the log")
}
:local fasttrack [/ip firewall filter find where action=fasttrack-connection && !disabled && !dynamic]
:if ([:len $fasttrack] > 0) do={ /ip firewall filter disable $fasttrack; $info "fasttrack turned off: bandwidth limits and quotas would not apply" }
:local openServices ""
:foreach s in=[/ip service find where name~"^(telnet|ssh|ftp|api|api-ssl)\$" && !disabled && !dynamic] do={
:set openServices ($openServices . " " . [/ip service get $s name])
:if ($disableServices = "yes") do={ /ip service disable $s }
}
:if ([:len $openServices] > 0) do={
:if ($disableServices = "yes") do={ $info ("services turned off:" . $openServices) } else={
$warn ("services open on the router:" . $openServices . ", turn them off if they are not used (disableServices)")
}
}
:local coaFrom $hmIp
:if ([:len $coaIp] > 0) do={ :set coaFrom $coaIp }
:local coaState ""
:foreach f in=[/ip firewall filter find where chain="input" && !disabled] do={
:if ($coaState = "") do={
:local x [/ip firewall filter get $f]
:local act [:tostr ($x->"action")]
:local proto [:tostr ($x->"protocol")]
:local ports [:tostr ($x->"dst-port")]
:local src [:tostr ($x->"src-address")]
:local match true
:if (([:len $proto] > 0) && ($proto != "udp") && ($proto != "17")) do={ :set match false }
:if (([:len [:tostr ($x->"connection-state")]] > 0) && ([:typeof [:find [:tostr ($x->"connection-state")] "new"]] = "nil")) do={ :set match false }
:if (([:len $src] > 0) && ($src != $coaFrom)) do={ :set match false }
:if ([:len $ports] > 0) do={
:local portMatch false
:foreach part in=[:toarray $ports] do={
:local one [:tostr $part]
:local dash [:find $one "-"]
:if ([:typeof $dash] = "nil") do={
:if ($one = $coaPort) do={ :set portMatch true }
} else={
:if (([:tonum $coaPort] >= [:tonum [:pick $one 0 $dash]]) && ([:tonum $coaPort] <= [:tonum [:pick $one ($dash + 1) [:len $one]]])) do={ :set portMatch true }
}
}
:if ($portMatch = false) do={ :set match false }
}
:if ($match = true) do={
:if (($act = "drop") || ($act = "reject")) do={ :set coaState "blocked" }
:if (($act = "accept") && ([:len ([:tostr ($x->"in-interface")] . [:tostr ($x->"in-interface-list")] . [:tostr ($x->"src-address-list")])] = 0)) do={ :set coaState "open" }
}
}
}
:if (($general = false) && ($coaState = "blocked")) do={ $warn ("the firewall may block CoA messages (UDP " . $coaPort . " from " . $coaFrom . "): disconnections sent by HotspotManager may not work") }
$info ("in HotspotManager, NAS-ID: " . $ident . " / AP MAC address: " . $mac)
$info "in HotspotManager, leave the controller IP override field empty: the router gives its own name"
$info ("time zone " . [:tostr [/system clock get time-zone-name]] . ", it must be the same in HotspotManager")
:if ($problems = 0) do={ $info "DONE: installation completed, test the portal with a phone" } else={ $warn ("FINISHED WITH " . $problems . " PROBLEM(S), see the messages above") }
}

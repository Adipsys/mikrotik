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
# Checks: nothing is changed before they all pass
# ============================================================

:local stop do={ :put ("hminstall: STOP " . $1); :log error ("hminstall: STOP " . $1); :error ("hminstall: " . $1) }
:local info do={ :put ("hminstall: " . $1); :log info ("hminstall: " . $1) }
:local warn do={ :put ("hminstall: WARNING " . $1); :log warning ("hminstall: WARNING " . $1) }

# settings: all the errors are given at once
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
    # one site: letters, digits, dots, dashes and *, with at least two letters or digits together ("*" alone would open everything)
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
# 7.25.2 = 72502. 7.23 is enough to get the certificate, but before 7.24.7 and 7.25.2 the services may keep the old one after its
# renewal (MikroTik changelog)
:if ((([:tonum [:pick $ver 0 $d1]] * 10000) + ([:tonum $minorText] * 100) + [:tonum $patch]) < 72502) do={ $stop ("RouterOS 7.25.2 minimum, this router runs " . $ver . ": run routeros-upgrade.rsc first") }
:if ([:len [/system scheduler find where name="upgrade-auto"]] > 0) do={ $stop "RouterOS upgrade in progress, wait for upgrade: DONE in the log" }
:local menuOk true
:do { :local c [:parse ":return [:len [/ip hotspot find]]"]; :local n [$c] } on-error={ :set menuOk false }
:if ($menuOk = false) do={ $stop "the hotspot package is missing" }
:local modeOk true
:do { :if ([:tostr [/system device-mode get hotspot]] = "false") do={ :set modeOk false } } on-error={}
:if ($modeOk = false) do={ $stop "hotspot is blocked by device-mode: run /system/device-mode/update mode=advanced and confirm on the router" }

# base MAC address = NAS-ID and AP address in HotspotManager
:local macText ""
:do { :set macText [:tostr [/interface ethernet get [find where default-name="ether1"] mac-address]] } on-error={}
:if ([:len $macText] != 17) do={ $stop "MAC address of ether1 not found" }
:local mac ""
:for i from=0 to=16 do={ :local c [:pick $macText $i]; :if ($c = ":") do={ :set c "-" }; :set mac ($mac . $c) }

# $1 = hotspot id, $2 = base MAC. True for a HotspotManager hotspot, even if some of its pages are missing or damaged:
# one page calls hotspot.php, or the profile was created by this script, or it is named after the MAC and uses RADIUS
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

# General mode: the active hotspots whose pages call HotspotManager, with the server name read in these pages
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
                    # https://<server>/hotspot.php?login_url=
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

# active hotspots, and those that already call HotspotManager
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

# existing hotspot on this interface: brought into line with HotspotManager, even if it was used by another portal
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

# the router must reach HotspotManager and Let's Encrypt: all the network causes are given at once
# $1 = server name. Returns "ok", "down: <cause>" (no connection) or "odd: <cause>" (it answers, but not as expected).
# Built with :parse because :onerror is unknown to old RouterOS versions, which must still get the message about the version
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

# ============================================================
# Backup of the current configuration, before any change
# ============================================================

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
    # an incomplete backup must not count as the previous one next time
    :if ($saved = false) do={ :do { /file remove [find where name~("^" . $bk . "\\.(backup|rsc)\$")] } on-error={}; $stop ("backup " . $bk . $ext . " could not be saved, nothing was changed (free space? old before-hminstall files?)") }
}
$info ("backup saved: " . $bk . ".backup / .rsc")
# only this backup and the previous one are kept. Files with any other name are never touched
:local bkFiles [/file find where name~"^(flash/)?before-hminstall-[0-9-]+\\.(backup|rsc)\$"]
# $1 = file name. Returns its date and time as a number: RouterOS cannot tell which of two strings is the greater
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

# ============================================================
# Clock and DNS
# ============================================================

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

# ============================================================
# Captive portal pages
# ============================================================

:if ([:len $dir] = 0) do={
    :set dir "HotspotManagerFiles"
    :if ([:len [/file find where name="flash"]] > 0) do={ :set dir "flash/HotspotManagerFiles" }
}
# $1 = file, $2 = contents. Returns "ok" (already right), "fixed" (the old one is kept as .bak), "created" or "error"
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
#@FILES@
:if ($pagesOk = false) do={ $stop ("the portal pages could not be written in " . $dir . " (free space?)") }
$info ("portal pages in " . $dir . ":" . [:pick $pagesText 0 ([:len $pagesText] - 1)])
}

# ============================================================
# Identity, RADIUS and CoA
# ============================================================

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
    # the router asks the servers in order and waits for the timeout of each one: HotspotManager must be first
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
    # servers added by this script for a previous HotspotManager address
    :foreach r in=[/radius find where comment="HotspotManager" && !disabled] do={
        :local old [:tostr [/radius get $r address]]
        :if (($old != $hmIp) && ($old != $coaIp)) do={ /radius disable $r; $warn ("old RADIUS server disabled: " . $old) }
    }
    :if ([:len $coaPort] = 0) do={ :set coaPort [:tostr [/radius incoming get port]] }
    /radius incoming set accept=yes port=$coaPort
    $info ("CoA accepted on port " . $coaPort)
}

# ============================================================
# User profile and walled garden
# ============================================================

:if ($general = false) do={
    /ip hotspot user profile set [find where default=yes] shared-users=unlimited

    # *.example.com for wifi.example.com ; the full name if it has only two parts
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

# ============================================================
# User traffic logs
# ============================================================

:if (($general = false) && ($sendLogs = "yes")) do={
    :if ([:len $syslogPort] = 0) do={ :set syslogPort "514" }
    # $1 = logging rule, $2 = HotspotManager address. Returns the action if the rule sends the firewall logs there, or ""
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
    # an existing action with another name is used: a second one would send every line twice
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

# ============================================================
# Hotspot profile and server
# ============================================================

:if ($general = false) do={
    :if ([:len $profileId] = 0) do={
        :if ([:len [/ip hotspot profile find where name="HotspotManager"]] = 0) do={ /ip hotspot profile add name="HotspotManager" login-by=http-pap }
        :set profileId [:pick [/ip hotspot profile find where name="HotspotManager"] 0]
        /ip hotspot profile set $profileId html-directory=$dir login-by=http-pap
    }
    # https is kept, mac depends on macAuth, the other methods bypass the portal or do not work with it: removed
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
        # no idle timeout: HotspotManager decides how long a session lasts. An existing hotspot keeps its own value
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

# general mode: nothing is changed here, only what is missing is reported
:if ($general = true) do={
    :local hotspotRadius 0
    :foreach r in=[/radius find where !disabled] do={ :if ([:typeof [:find [:tostr [/radius get $r service]] "hotspot"]] != "nil") do={ :set hotspotRadius ($hotspotRadius + 1) } }
    :if ($hotspotRadius = 0) do={ $warn "no RADIUS server for the hotspot: use the installation script"; :set problems ($problems + 1) }
    :if ([:tostr [/radius incoming get accept]] != "true") do={ $warn "CoA is off (RADIUS incoming): disconnections sent by HotspotManager do not work, use the installation script" }
    $info "RADIUS, CoA, traffic logs, login methods and DNS servers are not changed in general mode"
}

# ============================================================
# HTTPS: Let's Encrypt certificate, DHCP option 114, api.json (messages: "acme:")
# ============================================================

:local httpsOk true
:local acmeErrors 0
:do {
#@ACME@
:set acmeErrors $nonFatalErrors
} on-error={ :set httpsOk false }
:if ($general = false) do={ :set targetProfiles {$profileId} }
:local httpsMissing false
:foreach t in=$targetProfiles do={
    :if ([:typeof [:find [:tostr [/ip hotspot profile get $t login-by]] "https"]] = "nil") do={ :set httpsMissing true; :set httpsOk false }
}
:if ($httpsOk = false) do={
    :set problems ($problems + 1)
    # HTTPS is mandatory: a new hotspot without it is not left running. One that was already running is not cut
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

# ============================================================
# Fasttrack: always turned off, its traffic bypasses the bandwidth limits and the quotas
# ============================================================

:local fasttrack [/ip firewall filter find where action=fasttrack-connection && !disabled && !dynamic]
:if ([:len $fasttrack] > 0) do={ /ip firewall filter disable $fasttrack; $info "fasttrack turned off: bandwidth limits and quotas would not apply" }

# ============================================================
# Administration services
# ============================================================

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

# ============================================================
# Summary
# ============================================================

# CoA: would the firewall drop a new UDP packet from HotspotManager? Only a warning, the rules are never changed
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
            # an accept rule limited to an interface or an address list may not apply to HotspotManager: not counted
            :if (($act = "accept") && ([:len ([:tostr ($x->"in-interface")] . [:tostr ($x->"in-interface-list")] . [:tostr ($x->"src-address-list")])] = 0)) do={ :set coaState "open" }
        }
    }
}
:if (($general = false) && ($coaState = "blocked")) do={ $warn ("the firewall may block CoA messages (UDP " . $coaPort . " from " . $coaFrom . "): disconnections sent by HotspotManager may not work") }
$info ("in HotspotManager, NAS-ID: " . $ident . " / AP MAC address: " . $mac)
$info "in HotspotManager, leave the controller IP override field empty: the router gives its own name"
$info ("time zone " . [:tostr [/system clock get time-zone-name]] . ", it must be the same in HotspotManager")
:if ($problems = 0) do={ $info "DONE: installation completed, test the portal with a phone" } else={ $warn ("FINISHED WITH " . $problems . " PROBLEM(S), see the messages above") }

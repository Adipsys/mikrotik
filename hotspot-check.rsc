{
# Controle d'un routeur MikroTik avec HotspotManager - LECTURE SEULE, rien n'est modifie
# Terminal : glisser ce fichier dans Files, puis /import file-name=hotspot-check.rsc. Marche sans acces a GitHub.
# Cloutik : a coller tel quel dans la configuration "Global check"
# Controle : RouterOS >= 7.25.2, RouterBOOT, mise a jour non terminee, paquet hotspot (smips), heure (NTP), nom IP Cloud,
#   certificat HTTPS, option DHCP 114, profils hotspot et api.json, RADIUS, CoA, fasttrack
# Messages dans le journal : "hmcheck:". Une ligne "hmcheck: KO ..." par probleme
# Derniere ligne : "hmcheck: <routeur> ALL OK" ou "hmcheck: <routeur> N problem(s)"
# Pour corriger : version et RouterBOOT : loaders/routeros-upgrade.rsc (Cloutik "MAJ V6 -> V7")
#   RADIUS et CoA : loaders/hotspot-install.rsc (Cloutik "Installation / Mise en conformite" du serveur)
#   le reste : loaders/hotspot-compliance.rsc (Cloutik "Mise en conformite - General")

:local id [/system identity get name]
:local nKo 0
:local hmMarker "hotspot.php?login_url="

# ---------- RouterOS, RouterBOOT, upgrade chain ----------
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
    :log warning ("hmcheck: KO RouterOS " . $ver . " < 7.25.2 (run MAJ V6 -> V7)")
    :set nKo ($nKo + 1)
} else={
    :log info ("hmcheck: RouterOS " . $ver)
}
:do {
    :if ([/system routerboard get routerboard] = true) do={
        :local fwCur [/system routerboard get current-firmware]
        :local fwNew [/system routerboard get upgrade-firmware]
        :if ($fwCur != $fwNew) do={
            :log warning ("hmcheck: KO RouterBOOT " . $fwCur . " (" . $fwNew . " available, run MAJ V6 -> V7)")
            :set nKo ($nKo + 1)
        }
    }
} on-error={}
:if ([:len [/system scheduler find where name="upgrade-auto"]] > 0) do={
    :log warning "hmcheck: KO scheduler upgrade-auto still there (upgrade chain not finished, see upgrade: messages)"
    :set nKo ($nKo + 1)
}
:local hsOk true
:do { :local c [:parse "/ip hotspot print count-only"]; $c } on-error={ :set hsOk false }
:if ($hsOk = false) do={
    :log warning "hmcheck: KO hotspot menu missing (smips without hotspot package?), other checks skipped"
    :set nKo ($nKo + 1)
    :log warning ("hmcheck: " . $id . " " . $nKo . " problem(s)")
    :error "hmcheck: no hotspot"
}

# ---------- clock (no battery: wrong date after a reboot breaks certificates) ----------
:local today [:tostr [/system clock get date]]
# 2027-01-31, or jan/31/2027 in old versions
:local year [:pick $today 0 4]
:if ([:pick $today 4] != "-") do={ :set year [:pick $today ([:len $today] - 4) [:len $today]] }
:if ([:tonum $year] < 2026) do={
    :log warning ("hmcheck: KO clock " . $today . " (enable NTP)")
    :set nKo ($nKo + 1)
}
:local ntpOn true
:do { :if ([:tostr [/system ntp client get enabled]] != "true") do={ :set ntpOn false } } on-error={}
:if ($ntpOn = false) do={
    :log warning "hmcheck: KO NTP client is off (wrong clock after a reboot)"
    :set nKo ($nKo + 1)
}

# ---------- IP Cloud ----------
:local fqdn [:tostr [/ip cloud get dns-name]]
:local ddns [:tostr [/ip cloud get ddns-enabled]]
:local sfx ".sn.mynetname.net"
:local cloudOk true
:if ((($ddns != "yes") && ($ddns != "true")) || ([:len $fqdn] <= [:len $sfx]) || ([:pick $fqdn ([:len $fqdn] - [:len $sfx]) [:len $fqdn]] != $sfx)) do={
    :log warning ("hmcheck: KO IP Cloud: ddns-enabled=" . $ddns . " dns-name=" . $fqdn . " (certificate, option 114 value and profile names not checked)")
    :set nKo ($nKo + 1)
    :set cloudOk false
}

# ---------- ACME certificate ----------
:if ($cloudOk = true) do={
:local certIds [/certificate find where name=$fqdn]
:if ([:len $certIds] != 1) do={
    :log warning ("hmcheck: KO no certificate named " . $fqdn)
    :set nKo ($nKo + 1)
} else={
    :local certId [:pick $certIds 0]
    :if ([:len [/certificate find acme-managed name=$fqdn]] = 0) do={
        :log warning ("hmcheck: KO certificate " . $fqdn . " is not ACME-managed")
        :set nKo ($nKo + 1)
    }
    :local exp 0s
    :do { :set exp [/certificate get $certId expires-after] } on-error={}
    :if ($exp <= 0s) do={
        :log warning ("hmcheck: KO certificate " . $fqdn . " expired (" . [:tostr [/certificate get $certId invalid-after]] . ")")
        :set nKo ($nKo + 1)
    } else={
        :if ($exp < 10d) do={
            :log warning ("hmcheck: KO certificate " . $fqdn . " expires in " . [:tostr $exp] . " (not renewed)")
            :set nKo ($nKo + 1)
        } else={
            :log info ("hmcheck: certificate " . $fqdn . " valid until " . [:tostr [/certificate get $certId invalid-after]])
        }
    }
}
}

# ---------- DHCP option 114 value ----------
:local capValue ("'https://" . $fqdn . "/api'")
:local capNames [:toarray ""]
:foreach o in=[/ip dhcp-server option find where code=114] do={
    :local oName [/ip dhcp-server option get $o name]
    :set capNames ($capNames, $oName)
    :if (($cloudOk = true) && ([/ip dhcp-server option get $o value] != $capValue)) do={
        :log warning ("hmcheck: KO option 114 " . $oName . " = " . [/ip dhcp-server option get $o value] . " (expected " . $capValue . ")")
        :set nKo ($nKo + 1)
    }
}
:if ([:len $capNames] = 0) do={
    :log warning "hmcheck: KO no DHCP option with code 114"
    :set nKo ($nKo + 1)
}

# ---------- HM hotspot servers ----------
:local hmProfiles [:toarray ""]
:local nHm 0
:foreach hsId in=[/ip hotspot find where disabled=no] do={
    :local hsName [/ip hotspot get $hsId name]
    :local pIds [/ip hotspot profile find where name=[/ip hotspot get $hsId profile]]
    :if ([:len $pIds] = 1) do={
        :local pId [:pick $pIds 0]
        :local lIds [/file find where name=([/ip hotspot profile get $pId html-directory] . "/login.html")]
        :if (([:len $lIds] = 1) && ([:typeof [:find [/file get [:pick $lIds 0] contents] $hmMarker]] != "nil")) do={
            :set nHm ($nHm + 1)
            :if ([:typeof [:find $hmProfiles $pId]] = "nil") do={ :set hmProfiles ($hmProfiles, $pId) }

            # option 114 sent on the DHCP network of each address of the hotspot interface
            :local hsIf [/ip hotspot get $hsId interface]
            :local bySet false
            :foreach srv in=[/ip dhcp-server find where interface=$hsIf] do={
                :local setName [:tostr [/ip dhcp-server get $srv dhcp-option-set]]
                :foreach setId in=[/ip dhcp-server option sets find where name=$setName] do={
                    :local setOpts [:toarray [/ip dhcp-server option sets get $setId options]]
                    :foreach n in=$capNames do={ :if ([:typeof [:find $setOpts $n]] != "nil") do={ :set bySet true } }
                }
            }
            :local nNet 0
            :foreach aId in=[/ip address find where interface=$hsIf and disabled=no] do={
                :local a [/ip address get $aId address]
                :local ip [:toip [:pick $a 0 [:find $a "/"]]]
                :local bestId ""
                :local bestLen -1
                :foreach cId in=[/ip dhcp-server network find] do={
                    :local cNet [/ip dhcp-server network get $cId address]
                    :if ($ip in $cNet) do={
                        :local cStr [:tostr $cNet]
                        :local cLen [:tonum [:pick $cStr ([:find $cStr "/"] + 1) [:len $cStr]]]
                        :if ($cLen > $bestLen) do={ :set bestId $cId; :set bestLen $cLen }
                    }
                }
                :if ($bestLen >= 0) do={
                    :set nNet ($nNet + 1)
                    :local netOpts [:toarray [/ip dhcp-server network get $bestId dhcp-option]]
                    :local sent $bySet
                    :foreach n in=$capNames do={ :if ([:typeof [:find $netOpts $n]] != "nil") do={ :set sent true } }
                    :if ($sent = false) do={
                        :log warning ("hmcheck: KO hotspot " . $hsName . ": DHCP network " . [:tostr [/ip dhcp-server network get $bestId address]] . " does not send option 114")
                        :set nKo ($nKo + 1)
                    }
                }
            }
            :if ($nNet = 0) do={
                :log warning ("hmcheck: KO hotspot " . $hsName . ": no DHCP network for interface " . $hsIf)
                :set nKo ($nKo + 1)
            }
        }
    }
}
:if ($nHm = 0) do={
    :log warning "hmcheck: KO no active hotspot server calling HM (login.html with hotspot.php)"
    :set nKo ($nKo + 1)
}

# ---------- RADIUS, CoA, fasttrack ----------
:local nRadius 0
:foreach r in=[/radius find where !disabled] do={ :if ([:typeof [:find [:tostr [/radius get $r service]] "hotspot"]] != "nil") do={ :set nRadius ($nRadius + 1) } }
:if ($nRadius = 0) do={
    :log warning "hmcheck: KO no RADIUS server for the hotspot"
    :set nKo ($nKo + 1)
}
:if ([:tostr [/radius incoming get accept]] != "true") do={
    :log warning "hmcheck: KO CoA is off (RADIUS incoming): disconnections sent by HotspotManager do not work"
    :set nKo ($nKo + 1)
}
:if ([:len [/ip firewall filter find where action=fasttrack-connection && !disabled && !dynamic]] > 0) do={
    :log warning "hmcheck: KO fasttrack is on: bandwidth limits and quotas do not apply"
    :set nKo ($nKo + 1)
}

# ---------- HM hotspot profiles + api.json ----------
:foreach pId in=$hmProfiles do={
    :local pName [/ip hotspot profile get $pId name]
    :local dir [/ip hotspot profile get $pId html-directory]
    :if (($cloudOk = true) && ([/ip hotspot profile get $pId dns-name] != $fqdn)) do={
        :log warning ("hmcheck: KO profile " . $pName . ": dns-name=" . [/ip hotspot profile get $pId dns-name] . " (expected " . $fqdn . ")")
        :set nKo ($nKo + 1)
    }
    :if (($cloudOk = true) && ([:tostr [/ip hotspot profile get $pId ssl-certificate]] != $fqdn)) do={
        :log warning ("hmcheck: KO profile " . $pName . ": ssl-certificate=" . [:tostr [/ip hotspot profile get $pId ssl-certificate]] . " (expected " . $fqdn . ")")
        :set nKo ($nKo + 1)
    }
    :local lb [:toarray [/ip hotspot profile get $pId login-by]]
    :if (([:typeof [:find $lb "https"]] = "nil") || ([:typeof [:find $lb "http-pap"]] = "nil")) do={
        :log warning ("hmcheck: KO profile " . $pName . ": login-by=" . [:tostr $lb] . " (https and http-pap needed)")
        :set nKo ($nKo + 1)
    }

    :local apiFile ($dir . "/api.json")
    :local apiIds [/file find where name=$apiFile]
    :if ([:len $apiIds] = 0) do={
        :log warning ("hmcheck: KO " . $apiFile . " missing")
        :set nKo ($nKo + 1)
    } else={
        :local t [/file get [:pick $apiIds 0] contents]
        :local key "\"user-portal-url\":"
        :local k [:find $t $key]
        :if ([:typeof [:find $t "\"captive\""]] = "nil") do={
            :log warning ("hmcheck: KO " . $apiFile . " is not a captive portal file")
            :set nKo ($nKo + 1)
        } else={
            :if ([:typeof $k] = "nil") do={
                :log warning ("hmcheck: KO " . $apiFile . " has no user-portal-url")
                :set nKo ($nKo + 1)
            } else={
                :local v ($k + [:len $key])
                :while ([:pick $t $v] = " ") do={ :set v ($v + 1) }
                :if ([:pick $t $v] != "\"") do={
                    :log warning ("hmcheck: KO " . $apiFile . ": user-portal-url not quoted")
                    :set nKo ($nKo + 1)
                } else={
                    :local rest [:pick $t ($v + 1) [:len $t]]
                    :local e [:find $rest "\""]
                    :if ([:typeof $e] = "nil") do={
                        :log warning ("hmcheck: KO " . $apiFile . ": user-portal-url has no closing quote")
                        :set nKo ($nKo + 1)
                    } else={
                        :local url [:pick $rest 0 $e]
                        :local q [:find $url "?"]
                        :if ([:typeof $q] = "nil") do={ :set q [:len $url] }
                        :local short [:pick $url 0 $q]
                        :if ([:typeof [:find $url " "]] != "nil") do={
                            :log warning ("hmcheck: KO " . $apiFile . ": space in user-portal-url (" . $short . ")")
                            :set nKo ($nKo + 1)
                        } else={
                            :if ([:pick $url 0 8] != "https://") do={
                                :log warning ("hmcheck: KO " . $apiFile . ": user-portal-url not https (" . $short . ")")
                                :set nKo ($nKo + 1)
                            } else={
                                :log info ("hmcheck: " . $apiFile . " portal " . $short)
                            }
                        }
                    }
                }
            }
        }
    }
}

:if ($nKo = 0) do={
    :log info ("hmcheck: " . $id . " ALL OK")
} else={
    :log warning ("hmcheck: " . $id . " " . $nKo . " problem(s)")
}
}

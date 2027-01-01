{
# Loader : telecharge la derniere version de hotspot-install.rsc (github.com/Adipsys/mikrotik) et la lance avec les reglages ci-dessous.
# A coller dans le terminal de WinBox ou dans une tache Cloutik. RouterOS 7.25.2 minimum.
# Le routeur doit joindre raw.githubusercontent.com. Messages dans le journal : "loader:", puis "hminstall:"
# Le texte rempli contient le secret RADIUS : ne pas le diffuser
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

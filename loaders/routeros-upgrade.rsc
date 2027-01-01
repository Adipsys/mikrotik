# Loader : met a jour RouterOS (version 6 ou 7) et RouterBOOT. LE ROUTEUR REDEMARRE PLUSIEURS FOIS.
# Telecharge la derniere version de routeros-upgrade.rsc (github.com/Adipsys/mikrotik) et la lance. A coller dans le terminal ou Cloutik.
# Le routeur doit joindre raw.githubusercontent.com. Messages dans le journal : "loader:", puis "upgrade:"
# RouterOS 7 : le certificat de GitHub est toujours controle. RouterOS 6 : il ne l'est pas.
{
:local name "routeros-upgrade.rsc"
:local url ("https://raw.githubusercontent.com/Adipsys/mikrotik/stable/" . $name)
:local dst ("loader-" . $name)
:local downloaded false
:do { /file remove [find where name=$dst] } on-error={}
:if ([:pick [/system resource get version] 0 2] = "6.") do={
    :do { /tool fetch url=$url dst-path=$dst check-certificate=no; :set downloaded true } on-error={}
} else={
    :do { /tool fetch url=$url dst-path=$dst check-certificate=yes; :set downloaded true } on-error={}
    # Before 7.19, or after some upgrades, the router trusts no authority. The one of GitHub (ISRG Root X1) is then added for
    # this download only, and used only if its SHA-256 fingerprint is the expected one
    :if ($downloaded = false) do={
        :log info "loader: second try with the certificate authority ISRG Root X1, added for this download only"
        :local caFile "loader-ca.pem"
        :local caPrint "96bcec06264976f37460779acf28c5a7cfe8a3c0aae11a8ffcee05c0bddf08c6"
        :local before [/certificate find]
        :local caOk false
        :do {
            /tool fetch url="https://letsencrypt.org/certs/isrgrootx1.pem" dst-path=$caFile check-certificate=no
            :delay 1s
            /certificate import file-name=$caFile passphrase=""
            :delay 1s
        } on-error={}
        :foreach c in=[/certificate find] do={
            :if ([:typeof [:find $before $c]] = "nil") do={
                :if ([/certificate get $c fingerprint] = $caPrint) do={ :set caOk true } else={ /certificate remove $c }
            }
        }
        :if ($caOk = true) do={
            :do { /tool fetch url=$url dst-path=$dst check-certificate=yes; :set downloaded true } on-error={}
        }
        :foreach c in=[/certificate find] do={ :if ([:typeof [:find $before $c]] = "nil") do={ /certificate remove $c } }
        :do { /file remove [find where name=$caFile] } on-error={}
    }
}
:local failed false
:if ($downloaded = true) do={
    # on some versions (seen on 7.16) the file shows up a moment after the download
    :local i 0
    :while (([:len [/file find where name=$dst]] = 0) && ($i < 20)) do={ :delay 500ms; :set i ($i + 1) }
    :log info ("loader: " . $name . " downloaded, running it")
    :do { /import file-name=$dst } on-error={ :set failed true }
}
:do { /file remove [find where name=$dst] } on-error={}
:if ($downloaded = false) do={
    :log error ("loader: " . $name . " could not be downloaded, nothing was changed: the cause is in the log just above")
    :error ("loader: " . $name . " could not be downloaded, nothing was changed")
}
:if ($failed = true) do={
    :log error ("loader: " . $name . " failed, see the messages above")
    :error ("loader: " . $name . " failed, see the router log")
}
}

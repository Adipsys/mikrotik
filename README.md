# MikroTik + HotspotManager

**Français** · [English](README.en.md)

Mode opératoire pour installer le portail captif **HotspotManager** sur un routeur MikroTik, ou remettre en conformité un
routeur déjà installé.

## Quel script lancer ?

| Situation | Script | Résultat dans le journal |
|---|---|---|
| RouterOS avant la 7.25.2 | [`loaders/routeros-upgrade.rsc`](loaders/routeros-upgrade.rsc) | `upgrade: DONE` |
| Nouveau hotspot, ou serveur HotspotManager à changer | [`loaders/hotspot-install.rsc`](loaders/hotspot-install.rsc) | `hminstall: DONE` |
| Hotspot HotspotManager déjà en service, à mettre à jour | [`loaders/hotspot-compliance.rsc`](loaders/hotspot-compliance.rsc) | `hminstall: DONE` |
| Contrôler le routeur sans rien modifier | [`hotspot-check.rsc`](hotspot-check.rsc) | `hmcheck: … ALL OK` |

Les fichiers de `loaders/` sont courts : ils téléchargent la dernière version du script, puis la lancent.

## 1. Avant de commencer

- Le contrôleur et l'AP sont créés dans HotspotManager, comme décrit dans la
  [documentation](https://docs.adipsys.com/content/20/17/fr/mikrotik.html) (compte requis).
- Le routeur a accès à Internet, et le réseau WiFi a une adresse IP et un serveur DHCP.

## 2. Mettre à jour RouterOS

Seulement si la version est inférieure à 7.25.2. Elle s'affiche avec `/system resource print`.

1. Ouvrir [`loaders/routeros-upgrade.rsc`](loaders/routeros-upgrade.rsc) et copier tout le texte.
2. Dans WinBox, ouvrir **New Terminal** et coller.
3. Attendre `upgrade: DONE` dans **Log** avant de continuer.

Le routeur **redémarre plusieurs fois** et continue seul : prévoir une coupure. Il sauvegarde sa configuration avant de changer
de version.

## 3. Installer le hotspot

1. Ouvrir [`loaders/hotspot-install.rsc`](loaders/hotspot-install.rsc) et copier tout le texte dans un éditeur.
2. Remplir les réglages en haut du texte, et rien d'autre.
3. Dans WinBox, ouvrir **New Terminal** et coller.
4. Attendre `hminstall: DONE` dans **Log**.

> Le texte rempli contient le secret RADIUS : ne pas le diffuser.

**Réglages obligatoires**

| Réglage | Valeur |
|---|---|
| `hmServer` | Nom du serveur HotspotManager, sans `https://`. Exemple : `wifi.example.com` |
| `hmIp` | Adresse IP de ce serveur |
| `radiusSecret` | Secret RADIUS, le même que dans HotspotManager |
| `sendLogs` | `yes` pour envoyer les logs de trafic à HotspotManager, sinon `no` |

<details>
<summary><b>Réglages en option</b> : à laisser tels quels si vous n'en avez pas besoin</summary>

| Réglage | Utilité |
|---|---|
| `hsInterface` | Interface du réseau WiFi, si ce n'est ni `bridge` ni celle du hotspot déjà en place |
| `coaIp` | Adresse qui envoie les messages CoA, si ce n'est pas `hmIp` |
| `macAuth` | Authentification par adresse MAC : `keep` ne change rien, `yes` l'active, `no` la coupe |
| `disableServices` | `yes` coupe telnet, ssh, ftp, api et api-ssl. WinBox et WebFig ne changent pas |
| `dnsServers` | Serveurs DNS, séparés par des virgules |
| `radiusAuthPort`, `radiusAcctPort`, `coaPort` | Ports, s'ils sont différents de 1812, 1813 et 3799 |
| `syslogPort` | Port des logs, s'il est différent de 514 |
| `walledGarden` | Sites ouverts avant la connexion : `*.example.com,help.example.org` |

</details>

**Ce que fait le script**

- Il contrôle tout avant de commencer. S'il manque quelque chose, il s'arrête **sans rien modifier** et donne toutes les causes.
- Il sauvegarde la configuration sur le routeur : fichiers `before-hminstall-…`. Ils contiennent des secrets, ne pas les diffuser.
- Il configure RADIUS, CoA, les pages du portail, le certificat HTTPS Let's Encrypt et la détection automatique du portail.
- Il désactive fasttrack, incompatible avec les limites de débit et les quotas.
- Il installe les pages du portail dans `HotspotManagerFiles`. Si un hotspot existe déjà, il garde son dossier et y remplace les
  pages : les anciennes restent à côté, en `.bak`.
- Il ne change pas le pare-feu : il avertit si une règle peut bloquer les messages CoA.

Il peut être relancé : si tout est déjà conforme, il ne change rien.

## 4. Mettre à jour un hotspot déjà en service

Coller [`loaders/hotspot-compliance.rsc`](loaders/hotspot-compliance.rsc) dans **New Terminal**. Il n'y a rien à remplir : le
serveur est lu dans les pages du routeur.

Il corrige les pages, le certificat, la détection automatique du portail, l'heure et fasttrack. Il ne change ni RADIUS, ni CoA, ni
les logs, ni les serveurs DNS.

## 5. Vérifier

1. Télécharger [`hotspot-check.rsc`](https://raw.githubusercontent.com/Adipsys/mikrotik/stable/hotspot-check.rsc), le glisser dans
   **Files** sur le routeur, puis lancer `/import file-name=hotspot-check.rsc` dans le terminal. Il ne modifie rien. Dans **Log**, la
   dernière ligne `hmcheck:` doit finir par `ALL OK`. Supprimer ensuite le fichier.
2. Connecter un téléphone au WiFi : le portail doit s'ouvrir seul, sans avertissement.

## En cas de problème

Les messages sont dans **Log**. Corriger la cause, puis relancer le même script.

| Message | Que faire |
|---|---|
| `loader: … could not be downloaded` | Le routeur n'atteint pas `raw.githubusercontent.com` : vérifier Internet et DNS, ou utiliser l'installation [sans accès à GitHub](#sans-accès-à-github) |
| `RouterOS 7.25.2 minimum` | Faire d'abord l'[étape 2](#2-mettre-à-jour-routeros) |
| `… setting(s) to correct` | Corriger les réglages cités juste au-dessus dans le journal |
| `no IP address on interface …`, `no DHCP server on interface …` | Configurer le réseau WiFi, ou corriger `hsInterface` |
| `hotspot is blocked by device-mode` | Lancer `/system/device-mode/update mode=advanced`, puis confirmer sur le routeur comme il le demande |
| `HotspotManager cannot be reached`, `Let's Encrypt cannot be reached` | Ouvrir l'accès HTTPS du routeur vers ces serveurs |
| `HTTPS IS NOT READY` | Lire les messages `acme:`, corriger, puis relancer |
| `identity … kept` | Le nom du routeur n'est pas son adresse MAC : il doit être le NAS-ID dans HotspotManager |
| `the firewall may block CoA messages` | Autoriser le port CoA (UDP 3799) depuis HotspotManager |

## Sans accès à GitHub

1. [Télécharger le dépôt (zip)](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip) sur un ordinateur.
2. Remplir les réglages en haut de `hotspot-install.rsc`, à la racine.
3. Glisser ce fichier dans **Files** sur le routeur, puis lancer dans le terminal :

```routeros
/import file-name=hotspot-install.rsc
```

4. Supprimer ensuite le fichier du routeur : il contient le secret RADIUS.

Le routeur doit quand même joindre HotspotManager et Let's Encrypt.

## Contenu du dépôt

| Emplacement | Contenu |
|---|---|
| `loaders/` | Textes courts à coller, toujours à jour |
| `hotspot-install.rsc`, `routeros-upgrade.rsc` | Scripts complets, téléchargés par les loaders |
| `hotspot-check.rsc` | Contrôle en lecture seule |
| `installation-manuelle/` | Pages du portail, pour une installation sans le script (non recommandée). **Inutile si vous utilisez le script** : il les contient déjà |
| `dev/` | Sources et tests, pour la maintenance du dépôt |

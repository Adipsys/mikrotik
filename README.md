# MikroTik + HotspotManager

[English below](#english)

Fichiers et scripts pour utiliser un routeur MikroTik avec le portail captif **HotspotManager**.

| Je veux… | Aller dans | RouterOS |
|---|---|---|
| Installer les pages du portail captif sur le routeur | [`hotspot/`](hotspot/) | 6 et 7 |
| Activer le HTTPS du HotSpot (certificat Let's Encrypt) et la détection automatique du portail | [`scripts/hotspot-acme-letsencrypt.rsc`](scripts/hotspot-acme-letsencrypt.rsc) | 7.23 et plus |
| Mettre à jour le routeur vers la dernière version 7 stable | [`scripts/routeros-upgrade.rsc`](scripts/routeros-upgrade.rsc) | 6.48 et plus, 7.x |

**[Télécharger tous les fichiers (zip)](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip)**

Ordre conseillé : mise à jour du routeur, pages du portail, puis HTTPS. Faire une sauvegarde du routeur et lire le
[mode d'emploi des scripts](scripts/) avant de les lancer.

## English

Files and scripts to use a MikroTik router with the **HotspotManager** captive portal.

| I want to… | Go to | RouterOS |
|---|---|---|
| Install the captive portal pages on the router | [`hotspot/`](hotspot/) | 6 and 7 |
| Enable HotSpot HTTPS (Let's Encrypt certificate) and automatic portal detection | [`scripts/hotspot-acme-letsencrypt.rsc`](scripts/hotspot-acme-letsencrypt.rsc) | 7.23 or later |
| Upgrade the router to the latest stable version 7 | [`scripts/routeros-upgrade.rsc`](scripts/routeros-upgrade.rsc) | 6.48 or later, 7.x |

**[Download all files (zip)](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip)**

Recommended order: router upgrade, portal pages, then HTTPS. Back up the router and read the
[script instructions](scripts/#english) before running them.

---

Maintenance du dépôt : voir [`dev/`](dev/).

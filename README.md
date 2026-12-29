# MikroTik + HotspotManager

[English below](#english)

Fichiers et scripts pour utiliser un routeur MikroTik avec le portail captif **HotspotManager**.

| Je veux… | Aller dans | RouterOS |
|---|---|---|
| **Tout installer (recommandé)** : portail, RADIUS, hotspot et HTTPS | [`scripts/hotspot-install.rsc`](scripts/hotspot-install.rsc) | 7.23 et plus |
| Mettre à jour le routeur vers la dernière version 7 stable | [`scripts/routeros-upgrade.rsc`](scripts/routeros-upgrade.rsc) | 6.48 et plus, 7.x |
| Installer les pages du portail à la main (non recommandé) | [`hotspot/`](hotspot/) | 6 et 7 |

**[Télécharger tous les fichiers (zip)](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip)**

Ordre conseillé : mise à jour du routeur si besoin, puis installation. Faire une sauvegarde du routeur et lire le
[mode d'emploi des scripts](scripts/) avant de les lancer.

## English

Files and scripts to use a MikroTik router with the **HotspotManager** captive portal.

| I want to… | Go to | RouterOS |
|---|---|---|
| **Install everything (recommended)**: portal, RADIUS, hotspot and HTTPS | [`scripts/hotspot-install.rsc`](scripts/hotspot-install.rsc) | 7.23 or later |
| Upgrade the router to the latest stable version 7 | [`scripts/routeros-upgrade.rsc`](scripts/routeros-upgrade.rsc) | 6.48 or later, 7.x |
| Install the portal pages by hand (not recommended) | [`hotspot/`](hotspot/) | 6 and 7 |

**[Download all files (zip)](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip)**

Recommended order: router upgrade if needed, then installation. Back up the router and read the
[script instructions](scripts/#english) before running them.

---

Maintenance du dépôt : voir [`dev/`](dev/).

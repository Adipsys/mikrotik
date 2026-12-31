# MikroTik + HotspotManager

[English below](#english)

Installer le portail captif **HotspotManager** sur un routeur MikroTik.

| Étape | Fichier | Pour |
|---|---|---|
| 1. Mettre à jour le routeur | [`routeros-upgrade.rsc`](routeros-upgrade.rsc) | RouterOS avant la 7.23 seulement |
| 2. Installer le hotspot | [`hotspot-install.rsc`](hotspot-install.rsc) | RouterOS 7.23 et plus |

- L'étape 1 redémarre le routeur plusieurs fois. Attendre `upgrade: DONE` dans le journal avant l'étape 2.
- Pour l'étape 2, remplir les réglages en haut du fichier. Le résultat est dans le journal (`hminstall:`).
- Le fichier rempli contient le secret RADIUS : ne pas le diffuser.

Sans le script (non recommandé) : les pages du portail sont dans [`HotspotManagerFiles/`](HotspotManagerFiles/). Y remplacer `hmservername.fr` par
le nom de votre serveur HotspotManager.

**[Tout télécharger (zip)](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip)** ·
**[Documentation](https://docs.adipsys.com/content/20/17/fr/mikrotik.html)** (compte requis)

## English

Install the **HotspotManager** captive portal on a MikroTik router.

| Step | File | For |
|---|---|---|
| 1. Upgrade the router | [`routeros-upgrade.rsc`](routeros-upgrade.rsc) | RouterOS before 7.23 only |
| 2. Install the hotspot | [`hotspot-install.rsc`](hotspot-install.rsc) | RouterOS 7.23 or later |

- Step 1 reboots the router several times. Wait for `upgrade: DONE` in the log before step 2.
- For step 2, fill in the settings at the top of the file. The result is in the log (`hminstall:`).
- The completed file contains the RADIUS secret: do not share it.

Without the script (not recommended): the portal pages are in [`HotspotManagerFiles/`](HotspotManagerFiles/). Replace `hmservername.fr` in them with
the name of your HotspotManager server.

**[Download everything (zip)](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip)** ·
**[Documentation](https://docs.adipsys.com/content/20/17/en/mikrotik.html)** (account required)

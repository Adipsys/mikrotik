# Pages du portail captif

[English below](#english)

1. [Télécharger le zip](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip) et ouvrir le dossier `hotspot`.
2. Remplacer `hmservername.fr` par le nom de votre serveur HotspotManager (exemple : `wifi.example.com`) dans les 6
   fichiers indiqués ci-dessous.
3. Copier le dossier `hotspot` dans **Files** sur le routeur.
4. Dans **IP > Hotspot > Server Profiles**, vérifier que **HTML Directory** indique ce dossier.

| Fichier | Nom du serveur à remplacer |
|---|---|
| `login.html`, `rlogin.html`, `redirect.html`, `logout.html`, `status.html` | Oui |
| `api.json` | Oui, en gardant les guillemets autour de l'adresse |
| `alogin.html`, `error.html` | Non |

`api.json` permet aux téléphones de détecter le portail. Sans les guillemets, il est invalide.

## English

1. [Download the zip](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip) and open the `hotspot` folder.
2. Replace `hmservername.fr` with the name of your HotspotManager server (example: `wifi.example.com`) in the 6 files
   listed below.
3. Copy the `hotspot` folder to **Files** on the router.
4. In **IP > Hotspot > Server Profiles**, check that **HTML Directory** points to this folder.

| File | Server name to replace |
|---|---|
| `login.html`, `rlogin.html`, `redirect.html`, `logout.html`, `status.html` | Yes |
| `api.json` | Yes, keep the quotes around the address |
| `alogin.html`, `error.html` | No |

`api.json` lets phones detect the portal. Without the quotes, it is invalid.

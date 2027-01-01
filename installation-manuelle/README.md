# Installation à la main (non recommandée)

**Vous utilisez le script d'installation ? Ce dossier n'est pas pour vous** : le script contient déjà ces pages et les installe
tout seul. Revenir au [mode opératoire](../README.md).

Le dossier [`HotspotManagerFiles/`](HotspotManagerFiles/) contient les pages du portail, à copier sur le routeur :

1. [Télécharger le dépôt (zip)](https://github.com/Adipsys/mikrotik/archive/refs/heads/stable.zip).
2. Dans tous les fichiers de `HotspotManagerFiles/`, remplacer `hmservername.fr` par le nom de votre serveur HotspotManager,
   par exemple `wifi.example.com`.
3. Dans WinBox, ouvrir **Files** et y glisser le dossier. Si le routeur a un dossier `flash`, le déposer dedans : sinon il serait
   perdu au redémarrage.
4. Dans **IP > Hotspot > Server Profiles**, choisir ce dossier dans **HTML Directory**.

Le reste de la configuration manuelle (RADIUS, CoA, certificat, option DHCP 114) est dans la
[documentation](https://docs.adipsys.com/content/20/17/fr/mikrotik.html) (compte requis).

**Hotspot déjà en service ?** Le dossier du routeur peut porter un autre nom, comme `hotspot`. C'est normal : le script garde celui
qui est utilisé.

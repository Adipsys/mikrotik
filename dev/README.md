# Maintenance du dépôt

Ce dossier ne sert pas aux clients. Une seule branche, `stable` : chaque push est tout de suite en ligne, ne pousser que ce
qui a été testé.

Les deux scripts de la racine sont générés, ne pas les modifier à la main :

| Script | Sources | Commande |
|---|---|---|
| `hotspot-install.rsc` | `hotspot-install.src.rsc`, `hotspot-acme-letsencrypt.rsc` et les pages de `HotspotManagerFiles/` | `python3 dev/build-hotspot-install.py` |
| `routeros-upgrade.rsc` | `routeros-upgrade-step.rsc` | `python3 dev/build-routeros-upgrade.py` |

- `hotspot-acme-letsencrypt.rsc` : partie HTTPS, incluse dans l'installation. Plus proposée seule.
- `loaders/` : à coller une fois dans une tâche Cloutik. Ils téléchargent la dernière version du script sur `stable` et la
  lancent. Celui de l'installation contient les réglages à remplir : une tâche par serveur HotspotManager.
- `loaders/hotspot-compliance.rsc` : remet en conformité un routeur qui a déjà un hotspot HotspotManager, sans réglage ni secret
  (mode général de `hotspot-install.rsc`). Pages, HTTPS, option DHCP 114, heure et fasttrack seulement ; ne change ni RADIUS,
  ni CoA, ni logs, ni méthodes de connexion, ni DNS.
- `hotspot-check.rsc` : contrôle d'un routeur en lecture seule. Copie de la configuration Cloutik « Global check », pas un
  chargeur : il doit marcher sans Internet. Après un changement ici, le recoller dans Cloutik.
- `test-hotspot-install.py` : teste l'installation et ses deux chargeurs sur des routeurs virtuels (Docker). À lancer avant chaque
  push.

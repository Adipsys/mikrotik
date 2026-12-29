# Maintenance du dépôt

Ce dossier ne sert pas aux clients. Une seule branche, `stable` : chaque push est tout de suite en ligne, ne pousser que ce
qui a été testé.

Les deux scripts de la racine sont générés, ne pas les modifier à la main :

| Script | Sources | Commande |
|---|---|---|
| `hotspot-install.rsc` | `hotspot-install.src.rsc`, `hotspot-acme-letsencrypt.rsc` et les pages de `hotspot/` | `python3 dev/build-hotspot-install.py` |
| `routeros-upgrade.rsc` | `routeros-upgrade-step.rsc` | `python3 dev/build-routeros-upgrade.py` |

- `hotspot-acme-letsencrypt.rsc` : partie HTTPS de l'installation. Peut aussi être lancé seul sur un hotspot déjà installé.
- `loaders/` : à coller une fois dans une tâche Cloutik, ils téléchargent la dernière version du script et la lancent. Il n'y
  en a pas pour l'installation, car ses réglages sont à remplir.

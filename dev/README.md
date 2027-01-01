# Maintenance du dépôt

Ce dossier ne sert pas aux clients. Une seule branche, `stable` : chaque push est tout de suite en ligne, ne pousser que ce
qui a été testé. Le dépôt est **public** : aucun secret, aucune adresse réelle, aucun nom de client.

## Scripts générés

Ne pas les modifier à la main :

| Script | Sources | Commande |
|---|---|---|
| `hotspot-install.rsc` | `dev/hotspot-install.src.rsc`, `dev/hotspot-acme-letsencrypt.rsc` et les pages de `installation-manuelle/HotspotManagerFiles/` | `python3 dev/build-hotspot-install.py` |
| `routeros-upgrade.rsc` | `dev/routeros-upgrade-step.rsc` | `python3 dev/build-routeros-upgrade.py` |

## Autres fichiers

- `loaders/` : textes collés par les clients ou dans une tâche Cloutik. Ils téléchargent la dernière version du script sur `stable`.
  Celui de l'installation contient les réglages : une tâche Cloutik par serveur HotspotManager.
- `loaders/hotspot-compliance.rsc` : lance `hotspot-install.rsc` en mode général, sans réglage ni secret.
- `hotspot-check.rsc` : pas un loader, il doit marcher sans accès à GitHub. Après un changement, le recoller dans Cloutik
  (« Global check »).

## Avant chaque push

1. `python3 dev/build-test-image.py`, une seule fois par version : image RouterOS 7.25, absente de Docker Hub (environ cinq minutes).
2. `python3 dev/test-hotspot-install.py` : installation, loaders et contrôle sur des routeurs virtuels (Docker). Doit finir par `ALL OK`.
3. `python3 dev/check-public.py` : cherche les données sensibles. Doit finir par `NOTHING SENSITIVE FOUND`.

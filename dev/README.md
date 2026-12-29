# Maintenance du dépôt

`routeros-upgrade-step.rsc` est la source d'une étape de la mise à jour. `scripts/routeros-upgrade.rsc` est généré à
partir d'elle et ne doit pas être modifié à la main :

```sh
python3 dev/build-routeros-upgrade.py
```

`scripts/hotspot-install.rsc` est généré à partir de `hotspot-install.src.rsc`, des pages de `hotspot/` et de
`hotspot-acme-letsencrypt.rsc`. À relancer après chaque changement de l'un d'eux :

```sh
python3 dev/build-hotspot-install.py
```

## hotspot-acme-letsencrypt.rsc

Seuls les **serveurs HotSpot actifs dont le `login.html` appelle HotspotManager** (`hotspot.php?login_url=`) sont
configurés. Les autres serveurs HotSpot (portail local…) et ceux qui sont désactivés ne sont pas touchés.

Partie HTTPS de l'installation. Ce script peut aussi être lancé seul sur un hotspot déjà installé ; son chargeur est dans
`loaders/`. Il n'est plus proposé aux clients.

Ce que fait le script, dans l'ordre :

1. Vérifie que RouterOS est en 7.23 ou plus.
2. Active le DDNS MikroTik IP Cloud et récupère le nom du routeur (`xxxx.sn.mynetname.net`).
3. Obtient un certificat Let's Encrypt pour ce nom avec le client ACME de RouterOS, ou reprend celui qui existe, et
   attend jusqu'à 3 minutes qu'il soit émis. RouterOS le renouvelle ensuite.
4. Pour chaque profil HotSpot concerné : met le nom HTTPS et le certificat, et ajoute les méthodes de connexion
   `http-pap` et `https` si elles manquent (les méthodes existantes sont gardées).
5. Fait pointer l'option DHCP 114 (API de portail captif, RFC 8910) vers le nouveau nom HTTPS : les options de code 114
   existantes sont mises à jour ; sinon une option `iOS-CNA` est créée et ajoutée aux réseaux DHCP qui servent les
   interfaces HotSpot.
6. Vérifie `api.json` dans le dossier du HotSpot (API de portail captif servie sur `/api`) : le crée s'il manque, le
   reconstruit si ce n'est pas un fichier de portail captif (l'ancien est gardé en `api.json.bak`) et corrige les
   guillemets de l'URL du portail.

Ce qu'il ne modifie jamais : pare-feu, RADIUS, DNS, services d'administration, certificats non gérés par ACME, autres
options DHCP.

Prérequis : IP Cloud disponible sur le routeur, et Let's Encrypt capable de valider le nom IP Cloud.

En cas d'échec : le script s'arrête à la première vérification qui échoue (version, IP Cloud, certificat), avant de
modifier un profil HotSpot. Un profil HotSpot qui ne peut pas être configuré est remis dans son état d'origine, puis le
script s'arrête. Le dernier message indique `completed successfully` ou `completed with N error(s)`.

Le script peut être relancé : il reprend le certificat existant et ne change que ce qui manque encore.

## Branche

Une seule branche, `stable`, lue par les clients, les chargeurs et la documentation : chaque push est tout de suite en
ligne. Ne pousser que ce qui a été testé.

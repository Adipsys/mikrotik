# Scripts RouterOS

[English below](#english)

| Script | Rôle | RouterOS | Préfixe du journal |
|---|---|---|---|
| [`hotspot-install.rsc`](hotspot-install.rsc) | **Installation complète** : portail, RADIUS, CoA, hotspot, HTTPS, logs en option | 7.23 et plus | `hminstall:` |
| [`routeros-upgrade.rsc`](routeros-upgrade.rsc) | Mise à jour vers la dernière RouterOS v7 stable et RouterBOOT, étape par étape. **Redémarre le routeur plusieurs fois** | 6.48 et plus, 7.x | `upgrade:` |

Pour lancer un script : le copier dans **Files** sur le routeur, puis dans le terminal
`/import file-name=nom-du-script.rsc`. Il peut aussi être envoyé en tâche Cloutik. Le résultat est dans le journal du
routeur (**Log**).

## hotspot-install.rsc

1. Créer le contrôleur et l'AP dans HotspotManager, et noter le secret RADIUS.
2. Remplir les réglages en haut du script : `hmServer` (nom du serveur HM), `hmIp` (son adresse IP) et
   `radiusSecret` sont **obligatoires**. Choisir aussi `sendLogs` (logs légaux).
   Les valeurs se mettent entre les guillemets, dans le fichier sur le PC ou dans le texte collé dans la tâche Cloutik.
3. Lancer le script et lire le journal, préfixe `hminstall:`. Le dernier message doit être `DONE`.
4. Vérifier dans HotspotManager le NAS-ID et l'adresse MAC de l'AP donnés par le script, puis tester avec un téléphone.
   Dans la fiche du contrôleur, laisser vide le champ de surcharge de l'IP : le routeur donne lui-même son nom.

L'interface doit déjà avoir une adresse IP et un serveur DHCP. Si un réglage manque ou si un contrôle échoue, le
script donne la cause et s'arrête sur `STOP` sans rien modifier.

Avant toute modification, le script sauvegarde la configuration sur le routeur : `before-hminstall-<date>.backup`
(complète) et `.rsc` (lisible). Si la sauvegarde échoue, il s'arrête sans rien modifier. Pour revenir en arrière :
**Files**, choisir le `.backup`, puis **Restore** (le routeur redémarre). Le `.backup` n'est pas chiffré et contient les
mots de passe et secrets : ne pas le diffuser. Une sauvegarde est créée à chaque lancement : supprimer les anciennes.

Les pages du portail vont dans le dossier `hotspot` (`flash/hotspot` si le routeur a un dossier `flash`), ou restent
dans le dossier du hotspot existant. Chaque page est vérifiée : bonne, elle est gardée ; différente, elle est corrigée
(copie en `.bak`) ; absente, elle est créée.

Le serveur RADIUS HotspotManager est placé en premier : le routeur interroge les serveurs dans l'ordre et attend 3
secondes ceux qui ne répondent pas. Les autres serveurs RADIUS du hotspot sont gardés et signalés : les désactiver s'ils
ne servent plus.

Réglages facultatifs :

- `hsInterface` : vide, le script prend l'interface du hotspot existant, ou `bridge` pour une installation neuve. S'il y a
  plusieurs hotspots, il s'arrête et demande lequel choisir. Tout ce qui est branché sur cette interface passe par le portail.
- `macAuth` : `keep` ne change rien, `yes` active l'authentification par adresse MAC, `no` la désactive.
- Ports RADIUS et CoA : vides, ceux du routeur sont gardés, ou 1812, 1813 et 3799 pour une installation neuve.

Le HTTPS (nom IP Cloud et certificat Let's Encrypt) est obligatoire. Si le certificat n'est pas obtenu, un nouveau
hotspot reste désactivé ; un hotspot déjà en service n'est pas coupé, mais le script le signale. Corriger la cause, puis
relancer le script. Il peut être relancé à tout moment.

Sur un hotspot existant, le script met en conformité avec HotspotManager, même s'il servait à un autre portail : les
pages du portail modifiées sont remplacées (copie en `.bak`), un autre certificat est remplacé par Let's Encrypt et les
méthodes de connexion autres que HTTP PAP, HTTPS et MAC sont retirées. À lancer de préférence en dehors des heures
d'ouverture.

Pour une installation neuve, ou un hotspot qui servait à un autre portail, le script renomme le routeur avec l'adresse
MAC de `ether1` (NAS-ID). Il ne modifie ni le pare-feu, sauf la règle de log si `sendLogs` vaut `yes`, ni les services
d'administration. Il prévient si le pare-feu risque de bloquer les messages CoA. Il ne gère pas le multi-SSID.

Le fichier rempli contient le secret RADIUS : ne pas le publier, et le supprimer du routeur après usage.

## routeros-upgrade.rsc

Met à jour le routeur une étape à la fois : v6 → dernière 6.49 → dernière v7 stable → RouterBOOT. Chaque étape
redémarre le routeur, et l'étape suivante se lance toute seule après le redémarrage.

Le script installe le script `upgrade-routeros` et un scheduler de démarrage `upgrade-auto`, puis lance la première
étape. Le scheduler est supprimé à la fin (`DONE`) ou à n'importe quel `STOP`.

À chaque étape :

- si le routeur vient de démarrer, attente de 60 s pour que le WAN et le DNS soient prêts ;
- contrôle de la mémoire et de l'espace libres, sauvegarde et export (`before-upgrade-<version>`, dans `flash/` si le
  routeur en a un), puis téléchargement de la nouvelle version ;
- redémarrage seulement si le téléchargement est confirmé ;
- sur les routeurs `smips` (hAP lite…), téléchargement en plus du paquet HotSpot séparé à partir de RouterOS 7.20 ; si
  ce téléchargement échoue, arrêt sans redémarrage.

`STOP` : l'étape a été annulée sans redémarrage. Lire le message, corriger la cause, puis relancer le script.
`DONE` : le routeur est à jour (RouterOS et RouterBOOT).

À lancer par vagues et en dehors des heures d'ouverture : chaque étape redémarre le routeur.

## Chargeurs

Au lieu de coller un script, on colle une seule fois son chargeur, dans [`loaders/`](loaders/) (même nom de fichier). Le
chargeur télécharge le script depuis la branche `stable` de ce dépôt et l'exécute : chaque lancement utilise la dernière
version livrée, sans modifier la tâche Cloutik.

- Le routeur doit avoir un accès HTTPS à `raw.githubusercontent.com`.
- Le certificat est vérifié en RouterOS 7. RouterOS 6 n'a pas de magasin d'autorités de certification, il n'est donc
  pas vérifié.
- Les messages vont dans le journal du routeur avec le préfixe `loader:`.

## English

| Script | Purpose | RouterOS | Log prefix |
|---|---|---|---|
| [`hotspot-install.rsc`](hotspot-install.rsc) | **Complete installation**: portal, RADIUS, CoA, hotspot, HTTPS, optional logs | 7.23 or later | `hminstall:` |
| [`routeros-upgrade.rsc`](routeros-upgrade.rsc) | Upgrade to the latest stable RouterOS v7 and RouterBOOT, step by step. **Reboots the router several times** | 6.48 or later, 7.x | `upgrade:` |

To run a script: copy it to **Files** on the router, then run `/import file-name=script-name.rsc` in the terminal.
The result is in the router log.

- **Installation**: create the controller and the AP in HotspotManager, fill in the settings at the top of the script
  (`hmServer`, `hmIp` and `radiusSecret` are required),
  then run it. The interface must already have an IP address and a DHCP server. The last message must be `DONE`. `STOP`
  means nothing was changed. The configuration is first backed up on the router (`before-hminstall-<date>`): the
  `.backup` file is not encrypted and contains the secrets, do not share it. The optional settings
  (interface, MAC authentication, ports) keep what is already on the router when left as is. Without a certificate, a
  new hotspot stays disabled; one that was already running is not cut. Fix the cause and run it again. An existing
  hotspot is brought into line with HotspotManager, even if it was used by another portal: modified portal pages are replaced (copy in `.bak`) and another certificate is replaced by Let's Encrypt.
  In HotspotManager, leave the controller IP override field empty. Portal pages go to the `hotspot` folder
  (`flash/hotspot` if the router has a `flash` folder); missing pages are created.
  On a new installation, the script renames the router with the MAC address of `ether1` (NAS-ID). The completed file contains the RADIUS
  secret: do not publish it, and delete it from the router afterwards.
- **Upgrade**: run it outside opening hours. `DONE` means the router is up to date. `STOP` means the step was cancelled
  without a reboot: read the message, fix the cause and run the script again.
- **`loaders/`** (optional): short scripts that download the latest released version from this repository and run it.
  The router needs HTTPS access to `raw.githubusercontent.com`.

# Scripts MikroTik pour HotspotManager

Dépôt **public**, lu par les clients et par les tâches Cloutik. Une seule branche, `stable` : **chaque push est tout de suite
en ligne** et sera exécuté sur de vrais routeurs en service.

## Avant chaque push

Ne rien pousser sans la demande explicite du mainteneur, et seulement si tout ceci est fait :

1. Régénérer les scripts de la racine, jamais modifiés à la main : `python3 dev/build-hotspot-install.py` et
   `python3 dev/build-routeros-upgrade.py`.
2. `python3 dev/test-hotspot-install.py` doit finir par `ALL OK` (Docker, environ cinq minutes). RouterOS 7.25
   n'existe pas sur Docker Hub : `python3 dev/build-test-image.py` fabrique l'image, une fois par version. Un cas ajouté ou un
   défaut corrigé dans le script = un cas ajouté dans ce test.
3. Dire clairement ce qui n'a été testé que sur routeur virtuel. Certificat Let's Encrypt, portail, RADIUS et CoA ne se
   testent que sur un vrai routeur de test, jamais sur celui d'un client.
4. `routeros-upgrade.rsc` n'a pas de test automatique : tout changement se teste sur un routeur virtuel en version 6 et 7.
5. `python3 dev/check-public.py` doit finir par `NOTHING SENSITIVE FOUND`. Noms de clients et de serveurs à chercher : dans
   `.git/private-words.txt`, jamais versionné, à compléter à chaque nouveau client.
6. Relire le diff : aucun secret, adresse IP réelle, adresse MAC, nom de client ou de serveur. Exemples autorisés :
   `wifi.example.com`, `192.0.2.x`.

## Règles des scripts

- Contrôler avant de modifier, donner toutes les causes d'erreur d'un coup, faire une sauvegarde avant tout changement.
- Pouvoir être relancé sans rien changer si tout est déjà conforme, et ne pas couper un hotspot en service.
- Ne pas modifier les règles de pare-feu existantes : avertir seulement.
- Ne jamais écrire le secret RADIUS dans le journal ni le laisser en mémoire.
- Garder `{ }` autour du script : un collage coupé ne s'exécute pas.
- Les réglages de `loaders/hotspot-install.rsc` sont les mêmes que ceux du script : les changer ensemble.
- Ne pas déplacer ni renommer `hotspot-install.rsc` et `routeros-upgrade.rsc` : les loaders collés dans Cloutik et chez les
  clients les téléchargent à cette adresse.
- `hotspot-check.rsc` est collé tel quel dans Cloutik (« Global check ») : le recoller après chaque changement.
- RouterOS 7.25.2 minimum : avant 7.24.7 et 7.25.2, les services peuvent garder l'ancien certificat après son renouvellement.
  Même contrôle dans `dev/hotspot-install.src.rsc`, les deux loaders et `hotspot-check.rsc` : les changer ensemble, ainsi que
  les README et les textes collés dans Cloutik.
- Français par défaut (README, commentaires, réglages), sans accents dans les `.rsc` ; messages du journal en anglais.
- `README.md` (français) et `README.en.md` sont le mode opératoire des clients : les changer ensemble, avec les réglages et les
  messages du script.

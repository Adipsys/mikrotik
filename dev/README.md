# Maintenance du dépôt

`routeros-upgrade-step.rsc` est la source d'une étape de la mise à jour. `scripts/routeros-upgrade.rsc` est généré à
partir d'elle et ne doit pas être modifié à la main :

```sh
python3 dev/build-routeros-upgrade.py
```

## Branches

- `main` : travail en cours, jamais utilisée par les chargeurs ni par la documentation.
- `stable` : version livrée, lue par les chargeurs et la documentation. Elle n'avance que sur un commit de `main` testé.

# L5 - Performance et sécurité

Ordre : `10_requetes_lentes.sql` et `11_vue_materialisee.sql` avec BDD-coop,
puis `12_securite_system.sql` avec BDD-system, puis `13_securite_preuves.sql` bloc par bloc
(BDD-comptable, BDD-angers, BDD-coop). Les quatre scripts peuvent être relancés.

## Trois requêtes lentes

Mesure : `GATHER_PLAN_STATISTICS` dans la requête, puis `DBMS_XPLAN.DISPLAY_CURSOR(... 'ALLSTATS LAST')`.
Buffers = blocs lus.

| Requête | Avant | Blocs lus avant | Ce qu'on ajoute | Après | Blocs lus après |
|---------|-------|-----------------|-----------------|-------|-----------------|
| R4 : personnes sur les trois sites | | | index sur NVL(ID_CLIENT_PRINCIPAL, ID_CLIENT) | | |
| Commandes du jour de pic | | | index couvrant (DATE_COMMANDE, MONTANT) | | |
| Personne par e-mail normalisé | | | index sur LOWER(REPLACE(EMAIL, ' ')) | | |

R4 : la sous-requête retrouve les commandes d'une personne par `NVL(ID_CLIENT_PRINCIPAL, ID_CLIENT)`.
Un index sur ID_CLIENT ne sert pas, puisque la condition porte sur une expression : CLIENT est relu
en entier pour chaque personne et chaque site. L'index sur l'expression supprime cette relecture.

Jour de pic : l'index contient la date et le montant, donc la requête lit l'index seul,
sans aller dans la table.

E-mail : c'est la règle « même personne ». Le même calcul est fait à chaque inscription
pour repérer un doublon.

## Vue matérialisée

`MV_CA_SITE_MOIS` : chiffre d'affaires par site et par mois (78 lignes), rafraîchie à la demande.
Avec `ENABLE QUERY REWRITE`, Oracle répond à la requête du chiffre d'affaires par site à partir
de la vue, sans que la requête change (opération MAT_VIEW REWRITE ACCESS dans le plan).

| | Blocs lus |
|-|-----------|
| Sans la vue | |
| Avec la vue | |

Limite : entre deux rafraîchissements, la vue peut être en retard sur les commandes.

## Sécurité

| Compte | Rôle | Ce qu'il voit | Ce qu'il ne voit pas |
|--------|------|---------------|----------------------|
| COMPTABLE | ROLE_COMPTABLE | V_COMMANDE_COMPTA : commandes valides, site, montant, statut | aucune donnée sur les clients ; CLIENT et COMMANDE : ORA-00942 |
| RESP_ANGERS | ROLE_SITE | clients et commandes du site d'Angers | les autres sites (sécurité par ligne) ; e-mail et téléphone masqués ; modification : ORA-41900 |
| COOP | propriétaire | tout, en clair | |

Mécanismes : sécurité par ligne (DBMS_RLS) sur CLIENT et COMMANDE, masquage (DBMS_REDACT)
de l'e-mail et du téléphone. Les données ne changent pas en base, seul ce que voit le compte change.

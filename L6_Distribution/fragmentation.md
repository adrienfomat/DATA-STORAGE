# L6 - Distribution

Ordre : `13_sites_et_fragments.sql` (BDD-system), `14_siege_liens_vues.sql` (BDD-siege),
`15_panne_reprise.sql` (bloc par bloc), puis `mongodb/17_sharding.js` sur le cluster MongoDB.
Connexion à créer : BDD-siege (siege_user / siege_pass, FREEPDB1).
Pour relancer 13, se déconnecter d'abord de BDD-siege.

## Répartition mesurée

| Site | Paniers | Commandes | Clients |
|------|---------|-----------|---------|
| Angers (2) | 10 558 | 169 710 | 9 307 |
| Laval (3) | 5 000 | 81 784 | 4 630 |
| Le Mans (4) | 7 299 | 118 315 | 6 600 |
| Paris (1, siège) | 0 | 0 | 0 |

93,7 % des commandes sont passées sur le site du client. Chaque site travaille donc presque
uniquement sur ses propres données : on découpe par site. Le siège ne vend rien, il ne garde
que la table des fermes et lit le reste à distance.

## Fragments

- PANIER_s = σ(ID_FERME = s)(PANIER)
- COMMANDE_s = COMMANDE ⋉ PANIER_s (fragmentation dérivée : le site d'une commande est celui de son panier)
- CLIENT_s = σ(ID_FERME = s)(CLIENT)

Une contrainte CHECK inscrit le prédicat sur chaque site (par exemple ID_FERME = 2 à Angers).
La clé étrangère COMMANDE -> PANIER reste possible sur chaque site. Celle vers CLIENT non :
6,3 % des commandes viennent d'un client d'un autre site.

## Vérification

- Complétude et reconstruction : les vues globales du siège (UNION ALL des trois fragments)
  redonnent 22 857 paniers, 369 809 commandes et 20 537 clients, comme la base centralisée.
- Disjonction : les CHECK empêchent une ligne d'être sur deux sites.
- Le chiffre d'affaires par site calculé au siège à travers les liens est égal à C5.

## Panne et reprise

Le siège garde une réplique des paniers d'Angers (vue matérialisée rafraîchie à la demande).
Panne simulée en verrouillant le compte du site : la vue globale répond ORA-28000.
Bascule : la vue globale lit Angers sur la réplique, le catalogue reste consultable.
Reprise : le compte est déverrouillé, la vue revient sur le site et la réplique est rafraîchie.
Pendant la panne, on ne commande pas sur Angers : la réplique peut dater et le contrôle des
places (L4) se fait sur le site.

## Collection MongoDB shardée

Collection `coop.commandes`, une zone par site (un shard chacun), clé `{ site: 1, _id: 1 }`.
Même découpage que dans Oracle, pour la même raison mesurée : les requêtes d'un site portent
sur ses commandes, et le routeur n'interroge alors qu'un shard (SINGLE_SHARD). Une recherche
par client, qui ne contient pas la clé, interroge tous les shards (SHARD_MERGE).
Limite : les shards ne sont pas équilibrés (Angers a 46 % des commandes) ; c'est le prix
de la localité.

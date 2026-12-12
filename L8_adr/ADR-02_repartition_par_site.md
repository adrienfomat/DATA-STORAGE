# ADR-02 · Répartir les données selon le site du panier

**Statut :** accepté le 03/12/2026.

## 1. Contexte

La coopérative a trois sites qui vendent (Angers, Laval, Le Mans) et un siège à Paris qui ne vend pas.
Il faut décider où ranger les paniers, les commandes et les clients. Volumes : 22 857 paniers,
369 809 commandes, 20 537 clients. Répartition des commandes : Angers 45,9 %, Laval 22,1 %,
Le Mans 32,0 %. Le siège consulte le chiffre d'affaires de tous les sites (C5).
Contrainte imposée : aucune (l'activité a été retirée par l'enseignante le 30/11/2026).

## 2. Options envisagées

- A. Tout au siège : une seule base Oracle, les sites s'y connectent à distance.
- B. Oracle réparti selon le site du panier : PANIER et CLIENT par site, COMMANDE par fragmentation dérivée du panier ; liens et vues globales au siège ; réplique des paniers au siège.
- C. Oracle réparti selon le site du client : les commandes rangées avec leur client.
- D. MongoDB shardé avec une clé hachée sur le client, sans lien avec les sites.

## 3. Critères

| Critère | A · centralisé | B · site du panier | C · site du client | D · MongoDB haché |
|---------|----------------|--------------------|--------------------|-------------------|
| Cohérence | ++ | + (clé étrangère COMMANDE → PANIER possible sur chaque site) | − (le contrôle des places doit lire un autre site) | + |
| Disponibilité | −− (le siège tombe, tout tombe) | + (une panne n'arrête qu'un site, bascule sur la réplique) | + | + |
| Latence | − (chaque site passe par le réseau) | ++ (93,7 % des commandes restent locales) | ++ (93,7 % aussi) | − (une requête par site interroge tous les shards) |
| Volumétrie | + | + (Angers porte 46 % du volume) | + | ++ (équilibré) |
| Coût | ++ | − (quatre schémas, des liens) | − | − (cluster) |
| Sécurité | + | ++ (chaque site ne voit que ses lignes) | + | + |

## 4. Mesures

- 93,7 % des commandes sont passées sur le site du client (`13_sites_et_fragments.sql`) : un site travaille presque seulement sur ses données.
- Répartition par site : 10 558 / 5 000 / 7 299 paniers et 169 710 / 81 784 / 118 315 commandes.
- Reconstruction au siège par les vues globales : 22 857 paniers, 369 809 commandes, 20 537 clients, et chiffre d'affaires par site recalculé à travers les liens (A68).
- Panne simulée d'Angers : le siège reçoit ORA-28000, puis, après bascule sur la réplique, le catalogue répond à nouveau (22 857 paniers, A69).
- MongoDB, une zone par site, clé `{ site, _id }` : chaque shard reçoit exactement les commandes de son site (169 710 / 81 784 / 118 315, A70).

## 5. Décision

Nous choisissons B : le site d'une commande est celui de son panier (règle 14), et c'est sur ce
site que l'on contrôle les places. Ranger la commande avec son panier garde ce contrôle local,
alors que l'option C l'obligerait à lire un autre site pour 6,3 % des commandes.

## 6. Conséquences et risques

- Facile : chaque site commande sans passer par le réseau ; le siège interroge des vues sans citer de lien.
- Difficile : une requête du siège lit les trois sites ; une commande groupée multi-sites devient une transaction répartie (ADR-01).
- Le client n'est que sur son site : pour 6,3 % des commandes, le client est sur un autre site, sans clé étrangère possible.
- Déséquilibre : Angers porte 46 % des commandes ; accepté, c'est le prix de la localité.
- Panne d'un site : catalogue lisible au siège par la réplique (données du dernier rafraîchissement), mais pas de commande sur ce site tant qu'il est coupé.
- Seuil de révision : si plus de 20 % des commandes sont passées hors du site du client, nous reprendrons la question (copie des clients sur chaque site ou option C).

## 7. Volet RGPD

- Données personnelles : nom, prénom, e-mail, téléphone et date d'inscription des clients ; leurs commandes.
- Minimisation : les clients restent sur leur site ; la réplique du siège ne copie que les paniers, sans donnée personnelle ; le comptable du siège ne voit que des montants (L5).
- Conservation : clients inactifs depuis 3 ans anonymisés (proposition, à valider par la coopérative) ; commandes gardées la durée comptable (ADR-01).
- Effacement : sur le site du client (fragment CLIENT), puis dans MongoDB (documents du client), Cassandra (partition du client) ; rien à effacer dans la réplique du siège ni dans Redis. Les sauvegardes expirent à leur rotation.
- Localisation : tous les sites et le siège sont en France ; aucun transfert hors de l'Union européenne.

## 8. Liens

L6 (`13_sites_et_fragments.sql`, `14_siege_liens_vues.sql`, `15_panne_reprise.sql`, `mongodb/17_sharding.js`), ADR-01.

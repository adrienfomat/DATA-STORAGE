# ADR-01 · Garantir la commande groupée « tout ou rien » dans un package Oracle

**Statut :** accepté le 30/11/2026.

## 1. Contexte

Une commande groupée réunit des paniers de plusieurs fermes, souvent sur plusieurs sites.
Nos données comptent 2 515 commandes groupées, dont 1 770 touchent au moins deux sites (C8).
Il faut tout accepter ou tout refuser, et ne jamais vendre plus de places qu'un panier n'en a.
Les données reçues montrent que ce n'était pas le cas : 31 paniers sont en sur-réservation (C7).
Le risque est maximal au pic du 5 décembre 2026 : 4 405 commandes valides ce jour-là (C4),
9,4 fois la moyenne d'une journée (R7).
Contrainte imposée : aucune (l'activité a été retirée par l'enseignante le 30/11/2026).

## 2. Options envisagées

- A. Oracle : un package PL/SQL (`PKG_COMMANDE.COMMANDER_GROUPE`), une seule transaction, verrou `SELECT … FOR UPDATE` sur les paniers.
- B. Oracle sans verrou : on lit les places restantes, puis on insère.
- C. Redis : un compteur de places par panier, décrémenté par un script Lua, la commande étant écrite ensuite dans Oracle.
- D. MongoDB : une transaction multi-documents sur la collection shardée des commandes.

## 3. Critères

| Critère | A · package + verrou | B · sans verrou | C · Redis + Oracle | D · MongoDB |
|---------|----------------------|-----------------|--------------------|-------------|
| Cohérence | ++ (tout ou rien, ORA-20013) | −− (−1 place mesurée) | + (Lua atomique, mais deux bases à garder d'accord) | + (transaction, mais entre shards) |
| Disponibilité | + | + | + | + |
| Latence | − (attente sur le verrou) | ++ | ++ (en mémoire) | − (transaction distribuée) |
| Volumétrie (370 000 commandes) | ++ | ++ | ++ (22 857 clés) | ++ |
| Coût | ++ (déjà en place) | ++ | − (un moteur de plus) | − (cluster à exploiter) |
| Sécurité | ++ (rôles, audit L4/L5) | ++ | − (pas de rôles fins dans notre kit) | + |

## 4. Mesures

- Sans verrou (option B), deux sessions sur un panier d'une place : les deux commandes passent, places restantes = −1 (annexes A51, A54).
- Avec `FOR UPDATE` : la deuxième session attend, puis voit 0 place et ne commande pas ; il reste une seule commande (A52, A55 à A57).
- Groupe refusé par sur-réservation : ORA-20013, et le premier panier traité garde ses places (A45, A46, A48).
- Groupe sur un seul site : ORA-20010 (A49). Chaque commande acceptée est tracée dans AUDIT_COMMANDE (A47).
- Redis : le script Lua accepte 2 places puis refuse 100 places (« refus : il reste 8 place(s) », A71).

## 5. Décision

Nous choisissons A : la commande groupée est une seule transaction Oracle, qui verrouille les
paniers dans l'ordre de leurs identifiants avant de compter les places. C'est la seule option
mesurée qui donne le « tout ou rien » et l'absence de sur-réservation dans la même base que la comptabilité.

## 6. Conséquences et risques

- Facile : une seule procédure à appeler ; les erreurs ont un code clair (−20010 à −20013) ; l'audit est automatique.
- Difficile : au pic, les commandes d'un même panier passent l'une après l'autre (attente sur le verrou).
- Risque d'interblocage entre deux groupes : parade, verrouiller toujours dans l'ordre croissant des paniers.
- Avec la répartition par site (ADR-02), un groupe multi-sites devient une transaction répartie : si un site est en panne, le groupe est refusé.
- Seuil de révision : si l'attente sur le verrou dépasse une seconde au pic, ou si plus de 10 % des commandes du pic sont refusées pour cause d'attente, nous reprendrons l'option C (Redis pour réserver, Oracle pour enregistrer).

## 7. Volet RGPD

- Données personnelles : l'identifiant du client dans COMMANDE et AUDIT_COMMANDE. Le journal d'audit ne garde ni nom, ni e-mail, ni téléphone.
- Minimisation : le comptable ne voit que la vue V_COMMANDE_COMPTA, sans client ; un responsable de site ne voit que son site, e-mail et téléphone masqués (L5).
- Conservation : les commandes sont des pièces comptables, gardées pendant la durée légale (10 ans, à confirmer avec la coopérative) ; le journal d'audit est purgé après un an.
- Effacement : le client est anonymisé (nom, e-mail et téléphone vidés) plutôt que supprimé, car ses commandes restent en comptabilité. La même anonymisation s'applique aux fragments des sites (L6) ; Redis ne contient aucune donnée personnelle ; l'historique Cassandra du client est supprimé par sa partition. Les sauvegardes expirent à leur rotation.
- Localisation : une seule instance Oracle, en France ; aucun transfert hors de l'Union européenne.

## 8. Liens

L4 (`07_triggers.sql`, `08_pkg_commande_groupee.sql`, `09_concurrence_*.sql`), L7 (Redis), ADR-02.

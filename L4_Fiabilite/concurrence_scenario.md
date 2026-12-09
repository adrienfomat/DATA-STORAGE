# L4 - Anomalie de concurrence

Deux feuilles non partagées sur BDD-coop dans SQL Developer (Ctrl+Maj+N), donc deux sessions Oracle.
Session A : `09_concurrence_session_A.sql`, session B : `09_concurrence_session_B.sql`.
On joue les étapes dans l'ordre des numéros, sur un panier de test qui n'a qu'une place.

## Partie 1 : l'anomalie (sur-réservation)

| Étape | Session A | Session B | Places libres |
|-------|-----------|-----------|---------------|
| A2 | regarde les places | | 1 |
| B3 | | regarde les places | 1 |
| A4 | commande 1 place, COMMIT | | |
| B5 | | commande 1 place, COMMIT | |
| A6 | regarde les places | | -1 |

Chaque session a lu "1 place" avant que l'autre ne commande. Les deux commandes passent :
2 places vendues pour une capacité de 1. C'est une mise à jour perdue : la lecture de B
n'était plus vraie au moment où il a écrit.

## Partie 2 : la correction (verrou)

| Étape | Session A | Session B | Places libres |
|-------|-----------|-----------|---------------|
| A8 | verrouille le panier (FOR UPDATE), regarde | | 1 |
| B9 | | veut verrouiller le panier : bloqué | |
| A10 | commande 1 place, COMMIT (libère le verrou) | | |
| B11 | | débloqué, regarde les places | 0 |
| A12 | regarde les places | | 0 |

B attend que A ait fini, puis lit la vraie valeur et ne commande pas.
C'est ce que fait la procédure `PKG_COMMANDE.COMMANDER_GROUPE` : elle verrouille chaque panier
avant de compter ses places (et dans l'ordre des identifiants, pour éviter les interblocages).

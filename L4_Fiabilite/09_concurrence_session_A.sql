-- Anomalie de concurrence : session A.
-- Ouvrir deux feuilles NON partagées sur BDD-coop (Ctrl+Maj+N) : une pour A, une pour B.
-- Jouer les étapes une par une (Ctrl+Entrée), dans l'ordre des numéros, en passant d'une feuille
-- à l'autre. Les étapes de B sont dans 09_concurrence_session_B.sql.

-- ===== Partie 1 : l'anomalie (pas de verrou) =====

-- A1 : un panier de test avec UNE seule place
DELETE FROM COMMANDE WHERE ID_PANIER = 900009;
DELETE FROM PANIER WHERE ID_PANIER = 900009;
INSERT INTO PANIER VALUES (900009, 'Panier test concurrence', 'mixte', 2, TRUNC(SYSDATE) + 30, 60, 1, 20);
COMMIT;

-- A2 : A regarde les places libres -> 1
SELECT PKG_COMMANDE.PLACES_RESTANTES(900009) AS PLACES_LIBRES FROM DUAL;

-- (B3 : B regarde aussi -> 1)

-- A4 : A voit 1 place, il commande
INSERT INTO COMMANDE (ID_COMMANDE, ID_CLIENT, ID_PANIER, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT)
VALUES (SEQ_COMMANDE.NEXTVAL, 1, 900009, SYSDATE, 1, NULL, 'CONFIRMEE');
COMMIT;

-- (B5 : B a vu 1 place lui aussi, il commande)

-- A6 : résultat, -1 place : le panier est en sur-réservation
SELECT PKG_COMMANDE.PLACES_RESTANTES(900009) AS PLACES_LIBRES FROM DUAL;
SELECT ID_COMMANDE, ID_CLIENT, NB_PLACES FROM COMMANDE WHERE ID_PANIER = 900009;

-- ===== Partie 2 : la correction (verrou sur le panier avant de compter) =====

-- A7 : on repart d'un panier vide
DELETE FROM COMMANDE WHERE ID_PANIER = 900009;
COMMIT;

-- A8 : A verrouille le panier, puis regarde les places -> 1
SELECT ID_PANIER, CAPACITE FROM PANIER WHERE ID_PANIER = 900009 FOR UPDATE;
SELECT PKG_COMMANDE.PLACES_RESTANTES(900009) AS PLACES_LIBRES FROM DUAL;

-- (B9 : B veut verrouiller le même panier : sa feuille reste bloquée)

-- A10 : A commande et valide, ce qui libère le verrou
INSERT INTO COMMANDE (ID_COMMANDE, ID_CLIENT, ID_PANIER, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT)
VALUES (SEQ_COMMANDE.NEXTVAL, 1, 900009, SYSDATE, 1, NULL, 'CONFIRMEE');
COMMIT;

-- (B11 : B est débloqué, il voit 0 place et ne commande pas)

-- A12 : résultat, 0 place libre, une seule commande
SELECT PKG_COMMANDE.PLACES_RESTANTES(900009) AS PLACES_LIBRES FROM DUAL;
SELECT ID_COMMANDE, ID_CLIENT, NB_PLACES FROM COMMANDE WHERE ID_PANIER = 900009;

-- A13 : nettoyage
DELETE FROM COMMANDE WHERE ID_PANIER = 900009;
DELETE FROM PANIER WHERE ID_PANIER = 900009;
COMMIT;

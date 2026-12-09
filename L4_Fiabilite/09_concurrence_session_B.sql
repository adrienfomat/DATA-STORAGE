-- Anomalie de concurrence : session B.
-- À jouer dans une deuxième feuille NON partagée sur BDD-coop (Ctrl+Maj+N),
-- en alternance avec 09_concurrence_session_A.sql.

-- ===== Partie 1 : l'anomalie (pas de verrou) =====

-- B3 : B regarde les places libres -> 1 (A n'a pas encore commandé)
SELECT PKG_COMMANDE.PLACES_RESTANTES(900009) AS PLACES_LIBRES FROM DUAL;

-- B5 : B a vu 1 place, il commande (après la commande de A)
INSERT INTO COMMANDE (ID_COMMANDE, ID_CLIENT, ID_PANIER, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT)
VALUES (SEQ_COMMANDE.NEXTVAL, 2, 900009, SYSDATE, 1, NULL, 'CONFIRMEE');
COMMIT;

-- ===== Partie 2 : la correction =====

-- B9 : B veut aussi verrouiller le panier. A le tient déjà : la feuille reste bloquée
-- jusqu'au COMMIT de A (étape A10).
SELECT ID_PANIER, CAPACITE FROM PANIER WHERE ID_PANIER = 900009 FOR UPDATE;

-- B11 : une fois débloqué, B compte les places -> 0, donc il ne commande pas
SELECT PKG_COMMANDE.PLACES_RESTANTES(900009) AS PLACES_LIBRES FROM DUAL;
ROLLBACK;

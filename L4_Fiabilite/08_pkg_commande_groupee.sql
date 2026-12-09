-- Package de la commande groupée multi-sites.
-- À lancer avec BDD-coop, après 07_triggers.sql.
--
-- COMMANDER_GROUPE enregistre en une fois les commandes d'un client sur plusieurs paniers
-- (au moins deux sites différents). C'est tout ou rien : si un seul panier n'a plus assez
-- de places, ou si un panier a déjà commencé, aucune commande du groupe n'est gardée.
-- Chaque panier est verrouillé (FOR UPDATE) avant de compter ses places : deux clients
-- ne peuvent pas prendre la même dernière place (voir 09_concurrence).

CREATE OR REPLACE TYPE T_LISTE_PANIERS AS TABLE OF NUMBER;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE SEQ_COMMANDE';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/
BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE SEQ_GROUPE';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

-- les identifiants du fichier vont jusqu'à 370099 et G0xxxx : on part plus haut
CREATE SEQUENCE SEQ_COMMANDE START WITH 1000000;
CREATE SEQUENCE SEQ_GROUPE START WITH 50000;

CREATE OR REPLACE PACKAGE PKG_COMMANDE AS
    -- places encore libres sur un panier (capacité - places des commandes valides confirmées)
    FUNCTION PLACES_RESTANTES (p_id_panier IN NUMBER) RETURN NUMBER;

    PROCEDURE COMMANDER_GROUPE (
        p_id_client  IN  NUMBER,
        p_paniers    IN  T_LISTE_PANIERS,
        p_nb_places  IN  NUMBER,
        p_id_groupe  OUT VARCHAR2
    );
END PKG_COMMANDE;
/

CREATE OR REPLACE PACKAGE BODY PKG_COMMANDE AS

    FUNCTION PLACES_RESTANTES (p_id_panier IN NUMBER) RETURN NUMBER IS
        v_capacite PANIER.CAPACITE%TYPE;
        v_prises   NUMBER;
    BEGIN
        SELECT CAPACITE INTO v_capacite FROM PANIER WHERE ID_PANIER = p_id_panier;
        SELECT NVL(SUM(NB_PLACES), 0) INTO v_prises
          FROM V_COMMANDE_VALIDE
         WHERE ID_PANIER = p_id_panier
           AND STATUT = 'CONFIRMEE';
        RETURN v_capacite - v_prises;
    END PLACES_RESTANTES;

    PROCEDURE COMMANDER_GROUPE (
        p_id_client  IN  NUMBER,
        p_paniers    IN  T_LISTE_PANIERS,
        p_nb_places  IN  NUMBER,
        p_id_groupe  OUT VARCHAR2
    ) IS
        v_nb_sites  NUMBER;
        v_debut     PANIER.DEBUT%TYPE;
        v_reste     NUMBER;
    BEGIN
        SAVEPOINT avant_groupe;

        SELECT COUNT(DISTINCT p.ID_FERME) INTO v_nb_sites
          FROM PANIER p
         WHERE p.ID_PANIER IN (SELECT COLUMN_VALUE FROM TABLE(p_paniers));
        IF v_nb_sites < 2 THEN
            RAISE_APPLICATION_ERROR(-20010, 'Une commande groupée doit toucher au moins deux sites');
        END IF;

        p_id_groupe := 'G' || SEQ_GROUPE.NEXTVAL;
        INSERT INTO COMMANDE_GROUPEE (ID_GROUPE) VALUES (p_id_groupe);

        -- paniers pris dans l'ordre des identifiants : deux groupes qui se croisent
        -- verrouillent dans le même ordre, ce qui évite les interblocages
        FOR r IN (SELECT COLUMN_VALUE AS ID_PANIER FROM TABLE(p_paniers) ORDER BY 1) LOOP
            BEGIN
                SELECT DEBUT INTO v_debut FROM PANIER WHERE ID_PANIER = r.ID_PANIER FOR UPDATE;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    RAISE_APPLICATION_ERROR(-20011, 'Panier inexistant : ' || r.ID_PANIER);
            END;

            IF SYSDATE > v_debut THEN
                RAISE_APPLICATION_ERROR(-20012, 'Panier ' || r.ID_PANIER || ' déjà commencé');
            END IF;

            v_reste := PLACES_RESTANTES(r.ID_PANIER);
            IF p_nb_places > v_reste THEN
                RAISE_APPLICATION_ERROR(-20013, 'Sur-réservation sur le panier ' || r.ID_PANIER ||
                                        ' : ' || v_reste || ' place(s) libre(s)');
            END IF;

            -- montant laissé vide : TRG_COMMANDE_MONTANT le calcule
            INSERT INTO COMMANDE (ID_COMMANDE, ID_CLIENT, ID_PANIER, DATE_COMMANDE,
                                  NB_PLACES, MONTANT, STATUT, ID_GROUPE)
            VALUES (SEQ_COMMANDE.NEXTVAL, p_id_client, r.ID_PANIER, SYSDATE,
                    p_nb_places, NULL, 'CONFIRMEE', p_id_groupe);
        END LOOP;

        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO avant_groupe;
            p_id_groupe := NULL;
            RAISE;
    END COMMANDER_GROUPE;

END PKG_COMMANDE;
/

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
  FROM USER_OBJECTS
 WHERE OBJECT_NAME IN ('PKG_COMMANDE', 'T_LISTE_PANIERS')
 ORDER BY OBJECT_TYPE;

-- Tests sur trois paniers créés pour l'occasion (ils commencent dans 30 jours)
DELETE FROM COMMANDE WHERE ID_PANIER IN (900000, 900001, 900002);
DELETE FROM PANIER WHERE ID_PANIER IN (900000, 900001, 900002);
INSERT INTO PANIER VALUES (900001, 'Panier test Angers', 'fromage', 2, TRUNC(SYSDATE) + 30, 60, 3, 10);
INSERT INTO PANIER VALUES (900002, 'Panier test Laval',  'fruits',  3, TRUNC(SYSDATE) + 30, 60, 3, 12);
INSERT INTO PANIER VALUES (900000, 'Panier test Le Mans', 'viande', 4, TRUNC(SYSDATE) + 30, 60, 3, 15);
COMMIT;

SET SERVEROUTPUT ON

-- Test 1 : accepté. 2 places sur Angers et Laval.
DECLARE
    v_groupe VARCHAR2(10);
BEGIN
    PKG_COMMANDE.COMMANDER_GROUPE(1, T_LISTE_PANIERS(900001, 900002), 2, v_groupe);
    DBMS_OUTPUT.PUT_LINE('Test 1 : groupe ' || v_groupe || ' enregistré');
END;
/

SELECT ID_COMMANDE, ID_PANIER, NB_PLACES, MONTANT, STATUT, ID_GROUPE
  FROM COMMANDE WHERE ID_PANIER IN (900000, 900001, 900002) ORDER BY ID_COMMANDE;

-- Test 2 : refusé. 2 places sur 900000 (Le Mans, 3 libres) et 900002 (Laval, 1 libre).
-- La commande sur 900000 est faite d'abord, puis 900002 est refusé : tout est annulé,
-- y compris la commande sur 900000 (ORA-20013 attendue).
DECLARE
    v_groupe VARCHAR2(10);
BEGIN
    PKG_COMMANDE.COMMANDER_GROUPE(1, T_LISTE_PANIERS(900000, 900002), 2, v_groupe);
END;
/

-- Toujours 2 commandes, et 900000 a encore ses 3 places : le groupe refusé n'a rien laissé
SELECT ID_COMMANDE, ID_PANIER, NB_PLACES, MONTANT, STATUT, ID_GROUPE
  FROM COMMANDE WHERE ID_PANIER IN (900000, 900001, 900002) ORDER BY ID_COMMANDE;

SELECT ID_PANIER, PKG_COMMANDE.PLACES_RESTANTES(ID_PANIER) AS PLACES_LIBRES
  FROM PANIER WHERE ID_PANIER IN (900000, 900001, 900002) ORDER BY ID_PANIER;

-- Test 3 : refusé. Un seul site (ORA-20010 attendue).
DECLARE
    v_groupe VARCHAR2(10);
BEGIN
    PKG_COMMANDE.COMMANDER_GROUPE(1, T_LISTE_PANIERS(900001), 1, v_groupe);
END;
/

-- Le journal d'audit a noté les deux commandes du test 1
SELECT ACTION, ID_COMMANDE, NOUVEAU_STATUT, NOUVEAU_NB_PLACES, NOUVEAU_MONTANT
  FROM AUDIT_COMMANDE
 WHERE ID_COMMANDE IN (SELECT ID_COMMANDE FROM COMMANDE WHERE ID_PANIER IN (900000, 900001, 900002))
 ORDER BY ID_AUDIT;

-- Nettoyage des données de test
DELETE FROM COMMANDE WHERE ID_PANIER IN (900000, 900001, 900002);
DELETE FROM COMMANDE_GROUPEE g
 WHERE g.ID_GROUPE LIKE 'G5%'
   AND NOT EXISTS (SELECT 1 FROM COMMANDE c WHERE c.ID_GROUPE = g.ID_GROUPE);
DELETE FROM PANIER WHERE ID_PANIER IN (900000, 900001, 900002);
COMMIT;

-- Décomposition et dénormalisation.
-- À lancer avec BDD-coop, après 05_commandes_a_plat.sql.
--
-- La table à plat se découpe en FERME, CLIENT, PANIER, COMMANDE_GROUPEE et COMMANDE,
-- ce qui correspond au modèle de L1, à une colonne près : CLIENT.VILLE.
-- La DF4 (VILLE_CLIENT -> ID_FERME_CLIENT) montre que la ville du client
-- est en fait la ville de son site : on la retire de CLIENT, elle se retrouve dans FERME.

-- 1. Avant de supprimer la colonne : la ville du client est toujours celle de sa ferme ?
SELECT COUNT(*) AS CLIENTS, 
       SUM(CASE WHEN cl.VILLE = f.VILLE THEN 1 ELSE 0 END) AS MEME_VILLE
  FROM CLIENT cl
  JOIN FERME f ON f.ID_FERME = cl.ID_FERME;

-- 2. On retire la colonne en double
ALTER TABLE CLIENT DROP COLUMN VILLE;

-- La ville d'un client se lit maintenant par la jointure avec FERME
CREATE OR REPLACE VIEW V_CLIENT AS
SELECT cl.ID_CLIENT, cl.NOM, cl.PRENOM, cl.EMAIL, cl.TELEPHONE,
       f.VILLE, cl.ID_FERME, cl.DATE_INSCRIPTION, cl.ID_CLIENT_PRINCIPAL
  FROM CLIENT cl
  JOIN FERME f ON f.ID_FERME = cl.ID_FERME;

SELECT VILLE, COUNT(*) AS NB_CLIENTS FROM V_CLIENT GROUP BY VILLE ORDER BY VILLE;

-- 3. Décomposition sans perte : en rejoignant les tables on retrouve exactement
--    les lignes de la table à plat (les deux MINUS doivent renvoyer 0)
SELECT COUNT(*) AS LIGNES_PERDUES FROM (
    SELECT ID_COMMANDE, ID_CLIENT, NOM, PRENOM, VILLE_CLIENT, ID_PANIER, LIBELLE, PRIX_UNITAIRE, MONTANT
      FROM COMMANDE_A_PLAT
    MINUS
    SELECT c.ID_COMMANDE, c.ID_CLIENT, v.NOM, v.PRENOM, v.VILLE, c.ID_PANIER, p.LIBELLE, p.PRIX_UNITAIRE, c.MONTANT
      FROM COMMANDE c
      JOIN V_CLIENT v ON v.ID_CLIENT = c.ID_CLIENT
      JOIN PANIER p ON p.ID_PANIER = c.ID_PANIER);

SELECT COUNT(*) AS LIGNES_EN_TROP FROM (
    SELECT c.ID_COMMANDE, c.ID_CLIENT, v.NOM, v.PRENOM, v.VILLE, c.ID_PANIER, p.LIBELLE, p.PRIX_UNITAIRE, c.MONTANT
      FROM COMMANDE c
      JOIN V_CLIENT v ON v.ID_CLIENT = c.ID_CLIENT
      JOIN PANIER p ON p.ID_PANIER = c.ID_PANIER
    MINUS
    SELECT ID_COMMANDE, ID_CLIENT, NOM, PRENOM, VILLE_CLIENT, ID_PANIER, LIBELLE, PRIX_UNITAIRE, MONTANT
      FROM COMMANDE_A_PLAT);

-- 4. Dénormalisation assumée : on garde MONTANT dans COMMANDE.
-- MONTANT se calcule (NB_PLACES x PRIX_UNITAIRE du panier, DF6), donc en théorie
-- COMMANDE n'est pas en 3NF. On le garde quand même :
--  - c'est le prix payé le jour de la commande : si le prix du panier change,
--    le chiffre d'affaires passé ne bouge pas ;
--  - les calculs de chiffre d'affaires (C5, R5, R6) n'ont pas besoin de lire PANIER.
-- Ce qui garde la copie juste : un trigger qui calcule le montant s'il est absent
-- et refuse un montant différent de places x prix.

CREATE OR REPLACE TRIGGER TRG_COMMANDE_MONTANT
BEFORE INSERT OR UPDATE OF NB_PLACES, MONTANT, ID_PANIER ON COMMANDE
FOR EACH ROW
DECLARE
    v_prix PANIER.PRIX_UNITAIRE%TYPE;
BEGIN
    SELECT PRIX_UNITAIRE INTO v_prix FROM PANIER WHERE ID_PANIER = :NEW.ID_PANIER;
    IF :NEW.MONTANT IS NULL THEN
        :NEW.MONTANT := :NEW.NB_PLACES * v_prix;
    ELSIF :NEW.MONTANT <> :NEW.NB_PLACES * v_prix THEN
        RAISE_APPLICATION_ERROR(-20001, 'Montant incohérent : ' || :NEW.MONTANT ||
                                ' au lieu de ' || (:NEW.NB_PLACES * v_prix));
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20002, 'Panier inexistant : ' || :NEW.ID_PANIER);
END;
/

-- Test 1 : montant absent, le trigger le calcule
INSERT INTO COMMANDE (ID_COMMANDE, ID_CLIENT, ID_PANIER, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT)
VALUES (9999999, 1, 1, DATE '2025-01-01', 3, NULL, 'CONFIRMEE');
SELECT c.ID_COMMANDE, c.NB_PLACES, p.PRIX_UNITAIRE, c.MONTANT
  FROM COMMANDE c JOIN PANIER p ON p.ID_PANIER = c.ID_PANIER
 WHERE c.ID_COMMANDE = 9999999;

-- Test 2 : montant faux, refusé (ORA-20001 attendue)
UPDATE COMMANDE SET MONTANT = 1 WHERE ID_COMMANDE = 9999999;

ROLLBACK;

-- 5. La mesure : chiffre d'affaires total avec le montant gardé,
--    puis en le recalculant depuis le panier. Comparer la colonne Buffers.
SELECT /*+ GATHER_PLAN_STATISTICS */ SUM(MONTANT) AS CA_TOTAL
  FROM COMMANDE;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));

SELECT /*+ GATHER_PLAN_STATISTICS */ SUM(c.NB_PLACES * p.PRIX_UNITAIRE) AS CA_TOTAL
  FROM COMMANDE c JOIN PANIER p ON p.ID_PANIER = c.ID_PANIER;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));

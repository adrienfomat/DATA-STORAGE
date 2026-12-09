-- Panne du site d'Angers et reprise.
-- À jouer bloc par bloc, dans la connexion indiquée, après 14_siege_liens_vues.sql.
--
-- Principe : le siège garde une réplique des paniers d'Angers (vue matérialisée, rafraîchie
-- à la demande). Quand Angers tombe, la vue globale bascule sur la réplique : le catalogue
-- reste lisible, mais il peut dater du dernier rafraîchissement, et on ne peut plus commander.

-- ===== Bloc 1 : BDD-siege, la réplique (avant la panne) =====
DROP MATERIALIZED VIEW IF EXISTS MV_PANIER_ANGERS;
CREATE MATERIALIZED VIEW MV_PANIER_ANGERS
  BUILD IMMEDIATE REFRESH COMPLETE ON DEMAND
AS SELECT * FROM PANIER@ANGERS_LINK;
SELECT COUNT(*) AS PANIERS_REPLIQUES FROM MV_PANIER_ANGERS;

-- ===== Bloc 2 : BDD-system, la panne =====
-- On verrouille le compte du site : le siège ne peut plus s'y connecter.
ALTER USER ANGERS_USER ACCOUNT LOCK;

-- ===== Bloc 3 : BDD-siege, la panne vue du siège, puis la bascule =====
-- (on ferme la connexion déjà ouverte par le lien, sinon elle resterait active ;
-- si le lien n'était pas ouvert, Oracle répond ORA-02081, sans importance)
COMMIT;
ALTER SESSION CLOSE DATABASE LINK ANGERS_LINK;

-- 3a. Le catalogue global ne répond plus (erreur attendue : ORA-28000, compte verrouillé)
SELECT COUNT(*) AS PANIERS FROM V_PANIER;

-- 3b. Bascule : Angers est lu sur la réplique du siège
CREATE OR REPLACE VIEW V_PANIER AS
SELECT * FROM MV_PANIER_ANGERS
UNION ALL SELECT * FROM PANIER@LAVAL_LINK
UNION ALL SELECT * FROM PANIER@LEMANS_LINK;

SELECT COUNT(*) AS PANIERS FROM V_PANIER;

-- ===== Bloc 4 : BDD-system, le site revient =====
ALTER USER ANGERS_USER ACCOUNT UNLOCK;

-- ===== Bloc 5 : BDD-siege, la reprise =====
-- retour au site, puis mise à jour de la réplique
CREATE OR REPLACE VIEW V_PANIER AS
SELECT * FROM PANIER@ANGERS_LINK
UNION ALL SELECT * FROM PANIER@LAVAL_LINK
UNION ALL SELECT * FROM PANIER@LEMANS_LINK;

EXEC DBMS_MVIEW.REFRESH('MV_PANIER_ANGERS', 'C')
SELECT COUNT(*) AS PANIERS FROM V_PANIER;

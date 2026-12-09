-- Le siège : liens vers les sites et vues globales.
-- À lancer avec BDD-siege (siege_user / siege_pass), après 13_sites_et_fragments.sql.
-- Le siège interroge les vues sans savoir sur quel site sont les données.

-- 1. Un lien par site (ici la même instance : hôte, port et service FREEPDB1)
DROP DATABASE LINK IF EXISTS ANGERS_LINK;
DROP DATABASE LINK IF EXISTS LAVAL_LINK;
DROP DATABASE LINK IF EXISTS LEMANS_LINK;
CREATE DATABASE LINK ANGERS_LINK CONNECT TO ANGERS_USER IDENTIFIED BY "angers_pass"
  USING '//localhost:1521/FREEPDB1';
CREATE DATABASE LINK LAVAL_LINK CONNECT TO LAVAL_USER IDENTIFIED BY "laval_pass"
  USING '//localhost:1521/FREEPDB1';
CREATE DATABASE LINK LEMANS_LINK CONNECT TO LEMANS_USER IDENTIFIED BY "lemans_pass"
  USING '//localhost:1521/FREEPDB1';

-- 2. Les vues globales : chaque table est l'union de ses fragments.
-- UNION ALL et pas UNION : les fragments sont disjoints, inutile de chercher des doublons.
CREATE OR REPLACE VIEW V_PANIER AS
SELECT * FROM PANIER@ANGERS_LINK
UNION ALL SELECT * FROM PANIER@LAVAL_LINK
UNION ALL SELECT * FROM PANIER@LEMANS_LINK;

CREATE OR REPLACE VIEW V_COMMANDE AS
SELECT * FROM COMMANDE@ANGERS_LINK
UNION ALL SELECT * FROM COMMANDE@LAVAL_LINK
UNION ALL SELECT * FROM COMMANDE@LEMANS_LINK;

CREATE OR REPLACE VIEW V_CLIENT AS
SELECT * FROM CLIENT@ANGERS_LINK
UNION ALL SELECT * FROM CLIENT@LAVAL_LINK
UNION ALL SELECT * FROM CLIENT@LEMANS_LINK;

-- 3. Contrôle de reconstruction : mêmes nombres de lignes que la base centralisée
-- (22 857 paniers, 369 809 commandes, 20 537 clients)
SELECT 'PANIER' AS TABLE_GLOBALE, COUNT(*) AS LIGNES FROM V_PANIER
UNION ALL SELECT 'COMMANDE', COUNT(*) FROM V_COMMANDE
UNION ALL SELECT 'CLIENT', COUNT(*) FROM V_CLIENT;

-- 4. Une requête du siège sur les trois sites : le chiffre d'affaires par site (C5).
-- Elle ne cite aucun lien.
SELECT f.ID_FERME, f.VILLE, SUM(c.MONTANT) AS CA
  FROM V_COMMANDE c
  JOIN V_PANIER p ON p.ID_PANIER = c.ID_PANIER
  JOIN FERME f ON f.ID_FERME = p.ID_FERME
 WHERE c.STATUT = 'CONFIRMEE' AND c.MONTANT >= 0 AND c.DATE_COMMANDE <= p.DEBUT
 GROUP BY f.ID_FERME, f.VILLE
 ORDER BY f.ID_FERME;

-- Vue matérialisée : chiffre d'affaires par site et par mois.
-- À lancer avec BDD-coop, après 10_requetes_lentes.sql.
-- Le tableau de bord du siège relit ce chiffre sans cesse (C5, R6). Au lieu de relire
-- les 370 000 commandes à chaque fois, on garde le résultat calculé (78 lignes).
-- ENABLE QUERY REWRITE : Oracle utilise la vue tout seul quand la requête s'y prête,
-- sans qu'on change la requête.

DROP MATERIALIZED VIEW IF EXISTS MV_CA_SITE_MOIS;

SET SERVEROUTPUT OFF
SET LINESIZE 200 PAGESIZE 200

-- Avant : chiffre d'affaires des commandes valides confirmées, par site
SELECT /*+ GATHER_PLAN_STATISTICS */ f.VILLE AS SITE, SUM(c.MONTANT) AS CA
  FROM COMMANDE c
  JOIN PANIER p ON p.ID_PANIER = c.ID_PANIER
  JOIN FERME f ON f.ID_FERME = p.ID_FERME
 WHERE c.STATUT = 'CONFIRMEE' AND c.MONTANT >= 0 AND c.DATE_COMMANDE <= p.DEBUT
 GROUP BY f.VILLE
 ORDER BY f.VILLE;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST -PREDICATE'));

-- La vue matérialisée
CREATE MATERIALIZED VIEW MV_CA_SITE_MOIS
  BUILD IMMEDIATE
  REFRESH COMPLETE ON DEMAND
  ENABLE QUERY REWRITE
AS
SELECT f.VILLE AS SITE, TO_CHAR(c.DATE_COMMANDE, 'YYYY-MM') AS MOIS,
       SUM(c.MONTANT) AS CA, COUNT(*) AS NB_COMMANDES
  FROM COMMANDE c
  JOIN PANIER p ON p.ID_PANIER = c.ID_PANIER
  JOIN FERME f ON f.ID_FERME = p.ID_FERME
 WHERE c.STATUT = 'CONFIRMEE' AND c.MONTANT >= 0 AND c.DATE_COMMANDE <= p.DEBUT
 GROUP BY f.VILLE, TO_CHAR(c.DATE_COMMANDE, 'YYYY-MM');

SELECT COUNT(*) AS LIGNES_DE_LA_VUE FROM MV_CA_SITE_MOIS;

-- Après : la même requête, sans rien changer. Le plan doit montrer MAT_VIEW REWRITE ACCESS.
SELECT /*+ GATHER_PLAN_STATISTICS */ f.VILLE AS SITE, SUM(c.MONTANT) AS CA
  FROM COMMANDE c
  JOIN PANIER p ON p.ID_PANIER = c.ID_PANIER
  JOIN FERME f ON f.ID_FERME = p.ID_FERME
 WHERE c.STATUT = 'CONFIRMEE' AND c.MONTANT >= 0 AND c.DATE_COMMANDE <= p.DEBUT
 GROUP BY f.VILLE
 ORDER BY f.VILLE;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST -PREDICATE'));

-- La vue est rafraîchie à la demande, par exemple chaque nuit ou après un chargement.
-- Entre deux rafraîchissements, ses chiffres peuvent être en retard sur les commandes :
-- c'est le prix à payer, acceptable pour un tableau de bord.
EXEC DBMS_MVIEW.REFRESH('MV_CA_SITE_MOIS', 'C')
SELECT MVIEW_NAME, STALENESS, LAST_REFRESH_DATE FROM USER_MVIEWS;

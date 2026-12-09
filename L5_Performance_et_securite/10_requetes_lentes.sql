-- Trois requêtes lentes, mesurées avant et après optimisation.
-- À lancer avec BDD-coop, après L4.
-- Chaque requête est exécutée avec GATHER_PLAN_STATISTICS, puis on affiche le plan réel :
-- la colonne Buffers donne le nombre de blocs lus.
-- Toujours lancer la ligne du plan juste après sa requête, sans rien exécuter entre les deux.

-- Remise à zéro (le script peut être relancé)
DROP INDEX IF EXISTS IX_CLIENT_PERSONNE;
DROP INDEX IF EXISTS IX_COMMANDE_DATE_MONTANT;
DROP INDEX IF EXISTS IX_CLIENT_EMAIL_NORM;
EXEC DBMS_STATS.GATHER_SCHEMA_STATS(USER)

SET SERVEROUTPUT OFF
SET LINESIZE 200 PAGESIZE 200

-- ===== Requête 1 : R4, les personnes qui ont commandé sur les trois sites =====
-- Une commande est rattachée à sa personne par NVL(ID_CLIENT_PRINCIPAL, ID_CLIENT).
-- Aucun index ne porte sur cette expression : CLIENT est relu en entier pour chaque test.

-- 1a : avant
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*) AS PERSONNES_SUR_TOUS_LES_SITES
  FROM CLIENT cl
 WHERE cl.ID_CLIENT_PRINCIPAL IS NULL
   AND NOT EXISTS (
        SELECT 1 FROM FERME f
         WHERE f.ROLE = 'site'
           AND NOT EXISTS (
                SELECT 1
                  FROM V_COMMANDE_VALIDE v
                  JOIN CLIENT c2 ON c2.ID_CLIENT = v.ID_CLIENT
                 WHERE NVL(c2.ID_CLIENT_PRINCIPAL, c2.ID_CLIENT) = cl.ID_CLIENT
                   AND v.ID_SITE = f.ID_FERME
                   AND v.STATUT = 'CONFIRMEE'));
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST -PREDICATE'));

-- 1b : index sur l'expression, puis même requête
CREATE INDEX IX_CLIENT_PERSONNE ON CLIENT (NVL(ID_CLIENT_PRINCIPAL, ID_CLIENT));
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'CLIENT')

SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*) AS PERSONNES_SUR_TOUS_LES_SITES
  FROM CLIENT cl
 WHERE cl.ID_CLIENT_PRINCIPAL IS NULL
   AND NOT EXISTS (
        SELECT 1 FROM FERME f
         WHERE f.ROLE = 'site'
           AND NOT EXISTS (
                SELECT 1
                  FROM V_COMMANDE_VALIDE v
                  JOIN CLIENT c2 ON c2.ID_CLIENT = v.ID_CLIENT
                 WHERE NVL(c2.ID_CLIENT_PRINCIPAL, c2.ID_CLIENT) = cl.ID_CLIENT
                   AND v.ID_SITE = f.ID_FERME
                   AND v.STATUT = 'CONFIRMEE'));
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST -PREDICATE'));

-- ===== Requête 2 : les commandes du jour de pic (5 décembre 2026) =====
-- Le suivi du pic se fait jour par jour. Sans index sur la date, toute la table est lue
-- pour en garder un peu plus de 1 %.

-- 2a : avant
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*) AS NB_COMMANDES, SUM(MONTANT) AS CA_DU_JOUR
  FROM COMMANDE
 WHERE DATE_COMMANDE >= DATE '2026-12-05' AND DATE_COMMANDE < DATE '2026-12-06';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST -PREDICATE'));

-- 2b : index couvrant (date, montant) : la requête n'a plus besoin de lire la table
CREATE INDEX IX_COMMANDE_DATE_MONTANT ON COMMANDE (DATE_COMMANDE, MONTANT);

SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*) AS NB_COMMANDES, SUM(MONTANT) AS CA_DU_JOUR
  FROM COMMANDE
 WHERE DATE_COMMANDE >= DATE '2026-12-05' AND DATE_COMMANDE < DATE '2026-12-06';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST -PREDICATE'));

-- ===== Requête 3 : retrouver une personne par son e-mail normalisé =====
-- C'est la règle « même personne » (minuscules, sans espaces), utilisée à chaque inscription
-- pour repérer un doublon. La fonction sur la colonne empêche l'usage d'un index simple.

-- 3a : avant
SELECT /*+ GATHER_PLAN_STATISTICS */ ID_CLIENT, NOM, PRENOM, ID_CLIENT_PRINCIPAL
  FROM CLIENT
 WHERE LOWER(REPLACE(EMAIL, ' ')) = 'sarah.roussel480@example.org';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST -PREDICATE'));

-- 3b : index sur la même expression
CREATE INDEX IX_CLIENT_EMAIL_NORM ON CLIENT (LOWER(REPLACE(EMAIL, ' ')));
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'CLIENT')

SELECT /*+ GATHER_PLAN_STATISTICS */ ID_CLIENT, NOM, PRENOM, ID_CLIENT_PRINCIPAL
  FROM CLIENT
 WHERE LOWER(REPLACE(EMAIL, ' ')) = 'sarah.roussel480@example.org';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST -PREDICATE'));

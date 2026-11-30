-- Valeurs de contrôle C1 à C9.
-- À lancer avec BDD-coop, après 02c_transfert.sql.
--
-- Rappel des définitions du sujet :
--  - commande valide : le panier existe, montant >= 0, date <= début du panier
--  - le site d'une commande est celui de son panier
--  - même personne = même e-mail en minuscules et sans espaces (sans e-mail = une personne)
--
-- Les commandes refusées au chargement sont dans REJET_COMMANDE.
-- Les commandes passées après le début du panier sont dans COMMANDE,
-- donc on passe par la vue ci-dessous pour ne garder que les valides.
-- Pour C4, C6 et C8 le sujet dit "valides" sans dire "confirmées" :
-- on compte donc aussi les commandes annulées.

CREATE OR REPLACE VIEW V_COMMANDE_VALIDE AS
SELECT c.ID_COMMANDE, c.ID_CLIENT, c.ID_PANIER, c.DATE_COMMANDE, c.NB_PLACES,
       c.MONTANT, c.STATUT, c.ID_GROUPE, p.ID_FERME AS ID_SITE, p.CATEGORIE
  FROM COMMANDE c
  JOIN PANIER p ON p.ID_PANIER = c.ID_PANIER
 WHERE c.MONTANT >= 0
   AND c.DATE_COMMANDE <= p.DEBUT;

-- C1 : nombre de personnes distinctes
-- (un doublon pointe vers sa ligne principale, on ne compte que les lignes principales)
SELECT COUNT(*) AS C1
  FROM CLIENT
 WHERE ID_CLIENT_PRINCIPAL IS NULL;

-- C2 : commandes non valides, par motif (la ligne sans motif donne le total)
SELECT MOTIF, COUNT(*) AS NB
  FROM (SELECT MOTIF FROM REJET_COMMANDE
        UNION ALL
        SELECT 'DATE_APRES_DEBUT'
          FROM COMMANDE c JOIN PANIER p ON p.ID_PANIER = c.ID_PANIER
         WHERE c.DATE_COMMANDE > p.DEBUT)
 GROUP BY ROLLUP (MOTIF)
 ORDER BY MOTIF;

-- C3 : commandes valides confirmées
SELECT COUNT(*) AS C3
  FROM V_COMMANDE_VALIDE
 WHERE STATUT = 'CONFIRMEE';

-- C4 : jour avec le plus de commandes valides
SELECT TRUNC(DATE_COMMANDE) AS JOUR, COUNT(*) AS NB
  FROM V_COMMANDE_VALIDE
 GROUP BY TRUNC(DATE_COMMANDE)
 ORDER BY NB DESC
 FETCH FIRST 1 ROWS WITH TIES;

-- C5 : chiffre d'affaires par site (valides confirmées)
SELECT f.ID_FERME, f.VILLE, SUM(v.MONTANT) AS CA
  FROM V_COMMANDE_VALIDE v
  JOIN FERME f ON f.ID_FERME = v.ID_SITE
 WHERE v.STATUT = 'CONFIRMEE'
 GROUP BY f.ID_FERME, f.VILLE
 ORDER BY f.ID_FERME;

-- C6 : personnes avec des commandes valides sur au moins deux sites
SELECT COUNT(*) AS C6
  FROM (SELECT NVL(cl.ID_CLIENT_PRINCIPAL, cl.ID_CLIENT) AS PERSONNE
          FROM V_COMMANDE_VALIDE v
          JOIN CLIENT cl ON cl.ID_CLIENT = v.ID_CLIENT
         GROUP BY NVL(cl.ID_CLIENT_PRINCIPAL, cl.ID_CLIENT)
        HAVING COUNT(DISTINCT v.ID_SITE) >= 2);

-- C7 : paniers en sur-réservation
SELECT COUNT(*) AS C7
  FROM (SELECT p.ID_PANIER
          FROM V_COMMANDE_VALIDE v
          JOIN PANIER p ON p.ID_PANIER = v.ID_PANIER
         WHERE v.STATUT = 'CONFIRMEE'
         GROUP BY p.ID_PANIER, p.CAPACITE
        HAVING SUM(v.NB_PLACES) > p.CAPACITE);

-- C8 : commandes groupées dont les commandes valides touchent au moins deux sites
SELECT COUNT(*) AS C8
  FROM (SELECT ID_GROUPE
          FROM V_COMMANDE_VALIDE
         WHERE ID_GROUPE IS NOT NULL
         GROUP BY ID_GROUPE
        HAVING COUNT(DISTINCT ID_SITE) >= 2);

-- C9 : places confirmées par catégorie (valides confirmées)
SELECT CATEGORIE, SUM(NB_PLACES) AS PLACES
  FROM V_COMMANDE_VALIDE
 WHERE STATUT = 'CONFIRMEE'
 GROUP BY CATEGORIE
 ORDER BY CATEGORIE;

-- Dix requêtes métier sur la base de la coopérative.
-- À lancer avec BDD-coop, après 03_valeurs_controle.sql (qui crée la vue V_COMMANDE_VALIDE).
-- Sauf mention contraire, on ne travaille que sur les commandes valides.

-- R1 (jointure externe) : nombre de paniers et de commandes valides par ferme,
-- en gardant aussi les fermes qui ne proposent aucun panier (le siège).
SELECT f.ID_FERME, f.VILLE, f.ROLE,
       COUNT(DISTINCT p.ID_PANIER) AS NB_PANIERS,
       COUNT(v.ID_COMMANDE) AS NB_COMMANDES_VALIDES
  FROM FERME f
  LEFT JOIN PANIER p ON p.ID_FERME = f.ID_FERME
  LEFT JOIN V_COMMANDE_VALIDE v ON v.ID_PANIER = p.ID_PANIER
 GROUP BY f.ID_FERME, f.VILLE, f.ROLE
 ORDER BY f.ID_FERME;

-- R2 (HAVING) : catégories de panier dont le taux d'annulation dépasse 7,8 %.
SELECT CATEGORIE,
       COUNT(*) AS NB_COMMANDES,
       SUM(CASE WHEN STATUT = 'ANNULEE' THEN 1 ELSE 0 END) AS NB_ANNULEES,
       ROUND(100 * SUM(CASE WHEN STATUT = 'ANNULEE' THEN 1 ELSE 0 END) / COUNT(*), 2) AS TAUX_ANNULATION
  FROM V_COMMANDE_VALIDE
 GROUP BY CATEGORIE
HAVING SUM(CASE WHEN STATUT = 'ANNULEE' THEN 1 ELSE 0 END) / COUNT(*) > 0.078
 ORDER BY TAUX_ANNULATION DESC;

-- R3 (sous-requête corrélée) : pour chaque site, nombre de paniers vendus plus cher
-- que le prix moyen des paniers de la même catégorie sur ce même site.
SELECT f.VILLE AS SITE, COUNT(*) AS PANIERS_AU_DESSUS_MOYENNE
  FROM PANIER p
  JOIN FERME f ON f.ID_FERME = p.ID_FERME
 WHERE p.PRIX_UNITAIRE > (SELECT AVG(p2.PRIX_UNITAIRE)
                            FROM PANIER p2
                           WHERE p2.CATEGORIE = p.CATEGORIE
                             AND p2.ID_FERME = p.ID_FERME)
 GROUP BY f.VILLE
 ORDER BY f.VILLE;

-- R4 (division) : personnes qui ont une commande valide confirmée sur chacun
-- des trois sites (il n'existe aucun site où elles n'ont rien commandé).
SELECT COUNT(*) AS PERSONNES_SUR_TOUS_LES_SITES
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

-- R5 (fenêtrage) : les 3 paniers qui rapportent le plus sur chaque site.
SELECT SITE, RANG, ID_PANIER, LIBELLE, CA
  FROM (SELECT f.VILLE AS SITE, p.ID_PANIER, p.LIBELLE, SUM(v.MONTANT) AS CA,
               RANK() OVER (PARTITION BY f.VILLE ORDER BY SUM(v.MONTANT) DESC) AS RANG
          FROM V_COMMANDE_VALIDE v
          JOIN PANIER p ON p.ID_PANIER = v.ID_PANIER
          JOIN FERME f ON f.ID_FERME = p.ID_FERME
         WHERE v.STATUT = 'CONFIRMEE'
         GROUP BY f.VILLE, p.ID_PANIER, p.LIBELLE)
 WHERE RANG <= 3
 ORDER BY SITE, RANG;

-- R6 (fenêtrage) : chiffre d'affaires par mois en 2025 et cumul depuis janvier.
SELECT TO_CHAR(DATE_COMMANDE, 'YYYY-MM') AS MOIS,
       SUM(MONTANT) AS CA_MOIS,
       SUM(SUM(MONTANT)) OVER (ORDER BY TO_CHAR(DATE_COMMANDE, 'YYYY-MM')) AS CA_CUMULE
  FROM V_COMMANDE_VALIDE
 WHERE STATUT = 'CONFIRMEE'
   AND DATE_COMMANDE >= DATE '2025-01-01' AND DATE_COMMANDE < DATE '2026-01-01'
 GROUP BY TO_CHAR(DATE_COMMANDE, 'YYYY-MM')
 ORDER BY MOIS;

-- R7 : pic de trafic. Les 5 jours où l'on a passé le plus de commandes valides,
-- comparés à la moyenne d'une journée.
SELECT JOUR, NB, MOYENNE_JOUR, ROUND(NB / MOYENNE_JOUR, 1) AS FOIS_LA_MOYENNE
  FROM (SELECT TRUNC(DATE_COMMANDE) AS JOUR, COUNT(*) AS NB,
               ROUND(AVG(COUNT(*)) OVER (), 1) AS MOYENNE_JOUR
          FROM V_COMMANDE_VALIDE
         GROUP BY TRUNC(DATE_COMMANDE))
 ORDER BY NB DESC
 FETCH FIRST 5 ROWS ONLY;

-- R8 : taux de remplissage moyen des paniers par site et par catégorie
-- (places confirmées / capacité).
SELECT f.VILLE AS SITE, t.CATEGORIE, ROUND(AVG(t.TAUX) * 100, 1) AS REMPLISSAGE_MOYEN
  FROM (SELECT p.ID_PANIER, p.ID_FERME, p.CATEGORIE,
               NVL(SUM(CASE WHEN v.STATUT = 'CONFIRMEE' THEN v.NB_PLACES END), 0) / p.CAPACITE AS TAUX
          FROM PANIER p
          LEFT JOIN V_COMMANDE_VALIDE v ON v.ID_PANIER = p.ID_PANIER
         GROUP BY p.ID_PANIER, p.ID_FERME, p.CATEGORIE, p.CAPACITE) t
  JOIN FERME f ON f.ID_FERME = t.ID_FERME
 GROUP BY f.VILLE, t.CATEGORIE
 ORDER BY f.VILLE, t.CATEGORIE;

-- R9 : part des commandes passées par des clients sur un autre site que le leur.
SELECT fc.VILLE AS SITE_DU_CLIENT,
       COUNT(*) AS NB_COMMANDES,
       SUM(CASE WHEN v.ID_SITE <> cl.ID_FERME THEN 1 ELSE 0 END) AS SUR_UN_AUTRE_SITE,
       ROUND(100 * SUM(CASE WHEN v.ID_SITE <> cl.ID_FERME THEN 1 ELSE 0 END) / COUNT(*), 1) AS POURCENTAGE
  FROM V_COMMANDE_VALIDE v
  JOIN CLIENT cl ON cl.ID_CLIENT = v.ID_CLIENT
  JOIN FERME fc ON fc.ID_FERME = cl.ID_FERME
 GROUP BY fc.VILLE
 ORDER BY fc.VILLE;

-- R10 : commandes groupées. Combien de groupes selon le nombre de sites
-- qu'ils touchent, et combien de commandes en moyenne par groupe.
SELECT NB_SITES, COUNT(*) AS NB_GROUPES, ROUND(AVG(NB_CMD), 2) AS COMMANDES_PAR_GROUPE
  FROM (SELECT ID_GROUPE, COUNT(DISTINCT ID_SITE) AS NB_SITES, COUNT(*) AS NB_CMD
          FROM V_COMMANDE_VALIDE
         WHERE ID_GROUPE IS NOT NULL
         GROUP BY ID_GROUPE)
 GROUP BY NB_SITES
 ORDER BY NB_SITES;

-- Ce que voit chaque compte, et ce qu'il ne voit pas.
-- À lancer après 12_securite_system.sql, chaque bloc dans la connexion indiquée.
-- Créer d'abord dans SQL Developer deux connexions sur FREEPDB1 (même hôte et port que BDD-coop) :
--   BDD-comptable   utilisateur comptable     mot de passe compta
--   BDD-angers      utilisateur resp_angers   mot de passe angers

-- ===== Bloc 1 : connexion BDD-comptable =====

-- 1a. Il voit les montants par site (mêmes chiffres que C5)
SELECT SITE, COUNT(*) AS NB_COMMANDES, SUM(MONTANT) AS CA
  FROM COOP.V_COMMANDE_COMPTA
 WHERE STATUT = 'CONFIRMEE'
 GROUP BY SITE
 ORDER BY SITE;

-- 1b. Il ne voit aucune colonne sur les personnes
SELECT * FROM COOP.V_COMMANDE_COMPTA FETCH FIRST 5 ROWS ONLY;

-- 1c. Il ne peut pas lire les clients (erreur attendue : ORA-00942)
SELECT NOM, EMAIL FROM COOP.CLIENT FETCH FIRST 5 ROWS ONLY;

-- 1d. Ni la table des commandes (erreur attendue : ORA-00942)
SELECT ID_CLIENT, MONTANT FROM COOP.COMMANDE FETCH FIRST 5 ROWS ONLY;

-- ===== Bloc 2 : connexion BDD-angers =====

-- 2a. Il ne voit que les clients d'Angers (ferme 2), alors que la requête ne filtre rien
SELECT COUNT(*) AS CLIENTS_VUS, MIN(ID_FERME) AS FERME_MIN, MAX(ID_FERME) AS FERME_MAX
  FROM COOP.CLIENT;

-- 2b. Et que les commandes passées sur le site d'Angers
SELECT p.ID_FERME AS SITE, COUNT(*) AS COMMANDES_VUES
  FROM COOP.COMMANDE c JOIN COOP.PANIER p ON p.ID_PANIER = c.ID_PANIER
 GROUP BY p.ID_FERME;

-- 2c. L'e-mail et le téléphone sont masqués
SELECT ID_CLIENT, NOM, PRENOM, EMAIL, TELEPHONE
  FROM COOP.CLIENT
 ORDER BY ID_CLIENT
 FETCH FIRST 5 ROWS ONLY;

-- 2d. Un client de Laval n'existe pas pour lui (0 ligne, sans erreur)
SELECT COUNT(*) AS CLIENTS_DE_LAVAL FROM COOP.CLIENT WHERE ID_FERME = 3;

-- 2e. Il ne peut pas modifier (erreur attendue : ORA-41900, droit UPDATE manquant)
UPDATE COOP.CLIENT SET TELEPHONE = NULL WHERE ID_CLIENT = 1;

-- ===== Bloc 3 : connexion BDD-coop =====
-- Le propriétaire des tables voit tout, en clair : les politiques ne visent que RESP_ANGERS.

SELECT COUNT(*) AS CLIENTS, COUNT(DISTINCT ID_FERME) AS SITES FROM CLIENT;
SELECT ID_CLIENT, NOM, PRENOM, EMAIL, TELEPHONE
  FROM CLIENT
 WHERE ID_FERME = 2
 ORDER BY ID_CLIENT
 FETCH FIRST 5 ROWS ONLY;

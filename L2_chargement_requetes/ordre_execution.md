# L2 - Chargement et requêtes

Prérequis : le compte coop et les tables de L1 existent, le conteneur `oracle-bdd` tourne.

1. `02a_tables_transit.sql` avec BDD-coop : crée les tables de transit (STG_...) et la table des rejets.
2. Dans un terminal, à la racine du dépôt :
   ```
   sh L2_chargement_requetes/02b_chargement.sh
   ```
   Le script copie `donnees/` et `ctl/` dans le conteneur et lance sqlldr pour les 4 fichiers.
   Les logs sont dans le conteneur (`/tmp/fermes.log`, etc.).
3. `02c_transfert.sql` avec BDD-coop : passe des tables de transit aux tables du modèle,
   trace les commandes rejetées et affiche les comptes de contrôle (lues / chargées / rejetées).
4. `03_valeurs_controle.sql` avec BDD-coop : crée la vue des commandes valides et calcule C1 à C9.
5. `04_requetes_metier.sql` avec BDD-coop : les dix requêtes métier.

Les scripts 02a, 02c, 03 et 04 peuvent être relancés.

Traitement des défauts (détail dans l'en-tête de 02c) :
- commande vers un panier qui n'existe pas : rejetée dans REJET_COMMANDE ;
- montant négatif : rejetée dans REJET_COMMANDE ;
- commande passée après le début du panier : gardée, mais exclue des commandes valides ;
- clients en double (même e-mail normalisé) : gardés, reliés à la ligne principale ;
- e-mail vide : gardé.

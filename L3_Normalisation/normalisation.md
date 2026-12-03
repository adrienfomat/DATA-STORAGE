# L3 - Normalisation

Ordre : `05_commandes_a_plat.sql` puis `06_decomposition.sql`, avec BDD-coop, après les scripts de L2.

## La table des commandes à plat

`COMMANDE_A_PLAT` : une ligne par commande (369 809 lignes), avec toutes les colonnes de la commande,
du client, du panier et des deux fermes (celle du client et celle du panier).

Chaque client y est recopié 18 fois en moyenne (20 537 clients pour 369 809 lignes).
Si un client change de téléphone, il faut modifier toutes ses lignes : c'est l'anomalie de mise à jour
qu'on veut éviter.

## Dépendances fonctionnelles

Vérifiées sur nos données par `05_commandes_a_plat.sql` (0 ligne qui les contredit) :

- DF1 : ID_CLIENT -> NOM, PRENOM, EMAIL, TELEPHONE, VILLE_CLIENT, ID_FERME_CLIENT, DATE_INSCRIPTION
- DF2 : ID_PANIER -> LIBELLE, CATEGORIE, DEBUT, DUREE_MINUTES, CAPACITE, PRIX_UNITAIRE, ID_FERME_PANIER
- DF3 : ID_FERME -> NOM, VILLE (pour la ferme du client comme pour celle du panier)
- DF4 : VILLE_CLIENT -> ID_FERME_CLIENT (un client d'Angers est toujours rattaché au site d'Angers)
- DF5 : LIBELLE -> ID_PANIER (le libellé est unique, c'est une autre clé de PANIER)
- DF6 : ID_PANIER, NB_PLACES -> MONTANT (montant = places x prix du panier, vrai pour toutes les commandes)
- et ID_COMMANDE -> toutes les colonnes (c'est la clé)

Ce qui n'est pas une dépendance, même si on pourrait le croire :

- EMAIL -> ID_CLIENT : faux, 65 e-mails sont partagés par deux identifiants (les doublons) ;
- TELEPHONE -> ID_CLIENT : faux, 66 numéros sont partagés ;
- ID_GROUPE -> ID_CLIENT : faux pour 9 groupes ;
- ID_GROUPE -> jour de commande : faux pour 1 500 groupes.

## Clé et forme normale de départ

La clé de la table à plat est ID_COMMANDE. Comme elle n'a qu'une colonne, la table est en 2NF,
mais pas en 3NF : NOM dépend de ID_CLIENT, qui dépend de ID_COMMANDE (dépendance transitive).
Même chose pour toutes les colonnes du panier et des fermes.

## Décomposition en 3NF / BCNF

On sépare selon les déterminants DF1, DF2 et DF3 :

- FERME (**ID_FERME**, NOM, VILLE, ROLE, #ID_FERME_SIEGE)
- CLIENT (**ID_CLIENT**, NOM, PRENOM, EMAIL, TELEPHONE, #ID_FERME, DATE_INSCRIPTION, #ID_CLIENT_PRINCIPAL)
- PANIER (**ID_PANIER**, LIBELLE, CATEGORIE, #ID_FERME, DEBUT, DUREE_MINUTES, CAPACITE, PRIX_UNITAIRE)
- COMMANDE_GROUPEE (**ID_GROUPE**)
- COMMANDE (**ID_COMMANDE**, #ID_CLIENT, #ID_PANIER, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT, #ID_GROUPE)

C'est le modèle de L1, à une différence près : la DF4 nous a montré que la ville du client
est toujours celle de son site (vérifié sur les 20 537 clients). Dans notre schéma de L1,
CLIENT avait donc une dépendance transitive ID_CLIENT -> ID_FERME -> VILLE.
On retire CLIENT.VILLE et on la lit dans FERME (vue `V_CLIENT`).

Chaque découpage se fait sur une clé étrangère qui est la clé de l'autre table, donc la décomposition
est sans perte. On l'a vérifié : en refaisant les jointures, on retrouve exactement les lignes de la
table à plat (0 ligne perdue, 0 ligne en trop).

Toutes les tables sont en BCNF, sauf COMMANDE à cause de MONTANT (DF6) : c'est notre dénormalisation.
DF6 n'est pas préservée par la décomposition (elle mélange COMMANDE et PANIER), c'est pour ça
qu'il faut un trigger.

## Dénormalisation assumée : MONTANT dans COMMANDE

MONTANT se recalcule (NB_PLACES x PRIX_UNITAIRE), mais on le garde :

- c'est le prix payé le jour de la commande. Si le prix d'un panier change, le chiffre d'affaires
  passé ne doit pas changer avec lui ;
- les calculs de chiffre d'affaires (C5, R5, R6) n'ont pas besoin de lire PANIER.

Mesure dans `06_decomposition.sql` (CA total, colonne Buffers du plan) : le calcul avec le montant
gardé lit seulement COMMANDE, le recalcul lit aussi PANIER et ajoute une jointure par hachage.

Ce qui garde la copie juste : le trigger `TRG_COMMANDE_MONTANT` calcule le montant quand il n'est
pas donné et refuse un montant différent de places x prix (ORA-20001).

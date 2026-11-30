-- Tables de transit : les CSV y sont chargés tels quels, en texte.
-- À lancer avec la connexion BDD-coop, avant le chargement par sqlldr.

BEGIN
    FOR t IN (SELECT table_name FROM user_tables
               WHERE table_name IN ('STG_FERME', 'STG_CLIENT', 'STG_PANIER', 'STG_COMMANDE', 'REJET_COMMANDE'))
    LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
    END LOOP;
END;
/

CREATE TABLE STG_FERME (
    ID_FERME  VARCHAR2(20),
    NOM       VARCHAR2(100),
    VILLE     VARCHAR2(100),
    ROLE      VARCHAR2(20)
);

CREATE TABLE STG_CLIENT (
    ID_CLIENT         VARCHAR2(20),
    NOM               VARCHAR2(100),
    PRENOM            VARCHAR2(100),
    EMAIL             VARCHAR2(200),
    TELEPHONE         VARCHAR2(30),
    VILLE             VARCHAR2(100),
    ID_FERME          VARCHAR2(20),
    DATE_INSCRIPTION  VARCHAR2(30)
);

CREATE TABLE STG_PANIER (
    ID_PANIER      VARCHAR2(20),
    LIBELLE        VARCHAR2(100),
    CATEGORIE      VARCHAR2(30),
    ID_FERME       VARCHAR2(20),
    DEBUT          VARCHAR2(30),
    DUREE_MINUTES  VARCHAR2(20),
    CAPACITE       VARCHAR2(20),
    PRIX_UNITAIRE  VARCHAR2(20)
);

CREATE TABLE STG_COMMANDE (
    ID_COMMANDE    VARCHAR2(20),
    ID_CLIENT      VARCHAR2(20),
    ID_PANIER      VARCHAR2(20),
    DATE_COMMANDE  VARCHAR2(30),
    NB_PLACES      VARCHAR2(20),
    MONTANT        VARCHAR2(20),
    STATUT         VARCHAR2(20),
    ID_GROUPE      VARCHAR2(20)
);

-- commandes refusées au transfert, avec le motif
CREATE TABLE REJET_COMMANDE (
    ID_COMMANDE    NUMBER(7),
    ID_CLIENT      NUMBER(6),
    ID_PANIER      NUMBER(6),
    DATE_COMMANDE  DATE,
    NB_PLACES      NUMBER(3),
    MONTANT        NUMBER(8,2),
    STATUT         VARCHAR2(10 CHAR),
    ID_GROUPE      VARCHAR2(10 CHAR),
    MOTIF          VARCHAR2(30 CHAR) NOT NULL,
    DATE_REJET     DATE DEFAULT SYSDATE NOT NULL,
    CONSTRAINT PK_REJET_COMMANDE PRIMARY KEY (ID_COMMANDE)
);

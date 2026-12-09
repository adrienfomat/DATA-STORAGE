-- Sécurité : rôles, comptes, vue de restriction, sécurité par ligne et masquage.
-- À lancer avec BDD-system, après 11_vue_materialisee.sql.
-- Le script peut être relancé : le premier bloc supprime ce qu'il a créé la fois d'avant.
--
-- Deux profils :
--  - COMPTABLE (siège) : les montants des commandes, sans aucune donnée sur les personnes ;
--  - RESP_ANGERS (responsable du site d'Angers) : les clients et les commandes de son site
--    seulement (sécurité par ligne), avec l'e-mail et le téléphone masqués.

-- Remise à zéro
BEGIN
    FOR p IN (SELECT OBJECT_NAME, POLICY_NAME FROM DBA_POLICIES WHERE OBJECT_OWNER = 'COOP') LOOP
        DBMS_RLS.DROP_POLICY('COOP', p.OBJECT_NAME, p.POLICY_NAME);
    END LOOP;
    FOR p IN (SELECT OBJECT_NAME, POLICY_NAME FROM REDACTION_POLICIES WHERE OBJECT_OWNER = 'COOP') LOOP
        DBMS_REDACT.DROP_POLICY('COOP', p.OBJECT_NAME, p.POLICY_NAME);
    END LOOP;
    FOR u IN (SELECT USERNAME FROM DBA_USERS WHERE USERNAME IN ('COMPTABLE', 'RESP_ANGERS')) LOOP
        EXECUTE IMMEDIATE 'DROP USER ' || u.USERNAME || ' CASCADE';
    END LOOP;
    FOR r IN (SELECT ROLE FROM DBA_ROLES WHERE ROLE IN ('ROLE_COMPTABLE', 'ROLE_SITE')) LOOP
        EXECUTE IMMEDIATE 'DROP ROLE ' || r.ROLE;
    END LOOP;
END;
/

-- 1. La vue de restriction : les commandes valides, sans le client
-- (ni nom, ni e-mail, ni téléphone, ni même l'identifiant du client)
CREATE OR REPLACE VIEW COOP.V_COMMANDE_COMPTA AS
SELECT v.ID_COMMANDE, v.DATE_COMMANDE, f.VILLE AS SITE, v.CATEGORIE,
       v.NB_PLACES, v.MONTANT, v.STATUT
  FROM COOP.V_COMMANDE_VALIDE v
  JOIN COOP.FERME f ON f.ID_FERME = v.ID_SITE;

-- 2. Les rôles : le droit va au rôle, le rôle va au compte
CREATE ROLE ROLE_COMPTABLE;
GRANT SELECT ON COOP.V_COMMANDE_COMPTA TO ROLE_COMPTABLE;

CREATE ROLE ROLE_SITE;
GRANT SELECT ON COOP.CLIENT TO ROLE_SITE;
GRANT SELECT ON COOP.COMMANDE TO ROLE_SITE;
GRANT SELECT ON COOP.PANIER TO ROLE_SITE;
GRANT SELECT ON COOP.FERME TO ROLE_SITE;

-- 3. Les comptes
CREATE USER COMPTABLE IDENTIFIED BY "compta";
GRANT CREATE SESSION, ROLE_COMPTABLE TO COMPTABLE;

CREATE USER RESP_ANGERS IDENTIFIED BY "angers";
GRANT CREATE SESSION, ROLE_SITE TO RESP_ANGERS;

-- 4. Sécurité par ligne (VPD) : Oracle ajoute une condition à toute requête de RESP_ANGERS.
-- Angers est la ferme 2. Pour COMMANDE, le site est celui du panier.
CREATE OR REPLACE FUNCTION COOP.F_CLIENTS_DU_SITE (p_schema VARCHAR2, p_objet VARCHAR2)
RETURN VARCHAR2 AS
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') = 'RESP_ANGERS' THEN
        RETURN 'ID_FERME = 2';
    END IF;
    RETURN NULL;
END;
/

CREATE OR REPLACE FUNCTION COOP.F_COMMANDES_DU_SITE (p_schema VARCHAR2, p_objet VARCHAR2)
RETURN VARCHAR2 AS
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') = 'RESP_ANGERS' THEN
        RETURN 'ID_PANIER IN (SELECT ID_PANIER FROM COOP.PANIER WHERE ID_FERME = 2)';
    END IF;
    RETURN NULL;
END;
/

BEGIN
    DBMS_RLS.ADD_POLICY(object_schema => 'COOP', object_name => 'CLIENT',
                        policy_name => 'P_CLIENTS_DU_SITE',
                        function_schema => 'COOP', policy_function => 'F_CLIENTS_DU_SITE',
                        statement_types => 'SELECT, UPDATE, DELETE');
    DBMS_RLS.ADD_POLICY(object_schema => 'COOP', object_name => 'COMMANDE',
                        policy_name => 'P_COMMANDES_DU_SITE',
                        function_schema => 'COOP', policy_function => 'F_COMMANDES_DU_SITE',
                        statement_types => 'SELECT, UPDATE, DELETE');
END;
/

-- 5. Masquage (Data Redaction) : l'e-mail et le téléphone restent intacts en base,
-- seul l'affichage est masqué pour RESP_ANGERS.
BEGIN
    DBMS_REDACT.ADD_POLICY(object_schema => 'COOP', object_name => 'CLIENT',
        policy_name => 'R_COORDONNEES_CLIENT',
        column_name => 'TELEPHONE', function_type => DBMS_REDACT.REGEXP,
        regexp_pattern => '[0-9]', regexp_replace_string => '*', regexp_position => 5,
        regexp_occurrence => 0, regexp_match_parameter => 'c',
        expression => 'SYS_CONTEXT(''USERENV'', ''SESSION_USER'') = ''RESP_ANGERS''');
    DBMS_REDACT.ALTER_POLICY(object_schema => 'COOP', object_name => 'CLIENT',
        policy_name => 'R_COORDONNEES_CLIENT', action => DBMS_REDACT.ADD_COLUMN,
        column_name => 'EMAIL', function_type => DBMS_REDACT.REGEXP,
        regexp_pattern => DBMS_REDACT.RE_PATTERN_EMAIL_ADDRESS,
        regexp_replace_string => DBMS_REDACT.RE_REDACT_EMAIL_NAME,
        regexp_position => 1, regexp_occurrence => 0, regexp_match_parameter => 'i');
END;
/

-- Contrôle : droits donnés aux rôles et politiques en place
SELECT GRANTEE, PRIVILEGE, TABLE_NAME FROM DBA_TAB_PRIVS
 WHERE GRANTEE IN ('ROLE_COMPTABLE', 'ROLE_SITE') ORDER BY 1, 3;
SELECT OBJECT_NAME, POLICY_NAME, 'VPD' AS TYPE FROM DBA_POLICIES WHERE OBJECT_OWNER = 'COOP'
UNION ALL
SELECT OBJECT_NAME, POLICY_NAME, 'MASQUAGE' FROM REDACTION_POLICIES WHERE OBJECT_OWNER = 'COOP';

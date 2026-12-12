DROP KEYSPACE IF EXISTS coop;
CREATE KEYSPACE coop WITH replication = {'class': 'SimpleStrategy', 'replication_factor': 1};
USE coop;

CREATE TABLE commandes_par_client (
  client INT, date_commande TIMESTAMP, id_commande INT,
  panier INT, places INT, montant DECIMAL, statut TEXT, groupe TEXT,
  PRIMARY KEY ((client), date_commande, id_commande)
) WITH CLUSTERING ORDER BY (date_commande DESC, id_commande ASC);

-- l'historique brut, tel que reçu (les commandes refusées dans Oracle y sont aussi)
COPY commandes_par_client (id_commande, client, panier, date_commande, places, montant, statut, groupe)
FROM '/tmp/commandes.csv' WITH HEADER = true;

-- La requête du besoin : les 5 dernières commandes du client 1658
SELECT date_commande, id_commande, panier, places, montant, statut
  FROM commandes_par_client
 WHERE client = 1658
 LIMIT 5;

-- Ce que la table ne sait pas faire : chercher sans le client.
-- Cassandra refuse (InvalidRequest ... ALLOW FILTERING) : il faudrait lire tous les nœuds.
SELECT id_commande FROM commandes_par_client WHERE panier = 3;

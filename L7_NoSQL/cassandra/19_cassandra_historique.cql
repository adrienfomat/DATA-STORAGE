-- Cassandra : l'historique des commandes de chaque client.
-- Kit 3-nosql, profil cassandra. Depuis la racine du dépôt :
--   docker cp donnees/commandes.csv cassandra:/tmp/
--   docker cp L7_nosql/cassandra/19_cassandra_historique.cql cassandra:/tmp/
--   docker exec -it cassandra cqlsh -f /tmp/19_cassandra_historique.cql
-- Le script peut être relancé.
--
-- Besoin : « mes commandes » sur le site, la page la plus consultée pendant le pic.
-- Une table par requête : la clé de partition est le client, les commandes y sont rangées
-- de la plus récente à la plus ancienne. Toutes les commandes d'un client sont sur le même
-- nœud, déjà triées : une seule lecture, quel que soit le volume total.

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

# L7 - NoSQL

Deux moteurs, chacun pour un besoin réel de la coopérative pendant le pic de fin d'année.
Kit 3-nosql : un moteur à la fois (arrêter le cluster MongoDB avant).

## Redis : les places restantes des paniers

`redis/18_redis_places.sh`

Pendant le pic (le 5 décembre, 9 fois plus de commandes qu'un jour moyen), chaque visiteur
regarde les places restantes avant de commander. Calculer ce chiffre dans Oracle relit les
commandes du panier à chaque fois. Redis le garde en mémoire : une clé `places:<id_panier>`
par panier (22 857 clés).

Commander = vérifier et décrémenter dans un seul script Lua, exécuté d'un bloc par Redis.
Deux clients ne peuvent donc pas prendre la même dernière place (même rôle que le FOR UPDATE de L4).

Contrôle : les valeurs chargées sont celles d'Oracle (par exemple 10 places pour le panier 3),
et 31 paniers ont une valeur négative, comme C7 (sur-réservation).

Limite : Redis n'est qu'un cache. La commande reste enregistrée dans Oracle, et les clés
sont rechargées après un chargement.

## Cassandra : l'historique des commandes d'un client

`cassandra/19_cassandra_historique.cql`

« Mes commandes » est une page très lue, et le volume grossit à chaque saison.
Table `commandes_par_client` : clé de partition = le client, rangement = date décroissante.
Les commandes d'un client sont sur un seul nœud et déjà triées : la page se lit en une requête.

Cassandra refuse une recherche sans le client (ALLOW FILTERING demandé) : une table sert une
requête. Pour chercher par panier, il faudrait une deuxième table, rangée par panier.

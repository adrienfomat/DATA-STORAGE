#!/bin/sh
# Redis : les places restantes de chaque panier, en mémoire, pour le pic de fin d'année.
# Kit 3-nosql, profil redis. Depuis la racine du dépôt :
#   docker cp donnees/paniers.csv redis:/tmp/
#   docker cp donnees/commandes.csv redis:/tmp/
#   docker cp L7_nosql/redis/18_redis_places.sh redis:/tmp/
#   docker exec -it redis sh /tmp/18_redis_places.sh
# Le script peut être relancé.

# 1. Chargement : places:<id_panier> = capacité - places confirmées des commandes valides
#    (mêmes règles que dans Oracle : montant >= 0 et commande passée avant le début du panier)
redis-cli DEL $(redis-cli --scan --pattern 'places:*') > /dev/null 2>&1
awk -F, '
  FNR == 1 { next }
  FILENAME ~ /paniers/ { cap[$1] = $7; debut[$1] = $5; next }
  ($2 in cap) && $7 == "CONFIRMEE" && $6 >= 0 && $4 <= debut[$3] { pris[$3] += $5 }
  END { for (p in cap) printf "SET places:%s %d\n", p, cap[p] - pris[p] }
' /tmp/paniers.csv /tmp/commandes.csv | redis-cli --pipe

echo "--- Paniers chargés :"
redis-cli --scan --pattern 'places:*' | wc -l

# 2. Commander : vérifier et décrémenter en une seule opération (script Lua exécuté d'un bloc).
#    Deux clients ne peuvent pas prendre la même dernière place, comme le FOR UPDATE d'Oracle.
COMMANDER='local r = tonumber(redis.call("GET", KEYS[1]))
if r == nil then return "panier inconnu" end
if r < tonumber(ARGV[1]) then return "refus : il reste " .. r .. " place(s)" end
return redis.call("DECRBY", KEYS[1], ARGV[1])'

echo "--- Panier 3 : places restantes"
redis-cli GET places:3
echo "--- Commande de 2 places"
redis-cli EVAL "$COMMANDER" 1 places:3 2
echo "--- Commande de 100 places"
redis-cli EVAL "$COMMANDER" 1 places:3 100
# on remet le panier comme il était
redis-cli INCRBY places:3 2 > /dev/null

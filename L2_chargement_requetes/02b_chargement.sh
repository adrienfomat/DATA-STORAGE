
CONTENEUR=${1:-oracle-bdd}

docker cp donnees "$CONTENEUR":/tmp/
docker cp L2_chargement_requetes/ctl "$CONTENEUR":/tmp/donnees/

docker exec -u root oracle-bdd chmod -R a+rX /tmp/donnees

for f in fermes clients paniers commandes
do
    echo "--- $f"
    docker exec "$CONTENEUR" sqlldr coop/coop@//localhost:1521/FREEPDB1 \
        control=/tmp/donnees/ctl/$f.ctl log=/tmp/$f.log bad=/tmp/$f.bad silent=header,feedback
done

// Collection MongoDB shardée : les commandes de la coopérative, une zone par site.
// Cluster du kit (2-mongodb-cluster), démarré et initialisé (docker compose run --rm init).
// Depuis la racine du dépôt :
//   docker cp donnees/commandes.csv mongos:/tmp/
//   docker cp donnees/paniers.csv mongos:/tmp/
//   docker cp L6_distribution/mongodb/17_sharding.js mongos:/tmp/
//   docker exec -it mongos mongosh --quiet --file /tmp/17_sharding.js
// Le script peut être relancé.

const fs = require('fs');
const SITES = { 2: 'ANGERS', 3: 'LAVAL', 4: 'LE_MANS' };

function lireCsv(fichier) {
  const lignes = fs.readFileSync(fichier, 'utf8').trim().split('\n');
  const entetes = lignes.shift().split(',');
  return lignes.map(l => {
    const v = l.split(',');
    const o = {};
    entetes.forEach((e, i) => { o[e] = v[i]; });
    return o;
  });
}

// Le site d'une commande est celui de son panier
const sitePanier = {};
lireCsv('/tmp/paniers.csv').forEach(p => { sitePanier[p.id_panier] = SITES[p.id_ferme]; });

const commandes = lireCsv('/tmp/commandes.csv')
  // comme dans Oracle : on écarte les commandes vers un panier inexistant et les montants négatifs
  .filter(c => sitePanier[c.id_panier] && Number(c.montant) >= 0)
  .map(c => ({
    _id: Number(c.id_commande),
    site: sitePanier[c.id_panier],
    client: Number(c.id_client),
    panier: Number(c.id_panier),
    date: new Date(c.date_commande.replace(' ', 'T') + 'Z'),
    places: Number(c.nb_places),
    montant: Number(c.montant),
    statut: c.statut,
    groupe: c.id_groupe ? c.id_groupe : null
  }));

// 1. Répartition mesurée par site : elle justifie la clé
print('--- Répartition des commandes par site');
const parSite = {};
commandes.forEach(c => { parSite[c.site] = (parSite[c.site] || 0) + 1; });
Object.keys(parSite).sort().forEach(s =>
  print(s + ' : ' + parSite[s] + ' commandes (' + (100 * parSite[s] / commandes.length).toFixed(1) + ' %)'));

// 2. Une zone par site, rattachée à un shard, puis la clé de sharding { site, _id }
db = db.getSiblingDB('coop');
db.commandes.drop();
sh.enableSharding('coop');
const zones = [['shard1-rs', 'AngersZone', 'ANGERS'],
               ['shard2-rs', 'LavalZone', 'LAVAL'],
               ['shard3-rs', 'LeMansZone', 'LE_MANS']];
zones.forEach(([shard, zone, site]) => {
  sh.addShardToZone(shard, zone);
  sh.updateZoneKeyRange('coop.commandes', { site: site, _id: MinKey },
                        { site: site + '\x00', _id: MinKey }, zone);
});
sh.shardCollection('coop.commandes', { site: 1, _id: 1 });

// 3. Insertion par le routeur, sans dire où ranger les documents
for (let i = 0; i < commandes.length; i += 10000) {
  db.commandes.insertMany(commandes.slice(i, i + 10000), { ordered: false });
}
print('--- Documents insérés : ' + db.commandes.countDocuments());

// 4. Où MongoDB les a rangés
print('--- Répartition sur les shards');
printjson(db.commandes.getShardDistribution());

// 5. Le routeur choisit les shards à interroger
const avecCle = db.commandes.find({ site: 'LAVAL', statut: 'CONFIRMEE' }).explain();
const sansCle = db.commandes.find({ client: 1658 }).explain();
print('--- Requête sur un site (avec la clé)  : ' + avecCle.queryPlanner.winningPlan.stage);
print('--- Requête sur un client (sans la clé) : ' + sansCle.queryPlanner.winningPlan.stage);

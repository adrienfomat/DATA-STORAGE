# L6 - CAP et PACELC

| Composant | Partition (P) : A ou C | Sinon (E) : L ou C | Ce qu'on a observé |
|-----------|------------------------|--------------------|--------------------|
| Oracle réparti (liens) | C | C | Site d'Angers coupé : le siège reçoit ORA-28000 au lieu d'une réponse incomplète. |
| Oracle avec la réplique du siège | A en lecture, C en écriture | C | Après bascule, le catalogue répond (données du dernier rafraîchissement), mais on ne commande pas tant que le site est coupé. |
| MongoDB shardé | C | C | Chaque site est sur un seul shard : si ce shard tombe, ses commandes ne sont plus lisibles ; les autres sites continuent. Lectures et écritures passent par le primaire. |

Classement : PC/EC. Pour une coopérative qui vend des places limitées, une sur-réservation
coûte plus cher qu'une indisponibilité de quelques minutes. On accepte seulement de lire
un catalogue un peu ancien pendant une panne.

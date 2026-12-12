# Déclaration d'usage de l'IA générative

## Outils utilisés

Claude (Anthropic), en conversation

## Pour quoi faire

- Lire le sujet et les supports du cours, et proposer un découpage du travail par livrable.
- Expliquer des notions (dépendances fonctionnelles, verrous, plans d'exécution, fragmentation).
- Aider à rédiger les ADR, le journal et ce rapport à partir de nos résultats.

## Ce qu'on a gardé, et ce qu'on a corrigé

- Tous les scripts ont été exécutés par nous, dans notre kit, dans l'ordre du dépôt. Seuls les résultats de nos captures figurent dans le rapport.
- Corrigé de notre côté : le droit de lecture des fichiers dans le conteneur Oracle (chmod dans 02b), les chemins de dossier pour MongoDB.
- Les choix (règles de gestion, traitement des défauts, décisions des ADR) ont été discutés et validés par nous.

## Cas où l'IA s'est trompée

1. Le script de transfert (02c) remettait le siège des fermes à NULL avant de recharger. À la relance dans notre kit, Oracle a refusé : `ORA-02290: check constraint (COOP.CK_FERME_DEPEND) violated`. Nous l'avons signalé, la ligne a été supprimée.
2. Le compte COOP créé au début ne pouvait pas lire les plans d'exécution : `User has no SELECT privilege on V$SESSION`. L'IA avait oublié ce droit ; il a été ajouté au script d'installation.
3. Le premier test du package « tout ou rien » ne prouvait rien : le panier refusé était traité en premier, donc aucune insertion n'avait eu lieu avant le refus. Détecté en relisant le résultat (aucune ligne n'était insérée avant le refus) ; le test a été refait avec un panier valide traité avant le panier refusé.

# Audit de départ (version 1.0.0, build 4)

Fait le 31 décembre 2026 sur le commit `486a17a`, avant toute modification du programme 2.0.

## Dépôt

- `main` ne contenait que le README du premier commit. Toute l'app est sur `claude/dazzling-dirac-9f47lv`, qui part de ce commit : aucune divergence, aucune fusion à résoudre.
- Une Release (`v1.0.0`), aucun ticket, aucune Pull Request.
- Environ 9 700 lignes de Swift : le paquet `KazCoeur` (règles, moteurs, coach, contenus, progression) et l'app SwiftUI.
- Contenus vérifiés dans les fichiers : 100 000 puzzles, 3 865 positions d'ouverture, 67 leçons, 14 finales, 16 ouvertures, 21 parties célèbres, 197 termes.

## Problèmes confirmés dans le code

| Problème | Conséquence | État |
|---|---|---|
| La restauration effaçait, enregistrait, puis insérait | progression perdue si le second enregistrement échouait | corrigé en 1.0.1 |
| Version, doublons et cohérence du fichier non contrôlés | données fausses acceptées | corrigé en 1.0.1 |
| Un nouveau champ du profil aurait rendu l'ancien illisible | profil remis à zéro sans le dire | corrigé en 1.0.1 |
| Base illisible : arrêt immédiat de l'app (`try!`) | app impossible à ouvrir | corrigé en 1.0.1 |
| Temps contrôlé toutes les 100 ms seulement | coup et incrément acceptés après la chute | corrigé en 1.0.1 |
| Pendule fondée sur l'heure de l'iPhone | un changement d'heure modifiait le temps restant | corrigé en 1.0.1 |
| Calculs du coach décomptés au joueur | temps perdu injustement | corrigé en 1.0.1 |
| Tous les coups repris : ancienne sauvegarde conservée | coups annulés de retour à la reprise | corrigé en 1.0.1 |
| Réponse tardive du coach après un retour dans l'app *(non signalé, trouvé pendant l'audit)* | un ancien coup pouvait être joué | corrigé en 1.0.1 |
| Import : liste des parties connues jamais mise à jour | doublons d'un même fichier ajoutés | corrigé en 1.0.1 |
| Import : comparaison sur les noms et les coups seulement | vraies parties distinctes fusionnées | corrigé en 1.0.1 |
| Import sur le fil principal, sans avancement ni annulation | app figée sur un gros fichier | corrigé en 1.0.1 |
| « La partie compte » affiché pour une position choisie | annonce fausse : elle ne comptait pas | corrigé en 1.0.1 |
| IPA de 192 Mo au lieu de 141 | copie inutile des modèles Maia | corrigé après la 1.0.0 |

## Points à surveiller

- Lancement : 4,3 à 4,8 s sur le simulateur de la CI, en version de débogage. Aucune mesure sur iPhone. Voir `PERFORMANCES.md`.
- Au démarrage, toutes les parties sont décodées sur le fil principal : sans effet aujourd'hui, à revoir pour un très gros historique.
- L'import depuis Lichess et Chess.com n'a pas pu être essayé contre les vrais serveurs : l'environnement de développement n'y a pas accès.
- Les tests sur iPhone reposent sur l'utilisateur (`TEST_IPHONE.md`).

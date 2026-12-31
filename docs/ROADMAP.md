# Feuille de route

Liste de travail du programme 2.0. États : **fait** (testé en CI ou sur simulateur), **en cours**, **à faire**, **reporté**, **bloqué**.
Seul l'utilisateur peut valider sur un iPhone : voir `TEST_IPHONE.md`.

## Phase 0 — Organisation
- [x] Audit du dépôt et du code (`AUDIT.md`)
- [x] Documentation de base
- [x] Pull Request n° 1 fusionnée dans `main` après une CI verte

## 1.0.1 — Fiabilité (validée en CI et sur simulateur, à confirmer sur iPhone)
- [x] Restauration en une transaction, copie de secours, retour en arrière
- [x] Pendule monotone, refus des coups tardifs, temps du coach neutralisé
- [x] Reprises de coups et sauvegarde automatique exactes
- [x] Import sans doublons, en arrière-plan, annulable, avec résumé
- [x] Règle unique de classement, annoncée avant la partie
- [x] Règles comparées à python-chess, positions bloquées
- [x] CI verte, captures relues, IPA livrée
- [ ] Import depuis les vrais serveurs Lichess et Chess.com (bloqué ici : à essayer sur l'iPhone)

## 1.1.0 — Performance et design
- [ ] Lancement mesuré et réduit sur simulateur (3,1 s) ; objectif de 2 s à vérifier sur iPhone
- [x] Trois profils de calcul, réglages avancés des moteurs
- [x] Audit visuel sur captures, petit et grand écran, clair, sombre, grand texte
- [x] Accueil adapté au niveau
- [x] Échiquier : menaces, flèches dessinées, couleurs, vitesse, mode concentration, mode gaucher
- [x] Rubrique « Confidentialité »

## 1.2.0 — Coach personnalisé
- [ ] *(écrit, à valider en CI)* Test de niveau adaptatif (10 à 25 exercices) avec indice de confiance
- [ ] *(écrit, à valider en CI)* Profil de 17 compétences, tiré de données réelles
- [ ] *(écrit, à valider en CI)* Erreurs récurrentes et rubrique « Mes erreurs »
- [ ] *(écrit, à valider en CI)* Explications à trois niveaux
- [ ] *(écrit, à valider en CI)* Séances de 5 à 60 minutes selon les faiblesses

## 1.3.0 — Université des échecs
- [ ] *(écrit, à valider en CI)* 97 leçons, dont 77 avec test de validation, et révision des leçons
- [ ] *(écrit, à valider en CI)* 30 ouvertures avec fiche, arbre, répertoire et réponses variées
- [ ] *(écrit, à valider en CI)* 28 finales : indices, positions variées, maîtrise
- [ ] *(écrit, à valider en CI)* 25 parties célèbres et « Trouve le coup »
- [ ] *(écrit, à valider en CI)* Statistiques avancées, rapport hebdomadaire et export PDF
- [ ] Quantités visées à terme (250 leçons, 1 500 exercices, 100 finales, 60 ouvertures, 100 parties, 400 termes) : par lots, sans remplissage
- Tables Syzygy : **reporté**, voir `SYZYGY.md`

## 1.4.0 — Écosystème Apple
- [ ] Notifications locales, widgets, activités en direct : seulement si l'IPA non signée reste installable
- [ ] iPad ; iCloud et Apple Watch à étudier (droits de signature nécessaires)

## 2.0.0 — Mon Coach
- [ ] Coach conversationnel local, chaque coup validé par les règles
- [ ] Reformulation par le modèle d'Apple, facultative, avec repli
- [ ] Services Lichess officiels, facultatifs

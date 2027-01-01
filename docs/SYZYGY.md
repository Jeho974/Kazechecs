# Tables Syzygy : étude

**État : reporté.** L'app n'affirme jamais qu'une finale est résolue exactement : ses verdicts viennent de Stockfish ou de positions théoriques connues.

## Ce qui est possible
- Stockfish 19 sait déjà lire ces tables (`SyzygyPath`). Le code est compilé dans l'app, sans fichier à lire.
- WDL donne gain, nulle ou perte ; DTZ, la distance au prochain coup de pion ou à la prochaine prise. Les deux tiennent compte de la règle des 50 coups : un gain trop long devient « gain annulé par les 50 coups ».
- Tailles publiées : 3 à 5 pièces, environ 1 Go ; 6 pièces, environ 150 Go. Seul le premier lot est envisageable sur un iPhone.

## Pourquoi c'est reporté
- 1 Go serait sept fois la taille actuelle de l'app.
- Aucune source officielle des fichiers n'est accessible depuis l'environnement de développement. Livrer une lecture jamais essayée sur de vrais fichiers serait une fausse promesse.
- Une consultation à distance demanderait le consentement de l'utilisateur et l'accord du service.

## Si le projet est repris
1. Import facultatif d'un dossier choisi par l'utilisateur, après contrôle de l'espace libre.
2. Vérification de chaque fichier avant de l'activer, suppression en un geste.
3. Mention « résultat exact » seulement si la position est couverte ; sinon, « évaluation de Stockfish ».
4. Tests sur des positions connues : gain, nulle, et gain annulé par les 50 coups.

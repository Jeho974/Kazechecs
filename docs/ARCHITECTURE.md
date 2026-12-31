# Architecture

```
Paquets/KazCoeur   paquet Swift, testé sans simulateur (macOS et Linux)
  ReglesEchecs     position 64 bits, coups légaux, notation, PGN, pendule, repérage des doublons
  CStockfish       sources officielles de Stockfish 19 et pont C
  Moteurs          Stockfish, Maia, adversaires
  Coach            qualité des coups, précision, motifs, explications
  Contenus         leçons, finales, ouvertures, parties, glossaire, puzzles (SQLite)
  Progression      Glicko-2, répétition espacée, séries, règle de classement
App/Sources        SwiftUI et SwiftData, cible iPhone
Scripts            réseaux, conversion de Maia, contenus, contrôle de l'IPA
```

## Choix structurants

- **Toute la logique testable est dans `KazCoeur`** ; l'app n'ajoute que l'affichage, l'enregistrement et l'enchaînement.
- **Données du joueur** : un seul modèle SwiftData (`Fiche` : genre, clé, date, JSON). Un champ facultatif s'ajoute sans migration.
- **Restauration** : contrôle complet (`Sauvegarde.controler`), copie de secours, puis un seul `save()` dans un contexte réservé. Le profil, stocké hors de la base, y attend d'être appliqué : une coupure entre les deux ne crée pas d'incohérence.
- **Pendule** : valeurs en secondes d'une horloge monotone. Le même instant sert à juger le coup et à mettre la pendule à jour. Une pendule enregistrée est toujours arrêtée.
- **Réponses asynchrones** : chaque contrôle porte un numéro, et la position est comparée avant d'appliquer une réponse.
- **Moteurs** : `Regie` ne lance qu'une recherche à la fois et donne la priorité à l'écran affiché. Voir `MOTEURS.md`.
- **Classement** : `NaturePartie` est la seule règle qui décide si une partie compte.

## Reconstruire l'app

Voir le [README](../README.md). La CI (`.github/workflows/ci.yml`) refait tout depuis les sources : conversion de Maia, contenus, tests, IPA, simulateur.

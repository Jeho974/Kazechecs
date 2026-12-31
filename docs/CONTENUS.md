# Contenus

| Contenu | Quantité | Origine | Contrôle |
|---|---|---|---|
| Puzzles | 100 000 | base publique Lichess (CC0) | échantillon de 1 200 rejoué par Stockfish à chaque CI |
| Positions d'ouverture nommées | 3 865 | chess-openings (CC0), noms traduits | tests |
| Leçons | 97, sur 6 niveaux, dont 77 avec test | textes originaux | chaque position et solution contrôlées par Stockfish |
| Finales jouables | 28 | textes originaux | idem |
| Ouvertures commentées | 30 | textes originaux | idem |
| Parties célèbres | 25 | coups du domaine public, commentaires originaux | coups légaux et résultat |
| « Trouve le coup » | 91 | tirés de ces parties | coup joué confirmé par Stockfish, profondeur 20 |
| Termes du glossaire | 243 | textes originaux | tests |

Les textes sources sont dans `Scripts/contenus` ; `compiler.py` produit les JSON embarqués et la CI vérifie qu'ils correspondent.

**Règle d'ajout** : aucun contenu de remplissage. Une position n'entre que si Stockfish confirme sa solution, et un texte que s'il explique un point précis.

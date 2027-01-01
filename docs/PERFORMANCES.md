# Performances

| Mesure | 1.0.0 (4) | 1.0.1 (5) | 1.1.0 (6) | 1.2.0 (7) | 1.3.0 (8) | 1.4.0 (9) | 2.0.0 (10) | Conditions |
|---|---|---|---|---|---|---|---|---|
| Lancement | 4,3 s en moyenne (2,9 à 7,1 s), 4,8 s sur une autre exécution | 4,3 s en moyenne (3,1 à 6,7 s) | de 3,1 à 4,8 s en moyenne selon l'exécution (4,8 s sur la version livrée) | 5,3 s en moyenne (4,5 à 6,4 s) | 4,1 s en moyenne (3,4 à 4,7 s) | 3,3 s en moyenne (3,0 à 3,6 s) | 3,4 s en moyenne (3,2 à 3,8 s) | simulateur iPhone 17 Pro Max, débogage, Mac partagé de la CI |
| Lecture des données au lancement | non mesurée | non mesurée | 0,05 s | 0,06 s | 0,05 s | 0,07 s | 0,05 s | même simulateur, app presque vide |
| Ouverture de 3 000 parties | non mesurée | non mesurée | 0,14 s | 0,16 s | 0,14 s | 0,18 s | 0,12 s | même simulateur |
| Stockfish, profil Équilibré | non mesuré | non mesuré | 1,09 million de nœuds par seconde, profondeur 24 en 4 s | non relevé | non relevé | non relevé | non relevé | même simulateur, 2 cœurs |
| Mémoire de l'app, moteur chargé | non mesurée | non mesurée | 309 Mo | non relevé | non relevé | non relevé | non relevé | même simulateur, débogage |
| Taille de l'IPA | 192 Mo publiés, 141 Mo sans la copie inutile des modèles | 141 Mo | 141 Mo | 141 Mo | 142 Mo | 142 Mo | 142 Mo | Release |

Ces lancements varient fortement selon la charge du Mac : ils servent à repérer une régression, pas à prédire l'iPhone.
Aucun gain de lancement n'est donc prouvé en 1.1.0.
**Aucune mesure sur iPhone à ce jour.** L'objectif est de moins de 2 s sur un iPhone récent ; Réglages › Moteurs affiche la durée du dernier lancement.

Profil de compétences sur 8 parties analysées : 1,3 s en tâche de fond (simulateur, débogage, 1.2.0).

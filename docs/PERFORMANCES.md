# Performances

| Mesure | 1.0.0 (4) | 1.0.1 (5) | 1.1.0 (6) | Conditions |
|---|---|---|---|---|
| Lancement | 4,3 s en moyenne (2,9 à 7,1 s), 4,8 s sur une autre exécution | 4,3 s en moyenne (3,1 à 6,7 s) | de 3,1 à 4,8 s en moyenne selon l'exécution (4,8 s sur la version livrée) | simulateur iPhone 17 Pro Max, débogage, Mac partagé de la CI |
| Lecture des données au lancement | non mesurée | non mesurée | 0,05 s | même simulateur, app presque vide |
| Ouverture de 3 000 parties | non mesurée | non mesurée | 0,14 s | même simulateur |
| Stockfish, profil Équilibré | non mesuré | non mesuré | 1,09 million de nœuds par seconde, profondeur 24 en 4 s | même simulateur, 2 cœurs |
| Mémoire de l'app, moteur chargé | non mesurée | non mesurée | 309 Mo | même simulateur, débogage |
| Taille de l'IPA | 192 Mo publiés, 141 Mo sans la copie inutile des modèles | 141 Mo | 141 Mo | Release |

Ces lancements varient fortement selon la charge du Mac : ils servent à repérer une régression, pas à prédire l'iPhone.
Aucun gain de lancement n'est donc prouvé en 1.1.0.
**Aucune mesure sur iPhone à ce jour.** L'objectif est de moins de 2 s sur un iPhone récent ; Réglages › Moteurs affiche la durée du dernier lancement.

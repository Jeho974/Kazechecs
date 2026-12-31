# Performances

| Mesure | 1.0.0 (4) | Conditions |
|---|---|---|
| Lancement | 4,3 s en moyenne (2,9 à 7,1 s), 4,8 s sur une autre exécution | simulateur iPhone 17 Pro Max, débogage, Mac partagé de la CI |
| Taille de l'IPA | 192 Mo publiés, 141 Mo sans la copie inutile des modèles | Release |

Ces lancements varient du simple au double selon la charge du Mac : ils servent à repérer une régression, pas à prédire l'iPhone.
**Aucune mesure sur iPhone à ce jour.** L'objectif est de moins de 2 s sur un iPhone récent.

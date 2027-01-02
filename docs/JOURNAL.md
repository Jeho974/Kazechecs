# Journal

Trois niveaux de vérification sont distingués : **CI** (macOS), **simulateur** et **iPhone** (à confirmer sur l’appareil).

## 31 décembre 2026 — Phase 0

- Sources officielles vérifiées (voir PLAN.md).
- `ReglesEchecs` écrit pour le projet : 14 séries perft exactes, dont la position initiale à la profondeur 5 et Kiwipete.
- Pont Stockfish 19 : mat, MultiPV, arrêts répétés, annulation, libération et redémarrage testés sous Linux.
- App minimale : échiquier complet et partie contre Stockfish.

## 31 décembre 2026 — Moteurs, contenus et interface (phases 1 à 6)

- Maia-3 5M et 23M convertis en Core ML 16 bits. Écart maximal avec PyTorch : 1,01 point de pourcentage (**CI**).
- Lc0 mesuré puis écarté, voir ESSAI_LC0.md.
- 67 leçons, 14 finales, 16 ouvertures, 21 parties célèbres, 197 termes. Chaque position et chaque solution contrôlées par Stockfish 19 (**CI**).
- 100 000 puzzles Lichess ; échantillon fixe de 1 200 puzzles rejoué par Stockfish, aucun désaccord (**CI**).
- 3 865 positions d'ouverture nommées en français.
- Interface : jouer, apprendre, puzzles, analyse, séance, progrès, réglages, sauvegarde, import.
- Parcours complets sur simulateur : partie contre Maia, bilan, leçon, puzzles, analyse, réglages, séance (**simulateur**). Ils ont révélé un plantage des couleurs dynamiques, corrigé et couvert par un test.
- Cent parties automatiques entre les adversaires, sans coup illégal ni blocage (**CI**).
- Écarts assumés : voir la section « Limites » de `docs/TEST_IPHONE.md`.

## 31 décembre 2026 — Audit et version 1.0.0 (phase 7)

- Captures relues écran par écran : échiquier trop petit, avantage matériel faux, modèle Maia mal affiché, bouton « Commencer » masqué, compteur coupé en très grand texte. Tous corrigés.
- Version 1.0.0 (4), commit `c2be30f` : 9 parcours sur 9 (**simulateur**), 60 tests des règles et moteurs, 9 tests des données, contenus et contrôles de l'IPA (**CI**).
- Thème de l'iPhone suivi en clair et en sombre, simulateur basculé par `simctl` : `XCUIDevice.appearance` est sans effet sous `xcodebuild` avec iOS 26.
- Lancement : 4,3 s en moyenne (2,9 à 7,1 s) sur le simulateur de la CI, version de débogage sur un Mac partagé. Objectif de 2 s **non atteint sur simulateur**, à mesurer sur l'**iPhone**. Aucun moteur n'est chargé au démarrage.
- Release `v1.0.0` publiée, IPA téléchargeable sans connexion. Elle pèse 192 Mo au lieu de 141 : la CI y a laissé une copie des modèles Maia sources, jamais lue par l'app. Corrigé pour les versions suivantes, et contrôlé sur chaque IPA.
- Premier essai réel : l'app s'ouvre et Maéva répond (**iPhone**, confirmé par l'utilisateur). Le reste de `docs/TEST_IPHONE.md` est à cocher.

## 31 décembre 2026 — Version 1.0.1 (5), fiabilité

- Audit du code : tous les problèmes signalés confirmés, plus deux découverts (voir AUDIT.md).
- Commit `fd3afd6` : 74 tests du cœur, 27 tests de l'app et 10 parcours d'interface réussis (**CI**, **simulateur**).
- Règles identiques à python-chess sur 900 positions (coups, notation, échec, mat, pat, matériel, perft) et 60 parties (**CI**).
- Captures relues une à une : rien de coupé. Défaut ancien relevé : une gaffe porte le signe « !! ». Prévu en 1.1.0.
- Reste à faire sur l'**iPhone** : mise à jour par-dessus la 1.0.0, restauration, fin de temps, import réel.

## 31 décembre 2026 — Version 1.1.0 (6), performances et présentation

- Commit `4095af1` : 28 tests de l'app et 12 parcours d'interface réussis (**simulateur**), règles, moteurs, contenus et IPA validés (**CI**).
- Captures relues : les dix défauts de `docs/AUDIT_VISUEL.md` ont disparu.
- L'étape « Petit iPhone » échouait avant de lancer l'app : Xcode ne voyait pas le simulateur tout juste créé. Elle précise maintenant la version d'iOS et ne réessaie que dans ce cas.
- Lancée pour de bon, elle a trouvé un vrai défaut : sur un iPhone SE, « Commencer » était caché sous l'écran « Nouvelle partie ». Le bouton est maintenant fixé en bas.
- Mesures dans `docs/PERFORMANCES.md`. Rien n'est encore mesuré sur l'**iPhone**.

## 1er janvier 2027 — Livraison de la 1.1.0

- Commit `f33cefc` : CI entièrement verte, dont le petit iPhone. Captures relues sur les deux tailles.
- IPA 1.1.0 (6) contrôlée : 141 Mo, non signée, SHA-256 `8c09b513…21e3`. Fusionnée dans `main` par la PR n° 2.

## 1er janvier 2027 — Version 1.2.0 (7), coach personnalisé

- Commit `5ba6753` : 33 tests de l'app et 14 parcours réussis (**simulateur**), CI entièrement verte. Fusionnée par la PR n° 3.
- Captures relues. Deux défauts corrigés en 1.3.0 : marge trop optimiste quand tout le test est raté, et « Avantage non converti », devenu « Avantage laissé échapper » car la partie pouvait être gagnée quand même.
- Lancement à 5,3 s en moyenne sur cette exécution, contre 2,8 s affichés par l'app elle-même. Écart dû au Mac partagé ou à la version : à surveiller, puis à mesurer sur l'**iPhone**.

## 1er janvier 2027 — Version 1.3.0 (8), université des échecs

- Commit `60ab87a` : 40 tests de l'app et 16 parcours réussis (**simulateur**), contenus vérifiés par Stockfish, CI entièrement verte. Fusionnée par la PR n° 4.
- Le compilateur d'Apple refusait une expression qui prenait six secondes ici : elle est découpée. Un contrôle local des expressions lentes évite de le découvrir en CI.
- Captures relues. Corrigé en 1.4.0 : colonnes des statistiques, « Janv. », « Finales » pris pour un défaut alors que c'était un point fort, captures prises trop tôt.
- Le lancement revient à 4,1 s en moyenne : la hausse de la 1.2.0 venait sans doute du Mac partagé.

## 1er janvier 2027 — Version 1.4.0 (9), rappels, raccourcis et iPad

- Commit `0729d78` : 44 tests de l'app, 17 parcours sur grand iPhone, petit iPhone, thème sombre et iPad 13 pouces (**simulateur**), CI entièrement verte. Fusionnée par la PR n° 5.
- Trois essais pour l'iPad, tous dus au test : la barre latérale contient des cellules et non des boutons, et le simulateur met jusqu'à 25 s à ouvrir un onglet la première fois, puis 4 s. Les autres simulateurs sont maintenant éteints avant lui.
- Captures relues. Corrigé en 1.4.0 : VoiceOver annonçait « 1 200 % » une fois l'objectif dépassé. Corrigé en 2.0.0 : deux lignes de Stockfish identiques pendant le calcul.
- À vérifier sur **iPhone** : la sonnerie des rappels, Siri et les raccourcis.

## 1er janvier 2027 — Version 2.0.0 (10), Mon Coach

- Commit `3639891` : 48 tests de l'app, 18 parcours sur grand iPhone, petit iPhone, thème sombre et iPad 13 pouces (**simulateur**), CI entièrement verte au premier passage. Fusionnée par la PR n° 6.
- Captures relues, « Mon Coach » compris, sur grand iPhone et sur iPad. Ses captures sur petit iPhone sont ajoutées après la livraison.
- Après la livraison, l'iPad s'est figé 30 s dans deux exécutions, pendant que l'outil de test lisait l'écran par l'accessibilité. Les piles relevées ensuite montrent le fil principal en attente de fichiers du système (descriptions d'icônes, images), pas dans le code de l'app. Cause probable : la machine de CI, déjà chargée par une demi-heure de tests iPhone. Le gel lui-même n'a pas été capturé.
- L'iPad a maintenant sa propre machine et trois passages par exécution. `FluiditeTests` mesure les blocages du fil principal sans cet outil. À confirmer sur un **iPad**, avec VoiceOver.
- Release v2.0.0 publiée le 2 janvier 2027. L'IPA publiée a été téléchargée et contrôlée : empreinte exacte, version 2.0.0 (10), non signée.
- Premier passage de sa CI en échec : deux tâches sans Mac disponible, et `testPlacement` bloqué à la question 2. « Suivant » s'est assombri au toucher sans déclencher son action. Aucune cause trouvée dans l'app, 14 passages réussis avant et un après, test inchangé. À traiter comme un bug s'il revient.
- La veille, sur `main` : `testEcransCharges` en échec parce qu'une notification d'iOS (« Ready for Apple Intelligence ») couvrait le bouton retour.

### Critères de validation finale

| Critère | État |
|---|---|
| Règles, pendules, sauvegarde et restauration, imports de fichiers | testés automatiquement |
| Moteurs, explications et contenus | contrôlés en CI, avec Stockfish |
| Aucune régression ni perte de progression connue | tests de non-régression réussis, **simulateur** |
| Navigation, thèmes, petit écran, iPad | parcours réussis et captures relues, **simulateur** |
| Compilation Release et IPA non signée | contrôlées à chaque version |
| Hors ligne | moteurs et contenus dans l'app ; à confirmer en mode avion sur **iPhone** |
| Accessibilité | libellés, grands textes et contrastes contrôlés ; VoiceOver à essayer sur **iPhone** |
| Imports Lichess et Chess.com en ligne | **non testés** : services injoignables depuis l'environnement de développement |
| Fluidité, chauffe, batterie, rappels, Siri, reformulation d'Apple | **à vérifier sur iPhone** |

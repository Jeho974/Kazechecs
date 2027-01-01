# Mon Coach

Trois couches, dans cet ordre :

1. **Règles et Stockfish.** Un coup cité est toujours légal ; une variante se rejoue sur l'échiquier. Une ligne illégale est écartée.
2. **Coach déterministe** (`Coach/Comprehension`, `Coach/Conversation`). La question est lue par mots clés, cases et coups légaux. La réponse est composée de faits : évaluation, échanges, motifs reconnus, progression du joueur. Sa source est toujours affichée.
3. **Reformulation facultative** par le modèle d'Apple, sur l'iPhone. Désactivée par défaut et proposée seulement si l'iPhone la permet. Une phrase qui cite un coup, une case ou un nombre absent des faits est jetée ; le texte d'origine reste consultable.

## Limites assumées
- Le coach ne tient pas une conversation libre. Hors de son domaine, il le dit et propose des questions.
- « Quelle est la menace ? » ne couvre que les menaces directes : mat en un coup ou gain de matériel.
- Sans motif reconnu, il dit que le coup améliore la position, sans inventer de raison.
- Avec peu de parties, il ne conclut ni sur un style ni sur un défaut.

## Contrôles
- Questions types, prises impossibles, fins de partie, absence de moteur : `ConversationTests`.
- Dix positions, plus de deux cents questions avec le vrai Stockfish : `ConversationMoteurTests`.

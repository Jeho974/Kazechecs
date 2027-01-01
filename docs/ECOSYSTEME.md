# Écosystème Apple : ce qui est inclus et ce qui ne l'est pas

L'IPA est livrée **sans signature** et re-signée à l'installation. Toute fonction qui demande un droit particulier peut empêcher cette installation. La règle est donc simple : l'IPA principale n'utilise aucun droit particulier et ne contient aucune extension.

| Fonction | Décision | Raison |
|---|---|---|
| Notifications locales | **incluses** (1.4.0) | aucun droit de signature nécessaire |
| Raccourcis et Siri | **inclus** (1.4.0) | App Intents placés dans l'app, sans extension |
| iPad, paysage, clavier | **inclus** (1.4.0) | même app |
| Widgets | reporté | extension séparée, à signer elle aussi ; pour lire la progression, elle a besoin d'un groupe d'apps |
| Activités en direct | reporté | affichées par la même extension que les widgets |
| iCloud | reporté | droit iCloud et conteneur liés à un compte développeur payant ; l'export de sauvegarde reste le moyen de changer d'iPhone |
| Apple Watch | reporté | app séparée, à signer et à installer avec celle de l'iPhone |

## Pour aller plus loin
Un essai de widget demanderait une IPA distincte, à installer seulement pour vérifier que l'outil de signature accepte une extension et un groupe d'apps. L'IPA principale n'en dépendrait pas. Cet essai ne peut se faire que sur l'iPhone de l'utilisateur.

## Rappels
Ils sont datés et refaits à chaque ouverture : une révision n'est annoncée que si elle est réellement due, un objectif que s'il n'est pas atteint. Douze jours sont préparés d'avance, soit 60 rappels au plus (iOS en garde 64).

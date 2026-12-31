#ifndef KAZECHECS_CSTOCKFISH_H
#define KAZECHECS_CSTOCKFISH_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct KEStockfish KEStockfish;

/// Une ligne d'analyse. Les chaînes ne sont valables que pendant l'appel.
typedef struct {
    int32_t     profondeur;
    int32_t     profondeurSelective;
    int32_t     rang;          // 1 = meilleure ligne (MultiPV)
    int32_t     centipions;    // du point de vue du camp au trait
    int32_t     mat;           // 0 si aucun ; positif : mat donné en n coups ; négatif : mat subi
    bool        estMat;
    int32_t     gain, nulle, perte;  // pour mille, camp au trait ; -1 si indisponible
    int32_t     borne;         // 0 exacte, 1 minorant, 2 majorant
    uint64_t    noeuds;
    uint64_t    noeudsParSeconde;
    uint64_t    tempsMs;
    const char* variante;      // coups UCI séparés par des espaces
} KEInfo;

typedef void (*KESurInfo)(void* contexte, const KEInfo* info);
typedef void (*KESurMeilleurCoup)(void* contexte, const char* coup, const char* reponse);

/// Crée le moteur et charge le réseau (fichier déjà vérifié par l'appelant). NULL en cas d'échec.
KEStockfish* ke_sf_creer(const char* cheminReseau);
/// Arrête la recherche, attend la fin des threads et libère la mémoire.
void ke_sf_detruire(KEStockfish* m);

/// Règle une option UCI. Attend la fin de la recherche en cours.
bool ke_sf_option(KEStockfish* m, const char* nom, const char* valeur);
/// Vide la table de hachage et l'historique.
void ke_sf_nouvelle_partie(KEStockfish* m);
/// `coups` : coups UCI séparés par des espaces (peut être vide). Faux si la position est refusée.
bool ke_sf_position(KEStockfish* m, const char* fen, const char* coups);

/// Lance une recherche. Une limite nulle est ignorée ; sans aucune limite, la recherche est infinie.
void ke_sf_chercher(KEStockfish* m, int32_t profondeur, uint64_t noeuds, int64_t millisecondes,
                    const char* coupsAutorises, void* contexte, KESurInfo surInfo, KESurMeilleurCoup surMeilleurCoup);
/// Demande l'arrêt ; le meilleur coup est tout de même annoncé. Utilisable depuis n'importe quel thread.
void ke_sf_arreter(KEStockfish* m);
/// Bloque jusqu'à la fin de la recherche.
void ke_sf_attendre(KEStockfish* m);

const char* ke_sf_version(void);
const char* ke_sf_reseau(void);

#ifdef __cplusplus
}
#endif
#endif

// Pont C entre KazÉchecs et la classe Stockfish::Engine. GPLv3 ou ultérieure, comme Stockfish.
#include "include/CStockfish.h"

#include <filesystem>
#include <memory>
#include <mutex>
#include <optional>
#include <sstream>
#include <string>
#include <vector>

#include "stockfish/attacks.h"
#include "stockfish/engine.h"
#include "stockfish/evaluate.h"
#include "stockfish/position.h"
#include "stockfish/tune.h"
#include "stockfish/uci.h"

using namespace Stockfish;

struct KEStockfish {
    Engine            moteur;
    void*             contexte         = nullptr;
    KESurInfo         surInfo          = nullptr;
    KESurMeilleurCoup surMeilleurCoup  = nullptr;
    KEStockfish() : moteur(std::nullopt) {}
};

namespace {
void lire_score(const Score& s, KEInfo& i) {
    s.visit([&](auto v) {
        using T = decltype(v);
        if constexpr (std::is_same_v<T, Score::Mate>) {
            i.estMat     = true;
            i.mat        = (v.plies > 0 ? v.plies + 1 : v.plies) / 2;
            i.centipions = v.plies > 0 ? 30000 : -30000;
        }
        else if constexpr (std::is_same_v<T, Score::Tablebase>)
            i.centipions = (v.win ? 20000 : -20000) - v.plies;
        else
            i.centipions = v.value;
    });
}

std::vector<std::string> decouper(const char* t) {
    std::vector<std::string> l;
    std::istringstream       f(t ? t : "");
    std::string              m;
    while (f >> m)
        l.push_back(m);
    return l;
}
}

extern "C" {

KEStockfish* ke_sf_creer(const char* cheminReseau) {
    static std::once_flag tables;
    std::call_once(tables, [] {
        Attacks::init();
        Position::init();
    });
    std::error_code e;
    if (!cheminReseau || !std::filesystem::is_regular_file(cheminReseau, e))
        return nullptr;

    auto  m = std::make_unique<KEStockfish>();
    auto* p = m.get();
    p->moteur.set_on_iter([](const auto&) {});
    p->moteur.set_on_start([] {});
    p->moteur.set_on_verify_network([](std::string_view) {});
    p->moteur.set_on_update_no_moves([p](const Engine::InfoShort& s) {
        KEInfo i{};
        i.profondeur = s.depth;
        i.rang       = 1;
        i.gain = i.nulle = i.perte = -1;
        i.variante                 = "";
        lire_score(s.score, i);
        if (p->surInfo)
            p->surInfo(p->contexte, &i);
    });
    p->moteur.set_on_update_full([p](const Engine::InfoFull& f) {
        KEInfo i{};
        i.profondeur          = f.depth;
        i.profondeurSelective = f.selDepth;
        i.rang                = int32_t(f.multiPV);
        i.noeuds              = f.nodes;
        i.noeudsParSeconde    = f.nps;
        i.tempsMs             = f.timeMs;
        i.borne               = f.bound.empty() ? 0 : f.bound == "lowerbound" ? 1 : 2;
        i.gain = i.nulle = i.perte = -1;
        lire_score(f.score, i);
        std::istringstream w{std::string(f.wdl)};
        w >> i.gain >> i.nulle >> i.perte;
        std::string pv(f.pv);
        i.variante = pv.c_str();
        if (p->surInfo)
            p->surInfo(p->contexte, &i);
    });
    p->moteur.set_on_bestmove([p](std::string_view c, std::string_view r) {
        std::string a(c), b(r);
        if (p->surMeilleurCoup)
            p->surMeilleurCoup(p->contexte, a.c_str(), b.c_str());
    });
    Tune::init(p->moteur.get_options());
    if (!ke_sf_option(p, "EvalFile", cheminReseau))
        return nullptr;
    return m.release();
}

void ke_sf_detruire(KEStockfish* m) {
    if (!m)
        return;
    m->moteur.stop();
    m->moteur.wait_for_search_finished();
    delete m;
}

bool ke_sf_option(KEStockfish* m, const char* nom, const char* valeur) {
    m->moteur.wait_for_search_finished();
    auto& o = m->moteur.get_options();
    if (!o.count(nom))
        return false;
    std::istringstream is(std::string("name ") + nom + " value " + valeur);
    o.setoption(is);
    return true;
}

void ke_sf_nouvelle_partie(KEStockfish* m) { m->moteur.search_clear(); }

bool ke_sf_position(KEStockfish* m, const char* fen, const char* coups) {
    m->moteur.wait_for_search_finished();
    return !m->moteur.set_position(fen, decouper(coups)).has_value();
}

void ke_sf_chercher(KEStockfish* m, int32_t profondeur, uint64_t noeuds, int64_t millisecondes,
                    const char* coupsAutorises, void* contexte, KESurInfo surInfo, KESurMeilleurCoup surMeilleurCoup) {
    m->moteur.wait_for_search_finished();
    m->contexte        = contexte;
    m->surInfo         = surInfo;
    m->surMeilleurCoup = surMeilleurCoup;
    Search::LimitsType l;
    l.startTime   = now();
    l.depth       = profondeur;
    l.nodes       = noeuds;
    l.movetime    = millisecondes;
    l.searchmoves = decouper(coupsAutorises);
    l.infinite    = profondeur == 0 && noeuds == 0 && millisecondes == 0;
    m->moteur.go(l);
}

void ke_sf_arreter(KEStockfish* m) { m->moteur.stop(); }
void ke_sf_attendre(KEStockfish* m) { m->moteur.wait_for_search_finished(); }

const char* ke_sf_version(void) { return "Stockfish 19"; }
const char* ke_sf_reseau(void) { return EvalFileDefaultName; }
}

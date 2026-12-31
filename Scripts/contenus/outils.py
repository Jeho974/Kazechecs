"""Petit langage d'écriture des leçons, et sélection reproductible de puzzles illustrant un thème."""
import hashlib, pathlib, sqlite3
import chess

RACINE = pathlib.Path(__file__).resolve().parents[2]
BASE = RACINE / "App/Ressources/Donnees/Puzzles.sqlite"
LETTRES = {"N": "C", "B": "F", "R": "T", "Q": "D", "K": "R"}


def san_fr(b, m):
    s = b.san(m)
    return "".join(LETTRES.get(c, c) for c in s) if not s.startswith("O") else s


def ligne_fr(b, coups):
    b, r = b.copy(), []
    for i, m in enumerate(coups):
        s = san_fr(b, m)
        r.append(f"{b.fullmove_number}. {s}" if b.turn else (f"{b.fullmove_number}… {s}" if i == 0 else s))
        b.push(m)
    return " ".join(r)


# --- Exercices -------------------------------------------------------------------------------------------------

def C(fen, consigne, solution, explication, acceptes=(), strategique=False):
    """Trouver un coup, ou une suite : les coups de rang pair sont ceux de l'élève."""
    b = chess.Board(fen)
    assert b.is_valid(), (fen, b.status())
    for u in solution.split():
        m = chess.Move.from_uci(u)
        assert m in b.legal_moves, (fen, u)
        b.push(m)
    e = dict(type="coup", fen=fen, consigne=consigne, solution=solution.split(), explication=explication)
    if acceptes:
        e["acceptes"] = list(acceptes)
    if strategique:
        e["strategique"] = True
    return e


def K(fen, consigne, controle, explication, cases=None):
    """Toucher des cases. `controle` décrit la réponse calculable par les règles ; voir `cases_attendues`."""
    c = sorted(cases.split() if cases else cases_attendues(fen, controle))
    assert c, (fen, controle)
    return dict(type="cases", fen=fen, consigne=consigne, cases=c, controle=controle, explication=explication)


def Q(consigne, choix, bonne, explication, fen=None, controle=None):
    e = dict(type="qcm", consigne=consigne, choix=choix, bonne=bonne, explication=explication)
    if fen:
        assert chess.Board(fen).is_valid(), fen
        e["fen"] = fen
    if controle:
        e["controle"] = controle
    return e


def J(fen, consigne, objectif, explication, coups=50):
    """Jouer la position contre le moteur : objectif `mat`, `gain`, `promotion` ou `nulle`."""
    assert chess.Board(fen).is_valid(), fen
    return dict(type="jouer", fen=fen, consigne=consigne, objectif=objectif, coupsMax=coups, explication=explication)


def cases_attendues(fen, controle):
    b = chess.Board(fen)
    genre, _, arg = controle.partition(":")
    if genre == "case":
        return arg.split(",")
    if genre == "coups":           # destinations légales de la pièce
        return sorted({chess.square_name(m.to_square) for m in b.legal_moves if m.from_square == chess.parse_square(arg)})
    if genre == "nonDefendues":    # pièces (hors roi) de la couleur donnée sans défenseur
        c = arg == "blanc"
        return [chess.square_name(s) for s, p in b.piece_map().items()
                if p.color == c and p.piece_type != chess.KING and not b.attackers(c, s)]
    if genre == "attaquants":      # pièces d'une couleur attaquant une case : attaquants:blanc,e5
        c, k = arg.split(",")
        return [chess.square_name(s) for s in b.attackers(c == "blanc", chess.parse_square(k))]
    if genre == "passes":
        c = arg == "blanc"
        r = []
        for s in b.pieces(chess.PAWN, c):
            f, k = chess.square_file(s), chess.square_rank(s)
            if not any(abs(chess.square_file(a) - f) <= 1 and (chess.square_rank(a) > k if c else chess.square_rank(a) < k)
                       for a in b.pieces(chess.PAWN, not c)):
                r.append(chess.square_name(s))
        return r
    if genre == "isoles":
        c = arg == "blanc"
        col = {chess.square_file(s) for s in b.pieces(chess.PAWN, c)}
        return [chess.square_name(s) for s in b.pieces(chess.PAWN, c) if not {chess.square_file(s) - 1, chess.square_file(s) + 1} & col]
    if genre == "clouees":
        c = arg == "blanc"
        return [chess.square_name(s) for s, p in b.piece_map().items() if p.color == c and p.piece_type != chess.KING and b.is_pinned(c, s)]
    raise ValueError(controle)


# --- Puzzles ---------------------------------------------------------------------------------------------------

_db = None
_pris = set()
_appels = []


def PZ(n, classement, themes, consigne, explication, filtre=None, longueur=None, sans=()):
    """Choisit `n` puzzles Lichess (CC0) du thème, dans un ordre stable, jamais deux fois le même."""
    global _db
    _appels.append((n, classement, themes, consigne, explication, filtre, longueur, sans))
    _db = _db or sqlite3.connect(BASE)
    themes = [themes] if isinstance(themes, str) else themes
    sql = "SELECT id, fen, coups, classement, n FROM puzzles p WHERE classement BETWEEN ? AND ?"
    for _ in themes:
        sql += " AND EXISTS (SELECT 1 FROM puzzle_themes t JOIN themes h ON h.n = t.theme WHERE t.puzzle = p.n AND h.nom = ?)"
    for _ in sans:
        sql += " AND NOT EXISTS (SELECT 1 FROM puzzle_themes t JOIN themes h ON h.n = t.theme WHERE t.puzzle = p.n AND h.nom = ?)"
    lignes = _db.execute(sql, (*classement, *themes, *sans)).fetchall()
    lignes.sort(key=lambda r: hashlib.blake2b(r[0].encode(), digest_size=8).digest())
    r = []
    for id_, fen, coups, cl, _ in lignes:
        coups = [chess.Move.from_uci(u) for u in coups.split()]
        if id_ in _pris or (longueur and (len(coups) // 2) not in longueur):
            continue
        b = chess.Board(fen)
        b.push(coups[0])
        s = coups[1:]
        if filtre and not filtre(b, s):
            continue
        _pris.add(id_)
        r.append((cl, dict(type="coup", fen=b.fen(), consigne=consigne.format(camp="Blancs" if b.turn else "Noirs"),
                           solution=[m.uci() for m in s], source=id_,
                           explication=explication.format(san=san_fr(b, s[0]), ligne=ligne_fr(b, s)))))
        if len(r) == n:
            break
    assert len(r) == n, f"{len(r)}/{n} puzzles pour {themes} {classement} : {consigne}"
    return [e for _, e in sorted(r, key=lambda x: x[0])]


def ajouter_tests(lecons, n=3):
    """Test de validation de chaque leçon : puzzles jamais vus, sur les mêmes thèmes. Les leçons sans puzzle réutilisent leurs exercices dans l'app."""
    for l in lecons:
        a = l.pop("_appels")
        if not a: continue
        r, i = [], 0
        while len(r) < n and i < 4 * len(a):
            x = a[i % len(a)]; i += 1
            # Un thème rare peut être épuisé : on passe au suivant.
            try: r += PZ(1, *x[1:])
            except AssertionError: pass
        if len(r) == n: l["test"] = r


def premiere(*types):
    """Le premier coup est joué par une pièce de ces types."""
    return lambda b, s: b.piece_type_at(s[0].from_square) in types


def tous(*f):
    return lambda b, s: all(g(b, s) for g in f)


def calme(b, s):
    return not b.is_capture(s[0]) and not b.gives_check(s[0])


def avant_poste(b, s):
    """Un cavalier va s'installer sur une case avancée, soutenue par un pion et qu'aucun pion adverse ne peut attaquer."""
    m, c = s[0], b.turn
    if b.piece_type_at(m.from_square) != chess.KNIGHT:
        return False
    f, r = chess.square_file(m.to_square), chess.square_rank(m.to_square)
    if r not in ((3, 4, 5) if c else (4, 3, 2)):
        return False
    if not any(b.piece_type_at(a) == chess.PAWN for a in b.attackers(c, m.to_square)):
        return False
    return not any(abs(chess.square_file(a) - f) == 1 and (chess.square_rank(a) > r if c else chess.square_rank(a) < r)
                   for a in b.pieces(chess.PAWN, not c))


def tour_colonne_ouverte(b, s):
    m = s[0]
    if b.piece_type_at(m.from_square) != chess.ROOK or not calme(b, s):
        return False
    f = chess.square_file(m.to_square)
    return f != chess.square_file(m.from_square) and not any(chess.square_file(p) == f for p in b.pieces(chess.PAWN, b.turn))


def septieme(b, s):
    m = s[0]
    return b.piece_type_at(m.from_square) == chess.ROOK and chess.square_rank(m.to_square) == (6 if b.turn else 1) and not b.gives_check(m)


def rupture(b, s):
    """Une poussée de pion non forcée qui attaque un pion adverse."""
    m = s[0]
    if b.piece_type_at(m.from_square) != chess.PAWN or not calme(b, s) or m.promotion:
        return False
    cibles = chess.BB_PAWN_ATTACKS[b.turn][m.to_square] & b.pieces_mask(chess.PAWN, not b.turn)
    return bool(cibles) and 2 <= chess.square_rank(m.to_square) <= 5 and len(b.piece_map()) >= 16


def sacrifice_fou_h7(b, s):
    m = s[0]
    return (b.piece_type_at(m.from_square) == chess.BISHOP and m.to_square == (chess.H7 if b.turn else chess.H2)
            and b.is_capture(m) and b.king(not b.turn) == (chess.G8 if b.turn else chess.G1)
            and s[1].to_square == m.to_square)


def sacrifice_qualite(b, s):
    m = s[0]
    p = b.piece_type_at(m.to_square)
    return (b.piece_type_at(m.from_square) == chess.ROOK and p in (chess.KNIGHT, chess.BISHOP) and not b.gives_check(m)
            and len(s) > 2 and s[1].to_square == m.to_square)


def surcharge(b, s):
    """Une prise détourne un défenseur qui avait une seconde tâche, exploitée au coup suivant."""
    if len(s) < 3 or s[1].to_square != s[0].to_square:
        return False
    d, k = s[1].from_square, s[2].to_square
    if b.piece_type_at(d) == chess.KING or k == s[0].to_square:
        return False
    return d in b.attackers(not b.turn, s[0].to_square) and d in b.attackers(not b.turn, k) and s[2].from_square != s[0].to_square


def roi_non_roque(b, s):
    return b.king(not b.turn) == (chess.E8 if b.turn else chess.E1)


def prend_piece(b, s):
    return b.piece_type_at(s[0].to_square) in (chess.KNIGHT, chess.BISHOP, chess.ROOK, chess.QUEEN)


def LECON(id, niveau, titre, objectif, explication, demo, exercices, erreur, recapitulatif, termes=()):
    fen, coups = demo
    b = chess.Board(fen) if fen else chess.Board()
    assert b.is_valid(), (id, fen, b.status())
    etapes = []
    for u, t in coups:
        faute = u.endswith("?")
        m = chess.Move.from_uci(u.rstrip("?"))
        assert m in b.legal_moves, (id, u, b.fen())
        b.push(m)
        etapes.append(dict(coup=m.uci(), texte=t, **({"faute": True} if faute else {})))
    plats = []
    for e in exercices:
        plats += e if isinstance(e, list) else [e]
    assert len(plats) >= 5, (id, len(plats))
    appels = list(_appels); _appels.clear()
    return dict(_appels=appels, id=id, niveau=niveau, titre=titre, objectif=objectif, explication=explication,
                demonstration=dict(fen=fen or chess.STARTING_FEN, etapes=etapes), exercices=plats,
                erreurFrequente=erreur, recapitulatif=recapitulatif, termes=list(termes))

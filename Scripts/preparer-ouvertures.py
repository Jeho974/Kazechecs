#!/usr/bin/env python3
"""Construit Ouvertures.sqlite (position → code ECO et nom français) depuis lichess-org/chess-openings (CC0).

Usage : preparer-ouvertures.py <dossier chess-openings> <sortie.sqlite>
"""
import collections, csv, io, pathlib, re, sqlite3, sys
import chess, chess.pgn

FAMILLES = {
 "Amsterdam Attack": "Attaque d'Amsterdam", "Anderssen's Opening": "Ouverture Anderssen", "Hungarian Opening": "Ouverture hongroise", "Global Opening": "Ouverture globale",
 "Creepy Crawly Formation": "Formation rampante", "Formation": "Formation", "Lasker Simul Special": "Spéciale de Lasker en simultanée", "Polish Opening": "Ouverture polonaise", "Saragossa Opening": "Ouverture de Saragosse",
 "Sodium Attack": "Attaque du sodium", "Valencia Opening": "Ouverture de Valence", "Van't Kruijs Opening": "Ouverture Van 't Kruijs", "Nimzo-Larsen Attack": "Attaque Nimzo-Larsen", "Modern Defense": "Défense moderne",
 "King's Indian Attack": "Attaque est-indienne", "English Opening": "Ouverture anglaise", "English Orangutan": "Orang-outan anglais", "Australian Defense": "Défense australienne", "English Defense": "Défense anglaise",
 "Kangaroo Defense": "Défense kangourou", "Montevideo Defense": "Défense de Montevideo", "Polish Defense": "Défense polonaise", "Pterodactyl Defense": "Défense ptérodactyle", "Queen's Pawn Game": "Partie du pion dame",
 "Slav Indian": "Slave indienne", "Zaire Defense": "Défense du Zaïre", "Old Indian Defense": "Vieille-indienne", "Rat Defense": "Défense du rat", "Indian Defense": "Défense indienne", "Amazon Attack": "Attaque de l'Amazone",
 "Basque Opening": "Ouverture basque", "Canard Opening": "Ouverture Canard", "Paleface Attack": "Attaque du visage pâle", "Marienbad System": "Système de Marienbad", "Pseudo Queen's Indian Defense": "Pseudo-ouest-indienne",
 "East Indian Defense": "Défense est-indienne symétrique", "London System": "Système de Londres", "Mexican Defense": "Défense mexicaine", "Queen's Indian Accelerated": "Ouest-indienne accélérée", "Vulture Defense": "Défense du vautour",
 "Dutch Defense": "Défense hollandaise", "Fried Fox Defense": "Défense du renard frit", "Hippopotamus Defense": "Défense hippopotame", "King's Pawn Game": "Partie du pion roi", "Lemming Defense": "Défense du lemming",
 "Lion Defense": "Défense du lion", "St. George Defense": "Défense Saint-Georges", "Scandinavian Defense": "Défense scandinave", "Czech Defense": "Défense tchèque", "Sicilian Defense": "Défense sicilienne", "French Defense": "Défense française",
 "Bongcloud Attack": "Attaque Bongcloud", "Center Game": "Partie du centre", "King's Pawn Opening": "Ouverture du pion roi", "Portuguese Opening": "Ouverture portugaise", "Danish Gambit": "Gambit danois", "Bishop's Opening": "Partie du fou",
 "Vienna Gambit": "Gambit viennois", "Vienna Game": "Partie viennoise", "King's Gambit": "Gambit du roi", "Elephant Gambit": "Gambit éléphant", "King's Knight Opening": "Ouverture du cavalier roi", "Latvian Gambit": "Gambit letton",
 "Petrov's Defense": "Défense russe", "Dresden Opening": "Ouverture de Dresde", "Irish Gambit": "Gambit irlandais", "Scotch Game": "Partie écossaise", "Three Knights Opening": "Partie des trois cavaliers", "Four Knights Game": "Partie des quatre cavaliers",
 "Italian Game": "Partie italienne", "Ruy Lopez": "Partie espagnole", "Queen's Gambit": "Gambit dame", "Slav Defense": "Défense slave", "Semi-Slav Defense": "Défense semi-slave", "Catalan Opening": "Ouverture catalane",
 "Blumenfeld Countergambit": "Contre-gambit Blumenfeld", "Bogo-Indian Defense": "Défense bogo-indienne", "Queen's Indian Defense": "Défense ouest-indienne", "Nimzo-Indian Defense": "Défense nimzo-indienne", "King's Indian Defense": "Défense est-indienne",
 "Queen's Pawn": "Pion dame",
}
GENRES = {"Variation": "variante", "Variations": "variantes", "Gambit": "gambit", "Defense": "défense", "Attack": "attaque", "Line": "ligne", "System": "système", "Countergambit": "contre-gambit", "Formation": "formation",
 "Counterattack": "contre-attaque", "Opening": "ouverture", "Trap": "piège", "Bind": "étau", "Fianchetto": "fianchetto", "Game": "partie", "Sacrifice": "sacrifice", "Accepted": "accepté", "Declined": "refusé"}
FEMININ = {"variante", "variantes", "défense", "attaque", "ligne", "formation", "contre-attaque", "ouverture", "partie"}
# Compléments invariables, et adjectifs (masculin, féminin).
COMPLEMENTS = {"Exchange": "d'échange", "Advance": "d'avance", "Aachen": "d'Aix-la-Chapelle", "Amsterdam": "d'Amsterdam", "Berlin": "de Berlin", "Belgrade": "de Belgrade", "Birmingham": "de Birmingham", "Breslau": "de Breslau",
 "Brussels": "de Bruxelles", "Budapest": "de Budapest", "Cologne": "de Cologne", "Copenhagen": "de Copenhague", "Cracow": "de Cracovie", "Dresden": "de Dresde", "Edinburgh": "d'Édimbourg", "Frankfurt": "de Francfort", "Hastings": "de Hastings",
 "Kiel": "de Kiel", "Leningrad": "de Léningrad", "Linares": "de Linares", "Lisbon": "de Lisbonne", "London": "de Londres", "Manhattan": "de Manhattan", "Mannheim": "de Mannheim", "Melbourne": "de Melbourne", "Meran": "de Merano",
 "Moscow": "de Moscou", "Munich": "de Munich", "Paris": "de Paris", "Prague": "de Prague", "Riga": "de Riga", "Rio de Janeiro": "de Rio de Janeiro", "Scheveningen": "de Scheveningue", "Seville": "de Séville", "Stockholm": "de Stockholm",
 "Venice": "de Venise", "Vienna": "de Vienne", "Warsaw": "de Varsovie", "Wiesbaden": "de Wiesbaden", "Yerevan": "d'Erevan", "Zagreb": "de Zagreb", "Zurich": "de Zurich", "New York": "de New York", "Buenos Aires": "de Buenos Aires",
 "Mar del Plata": "de Mar del Plata", "San Francisco": "de San Francisco", "Santa Maria": "de Santa Maria", "Carlsbad": "de Carlsbad", "Cambridge Springs": "de Cambridge Springs", "Arkhangelsk": "d'Arkhangelsk", "Neo-Arkhangelsk": "néo-Arkhangelsk",
 "Novosibirsk": "de Novossibirsk", "Chelyabinsk": "de Tcheliabinsk", "Tashkent": "de Tachkent", "Voronezh": "de Voronej", "Chicago": "de Chicago", "Portland": "de Portland", "Portsmouth": "de Portsmouth", "Oxford": "d'Oxford", "Barmen": "de Barmen",
 "Tübingen": "de Tübingen", "Nürnberg": "de Nuremberg", "Düsseldorf": "de Düsseldorf", "Goteborg": "de Göteborg", "Dragon": "du dragon", "Lion's Jaw": "de la gueule du lion", "Hedgehog": "du hérisson", "Stonewall": "du mur de pierre",
 "Four Pawns": "des quatre pions", "Three Pawns": "des trois pions", "Two Knights": "des deux cavaliers", "Three Knights": "des trois cavaliers", "Four Knights": "des quatre cavaliers", "Six Pawns": "des six pions", "Bishop's": "du fou", "Bishop": "du fou",
 "King's Knight": "du cavalier roi", "Queen's Knight": "du cavalier dame", "King's": "du roi", "Queen's": "de la dame", "King's Fianchetto": "du fianchetto roi", "Queen's Fianchetto": "du fianchetto dame", "King's Pawn": "du pion roi", "Queen's Pawn": "du pion dame",
 "Fianchetto": "du fianchetto", "Double Fianchetto": "du double fianchetto", "Wing": "de l'aile", "Central": "du centre", "Center": "du centre", "Bayonet": "à la baïonnette", "Noah's Ark": "de l'arche de Noé", "Poisoned Pawn": "du pion empoisonné",
 "Pin": "du clouage", "Fishing Pole": "de la canne à pêche", "Lizard": "du lézard", "Monkey's Bum": "du singe", "Snake": "du serpent", "Spike": "de la pointe", "Elephant": "de l'éléphant", "Halloween": "d'Halloween", "Frankenstein-Dracula": "Frankenstein-Dracula",
 "Fool's Mate": "du mat du sot", "Fried Liver": "du foie frit", "Fegatello": "Fegatello", "Desperado": "du desperado", "Marienbad": "de Marienbad", "Crocodile": "du crocodile", "Falcon": "du faucon", "Cobra": "du cobra", "Scorpion": "du scorpion",
 "Porcupine": "du porc-épic", "Mosquito": "du moustique", "Mongoose": "de la mangouste", "Chameleon": "du caméléon", "Penguin": "du pingouin", "Walrus": "du morse", "Squirrel": "de l'écureuil", "Beefeater": "Beefeater", "Unicorn": "de la licorne",
 "Mustang": "du mustang", "Lobster": "du homard", "Crab": "du crabe", "Clam": "de la palourde", "Tortoise": "de la tortue", "Giraffe": "de la girafe", "Gibbon": "du gibbon", "Pterodactyl": "du ptérodactyle", "Kingside": "de l'aile roi", "Queenside": "de l'aile dame",
 "Correspondence": "par correspondance", "Main": "principale", "Retreat": "du repli", "Castling": "du roque", "Knight": "du cavalier", "Fingerslip": "du doigt qui glisse", "Sea-Cadet Mate": "du mat de l'élève officier", "Cheese": "du fromage", "Delayed Exchange": "d'échange retardé", "Double": "double"}
ADJECTIFS = {"Classical": ("classique",) * 2, "Modern": ("moderne",) * 2, "Closed": ("fermé", "fermée"), "Open": ("ouvert", "ouverte"), "Old": ("ancien", "ancienne"), "Accelerated": ("accéléré", "accélérée"), "Hyperaccelerated": ("hyperaccéléré", "hyperaccélérée"),
 "Symmetrical": ("symétrique",) * 2, "Symmetric": ("symétrique",) * 2, "Ultra-Symmetrical": ("ultrasymétrique",) * 2, "Orthodox": ("orthodoxe",) * 2, "Neo-Orthodox": ("néo-orthodoxe",) * 2, "Normal": ("normal", "normale"), "Traditional": ("traditionnel", "traditionnelle"),
 "Standard": ("standard",) * 2, "Quiet": ("calme",) * 2, "Positional": ("positionnel", "positionnelle"), "Dynamic": ("dynamique",) * 2, "Flexible": ("souple",) * 2, "Fluid": ("fluide",) * 2, "Extended": ("étendu", "étendue"), "Early": ("précoce",) * 2,
 "Improved": ("amélioré", "améliorée"), "Deferred": ("différé", "différée"), "Delayed": ("retardé", "retardée"), "Reversed": ("inversé", "inversée"), "Inverted": ("inversé", "inversée"), "Hybrid": ("hybride",) * 2, "Defensive": ("défensif", "défensive"),
 "Austrian": ("autrichien", "autrichienne"), "Australian": ("australien", "australienne"), "American": ("américain", "américaine"), "Argentine": ("argentin", "argentine"), "Argentinian": ("argentin", "argentine"), "Armenian": ("arménien", "arménienne"), "Bavarian": ("bavarois", "bavaroise"),
 "Bulgarian": ("bulgare",) * 2, "Catalan": ("catalan", "catalane"), "Chinese": ("chinois", "chinoise"), "Czech": ("tchèque",) * 2, "Danish": ("danois", "danoise"), "Dutch": ("hollandais", "hollandaise"), "English": ("anglais", "anglaise"), "Finnish": ("finlandais", "finlandaise"),
 "French": ("français", "française"), "German": ("allemand", "allemande"), "Hungarian": ("hongrois", "hongroise"), "Icelandic": ("islandais", "islandaise"), "Indian": ("indien", "indienne"), "Irish": ("irlandais", "irlandaise"), "Italian": ("italien", "italienne"),
 "Lithuanian": ("lituanien", "lituanienne"), "Maltese": ("maltais", "maltaise"), "Mediterranean": ("méditerranéen", "méditerranéenne"), "Mexican": ("mexicain", "mexicaine"), "Norwegian": ("norvégien", "norvégienne"), "Polish": ("polonais", "polonaise"), "Portuguese": ("portugais", "portugaise"),
 "Romanian": ("roumain", "roumaine"), "Russian": ("russe",) * 2, "Scandinavian": ("scandinave",) * 2, "Scotch": ("écossais", "écossaise"), "Sicilian": ("sicilien", "sicilienne"), "Slav": ("slave",) * 2, "Semi-Slav": ("semi-slave",) * 2, "Spanish": ("espagnol", "espagnole"),
 "Swedish": ("suédois", "suédoise"), "Swiss": ("suisse",) * 2, "Ukrainian": ("ukrainien", "ukrainienne"), "Viennese": ("viennois", "viennoise"), "Yugoslav": ("yougoslave",) * 2, "Westphalian": ("westphalien", "westphalienne"), "Siberian": ("sibérien", "sibérienne"),
 "Kazakh": ("kazakh", "kazakhe"), "Basque": ("basque",) * 2, "Baltic": ("balte",) * 2, "Eastern": ("oriental", "orientale"), "Western": ("occidental", "occidentale"), "Belgian": ("belge",) * 2, "Anglo-Indian": ("anglo-indien", "anglo-indienne"), "Anglo-Slav": ("anglo-slave",) * 2,
 "Anglo-Dutch": ("anglo-hollandais", "anglo-hollandaise"), "Anglo-Scandinavian": ("anglo-scandinave",) * 2, "Semi-Classical": ("semi-classique",) * 2, "Neo-Classical": ("néo-classique",) * 2, "Neo-Modern": ("néo-moderne",) * 2, "Primitive": ("primitif", "primitive"),
 "Drunken": ("ivre",) * 2, "Long": ("long", "longue"), "Short": ("court", "courte"), "Compromised": ("compromis", "compromise"), "Rare": ("rare",) * 2, "Wild": ("sauvage",) * 2}
ENTIERS = {"Grand Prix Attack": "attaque Grand Prix", "Max Lange Attack": "attaque Max Lange", "Max Lange Defense": "défense Max Lange", "Berlin Wall Defense": "mur de Berlin", "Two Knights": "deux cavaliers", "Three Knights": "trois cavaliers", "Advance": "variante d'avance",
 "Classical Main Line": "ligne principale classique", "Panno Main Line": "ligne principale Panno", "Two Pawns Attack": "attaque des deux pions", "King's Indian Attack": "attaque est-indienne", "King's Indian Variation": "variante est-indienne", "Queen's Indian Variation": "variante ouest-indienne",
 "Modern Exchange Variation": "variante d'échange moderne", "Old Sicilian": "ancienne sicilienne", "Fool's Mate": "mat du sot", "Sea-Cadet Mate": "mat de Légal", "Original Marshall Attack": "attaque Marshall originale", "Delayed Exchange": "échange retardé", "Central Exchange": "échange au centre",
 "Hedgehog": "hérisson", "Pseudo-Scandinavian": "pseudo-scandinave", "Neo-Catalan": "néo-catalane", "Accelerated Gurgenidze": "Gurgenidze accélérée", "Reversed Grünfeld": "Grünfeld inversée", "Reversed Alekhine": "Alekhine inversée", "Reversed Scandinavian": "scandinave inversée",
 "Reversed French": "française inversée", "Reversed Spanish": "espagnole inversée", "Reversed Tarrasch": "Tarrasch inversée", "Bishop's Attack": "attaque du fou", "Queen's Knight": "cavalier dame", "Immediate Fianchetto": "fianchetto immédiat", "Poisoned Pawn Accepted": "pion empoisonné accepté", "Main Line": "ligne principale", "Closed": "fermée", "Open": "ouverte", "Open Sicilian": "sicilienne ouverte", "Accepted": "accepté", "Declined": "refusé", "Giuoco Pianissimo": "Giuoco Pianissimo", "Giuoco Piano": "Giuoco Piano", "Morphy Defense": "défense Morphy",
 "Accelerated Dragon": "dragon accéléré", "Hyperaccelerated Dragon": "dragon hyperaccéléré", "Dragon Variation": "variante du dragon", "Chinese Dragon": "dragon chinois", "Yugoslav Attack": "attaque yougoslave", "Benoni Defense": "défense Benoni", "Modern Benoni": "Benoni moderne",
 "Old Benoni": "ancienne Benoni", "Maróczy Bind": "étau de Maróczy", "Berlin Wall": "mur de Berlin", "Rio Gambit Accepted": "gambit de Rio accepté", "Center Attack": "attaque au centre", "Two Knights Defense": "défense des deux cavaliers", "Vienna Gambit": "gambit viennois",
 "Old Main Line": "ancienne ligne principale", "New Main Line": "nouvelle ligne principale", "Modern Main Line": "ligne principale moderne", "Transpositional Variation": "variante de transposition", "Double Fianchetto": "double fianchetto", "Sideline": "variante secondaire", "Fianchetto": "fianchetto",
 "Queen's Gambit": "gambit dame", "King's Gambit": "gambit du roi", "Reversed Sicilian": "sicilienne inversée", "Symmetrical": "symétrique", "Classical": "classique", "Exchange": "échange", "Normal": "variante normale", "Refutation": "réfutation", "Central": "centrale", "Eastern": "orientale", "Western": "occidentale"}
LETTRES = {"N": "C", "B": "F", "R": "T", "Q": "D", "K": "R"}
# Mots anglais restants : le segment est alors abandonné, plutôt qu'affiché en anglais.
ANGLAIS = set("""Aged Alien Apocalypse Arctic Banker Battery Beach Beginner's Big Black Bouncing Brick Bryan Cave Cavalry Check Claw Columpio Connection Cook Corkscrew Cormorant Counterthrust Defenses Development Deviations Dodo Dog Doll Dream Drill Duck Edge Elbow Endgame Extension
 First Flank Folly Forcing Forgotten Fort Four Fried Full Fully Goblin Grab Grand Great Hammer Hawk Hay Head Hillbilly Holding Hook Horny Hunt Immediate Inner Intermezzo Invitation Kiddie Kingfisher Knights Lesser Lion Lion's Liver Mad Mafia Martian Mate Max Meadow Millennium Monster Move Name
 Netherlands Oldtimer Omega Offer Order Original Outflank Pawn Pawns Plan Pole Potato Prickly Provincial Push Queen Raptor Rat Return Rooks Rotary Second Semi Sharp Shuffle Shy Simul Slow Small Snail Special Storm Storming Swap Symmetry The Thunderbunny Toilet Transfer Tumbleweed Two Three Six Unpin Walk Wall Wasp Wayward Whale Whip Wimpy Wind Winter Woodchuck
 Woozle Young and with Blockade Break Center Crawly England Game Gent Godiva Kitchener Jaw Bum Break Double Exchange Advance Old New Main Line Early Reversed Anti-Fried Sacrifice Trap Bind Attack Gambit Variation Defense System Countergambit Accepted Declined Deferred Delayed Opening Formation Counterattack Queen's King's Knight's Bishop's Knight Bishop King Ultra-Delayed West
 Hippopotamus Swedes Stormy Pass Neo-Mongoloid""".split())
abandons = collections.Counter()


def coup(s):
    return re.sub(r"\b([NBRQK])(?=[a-h1-8x][a-h1-8x]?[1-8]?)", lambda m: LETTRES[m[1]], s)


def segment(s):
    s = s.strip().replace("’", "'")
    if s in ENTIERS: return ENTIERS[s]
    if re.fullmatch(r"(\d+\.+\s?)?[NBRQKa-h][a-h1-8x+=O\-NBRQ]*", s) and re.search(r"\d", s): return coup(s)
    m = re.fullmatch(r"with (.+)", s)
    if m and re.search(r"\d", m[1]) and " " not in m[1]: return "avec " + coup(m[1])
    mots, genre, suffixe = s.split(" "), None, ""
    if mots[-1] in ("Accepted", "Declined", "Deferred", "Reversed", "Delayed") and len(mots) > 1:
        suffixe = {"Accepted": "accepté", "Declined": "refusé", "Deferred": "différé", "Reversed": "inversé", "Delayed": "retardé"}[mots.pop()]
    if mots[-1] in GENRES and len(mots) > 1: genre = GENRES[mots.pop()]
    reste = " ".join(mots)
    fem = genre in FEMININ
    if suffixe and fem: suffixe += "e"
    if re.fullmatch(r"(\d+\.+\s?)?[NBRQKa-h]?[a-h1-8x]*[a-h][1-8]\+?", reste): reste = coup(reste)
    elif reste in COMPLEMENTS and genre: reste = COMPLEMENTS[reste]
    elif reste in ADJECTIFS: reste = ADJECTIFS[reste][fem or genre is None]
    elif mots[0] in ADJECTIFS and len(mots) > 1 and genre:
        fin = " ".join(mots[1:])
        if any(w in ANGLAIS for w in mots[1:]): return None
        reste = f"{COMPLEMENTS.get(fin, fin)} {ADJECTIFS[mots[0]][fem]}"
    else:
        reste = re.sub(r"('s?)$", "", reste) if genre else reste
        if any(w in ANGLAIS or w.rstrip("'s") in ANGLAIS for w in reste.split()): return None
        if any(w in ADJECTIFS or w in ("Wing", "Refutation") or re.search(r"-(English|Indian|Polish|Spanish|Austrian|Sicilian|Lithuanian)$", w) for w in reste.split()): return None
    return " ".join(x for x in (genre, reste, suffixe) if x)


def famille(f):
    base, _, avec = f.partition(", ")
    suffixe = ""
    for a, b in ((" Accepted", " accepté"), (" Declined", " refusé")):
        if base.endswith(a): base, suffixe = base[:-len(a)], b
    if base in FAMILLES: r = FAMILLES[base]
    else:
        *n, g = base.split(" ")
        assert g in GENRES, f
        r = f"{GENRES[g].capitalize()} {' '.join(n)}"
    if suffixe and r.split()[0] in ("Partie", "Défense"): suffixe += "e"
    r += suffixe
    x = [segment(p) for p in avec.split(", ")] if avec else []
    return ", ".join([r] + [p for p in x if p])


def traduire(nom):
    f, _, v = nom.partition(": ")
    segs = []
    for s in v.split(", ") if v else []:
        t = segment(s)
        if t is None:
            abandons[s] += 1
            break
        segs.append(t)
    return famille(f) + (" : " + ", ".join(segs) if segs else "")


def main():
    lignes = {}
    for f in "abcde":
        for r in csv.DictReader(open(pathlib.Path(sys.argv[1]) / f"{f}.tsv", encoding="utf-8"), delimiter="\t"):
            b = chess.pgn.read_game(io.StringIO(r["pgn"])).end().board()
            nom = re.sub(r"\bNeo-", "Néo-", traduire(r["name"]))
            lignes[b.epd()] = (r["eco"], nom, b.ply())
    sortie = pathlib.Path(sys.argv[2]); sortie.unlink(missing_ok=True)
    d = sqlite3.connect(sortie)
    d.execute("PRAGMA page_size=4096")
    d.execute("CREATE TABLE ouvertures(epd TEXT PRIMARY KEY, eco TEXT NOT NULL, nom TEXT NOT NULL, demi_coups INTEGER NOT NULL) WITHOUT ROWID")
    d.executemany("INSERT INTO ouvertures VALUES(?,?,?,?)", sorted((k, *v) for k, v in lignes.items()))
    d.commit(); d.execute("VACUUM"); d.close()
    print(len(lignes), "positions ;", sum(abandons.values()), "précisions laissées de côté faute de traduction")
    if len(sys.argv) > 3: print("; ".join(k for k, _ in abandons.most_common())); print("\n".join(sorted({v[1] for v in lignes.values()})[::int(sys.argv[3])]))


if __name__ == "__main__": main()

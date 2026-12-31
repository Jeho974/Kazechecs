#!/usr/bin/env python3
"""Sélectionne environ 100 000 puzzles de la base publique Lichess (CC0) et les range dans SQLite.

Usage : preparer-puzzles.py <lichess_db_puzzle.csv.zst> <Puzzles.sqlite>
Dépendance : zstandard. Source : https://database.lichess.org/#puzzles

La sélection est reproductible : à fichier source identique, sortie identique. L'empreinte de la source est
enregistrée dans la table `source`.
"""
import collections, hashlib, io, pathlib, sqlite3, sys
import zstandard

TOTAL, LARGEUR = 100_000, 100
IGNORES = {"short", "long", "veryLong", "oneMove", "master", "masterVsMaster", "superGM"}
MINIMUM_PAR_THEME = 40          # par tranche de 100 points, si la base en contient assez

source, cible = map(pathlib.Path, sys.argv[1:3])
empreinte = hashlib.sha256()
with open(source, "rb") as f:
    while b := f.read(1 << 22):
        empreinte.update(b)

tranches = collections.defaultdict(list)
total = 0
with open(source, "rb") as f:
    texte = io.TextIOWrapper(io.BufferedReader(zstandard.ZstdDecompressor().stream_reader(f), 1 << 20), encoding="utf-8")
    next(texte)
    for ligne in texte:
        total += 1
        c = ligne.rstrip("\n").split(",")
        classement, deviation, popularite, parties = int(c[3]), int(c[4]), int(c[5]), int(c[6])
        # Qualité : classement stable, votes très positifs, assez de tentatives (moins exigeant aux extrêmes, plus rares).
        rare = classement < 700 or classement >= 2400
        if deviation > (95 if rare else 85) or popularite < (85 if rare else 90) or parties < (200 if rare else 1000):
            continue
        if len(c[2].split()) > 14:
            continue
        ordre = hashlib.blake2b(c[0].encode(), digest_size=8).digest()
        tranches[classement // LARGEUR].append((ordre, c[0], c[1], c[2], classement, popularite, c[7]))

# Répartition égale entre tranches ; ce qu'une tranche ne peut fournir est redistribué.
reste, quotas, ouvertes = TOTAL, {t: 0 for t in tranches}, set(tranches)
while reste > 0 and ouvertes:
    part = max(1, reste // len(ouvertes))
    for t in sorted(ouvertes):
        n = min(part, len(tranches[t]) - quotas[t], reste)
        quotas[t] += n
        reste -= n
        if quotas[t] == len(tranches[t]):
            ouvertes.discard(t)

choisis = []
for t, l in sorted(tranches.items()):
    l.sort()
    pris, compte = set(), collections.Counter()
    for i, p in enumerate(l):       # d'abord assurer la variété des thèmes
        if len(pris) >= quotas[t]:
            break
        th = [x for x in p[6].split() if x not in IGNORES]
        if any(compte[x] < MINIMUM_PAR_THEME for x in th):
            pris.add(i)
            compte.update(th)
    for i in range(len(l)):
        if len(pris) >= quotas[t]:
            break
        pris.add(i)
    choisis += [l[i] for i in pris]
choisis.sort(key=lambda p: (p[4], p[0]))

cible.unlink(missing_ok=True)
db = sqlite3.connect(cible)
db.executescript("""
PRAGMA page_size = 4096;
CREATE TABLE puzzles (n INTEGER PRIMARY KEY, id TEXT NOT NULL, fen TEXT NOT NULL, coups TEXT NOT NULL,
                      classement INTEGER NOT NULL, popularite INTEGER NOT NULL);
CREATE TABLE themes (n INTEGER PRIMARY KEY, nom TEXT NOT NULL UNIQUE, nombre INTEGER NOT NULL);
CREATE TABLE puzzle_themes (theme INTEGER NOT NULL, puzzle INTEGER NOT NULL, PRIMARY KEY (theme, puzzle)) WITHOUT ROWID;
CREATE TABLE source (cle TEXT PRIMARY KEY, valeur TEXT NOT NULL);
""")
comptes = collections.Counter(x for p in choisis for x in p[6].split() if x not in IGNORES)
numeros = {x: i + 1 for i, x in enumerate(sorted(comptes))}
db.executemany("INSERT INTO themes VALUES (?, ?, ?)", [(numeros[x], x, comptes[x]) for x in sorted(comptes)])
db.executemany("INSERT INTO puzzles VALUES (?, ?, ?, ?, ?, ?)",
               [(i + 1, p[1], p[2], p[3], p[4], p[5]) for i, p in enumerate(choisis)])
db.executemany("INSERT INTO puzzle_themes VALUES (?, ?)",
               sorted((numeros[x], i + 1) for i, p in enumerate(choisis) for x in p[6].split() if x in numeros))
db.executemany("INSERT INTO source VALUES (?, ?)", [
    ("url", "https://database.lichess.org/lichess_db_puzzle.csv.zst"), ("sha256", empreinte.hexdigest()),
    ("licence", "CC0 1.0"), ("total", str(total))])
db.execute("CREATE INDEX puzzles_classement ON puzzles (classement)")
db.commit()
db.execute("VACUUM")
db.close()
print(f"{len(choisis)} puzzles sur {total}, {cible.stat().st_size / 1e6:.1f} Mo")
print({t * LARGEUR: n for t, n in sorted(quotas.items())})
print(comptes.most_common())

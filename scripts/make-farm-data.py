# Builds Modules/Farm/Data.lua: what each open-world enemy drops and how often,
# where it lives and how fast it comes back, from the VMaNGOS world database
# (https://github.com/vmangos/core, GPL-2.0) and the Forever client's own
# tables (wago.tools, product wowf).
#
#   gh release download db_latest -R vmangos/core -p "db-sqlite-*.zip"
#   unzip db-sqlite-*.zip
#   mkdir wago
#   for t in UiMapAssignment UiMap FactionTemplate ItemSparse; do
#     curl -A Mozilla/5.0 -o wago/$t.csv "https://wago.tools/db2/$t/csv?build=<build>"
#   done
#   python scripts/make-farm-data.py sqlite-dump/mangos.sqlite wago
#
# Josh 2026-12-08: "I'd like to create a gold making addon that tells me the
# most profitable items to farm for. It should show both world and current
# zone. It should take into account auction house price, vendor price, and
# drop rate."
#
# WHICH ENEMIES. Normal and rare enemies of Kalimdor and the Eastern Kingdoms
# that have loot, sell nothing, give no quests and are friendly to neither
# side. Elites, dungeons, raids and holiday spawns are left out.
#
# WHICH DROPS. An item an enemy drops at least once in MIN_CHANCE kills, that
# the Forever client still has, and that is not a quest item. Drops that need
# a quest or any other condition are left out. The chance follows the
# server's rules: a row outside a group rolls on its own; a group gives one of
# its rows, and rows with no chance of their own share what the others leave;
# a reference is another table, rolled `maxcount` times.
#
# WHERE. The database has each spawn's coordinates and no zone. The client's
# UiMapAssignment has each zone map's rectangle, and rectangles overlap. A
# spawn inside one rectangle is in that zone. A spawn inside several takes the
# zone of the nearest spawns whose zone is known: spawns inside one rectangle
# only, and those of enemies a quest of one zone sends you to kill or talk to
# (quest_template.ZoneOrSort). A few spawns of an enemy that land over a
# border go back to the zone most of them are in. Before any of that, a zone
# whose level range the enemy does not fit is ruled out when another fits.
# Spot-checked by hand on 47 enemies near borders; not checked against a
# second source.
#
# HOW FAST. A zone's spawns of an enemy, each coming back after its respawn
# time, give the most kills an hour the zone allows. The addon caps that with
# what one player can do.
import csv
import re
import sqlite3
import sys
from collections import Counter, defaultdict
from datetime import date

MIN_CHANCE = 0.01
QUEST_CLASS = 12
NORMAL, RARE = 0, 4
BIND_ON_PICKUP, BIND_QUEST = 1, 4
JUNK = 0
NEIGHBOURS = 5
NEW_AREAS = 10000
STRAYS = 0.3
OUT = "Modules/Farm/Data.lua"

# DROP RATES KNOWN TO BE WRONG (Josh 2026-12-08, of Elemental Air at 100 gold
# an hour: "That seems very high"). VMaNGOS and CMaNGOS both give these air
# elementals 67% to 85% for an item every other enemy drops at 4% to 22%.
# Players' loot in Classic says otherwise: the rates below are Wowhead
# Classic's, read on 2026-12-08 from the drop table Questie ships
# (QuestieDB/support/Forever/DropTables/classicItemDrops.lua). Forever Drop
# Tables had 5 Elemental Air in 15 looted corpses of the Whirlwind enemies,
# most kills leaving nothing to loot. (enemy, item): chance.
# Add a row only with a source for it.
CORRECTED = {
    (11578, 7069): 0.1084,  # Whirlwind Shredder, Elemental Air
    (11577, 7069): 0.1204,  # Whirlwind Stormwalker
    (11576, 7069): 0.1243,  # Whirlwind Ripper
    (9377, 7069): 0.1252,   # Swirling Vortex
    (8667, 7081): 0.3359,   # Gusting Vortex, Breath of Wind
    (9397, 7081): 0.2443,   # Living Storm
}

db = sqlite3.connect(sys.argv[1])
wago = sys.argv[2].rstrip("/\\")


def table(name):
    with open(f"{wago}/{name}.csv", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


# --------------------------------------------------------------------------
# Zones: the client's zone maps of the two continents
# --------------------------------------------------------------------------
ZONE_TYPE = "3"
maps = {r["ID"]: r for r in table("UiMap")}
zones = []      # (uiMap, continent, minX, minY, maxX, maxY, area id, name)
for r in table("UiMapAssignment"):
    m = maps.get(r["UiMapID"])
    if not m or m["Type"] != ZONE_TYPE or r["MapID"] not in ("0", "1") or r["AreaID"] == "0":
        continue
    # a zone new to WoW: Forever: the database has no enemy in it, and its
    # rectangle lies over Classic zones
    if int(r["AreaID"]) >= NEW_AREAS:
        continue
    zones.append((int(r["UiMapID"]), int(r["MapID"]), float(r["Region_0"]), float(r["Region_1"]),
                  float(r["Region_3"]), float(r["Region_4"]), int(r["AreaID"]), m["Name_lang"]))
by_area = {z[6]: z[0] for z in zones}
zone_name = {z[0]: z[7] for z in zones}

# an area's zone: itself, or the zone it is a part of
area_zone = {}
for entry, zone_id in db.execute("select entry, zone_id from area_template"):
    area_zone[entry] = zone_id or entry


# A zone's map shows a strip of its neighbours round the edge. A point in that
# strip of one map and well inside another belongs to the other.
EDGE = 0.08


def candidates(continent, x, y, fits=None):
    inside = []
    for z in zones:
        if z[1] == continent and z[2] <= x <= z[4] and z[3] <= y <= z[5]:
            depth = min((x - z[2]) / (z[4] - z[2]), (z[4] - x) / (z[4] - z[2]),
                        (y - z[3]) / (z[5] - z[3]), (z[5] - y) / (z[5] - z[3]))
            inside.append((depth, z[0]))
    # the level first: a zone the enemy does not fit, when another fits
    if fits and len(inside) > 1:
        inside = [d for d in inside if fits(d[1])] or inside
    deep = [z for depth, z in inside if depth >= EDGE]
    return deep or [z for _, z in inside]


# --------------------------------------------------------------------------
# Creatures and their spawns
# --------------------------------------------------------------------------
friendly = set()
for r in table("FactionTemplate"):
    # friend of players (1), the Alliance (2) or the Horde (4)
    if int(r["FriendGroup"]) & 7:
        friendly.add(int(r["ID"]))

creatures = {}
for entry, name, lo, hi, faction, flags, rank, loot in db.execute(
        "select entry, name, level_min, level_max, faction, npc_flags, rank, loot_id "
        "from creature_template order by patch"):
    creatures[entry] = (name, lo, hi, faction, flags, rank, loot)

seasonal = set()
try:
    seasonal = {g for (g,) in db.execute("select guid from game_event_creature")}
except sqlite3.Error:
    pass

# A spawn can be one of several enemies (id2 to id5): each gets an equal share.
spawns = defaultdict(list)      # npc -> [(continent, x, y, respawn seconds, share)]
for guid, a, b, c, d, e, continent, x, y, tmin, tmax in db.execute(
        "select guid, id, id2, id3, id4, id5, map, position_x, position_y, spawntimesecsmin, "
        "spawntimesecsmax from creature where map in (0, 1) and patch_max = 10"):
    if guid in seasonal:
        continue
    ids = [n for n in (a, b, c, d, e) if n and n in creatures]
    for npc in ids:
        spawns[npc].append((continent, x, y, max(1.0, (tmin + tmax) / 2), 1 / len(ids)))

# spawns whose zone a quest tells
quest_zone = {}
for entry, zone in db.execute("select entry, ZoneOrSort from quest_template where ZoneOrSort > 0"):
    ui = by_area.get(area_zone.get(zone, zone))
    if ui:
        quest_zone[entry] = ui
told = defaultdict(Counter)     # npc -> zones its quests name
for q, a, b, c, d in db.execute(
        "select entry, ReqCreatureOrGOId1, ReqCreatureOrGOId2, ReqCreatureOrGOId3, ReqCreatureOrGOId4 "
        "from quest_template"):
    if q in quest_zone:
        for npc in (a, b, c, d):
            if npc and npc > 0:
                told[npc][quest_zone[q]] += 1
for rel in ("creature_questrelation", "creature_involvedrelation"):
    for npc, q in db.execute(f"select id, quest from {rel}"):
        if q in quest_zone:
            told[npc][quest_zone[q]] += 1

known = defaultdict(list)       # continent -> [(x, y, zone)]
# a spawn only one zone's map holds is in that zone
for where in spawns.values():
    for continent, x, y, _, _ in where:
        inside = candidates(continent, x, y)
        if len(inside) == 1:
            known[continent].append((x, y, inside[0]))
for npc, votes in told.items():
    for continent, x, y, _, _ in spawns.get(npc, ()):
        inside = candidates(continent, x, y)
        # a quest names one zone; the spawn has to be inside that zone's map
        for zone, _ in votes.most_common():
            if zone in inside:
                known[continent].append((x, y, zone))
                break

CELL = 200.0
grid = defaultdict(list)
for continent, pts in known.items():
    for x, y, zone in pts:
        grid[(continent, int(x // CELL), int(y // CELL))].append((x, y, zone))


# Each zone's level range, from Modules/XP/Zones.lua. Neighbours seldom share
# one: Westfall is 10 to 20 and Stranglethorn Vale 30 to 45, so a level 34
# enemy on both maps is Stranglethorn's.
SLACK = 3
ranges = {}
with open("Modules/XP/Zones.lua", encoding="utf-8") as f:
    for m in re.finditer(r'\[(\d+)\] = \{ "[^"]*", (\d+), (\d+)', f.read()):
        ranges[int(m.group(1))] = (int(m.group(2)), int(m.group(3)))


def zone_of(continent, x, y, level):
    inside = candidates(continent, x, y, lambda z: z in ranges
                        and ranges[z][0] - SLACK <= level <= ranges[z][1] + SLACK)
    if len(inside) <= 1:
        return inside[0] if inside else None
    near = []
    cx, cy = int(x // CELL), int(y // CELL)
    for ring in range(0, 12):
        for i in range(cx - ring, cx + ring + 1):
            for j in range(cy - ring, cy + ring + 1):
                if max(abs(i - cx), abs(j - cy)) != ring:
                    continue
                for px, py, zone in grid.get((continent, i, j), ()):
                    if zone in inside:
                        near.append(((px - x) ** 2 + (py - y) ** 2, zone))
        # one more ring after enough were found, so a nearer one is not missed
        if len(near) >= NEIGHBOURS and ring >= 1:
            break
    if not near:
        return None
    near.sort()
    votes = Counter(zone for _, zone in near[:NEIGHBOURS])
    return votes.most_common(1)[0][0]


# --------------------------------------------------------------------------
# Loot
# --------------------------------------------------------------------------
def rows(tablename):
    out = defaultdict(list)
    for entry, item, chance, group, count_or_ref, maxcount, condition in db.execute(
            f"select entry, item, ChanceOrQuestChance, groupid, mincountOrRef, maxcount, condition_id "
            f"from {tablename} where patch_max = 10"):
        out[entry].append((item, chance, group, count_or_ref, maxcount, condition))
    return out


creature_loot = rows("creature_loot_template")
reference_loot = rows("reference_loot_template")
memo = {}


def expected(table_rows, depth=0):
    """{item: (chance of any, expected count)} for one roll of a loot table."""
    out = defaultdict(lambda: [1.0, 0.0])      # item -> [chance of none, count]

    def add(item_or_ref, p, count_or_ref, maxcount):
        if p <= 0:
            return
        if count_or_ref < 0:
            ref = -count_or_ref
            if depth > 6:
                return
            if ref not in memo:
                memo[ref] = expected(reference_loot.get(ref, ()), depth + 1)
            for item, (chance, count) in memo[ref].items():
                times = max(1, maxcount)
                o = out[item]
                o[0] *= (1 - p * chance) ** times
                o[1] += p * count * times
        else:
            o = out[item_or_ref]
            o[0] *= 1 - p
            o[1] += p * (count_or_ref + max(count_or_ref, maxcount)) / 2

    groups = defaultdict(list)
    for item, chance, group, count_or_ref, maxcount, condition in table_rows:
        # a quest's drop, or one with a condition: not counted
        if chance < 0 or condition:
            continue
        if group == 0:
            add(item, min(1.0, chance / 100), count_or_ref, maxcount)
        else:
            groups[group].append((item, chance, count_or_ref, maxcount))
    for members in groups.values():
        said = sum(m[1] for m in members)
        equal = [m for m in members if m[1] == 0]
        left = max(0.0, 100 - said) / len(equal) if equal else 0
        scale = 100 / said if said > 100 else 1
        for item, chance, count_or_ref, maxcount in members:
            add(item, (chance * scale if chance else left) / 100, count_or_ref, maxcount)
    return {item: (1 - o[0], o[1]) for item, o in out.items()}


items = {}
for entry, name, cls, bonding, sell in db.execute(
        "select entry, name, class, bonding, sell_price from item_template order by patch"):
    items[entry] = (name, cls, bonding, sell)
client = {}
for r in table("ItemSparse"):
    client[int(r["ID"])] = (r["Display_lang"], int(r["Bonding"]), int(r["SellPrice"]),
                            int(r["OverallQualityID"]))

# --------------------------------------------------------------------------
# Put together
# --------------------------------------------------------------------------
npcs, used = {}, set()
for npc, where in spawns.items():
    name, lo, hi, faction, flags, rank, loot = creatures[npc]
    if not loot or flags or rank not in (NORMAL, RARE) or faction in friendly:
        continue
    drops = []
    for item, (chance, count) in expected(creature_loot.get(loot, ())).items():
        fixed = CORRECTED.get((npc, item))
        if fixed is not None and chance > 0:
            chance, count = fixed, count * fixed / chance
        if chance < MIN_CHANCE or item not in items or item not in client:
            continue
        if items[item][1] == QUEST_CLASS or client[item][1] == BIND_QUEST:
            continue
        drops.append((item, chance, count))
    if not drops:
        continue
    placed = [(zone_of(c, x, y, (lo + hi) / 2), c, x, y, share * 3600 / respawn) for c, x, y, respawn, share in where]
    count = Counter(z for z, *_ in placed if z)
    if not count:
        continue
    home = count.most_common(1)[0][0]
    per_hour = defaultdict(float)
    for zone, c, x, y, rate in placed:
        if not zone:
            continue
        # a few strays over a border go back to where most of them live
        if zone != home and count[zone] < STRAYS * sum(count.values()) and home in candidates(c, x, y):
            zone = home
        per_hour[zone] += rate
    if not per_hour:
        continue
    npcs[npc] = (name, lo, hi, sorted(per_hour.items()), sorted(drops))
    used.update(d[0] for d in drops)


def lua(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def num(x):
    s = f"{x:.4f}".rstrip("0").rstrip(".")
    return s or "0"


out = [
    "-- What open-world enemies drop: from the VMaNGOS world database",
    "-- (https://github.com/vmangos/core), under the GPL 2.0 licence, with item",
    "-- names and vendor prices from the Forever client's own tables.",
    "--   items[item id] = { name, vendor price in copper, true when it binds on pickup,",
    "--     true when it is junk (grey) }",
    "--   zones[map id] = name",
    "--   npcs[npc id] = { name, lowest level, highest level,",
    "--     { map id, most kills an hour its spawns there allow, ... },",
    "--     { item id, chance in a kill, how many a kill gives on average, ... } }",
    f"-- GENERATED by scripts/make-farm-data.py on {date.today().isoformat()}; do not edit.",
    "local _, BT = ...",
    "BT.FarmData = {",
    "\titems = {",
]
for item in sorted(used):
    name, bonding, sell, quality = client[item]
    name = name or items[item][0]
    bop = bonding == BIND_ON_PICKUP
    flags = ", true, true" if quality == JUNK and bop else ", false, true" if quality == JUNK else ", true" if bop else ""
    out.append(f"\t\t[{item}] = {{ {lua(name)}, {sell}{flags} }},")
out += ["\t},", "\tzones = {"]
seen_zones = sorted({z for n in npcs.values() for z, _ in n[3]})
for z in seen_zones:
    out.append(f"\t\t[{z}] = {lua(zone_name[z])},")
out += ["\t},", "\tnpcs = {"]
for npc in sorted(npcs):
    name, lo, hi, where, drops = npcs[npc]
    w = ", ".join(f"{z}, {num(max(0.01, round(k, 2)))}" for z, k in where)
    d = ", ".join(f"{i}, {num(c)}, {num(n)}" for i, c, n in drops)
    out.append(f"\t\t[{npc}] = {{ {lua(name)}, {lo}, {hi}, {{ {w} }}, {{ {d} }} }},")
out += ["\t},", "}"]
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(out) + "\n")
print(len(npcs), "enemies,", len(used), "items,", sum(len(n[4]) for n in npcs.values()), "drops,",
      len(seen_zones), "zones,", sum(len(v) for v in known.values()), "spawns with a known zone")

# Builds Modules/XP/SpellLevelData.lua: the level each class learns each of
# its spells at, from the Forever client's own tables as wago.tools serves
# them (product wowf). For the Spells section of the Experience tooltip
# (Modules/XP/XP.lua, M.Spells).
#
#   py -I scripts/make-spell-levels.py <folder of CSVs> <build>
#
# The folder holds SpellName, Spell, SpellLevels, SpellMisc, SkillLine,
# SkillLineAbility, SkillRaceClassInfo and TraitDefinition as CSV:
#   https://wago.tools/db2/<Table>/csv?build=<build>
# (https://wago.tools/api/builds lists the builds; the one installed is in
# World of Warcraft\.build.info). Run it again after a patch.
#
# Josh 2026-12-03: "Are we able to list the untrained but trainable spells on
# the level tooltip?" The game's spellbook was tried first and holds only what
# you know (his What loaded: "30 read, 0 not learned"), so the list is made
# here.
#
# WHAT IS KEPT. A spell in one of a class's skill lines, learned from a
# trainer (AcquireMethod 0), with a level above 1, that no talent gives.
# WHAT IS LEFT OUT.
#   * an older game's spells, which the tables still hold: the Engraving line,
#     and a spell numbered between 100,000 and 1,200,000 (Forever's own are
#     above that, the first game's below) - unless the class has a spell of
#     the same name outside that range. Forever kept some of the older
#     numbers for ranks of its own spells: Ice Lance Rank 2 is 400640 and
#     Lacerate Rank 3 is 414644, and the first cut of this list had neither
#     (the review, 2026-12-03). Only a rank above 1 is kept this way: a
#     first rank with an older number (Frostfire Bolt, a second Curse of the
#     Elements at 20) is the older game's.
#   * pets' lines, mounts and companions
#   * a second copy of a spell: one name and rank is kept once, lowest number
#   * a spell the game hides from the spellbook (a stance's passive half, a
#     spell's effect), and the few in SKIP_NAMES
# A spell only one side or one race learns says so: "A", "H", or the race's
# bit (2 ^ (race id - 1)).
import collections
import csv
import io
import os
import re
import sys
from datetime import date

csv.field_size_limit(10 ** 9)
folder, build = sys.argv[1], sys.argv[2]
CLASSES = {1: "WARRIOR", 2: "PALADIN", 4: "HUNTER", 8: "ROGUE", 16: "PRIEST", 64: "SHAMAN", 128: "MAGE",
           256: "WARLOCK", 1024: "DRUID"}
SKIP_LINES = {"Mounts", "Companions", "Engraving", "Beast Training"}
OLD = (100000, 1200000)
# an effect that is in a class's line and is not a spell anyone trains
SKIP_NAMES = {"Clearcasting"}
HIDDEN = 0x80
ALLIANCE, HORDE = -1321907123, 1309324210


def rows(name):
    return csv.DictReader(io.open(os.path.join(folder, name + ".csv"), encoding="utf-8", newline=""))


def build_lists():
    names = {int(r["ID"]): r["Name_lang"] for r in rows("SpellName")}
    sub = {int(r["ID"]): r["NameSubtext_lang"] for r in rows("Spell")}
    lines = {int(r["ID"]): r["DisplayName_lang"] for r in rows("SkillLine")
             if r["CategoryID"] == "7" and r["DisplayName_lang"] not in SKIP_LINES
             and not r["DisplayName_lang"].startswith("Pet - ")}
    masks = collections.defaultdict(int)
    for r in rows("SkillRaceClassInfo"):
        masks[int(r["SkillID"])] |= int(r["ClassMask"])
    level = {int(r["SpellID"]): int(r["SpellLevel"]) for r in rows("SpellLevels") if r["DifficultyID"] == "0"}
    hidden = {int(r["SpellID"]) for r in rows("SpellMisc")
              if r.get("DifficultyID", "0") == "0" and int(r["Attributes_0"]) & HIDDEN}
    talents = set()
    for r in rows("TraitDefinition"):
        for key in ("SpellID", "OverridesSpellID", "VisibleSpellID"):
            if int(r.get(key) or 0):
                talents.add(int(r[key]))
    talent_names = {names[t] for t in talents if t in names}
    abilities = list(rows("SkillLineAbility"))
    # the names each class has a spell of outside the older game's numbers
    current = collections.defaultdict(set)
    for r in abilities:
        line, spell = int(r["SkillLine"]), int(r["Spell"])
        if line in lines and spell in names and not OLD[0] < spell < OLD[1]:
            for bit, cls in CLASSES.items():
                if masks[line] & bit:
                    current[cls].add(names[spell])
    out = collections.defaultdict(dict)
    for r in abilities:
        line, spell = int(r["SkillLine"]), int(r["Spell"])
        if line not in lines or spell not in names or r["AcquireMethod"] != "0":
            continue
        if spell in talents or spell in hidden or names[spell] in SKIP_NAMES:
            continue
        old = OLD[0] < spell < OLD[1]
        name, at = names[spell], level.get(spell, 0)
        # (a talent's later ranks are trained, and are kept; a spell whose
        # every rank is the talent's own name with no rank is not)
        if at < 2 or "(Passive)" in name or (name in talent_names and not sub.get(spell)):
            continue
        rank = re.match(r"Rank (\d+)$", sub.get(spell) or "")
        rank = int(rank.group(1)) if rank else 0
        low = int(r["RaceMasks_0"] or 0)
        who = "A" if low == ALLIANCE else "H" if low == HORDE else low if 0 < low < 2 ** 31 else None
        for bit, cls in CLASSES.items():
            if masks[line] & bit and (not old or (rank > 1 and name in current[cls])):
                key = (name, rank, who)
                if key not in out[cls] or spell < out[cls][key][1]:
                    out[cls][key] = (at, spell)
    return out, names


if __name__ == "__main__":
    lists, names = build_lists()
    text = ["-- The level each class learns each of its spells at: from the client's own",
            "-- tables, build %s." % build,
            "-- GENERATED by scripts/make-spell-levels.py on %s; do not edit." % date.today().isoformat(),
            "-- Each entry: level, spell, rank (0 for a spell with no ranks), its name,",
            "-- and who learns it where that is not everybody: \"A\", \"H\" or a race's bit.",
            "local _, BT = ...", "BT.SpellLevels = {"]
    total = 0
    for cls in sorted(lists):
        text.append("\t%s = {" % cls)
        entries = sorted((at, names[spell], rank, spell, who) for (name, rank, who), (at, spell) in lists[cls].items())
        for at, name, rank, spell, who in entries:
            tail = "" if who is None else (', "%s"' % who if isinstance(who, str) else ", %d" % who)
            text.append('\t\t{ %d, %d, %d, "%s"%s },' % (at, spell, rank, name.replace('"', '\\"'), tail))
            total += 1
        text.append("\t},")
    text.append("}")
    io.open("Modules/XP/SpellLevelData.lua", "w", encoding="utf-8", newline="\n").write("\n".join(text) + "\n")
    print(len(lists), "classes,", total, "spells")

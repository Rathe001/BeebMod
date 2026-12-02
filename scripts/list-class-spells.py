# Writes docs/forever-class-spells.md: every class's spells and talents in
# WoW: Forever, by the name the game gives each, from the client's own tables.
#
#   python scripts/list-class-spells.py <folder of CSVs> <build>
#
# Josh 2026-12-01: "Let's first scan the game files and make sure we have an
# updated list of spells/skills to work with." BeebMod finds a spell by its
# English name (the timer lanes, the stack rows), and a name from an older
# game is a lane that never shows. Forever calls Curse of Agony "Bane of
# Agony", and has no Crusader Strike. Look a name up here before writing it
# into the addon.
#
# The folder holds the client's tables as CSV, from wago.tools (product wowf;
# https://wago.tools/api/builds lists the builds, and the build the game has
# installed is in World of Warcraft\.build.info):
#   https://wago.tools/db2/<Table>/csv?build=<build>
# for SpellName, SkillLine, SkillLineAbility, SkillRaceClassInfo,
# TraitDefinition and SpellAuraOptions.
#
# A spell is a class's when it is in one of the class's skill lines
# (SkillLine category 7, by SkillRaceClassInfo's class mask). A talent is a
# spell a node of the talent trees gives (TraitDefinition). After a name:
# its numbers, lowest first; "talent"; and "stacks N" or "charges N" where
# the aura of that name has them.
import collections
import csv
import io
import os
import sys

csv.field_size_limit(10 ** 9)
folder, build = sys.argv[1], sys.argv[2]
CLASSES = {1: "Warrior", 2: "Paladin", 4: "Hunter", 8: "Rogue", 16: "Priest", 64: "Shaman", 128: "Mage",
           256: "Warlock", 1024: "Druid"}
SKIP = {"Mounts", "Companions"}
# an older game's rune engravings, in every class's lines
SKIP_NAMES = ("Engrave ",)


def rows(name):
    return csv.DictReader(io.open(os.path.join(folder, name + ".csv"), encoding="utf-8"))


def class_spells():
    """{ class: { skill line: { spell name: [ids] } } }, and the talents' ids."""
    names = {int(r["ID"]): r["Name_lang"] for r in rows("SpellName")}
    lines = {int(r["ID"]): r["DisplayName_lang"] for r in rows("SkillLine")
             if r["CategoryID"] == "7" and r["DisplayName_lang"] not in SKIP}
    masks = collections.defaultdict(int)
    for r in rows("SkillRaceClassInfo"):
        masks[int(r["SkillID"])] |= int(r["ClassMask"])
    talents = set()
    for r in rows("TraitDefinition"):
        for key in ("SpellID", "OverridesSpellID", "VisibleSpellID"):
            if int(r.get(key) or 0):
                talents.add(int(r[key]))
    out = collections.defaultdict(lambda: collections.defaultdict(lambda: collections.defaultdict(list)))
    for r in rows("SkillLineAbility"):
        line, spell = int(r["SkillLine"]), int(r["Spell"])
        if line in lines and spell in names and not names[spell].startswith(SKIP_NAMES):
            for bit, cls in CLASSES.items():
                if masks[line] & bit:
                    out[cls][lines[line]][names[spell]].append(spell)
    return out, talents, names


if __name__ == "__main__":
    spells, talents, names = class_spells()
    stacks = {int(r["SpellID"]): (int(r["CumulativeAura"]), int(r["ProcCharges"])) for r in rows("SpellAuraOptions")}
    by_name = collections.defaultdict(list)
    for spell, name in names.items():
        by_name[name].append(spell)
    text = [
        "# Class spells and talents in WoW: Forever",
        "",
        "Build %s. Made by `scripts/list-class-spells.py` from the game's own tables. Do not edit." % build,
        "",
        "BeebMod finds a spell by its English name. Look the name up here before writing it into the addon.",
        "After a name: its spell numbers, `talent` for one a talent node gives, and the stacks or charges",
        "of the aura of that name.",
        "",
    ]
    count = 0
    for cls in sorted(spells):
        text.append("## %s" % cls)
        text.append("")
        for line in sorted(spells[cls]):
            text.append("### %s" % line)
            text.append("")
            for name in sorted(spells[cls][line]):
                ids = sorted(spells[cls][line][name])
                notes = []
                if any(i in talents for i in ids):
                    notes.append("talent")
                most = [0, 0]
                for i in by_name[name]:
                    s = stacks.get(i)
                    if s:
                        most = [max(most[0], s[0]), max(most[1], s[1])]
                if 2 <= most[0] <= 20:
                    notes.append("stacks %d" % most[0])
                if 2 <= most[1] <= 20:
                    notes.append("charges %d" % most[1])
                shown = ", ".join(str(i) for i in ids[:6]) + (" and %d more" % (len(ids) - 6) if len(ids) > 6 else "")
                text.append("- %s: %s%s" % (name, shown, notes and (" · " + " · ".join(notes)) or ""))
                count += 1
            text.append("")
    with open("docs/forever-class-spells.md", "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(text))
    print(count, "spell names in", len(spells), "classes")

# Checks the stacks BeebMod tracks against the game's own tables.
#
#   python scripts/audit-stacks.py <folder of CSVs>
#
# Josh 2026-12-01, after a paladin's "Crusader Strike" turned out to be no
# spell of WoW: Forever's (the debuff on his target was Judgement of the
# Crusader): "We need to audit all these nameplate stacks, as well as the
# combo and buff stacks, and make sure the buff/debuff names match what we
# expect. I suspect there are more bugs like this."
#
# It reads the two tables out of the Lua:
#   M.STACKS        Modules/ResourceDisplay/ResourceDisplay.lua  buffs on you
#   M.ENEMY_STACKS  Modules/Nameplates/Nameplates.lua            debuffs on an enemy
# and for each line says:
#   the gate   whether a talent in Forever's trees, or a class spell, has the
#              line's name. A line nothing is named after never shows.
#   the auras  each number's own name, and whether the tables say it stacks
#              or has charges; and whether the talent or spell leads to it
#              (by its words, or by a spell it triggers)
#   left out   stacking auras the talent leads to that the line does not list
#
# The folder holds the client's tables as CSV, from wago.tools (product wowf;
# https://wago.tools/api/builds lists the builds):
#   https://wago.tools/db2/<Table>/csv?build=<build>
# for SpellName, Spell, SpellAuraOptions, SpellEffect, SkillLine,
# SkillLineAbility and TraitDefinition.
#
# And the timer lanes (T.SPELLS and T.GROUPS in Modules/UnitFrames/Timers.lua):
# that each name is a spell of that class in Forever. Run this way it found
# "Curse of Agony" (the game says "Bane of Agony"), "Polymorph: Pig" and
# "Polymorph: Turtle" (both are plain "Polymorph") and "Wyvern Sting" (no such
# spell). It needs SkillRaceClassInfo as well, for scripts/list-class-spells.py.
#
# Combo points are not in it: they are a power the game counts, not an aura.
# It ends with 1 where a gate or a lane's name fails.
import csv
import io
import os
import re
import sys

csv.field_size_limit(10 ** 9)
folder = sys.argv[1]


def rows(name):
    return csv.DictReader(io.open(os.path.join(folder, name + ".csv"), encoding="utf-8"))


names = {int(r["ID"]): r["Name_lang"] for r in rows("SpellName")}
words = {int(r["ID"]): (r["Description_lang"], r["AuraDescription_lang"]) for r in rows("Spell")}
stacks = {int(r["SpellID"]): (int(r["CumulativeAura"]), int(r["ProcCharges"])) for r in rows("SpellAuraOptions")}
triggers = {}
for r in rows("SpellEffect"):
    t = int(r["EffectTriggerSpell"] or 0)
    if t:
        triggers.setdefault(int(r["SpellID"]), set()).add(t)
lines = {int(r["ID"]): r["DisplayName_lang"] for r in rows("SkillLine")}
skill = {}
for r in rows("SkillLineAbility"):
    skill.setdefault(int(r["Spell"]), []).append(lines.get(int(r["SkillLine"]), r["SkillLine"]))
talents = set()
for r in rows("TraitDefinition"):
    for key in ("SpellID", "OverridesSpellID", "VisibleSpellID"):
        if int(r.get(key) or 0):
            talents.add(int(r[key]))
by_name = {}
for spell, name in names.items():
    by_name.setdefault(name, []).append(spell)


def leads_to(spell, depth=2):
    out, todo = set(), [(spell, 0)]
    while todo:
        cur, d = todo.pop()
        found = set(int(x) for x in re.findall(r"\$(\d{3,8})[a-zA-Z]", words.get(cur, ("", ""))[0]))
        found |= triggers.get(cur, set())
        for f in found:
            if f not in out and f != spell:
                out.add(f)
                if d + 1 < depth:
                    todo.append((f, d + 1))
    return out


def stacking(spell):
    s = stacks.get(spell)
    return bool(s and (s[0] >= 2 or s[1] >= 2))


def table(path, start):
    """Each line of a Lua table of { CLASS = { { name = ..., ids = { ... } } } }."""
    text = io.open(path, encoding="utf-8").read()
    body = text[text.index(start):]
    body = body[:body.index("\n}")]
    cls, out = None, []
    for line in body.split("\n"):
        head = re.match(r"\t(\w+) = \{", line)
        if head:
            cls = head.group(1)
        entry = re.search(r'name = "([^"]+)", ids = \{([^}]*)\}', line)
        if entry and not line.strip().startswith("--"):
            ids = [int(x) for x in re.findall(r"\d+", entry.group(2))]
            out.append((cls, entry.group(1), ids, "always = true" in line))
    return out


failed = 0
for title, path, start in (
        ("BUFFS ON YOU", "Modules/ResourceDisplay/ResourceDisplay.lua", "M.STACKS = {"),
        ("DEBUFFS ON AN ENEMY", "Modules/Nameplates/Nameplates.lua", "M.ENEMY_STACKS = {")):
    print(title)
    for cls, name, ids, always in table(path, start):
        same = by_name.get(name, [])
        as_talent = [s for s in same if s in talents]
        as_spell = [s for s in same if s in skill]
        if as_talent:
            gate = "a talent"
        elif as_spell:
            gate = "a class spell (%s)" % skill[as_spell[0]][0]
        elif always:
            gate = "always (no gate)"
        else:
            gate = "NOTHING IN FOREVER HAS THIS NAME: the line never shows"
            failed += 1
        print("  %s  %s: %s" % (cls, name, gate))
        linked = set()
        for s in as_talent + as_spell:
            linked |= leads_to(s) | {s}
        for spell in ids:
            notes = []
            if spell not in names:
                notes.append("NO SUCH SPELL")
            elif not stacking(spell):
                notes.append("the tables give it no stacks or charges")
            if linked and spell not in linked:
                notes.append("not led to by the talent or spell")
            print("      %d %s %s%s" % (spell, names.get(spell, "?"), stacks.get(spell, ""),
                                         notes and ("   <-- " + "; ".join(notes)) or ""))
        for spell in sorted(linked):
            if stacking(spell) and spell not in ids:
                print("      LEFT OUT: %d %s %s" % (spell, names.get(spell), stacks[spell]))
# the timer lanes: each name a spell of its class
import importlib.util

here = os.path.dirname(os.path.abspath(__file__))
loader = importlib.util.spec_from_file_location("class_spells", os.path.join(here, "list-class-spells.py"))
listing = importlib.util.module_from_spec(loader)
sys.argv = [sys.argv[0], folder, "audit"]
loader.loader.exec_module(listing)
by_class = {cls.upper(): set(n for line in found.values() for n in line)
            for cls, found in listing.class_spells()[0].items()}
text = io.open("Modules/UnitFrames/Timers.lua", encoding="utf-8").read()
groups = {}
body = text[text.index("T.GROUPS = {"):]
body = body[:body.index("\n}")]
for entry in re.finditer(r'\["([^"]+)"\] = \{([^}]*)\}', body):
    groups[entry.group(1)] = re.findall(r'"([^"]+)"', entry.group(2))
extra = set(re.findall(r'\["([^"]+)"\] = \{', text[text.index("T.AURA_IDS = {"):text.index("T.AURA_IDS = {") + 2000]))
body = text[text.index("T.SPELLS = {"):]
body = body[:body.index("\n}")]
print("TIMER LANES")
which = None
for line in body.split("\n"):
    head = re.match(r"\t(\w+) = \{", line)
    if head:
        which = head.group(1)
    entry = re.match(r"\t\t(\w+) = \{(.*)\}", line)
    if not entry or line.strip().startswith("--"):
        continue
    cls = entry.group(1)
    for name in re.findall(r'"([^"]+)"', entry.group(2)):
        members = groups.get(name, [name])
        missing = [m for m in members if m not in by_class.get(cls, ())]
        if missing:
            failed += 1
            print("  %s %s  %s: NO SUCH SPELL FOR THE CLASS: %s" % (which, cls, name, ", ".join(missing)))
print(failed and ("%d name(s) failed" % failed) or "every line and every lane has a talent or a spell of its name")
sys.exit(1 if failed else 0)

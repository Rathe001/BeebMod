# Builds Modules/BagWindow/QuestItemDataForever.lua: which quests the quest
# items NEW TO WOW: FOREVER are for, from the QuestieDB addon
# (https://github.com/Questie/QuestieDB, GPL-3.0).
#
#   python scripts/make-quest-items-forever.py \
#     "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/QuestieDB/QuestieDB_Forever.toc"
#
# Josh 2026-11-28: "Is there any other data source for the quests in the new
# zones? Maybe we could peek into the questie database?" The VMaNGOS database
# (make-quest-items.py) stops at the original game. QuestieDB 1.1.6 has
# Forever's quests. Its data is read HERE, when the addon is built, and
# shipped, so no other addon is asked while playing (Josh, the same day: "Can
# we make sure we depend on no other addons also?").
#
# QuestieDB keeps its data in its TOC file, a line for each field:
#   ## X-Quest-<number>-<field>: <base64 of CBOR>
#   ## X-Item-<number>-<field>: <base64 of CBOR>
#
# An item is kept when QuestieDB calls it a quest item (class 12), it is not
# on the VMaNGOS list already, and a quest:
#   asks for it          (the quest's objectives, field 10)
#   hands it over        (its source item, S.11)
#   needs it on the way  (its required source items, field 21)
#   is named by the item (the item's related quests, field 15)
#   names it in words    ("Deliver Friz's Secret Stash to Tazzik": field 8)
import base64
import re
import struct
import sys
from datetime import date

QUEST_CLASS = 12
# a name shorter than this is not looked for in a quest's words
NAME_MIN = 6


def dec(b, i=0):
    """One CBOR value at b[i]: (value, next index)."""
    t = b[i]
    major, small = t >> 5, t & 31
    i += 1
    if small < 24:
        n = small
    elif small == 24:
        n = b[i]
        i += 1
    elif small == 25:
        n = struct.unpack(">H", b[i:i + 2])[0]
        i += 2
    elif small == 26:
        n = struct.unpack(">I", b[i:i + 4])[0]
        i += 4
    elif small == 27:
        n = struct.unpack(">Q", b[i:i + 8])[0]
        i += 8
    else:
        n = None
    if major == 0:
        return n, i
    if major == 1:
        return -1 - n, i
    if major == 2:
        return bytes(b[i:i + n]), i + n
    if major == 3:
        return b[i:i + n].decode("utf-8", "replace"), i + n
    if major == 4:
        out = []
        for _ in range(n):
            v, i = dec(b, i)
            out.append(v)
        return out, i
    if major == 5:
        out = {}
        for _ in range(n):
            k, i = dec(b, i)
            v, i = dec(b, i)
            out[k] = v
        return out, i
    if major == 6:
        return dec(b, i)
    return None, i


def text(v):
    if isinstance(v, bytes):
        return v.decode("utf-8", "replace")
    return v if isinstance(v, str) else None


def numbers(o, out):
    if isinstance(o, bool):
        return
    if isinstance(o, int):
        out.add(o)
    elif isinstance(o, dict):
        for v in o.values():
            numbers(v, out)
    elif isinstance(o, list):
        for v in o:
            numbers(v, out)


items, quests = {}, {}
for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
    m = re.match(r"## X-(Item|Quest)-(\d+)-(\w+): (.*)", line)
    if not m:
        continue
    try:
        value = dec(base64.b64decode(m.group(4).strip()))[0]
    except Exception:
        continue
    (items if m.group(1) == "Item" else quests).setdefault(int(m.group(2)), {})[m.group(3)] = value

# the VMaNGOS list, which wins
listed = set(int(x) for x in re.findall(
    r"\[(\d+)\]=\{", open("Modules/BagWindow/QuestItemData.lua", encoding="utf-8").read().split("BT.QuestItemNames")[0]))


def scalars(d):
    return d.get("S") if isinstance(d.get("S"), dict) else {}


wanted = {}
for item, d in items.items():
    name = text(scalars(d).get(1))
    if scalars(d).get(12) == QUEST_CLASS and item not in listed and name:
        wanted[item] = name

titles = {q: text(scalars(d).get(1)) for q, d in quests.items()}
found = {}


def add(item, quest):
    if item in wanted and titles.get(quest):
        found.setdefault(item, set()).add(quest)


for quest, d in quests.items():
    o = d.get("10")
    o = o.get(3) if isinstance(o, dict) else (o[2] if isinstance(o, list) and len(o) > 2 else None)
    for one in o or []:
        if isinstance(one, list) and one and isinstance(one[0], int):
            add(one[0], quest)
    source = scalars(d).get(11)
    if isinstance(source, int):
        add(source, quest)
    needs = set()
    numbers(d.get("21"), needs)
    for item in needs:
        add(item, quest)
for item, d in items.items():
    related = set()
    numbers(d.get("15"), related)
    for quest in related:
        add(item, quest)

# by a quest's words, for the items nothing above found
words = []
for quest, d in quests.items():
    said = " ".join(t for t in (text(x) for x in (d.get("8") or [])) if t).lower()
    if said and titles.get(quest):
        words.append((quest, said))
named = 0
for item, name in wanted.items():
    if item in found or len(name) < NAME_MIN:
        continue
    low = name.lower()
    for quest, said in words:
        if low in said:
            add(item, quest)
    named += 1 if item in found else 0


def quote(s):
    return '"%s"' % s.replace("\\", "\\\\").replace('"', '\\"')


out = [
    "-- Which quests the quest items NEW TO WOW: FOREVER are for, by the item's",
    "-- number, and those quests' names: from the QuestieDB addon",
    "-- (https://github.com/Questie/QuestieDB), under the GPL 3.0 licence.",
    "-- These items get the tooltip's quest row and NEVER the mark in the bags",
    "-- (Modules/BagWindow/QuestItems.lua): the list is new and has gaps.",
    f"-- GENERATED by scripts/make-quest-items-forever.py on {date.today().isoformat()}; do not edit.",
    "local _, BT = ...",
    "BT.QuestItemQuestsForever = {",
]
line = []
for item in sorted(found):
    line.append("[%d]={%s}," % (item, ",".join(str(q) for q in sorted(found[item]))))
    if len(line) == 6:
        out.append("\t" + " ".join(line))
        line = []
if line:
    out.append("\t" + " ".join(line))
out.append("}")
out.append("BT.QuestItemNamesForever = {")
line, width = [], 0
used = sorted(set(q for qs in found.values() for q in qs))
for quest in used:
    one = "[%d]=%s," % (quest, quote(titles[quest]))
    if line and width + len(one) > 110:
        out.append("\t" + " ".join(line))
        line, width = [], 0
    line.append(one)
    width += len(one) + 1
if line:
    out.append("\t" + " ".join(line))
out.append("}")
out.append("")

with open("Modules/BagWindow/QuestItemDataForever.lua", "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(out))
print(len(wanted), "quest items not on the first list,", len(found), "with a quest (", named, "by a quest's words ),",
      len(used), "quest names")

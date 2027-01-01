-- YOUR HEALS AND DAMAGE OVER TIME, AS BARS (Josh 2026-09-24: "the HoT
-- running bar ... would help healers keep track of who has a HoT, especially
-- in a raid ... we could do the same for DoTs. It could start blinking
-- faster as it is about to expire").
--
-- A thin bar along the top of the health for your HoT on a friend - party,
-- raid, main tanks, a friendly target - and one stacked above the frame for
-- each of your DoTs on an enemy - target, focus, bosses. Each spell has a lane of its own and a colour of
-- its own, always in the same place, so Corruption is the purple one at the
-- top on every enemy. The bar runs down as the spell does, and in its last
-- seconds the part that has run out flashes red, faster and faster.
--
-- NOTHING HERE READS AN AURA. The client will not let us in a fight (see
-- Auras.lua), so each lane is one of its aura containers told to show only
-- that spell - `includeSpellIDs`, which it honours for your buffs on a
-- friend and your debuffs on an enemy - and its button carries a duration
-- bar the CLIENT runs down (SetDurationBar -> SetTimerDuration).
--
-- The flash is the client's too: see T.BlinkCurve.

-- Every spell in your class's list has its lane, in the list's order, and
-- every lane blinks as it runs out (the settings canvas, Josh 2026-10-04, cut
-- the choices). A spell is known by name and found in your spellbook, every
-- rank of it, so a lower rank cast from a macro shows too.
local _, BT = ...
local CreateFrame, C_Timer = BT.Cpu.For("Modules/UnitFrames/Timers.lua")

local F = BT.UnitFrames
local T = {}
F.Timers = T

local BLANK = "Interface\\Buttons\\WHITE8X8"

-- The heals and the damage over time each class casts, in the order their
-- lanes stack. English names: this client is English, and the names are
-- what the spellbook is searched for.
--
-- ONE HEAL A CLASS (Josh 2026-09-24: "we should only show 1 HoT. Typically
-- I think we'd only track rejuv, renew, and riptide"). The one a healer keeps
-- rolling across a raid; a warlock's damage over time is another matter, and
-- keeps its several lanes. One lane a raid cell is forty containers, not
-- eighty.
T.SPELLS = {
	hot = {
		DRUID = { "Rejuvenation" },
		PRIEST = { "Renew" },
		SHAMAN = { "Riptide" },
	},
	-- THE NAMES ARE FOREVER'S (Josh 2026-12-01: "Let's first scan the game
	-- files and make sure we have an updated list of spells/skills to work
	-- with"). docs/forever-class-spells.md is every class's spells by the
	-- name the installed game gives them, and scripts/audit-stacks.py checks
	-- these lists against it. It found three names from older games:
	-- "Curse of Agony" is "Bane of Agony" now, every Polymorph is called
	-- "Polymorph" but the cow's, and there is no Wyvern Sting.
	--
	-- AND THE DEBUFFS YOU KEEP UP (the same day, after a paladin's judgement
	-- got a lane: "How about additional things to track on enemy nameplates,
	-- like we are doing for judgements? Besides dots that is"). After a
	-- class's damage in its list: what you put on an enemy and put on again
	-- when it runs out. They are in T.MARKS, which gives them one colour of
	-- their own. A name in T.GROUPS is several spells in one lane, where an
	-- enemy can wear one of them at a time.
	dot = {
		DRUID = { "Moonfire", "Insect Swarm", "Rake", "Rip", "Faerie Fire", "Demoralizing Roar" },
		PRIEST = { "Shadow Word: Pain", "Devouring Plague", "Holy Fire", "Vampiric Embrace" },
		WARLOCK = { "Corruption", "Bane of Agony", "Immolate", "Siphon Life", "Bane of Doom", "Curse" },
		HUNTER = { "Serpent Sting", "Hunter's Mark", "Sting" },
		ROGUE = { "Rupture", "Garrote", "Expose Armor", "Hemorrhage" },
		WARRIOR = { "Rend", "Sunder Armor", "Demoralizing Shout", "Thunder Clap" },
		MAGE = { "Fireball", "Pyroblast" },
		SHAMAN = { "Flame Shock", "Stormstrike" },
		-- A PALADIN'S JUDGEMENT (Josh 2026-12-01, Judgement of the Crusader
		-- on his target with 36 seconds left: "let's add that judgement
		-- timer"). The judgement a seal leaves on the enemy, running down
		-- like a warlock's Corruption, so you see when to judge again. The
		-- lane is found by "Judgement" in your book; what it shows is the
		-- debuff, which has the seal's name (T.AURA_IDS).
		PALADIN = { "Judgement" },
	},
	-- YOUR CROWD CONTROL TOO (Josh 2026-11-05: "Can we do the same for CC
	-- spells as well (sap, polymorph, etc)? It should use a different
	-- colour"). A lane each, in the same stack as your damage and under it,
	-- nearest the plate, all in one colour. A spell you can cast on one enemy
	-- at a time, or on a few at once (Frost Nova, Psychic Scream), and none of
	-- the short stuns. Bosses get none: they can't be held.
	cc = {
		ROGUE = { "Sap", "Blind", "Gouge" },
		MAGE = { "Polymorph", "Polymorph: Cow", "Frost Nova" },
		WARLOCK = { "Fear", "Banish", "Howl of Terror", "Death Coil" },
		PRIEST = { "Shackle Undead", "Psychic Scream" },
		DRUID = { "Hibernate", "Entangling Roots" },
		HUNTER = { "Freezing Trap", "Scatter Shot", "Scare Beast" },
		PALADIN = { "Hammer of Justice", "Repentance", "Turn Undead" },
	},
}

-- the debuffs you keep up, among a class's damage: one colour (T.COLOURS.mark)
T.MARKS = {
	["Judgement"] = true, ["Faerie Fire"] = true, ["Demoralizing Roar"] = true, ["Vampiric Embrace"] = true,
	["Curse"] = true, ["Hunter's Mark"] = true, ["Sting"] = true, ["Expose Armor"] = true, ["Hemorrhage"] = true,
	["Sunder Armor"] = true, ["Demoralizing Shout"] = true, ["Thunder Clap"] = true, ["Stormstrike"] = true,
}

-- SEVERAL SPELLS, ONE LANE. An enemy wears one of a warlock's curses and one
-- of a hunter's stings (Serpent Sting is damage and has its own lane). The
-- lane is every one of them you have in your book.
T.GROUPS = {
	["Curse"] = { "Curse of the Elements", "Curse of Recklessness", "Curse of Weakness", "Curse of Tongues",
		"Curse of Exhaustion" },
	["Sting"] = { "Scorpid Sting", "Viper Sting" },
}

-- THE SPELL ON THE ENEMY IS NOT ALWAYS THE ONE IN YOUR BOOK. A trap you lay
-- holds the enemy with a spell of its own, "Freezing Trap Effect", a rank
-- each; the lane looks for those too, once the trap is in your book.
T.AURA_IDS = {
	["Freezing Trap"] = { 3355, 14308, 14309 },
	-- the judgements that stay on the enemy, every rank (the client's spell
	-- tables, build 1.60.1.71139): of the Crusader, of Light, of Wisdom, of
	-- Justice. The others (of Righteousness, of Command, of Fury) hit once
	-- and leave nothing to time.
	["Judgement"] = { 20188, 20300, 20301, 20302, 20303, 21183, 20185, 20344, 20345, 20346, 20186, 20354, 20355, 20184 },
}

-- a colour a lane, by its place in the class's list; crowd control has one
T.COLOURS = {
	hot = { { 0.36, 0.90, 0.46 }, { 0.30, 0.72, 1.00 }, { 1.00, 0.84, 0.36 } },
	dot = { { 0.76, 0.46, 1.00 }, { 1.00, 0.56, 0.22 }, { 1.00, 0.32, 0.30 }, { 0.40, 0.90, 0.80 } },
	cc = { { 0.62, 0.84, 1.00 } },
	-- a debuff you keep up (T.MARKS): gold, apart from the damage's colours
	-- and crowd control's pale blue
	mark = { { 1.00, 0.84, 0.36 } },
}

-- which frames carry which, and how tall a lane is on them. Crowd control
-- comes before damage, so its lanes are the stack's lowest.
T.KINDS = {
	party = { "hot" }, raid = { "hot" }, tank = { "hot" },
	target = { "hot", "cc", "dot" }, focus = { "cc", "dot" }, boss = { "dot" },
	-- OVER EVERY ENEMY (Josh 2026-10-03: "a way for multi dot classes to track
	-- their debuffs on all mobs"), on its nameplate (Modules/Nameplates)
	plate = { "cc", "dot" },
}

-- YOUR TARGET'S, ON ITS PLATE (Josh 2026-10-03: "Remove the DoT bar from the
-- personal resource display - the nameplates version deprecates that"). They
-- went over the resource display under your character from 2026-09-24; every
-- enemy's plate has them now, your target's included, so they are on the
-- plate alone, and over the target frame when its plate does not carry them.
--
-- WHEN THE PLATE CARRIES THEM (2026-10-17, audit). The target frame lost its
-- lanes whenever the module was on, but only the first twenty plates wear
-- ours: with the game's enemy plates switched off, a target out of plate
-- range, or one on a later token in a crowded pull, no timer showed anywhere.
-- The lanes can only be made out of a fight, and which plate is your target
-- changes in one, so the target frame keeps its lanes always and they are
-- put out of sight (alpha, which the client allows in a fight) while your
-- target's plate wears ours with lanes on it (T.PaintTargetDots).
function T.OnPlates()
	return BT.Enabled and BT.Enabled("nameplates") and true or false
end

-- what a frame of this kind shows
function T.Kinds(kind)
	return T.KINDS[kind]
end
T.LANE_H = { party = 3, target = 3, focus = 3, boss = 3, raid = 2, tank = 2 }
-- THICKER, AND SEE-THROUGH (Josh 2026-09-24: "can we make the DoT bars
-- thicker and add a bit of transparency?"). Above the frame they have the
-- room, and they are over the world rather than over the frame, where a
-- solid bar reads as something stuck to the screen.
-- TALLER, FOR THE SPELL'S PICTURE (Josh 2026-10-03: "Can we include small
-- spell icons on the dot timers ... Probably have to make the bars a bit
-- taller too"): five was a line; ten holds a picture you can tell apart
T.DOT_H = 10
T.DOT_ALPHA, T.DOT_BACK = 0.75, 0.3
-- OVER A NAMEPLATE (Josh 2026-10-03: "make them a bit thicker and much
-- shorter so they are readable above nameplates", then "make them the same
-- width as the bar"): as wide as the plate kind says (laneW), and this thick
T.PLATE_H = 9

-- A BIGGER PICTURE THAN BAR (Josh 2026-10-04: "Do we have room to make the
-- spell icon larger on the DoT timers?"). The picture was a square as tall as
-- its bar, seven units across on a plate once its edge was taken off. A lane
-- of damage is ICON_MORE taller than its bar now, the picture that tall, and
-- the bar keeps its height in the middle of the lane beside it.
T.ICON_MORE = 4

-- how tall a whole lane of damage is - its picture - and how tall a heal's,
-- which is its bar (T.Height)
function T.LaneHeight(kind, which)
	local h = T.Height(kind, which)
	return T.Above(which) and (h + T.ICON_MORE) or h
end

-- how tall a lane's bar is: a heal's by the frame's size, damage's thicker
function T.Height(kind, which)
	if kind == "plate" then
		return T.PLATE_H
	end
	if T.Above(which) then
		return T.DOT_H
	end
	return T.LANE_H[kind] or 3
end

-- how wide a lane is on a frame, and how far in from its left edge: the
-- frame's width less two at each side, or a plate's short lane, centred
function T.LaneWidth(b)
	local spec = b and b.bmSpec or {}
	return spec.laneW or ((spec.w or 100) - 4)
end

local function laneX(b)
	local spec = b and b.bmSpec or {}
	if spec.laneW and spec.w then
		return math.floor((spec.w - spec.laneW) / 2 + 0.5)
	end
	return 2
end
T.MAX_LANES = { hot = 1, dot = 7, cc = 4 }
-- how many a made-up frame wears (T.Show)
T.FAKE_LANES = 4
-- the last seconds, counted down; a blink gets shorter the nearer the end.
-- DAMAGE FROM THREE (Josh 2026-10-03: "I think we should start the dot
-- blinker at 3 seconds"), AND HEALS (2026-10-04: "make heals also 3
-- seconds"). Why short: "if it blinks too long, it will just become
-- distracting and kind of lose its attention grabbing value". Kept one a
-- kind, so either can move again on its own.
T.BLINK_FROM = { hot = 3, dot = 3 }

local function inCombat()
	return InCombatLockdown and InCombatLockdown() or false
end

local function myClass()
	if not UnitClass then
		return nil
	end
	local _, token = UnitClass("player")
	return type(token) == "string" and token or nil
end

-- the names this class could track, `which` being "hot" or "dot"
function T.Spells(which, class)
	return (T.SPELLS[which] or {})[class or myClass() or ""] or {}
end

-- A SPELL KEEPS ITS COLOUR, WHEREVER IT GOES: its place in the class's list
function T.Colour(which, name, class)
	if which == "dot" and T.MARKS[name] then
		return T.COLOURS.mark[1]
	end
	local list = T.COLOURS[which]
	for i, n in ipairs(T.Spells(which, class)) do
		if n == name then
			return list[((i - 1) % #list) + 1]
		end
	end
	return list[1]
end

-- (2026-10-05, cleanup) The lanes stack in the class's order. Your own order
-- (Josh 2026-09-24), a switch for each spell and the switches for the blink
-- went with the settings canvas, and so did the code that read them.

-- BLINK AS IT RUNS OUT (Josh 2026-09-24). In its last seconds a lane's empty
-- part flashes red, under the bar that is left: the countdown number that
-- started this went ("I think we can completely remove the number countdown
-- now. This is attention grabbing enough"). Heals and damage both blink.

-- the flash's red, 0-255 as an inline texture takes it
T.COVER = { 255, 92, 77 }

-- the spells a frame of this kind shows, with their colours and the lane
-- each takes: { { which, name, colour, slot }, ... }. Heals and damage count
-- their lanes from the top each - a frame is a friend or an enemy, never
-- both, so the two never show at once.
function T.Lanes(kind)
	local out = {}
	for _, which in ipairs(T.Kinds(kind) or {}) do
		local slot = 0
		for _, name in ipairs(T.Spells(which)) do
			if slot < (T.MAX_LANES[which] or 1) then
				slot = slot + 1
				out[#out + 1] = { which = which, name = name, colour = T.Colour(which, name), slot = slot }
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------------------
-- Every rank of a spell, from the spellbook
-- ---------------------------------------------------------------------------

local ids -- [name] = { [spellID] = true }

local function add(out, name, id)
	if type(name) == "string" and type(id) == "number" then
		out[name] = out[name] or {}
		out[name][id] = true
	end
end

local function readBook()
	local out = {}
	pcall(function()
		if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemInfo then
			local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
			for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
				local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
				if info then
					for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
						local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
						if item then
							add(out, item.name, item.spellID or item.actionID)
						end
					end
				end
			end
		elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
			local book = _G.BOOKTYPE_SPELL or "spell"
			for tab = 1, GetNumSpellTabs() do
				local _, _, offset, n = GetSpellTabInfo(tab)
				for i = offset + 1, offset + n do
					local _, id = GetSpellBookItemInfo(i, book)
					add(out, GetSpellBookItemName(i, book), id)
				end
			end
		end
	end)
	-- and whatever rank the name itself resolves to, should the book list
	-- only the highest
	for _, list in pairs(T.SPELLS) do
		for _, names in pairs(list) do
			for _, name in ipairs(names) do
				local id
				if C_Spell and C_Spell.GetSpellInfo then
					local ok, info = pcall(C_Spell.GetSpellInfo, name)
					id = ok and type(info) == "table" and info.spellID or nil
				elseif GetSpellInfo then
					local ok, _, _, _, _, _, _, sid = pcall(GetSpellInfo, name)
					id = ok and sid or nil
				end
				add(out, name, id)
			end
		end
	end
	for name, extra in pairs(T.AURA_IDS) do
		if out[name] then
			for _, id in ipairs(extra) do
				add(out, name, id)
			end
		end
	end
	return out
end

-- THE TALENTS YOU HAVE POINTS IN, by name: { [name] = true }, and how many.
-- The talents are the game's trait nodes (Modules/Upgrades/Read.lua,
-- Rd.Traits, reads them the same way).
--
-- HERE, AND KEPT (the review, 2026-12-01). The resource display read them
-- for its stacks and the nameplates reached into it for theirs, each walking
-- the whole tree whenever the spellbook changed: mounting, a druid's form.
-- They are read once and kept until a talent moves (T.DropTalents, on
-- TRAIT_CONFIG_UPDATED and PLAYER_TALENT_UPDATE).
--
-- NONE IS NOT KEPT (Josh 2026-12-30: "my 3 seal bars arent showing on
-- personal resource display"). At a login or a /reload the game may have no
-- talents to give yet. That was kept as "no talents", and with no talent
-- moving nothing asked again, so the rows were missing for the whole
-- session. An answer with nothing in it, or with a talent the game could not
-- name, stands for a second. T.TALENT_LOOKS are the seconds after a loading
-- screen at which it is asked again, until there is a whole one, and then
-- those who show things by talent are told (T.OnTalents). They are told once
-- after each loading screen, whoever it was that read them whole: a nameplate
-- asking between two looks used to end the looks with nobody told (review,
-- 2027-01-01).
local talents, talentCount
local talentsAt -- when an answer that may not be the whole one was read

local function hidden(v)
	return issecretvalue and issecretvalue(v) or false
end

function T.DropTalents()
	talents, talentCount, talentsAt = nil, nil, nil
end

-- whether the talents have been read whole
function T.TalentsRead()
	return talents ~= nil and talentsAt == nil
end

-- your talents by name, how many, and whether that is all of them
function T.Talents()
	local at = type(GetTime) == "function" and GetTime() or 0
	if talents and not (talentsAt and at - talentsAt >= 1) then
		return talents, talentCount, talentsAt == nil
	end
	local found, n, unnamed = {}, 0, false
	local whole = pcall(function()
		local config = C_ClassTalents.GetActiveConfigID()
		local info = config and C_Traits.GetConfigInfo(config)
		for _, tree in ipairs(info and info.treeIDs or {}) do
			for _, node in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
				local nodeInfo = C_Traits.GetNodeInfo(config, node)
				local entry = nodeInfo and nodeInfo.activeEntry and nodeInfo.activeEntry.entryID
				local rank = nodeInfo and nodeInfo.currentRank
				if entry and type(rank) == "number" and not hidden(rank) and rank > 0 then
					local e = C_Traits.GetEntryInfo(config, entry)
					local d = e and e.definitionID and C_Traits.GetDefinitionInfo(e.definitionID)
					local names = { d and d.overrideName or false }
					for _, id in ipairs({ d and d.spellID or false, d and d.overriddenSpellID or false }) do
						if type(id) == "number" and not hidden(id) and C_Spell and C_Spell.GetSpellName then
							names[#names + 1] = C_Spell.GetSpellName(id) or false
						end
					end
					local named = false
					for _, name in ipairs(names) do
						if type(name) == "string" and not hidden(name) and name ~= "" then
							named = true
							if not found[name] then
								found[name] = true
								n = n + 1
							end
						end
					end
					unnamed = unnamed or not named
				end
			end
		end
	end)
	talents, talentCount = found, n
	talentsAt = (not whole or n == 0 or unnamed) and at or nil
	return found, n, talentsAt == nil
end

-- whether you have what gives a buff or a debuff, by the line's name
-- ({ name, ids }): a talent you have points in, a spell in your book, or a
-- spell the game says is yours by one of the line's numbers
function T.Known(spec, have)
	if (have or T.Talents())[spec.name] then
		return true
	end
	local book = T.Ids(spec.name)
	if type(book) == "table" and next(book) ~= nil then
		return true
	end
	local ask = rawget(_G, "IsPlayerSpell") or rawget(_G, "IsSpellKnown")
	if type(ask) == "function" then
		for _, id in ipairs(spec.ids or {}) do
			local ok, known = pcall(ask, id)
			if ok and known == true then
				return true
			end
		end
	end
	return false
end

do
	local watch = CreateFrame("Frame")
	for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE", "PLAYER_ENTERING_WORLD" }) do
		pcall(watch.RegisterEvent, watch, event)
	end
	T.TALENT_LOOKS = { 1, 3, 8, 20 }
	local told, run = {}, 0
	function T.OnTalents(fn)
		told[#told + 1] = fn
	end
	-- asked again until they are read whole; `run` ends the looks of a
	-- loading screen before this one
	local function look(mine, i)
		if mine ~= run then
			return
		end
		T.Talents()
		if T.TalentsRead() then
			for _, fn in ipairs(told) do
				pcall(fn)
			end
		elseif T.TALENT_LOOKS[i + 1] then
			C_Timer.After(T.TALENT_LOOKS[i + 1] - T.TALENT_LOOKS[i], function() look(mine, i + 1) end)
		end
	end
	T.talentWatch = watch
	watch:SetScript("OnEvent", function(_, event)
		T.DropTalents()
		if event == "PLAYER_ENTERING_WORLD" and C_Timer and C_Timer.After then
			run = run + 1
			local mine = run
			T.Talents()
			C_Timer.After(T.TALENT_LOOKS[1], function() look(mine, 1) end)
		end
	end)
end

-- NOT FOUND IS NOT FINAL (Josh 2026-09-24: no bar at all on the first
-- try). The frames are dressed at login, which can be before the client has
-- filled the spellbook in; the empty answer was kept, and nothing asked
-- again. A spell not found is looked for again, at most once a second.
local readAt = -math.huge

local function now()
	return type(GetTime) == "function" and GetTime() or 0
end

local function bookIds(name)
	if not ids or (ids[name] == nil and now() - readAt >= 1) then
		ids = readBook()
		readAt = now()
	end
	return ids[name]
end

function T.Ids(name)
	local group = T.GROUPS[name]
	if not group then
		return bookIds(name)
	end
	-- a lane of several spells: every rank of each one you have
	local out
	for _, member in ipairs(group) do
		for id in pairs(bookIds(member) or {}) do
			out = out or {}
			out[id] = true
		end
	end
	return out
end

-- the same spells as a string, to tell whether a lane's are still the ones
-- the book has (a new rank is a new spell ID)
local function signature(set)
	local list = {}
	for id in pairs(set or {}) do
		list[#list + 1] = id
	end
	table.sort(list)
	return table.concat(list, ",")
end

-- ---------------------------------------------------------------------------
-- The flash: a colour against the seconds left, as a step curve
-- ---------------------------------------------------------------------------

-- how far each lane got, for T.Report (Over-time bars, on the Testing page):
-- buttons the client asked us to dress, duration bars and flashes it took
T.seen = { inits = 0, bars = 0, texts = 0 }

-- THE FLASH IS THE CLIENT'S (Josh 2026-09-24, /bt timers in game: 530
-- buttons dressed, 530 bars taken, blinks 0). No script of ours runs on the
-- client's aura buttons, so nothing of ours can blink one. What it will run
-- is a duration TEXT whose colour it takes from a curve over the time left,
-- every frame - and a text can be a picture: an inline texture exactly the
-- lane's size, red. The curve switches it on and off in the last seconds,
-- each half-blink shorter than the last (under a tenth of a second at the
-- very end, about 0.3 seconds when it starts from 3 seconds), and
-- keeps it out of sight before.
-- One curve for heals and one for damage, each from its own T.BLINK_FROM.
local curves = {}
function T.BlinkCurve(which)
	which = which == "hot" and "hot" or "dot"
	if curves[which] then
		return curves[which]
	end
	local from = T.BLINK_FROM[which]
	pcall(function()
		local c = C_CurveUtil.CreateColorCurve()
		c:SetType(Enum.LuaCurveType.Step)
		local at, lit = 0, true
		while at < from do
			c:AddPoint(at, CreateColor(1, 1, 1, lit and 1 or 0))
			at = at + 0.07 + 0.09 * at
			lit = not lit
		end
		c:AddPoint(from, CreateColor(1, 1, 1, 0))
		curves[which] = c
	end)
	return curves[which]
end

-- the options the flash is handed over with: the lane-sized red picture as
-- its whole text, our own binding (looked at every frame, the blink being in
-- its colour), and the curve for heals or for damage
local function flashOptions(w, h, which)
	local c = T.BlinkCurve(which)
	local prop = Enum and Enum.DurationTextBindingProperty and Enum.DurationTextBindingProperty.RemainingDuration
	if not (c and prop) then
		return nil
	end
	local r = T.COVER
	local strip = ("|T%s:%d:%d:0:0:8:8:0:8:0:8:%d:%d:%d|t"):format(BLANK, h, w, r[1], r[2], r[3])
	local opts = {
		textColor = { curve = c, property = prop },
		textFormat = { formatString = strip, components = {} },
	}
	pcall(function()
		local binding = C_DurationUtil.CreateDurationTextBinding()
		binding:SetUpdateInterval(0)
		binding:SetZeroDurationText("")
		binding:SetExpiredText("")
		opts.binding = binding
	end)
	return opts
end
T.FlashOptions = flashOptions

-- ---------------------------------------------------------------------------
-- A lane: one container, one button, one bar
-- ---------------------------------------------------------------------------

-- A lane, bottom to top: the dark track, the red flash, the bar. UNDER THE
-- BAR (Josh 2026-09-24: "it is sitting on top of the green bar... can it go
-- under?"): what is left of the spell stays in its colour, and the part that
-- has run out flashes red behind it. Each is a frame of its own, a level
-- apart, because a frame always draws over its parent's own textures - the
-- flash, as the button's own text, was hidden under the bar at first.
-- the room the spell's picture takes at a lane's left end: a square as tall as
-- the lane, and a pixel after it; none on a heal's lane
function T.IconRoom(h, above)
	return above and (h + 1) or 0
end

-- `h` is the whole lane's height and `barH` its bar's, in the lane's middle
-- after the picture (the same as `h` on a heal's lane)
local function laneButton(w, h, colour, above, barH)
	barH = barH or h
	return function(b)
		T.seen.inits = T.seen.inits + 1
		b:SetSize(w, h)
		pcall(b.SetMouseClickEnabled, b, false)
		pcall(b.SetMouseMotionEnabled, b, false)
		local level = b:GetFrameLevel() or 1
		-- THE SPELL'S PICTURE AT THE LEFT (Josh 2026-10-03: "Can we include
		-- small spell icons on the dot timers"): on damage's lanes, a square as
		-- tall as the lane with the aura's own picture in it, which the client
		-- puts there as on any aura button (SetIcon), and the bar after it. A
		-- heal's lane is a hairline along a cell, with no room for one.
		local left = T.IconRoom(h, above)
		if left > 0 then
			local edge = b:CreateTexture(nil, "BACKGROUND", nil, 1)
			edge:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
			edge:SetSize(h, h)
			edge:SetColorTexture(0, 0, 0, 0.85)
			local icon = b:CreateTexture(nil, "ARTWORK")
			icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
			icon:SetSize(h - 2, h - 2)
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			if b.SetIcon then
				pcall(b.SetIcon, b, icon)
			end
			b.bmIcon = icon
		end
		local bw = w - left
		-- the bar's strip: after the picture, as tall as the bar, in the
		-- middle of the lane
		local function strip(region)
			region:SetPoint("LEFT", b, "LEFT", left, 0)
			region:SetPoint("RIGHT", b, "RIGHT", 0, 0)
			region:SetHeight(barH)
		end
		local bg = b:CreateTexture(nil, "BACKGROUND")
		strip(bg)
		bg:SetColorTexture(0, 0, 0, above and T.DOT_BACK or 0.5)
		-- OVERSIZED, AND CUT TO THE LANE (Josh 2026-09-24: "the red bar
		-- still doesn't cover the full rail"): the client drew the picture
		-- short of the lane's end - by whatever it scales a text's picture
		-- by - so it is made twice the lane's width and a few pixels taller,
		-- and the frame it is on clips it to the lane's own edges
		local opts = flashOptions(bw * 2, barH + 6, above and "dot" or "hot")
		if opts and b.SetDurationText then
			-- the client only asks that the text be somewhere inside the button
			local under = CreateFrame("Frame", nil, b)
			strip(under)
			under:SetFrameLevel(level + 1)
			if under.SetClipsChildren then
				under:SetClipsChildren(true)
			end
			b.bmCountFrame = under
			local text = under:CreateFontString(nil, "OVERLAY")
			pcall(text.SetFont, text, BT.Fonts.Face("num") or _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
				BT.Fonts.Size(10), "")
			-- from where the bar starts, as wide as the picture makes it
			text:SetPoint("LEFT", b, "LEFT", left, 0)
			text:SetJustifyH("LEFT")
			text:SetWordWrap(false)
			local ok, err = pcall(b.SetDurationText, b, text, opts)
			if ok then
				T.seen.texts = T.seen.texts + 1
			elseif not T.seen.textRefused then
				T.seen.textRefused = tostring(err)
			end
		end
		local bar = CreateFrame("StatusBar", nil, b)
		strip(bar)
		bar:SetFrameLevel(level + 2)
		bar:SetStatusBarTexture(BLANK)
		bar:SetStatusBarColor(colour[1], colour[2], colour[3], above and T.DOT_ALPHA or 1)
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(1)
		b.bmBar = bar
		local dir = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime
		if b.SetDurationBar then
			local ok, err = pcall(b.SetDurationBar, b, bar, { direction = dir })
			if ok then
				T.seen.bars = T.seen.bars + 1
			elseif not T.seen.barRefused then
				T.seen.barRefused = tostring(err)
			end
		else
			T.seen.barRefused = "the button has no SetDurationBar"
		end
	end
end
T.LaneButton = laneButton

local function laneFor(b, set, lane)
	local kind = set.kind
	local h = T.Height(kind, lane.which)
	local w = T.LaneWidth(b)
	local spells = T.Ids(lane.name)
	if not (spells and next(spells)) then
		return nil
	end
	local spec = {
		key = "timer", max = 1, size = w, cellH = h, inside = true, flowAt = "TOPLEFT",
		filter = lane.which == "hot" and "HELPFUL|PLAYER" or "HARMFUL|PLAYER",
		candidate = { includeSpellIDs = spells },
		init = laneButton(w, h, lane.colour, T.Above(lane.which)),
	}
	local c = F.Auras.Container(set.host, spec, set.unit or b.bmUnit)
	if not c then
		return nil
	end
	c.bmSig = signature(spells)
	return c
end

-- WHERE A LANE GOES. Your one heal sits along the top of the health, inside
-- the frame, above the name. DAMAGE GOES ABOVE THE FRAME (Josh 2026-09-24,
-- a warlock's target in game: the third lane, Immolate, ran straight through
-- the enemy's name): a warlock keeps three or four going, and stacked
-- inside they reach the name; stacked upwards from the frame's top edge
-- they cover nothing.
function T.Above(which)
	return which == "dot" or which == "cc"
end

-- how far above a frame its damage starts: a pixel clear of it, and over a
-- plate clear of the threat ring and the target's outline outside it as well
local function clearOf(b)
	return (b.bmSpec and b.bmSpec.plate) and 5 or 1
end

-- `dx` moves it right of the lane's start (a made-up lane's bar, after its
-- picture: T.Show)
-- `dy` moves it down from the lane's top (a made-up lane's bar, in the
-- middle of its lane)
local function place(c, b, i, kind, which, dx, dy)
	local h = T.LaneHeight(kind, which)
	c:ClearAllPoints()
	if T.Above(which) then
		-- the lane's top edge, so the first one's bottom is clear of the
		-- frame and each next one a lane higher
		c:SetPoint("TOPLEFT", b, "TOPLEFT", laneX(b) + (dx or 0), clearOf(b) + h + (i - 1) * (h + 1) - (dy or 0))
	else
		c:SetPoint("TOPLEFT", b.health, "TOPLEFT", 0, -(i - 1) * (h + 1))
	end
end
T.Place = place

-- ALL YOUR DAMAGE IN ONE STACK, NO GAPS (Josh 2026-10-03: "can we collapse
-- them down now so we don't have blank bars for missing dots? They would just
-- be sorted by the order in the options"). Each spell had a container of its
-- own, kept in its place whether the spell was up or not. They are one
-- container now, a group in it for each spell in the class's order, each
-- group on a line of its own, growing up from the frame. The client's flow
-- layout gives a line only to a group with an aura in it, so the spells that
-- are up stack with nothing between them - in a fight too, as the client
-- lays them out itself. Each group has its spell's own button, so its own
-- colour.
local function dotSignature(lanes)
	local parts = {}
	for _, lane in ipairs(lanes) do
		parts[#parts + 1] = lane.name .. "=" .. signature(T.Ids(lane.name))
	end
	return table.concat(parts, ";")
end

local function dotStack(b, set, lanes)
	-- NONE KNOWN, NONE MADE (2026-10-17, audit): a class that knows none of
	-- its damage yet (a rogue below 14, a warrior below 4) made a container,
	-- hid it and made another at the next rebuild, on every frame, at every
	-- SPELLS_CHANGED - and the client never gives a frame back
	local any = false
	for _, lane in ipairs(lanes) do
		local spells = T.Ids(lane.name)
		if spells and next(spells) then
			any = true
			break
		end
	end
	if not any then
		return nil
	end
	local h, barH = T.LaneHeight(set.kind, "dot"), T.Height(set.kind, "dot")
	local w = T.LaneWidth(b)
	local ok, c = pcall(CreateFrame, "AuraContainer", nil, set.host, "CustomAuraContainerTemplate")
	if not (ok and c and c.AddAuraGroup) then
		return nil
	end
	pcall(c.SetEditModePreviewEnabled, c, false)
	local dir = AnchorUtil and AnchorUtil.FlowDirection
	if c.SetFlowLayoutAnchorPoint then
		pcall(c.SetFlowLayoutAnchorPoint, c, "BOTTOMLEFT")
	end
	if dir and c.SetFlowLayoutGrowthDirection then
		pcall(c.SetFlowLayoutGrowthDirection, c, dir.Right, dir.Up)
	end
	if c.SetFlowLayoutMaximumLineSize then
		pcall(c.SetFlowLayoutMaximumLineSize, c, w)
	end
	pcall(c.SetUnit, c, set.unit or b.bmUnit or "player")
	local made = 0
	for i, lane in ipairs(lanes) do
		local spells = T.Ids(lane.name)
		if spells and next(spells) then
			local added = pcall(c.AddAuraGroup, c, lane.name, "HARMFUL|PLAYER", {
				maxFrameCount = 1,
				initializeFrame = laneButton(w, h, lane.colour, true, barH),
				candidateFilters = { includeSpellIDs = spells },
				layout = { elementSpacing = 1, lineSpacing = 1, groupLineSpacing = 1, forceNewLine = true,
					elementWidth = w, elementHeight = h, layoutIndex = i },
			})
			if added then
				made = made + 1
			end
		end
	end
	if made == 0 then
		c:Hide()
		return nil
	end
	c.bmSig = dotSignature(lanes)
	return c
end
T.DotStack = dotStack

-- the stack's foot on the frame's top edge, at the lanes' left
local function placeStack(c, b)
	c:ClearAllPoints()
	c:SetPoint("BOTTOMLEFT", b, "TOPLEFT", laneX(b), clearOf(b))
end

local function drop(set, c)
	pcall(c.SetEnabled, c, false)
	c:Hide()
	for n = #set.list, 1, -1 do
		if set.list[n] == c then
			table.remove(set.list, n)
		end
	end
end

-- every button that wears lanes, to lay them out again when the plates go
-- on or off or a new rank is learned
local wearing = setmetatable({}, { __mode = "k" })
local pending, regen

local function afterFight()
	pending = true
	if not regen then
		regen = CreateFrame("Frame")
		regen:RegisterEvent("PLAYER_REGEN_ENABLED")
		regen:SetScript("OnEvent", function()
			if pending then
				pending = false
				T.Rebuild()
			end
		end)
	end
end

-- The lanes on one button, made, moved or put away to match the spells you
-- know.
-- Out of combat only: the containers are the client's.
function T.Build(b)
	local set = b and b.bmAuras
	if not (set and T.KINDS[set.kind]) then
		return 0
	end
	if inCombat() then
		afterFight()
		return 0
	end
	wearing[b] = true
	set.timers = set.timers or {}
	local want = {}
	local dots = {}
	for _, lane in ipairs(T.Lanes(set.kind)) do
		if T.Above(lane.which) then
			-- your crowd control and damage go in one stack (dotStack, below)
			dots[#dots + 1] = lane
		else
			T.BuildLane(b, set, lane, want)
		end
	end
	if #dots > 0 then
		want.dot = true
		local c = set.timers.dot
		if c and c.bmSig ~= dotSignature(dots) then
			drop(set, c)
			c = nil
		end
		if not c then
			c = dotStack(b, set, dots)
			if c then
				set.list[#set.list + 1] = c
				pcall(c.SetEnabled, c, not set.off and not set.paused)
			end
			set.timers.dot = c
		end
		if c then
			placeStack(c, b)
			c:Show()
		end
	end
	if set.kind == "target" then
		T.PaintTargetDots()
	end
	local shown = 0
	for key, c in pairs(set.timers) do
		if not want[key] then
			drop(set, c)
			set.timers[key] = nil
		else
			shown = shown + 1
		end
	end
	return shown
end

-- one heal's lane, a container of its own, made or moved
function T.BuildLane(b, set, lane, want)
	local key = lane.which .. ":" .. lane.name
	want[key] = true
	local c = set.timers[key]
	local spells = T.Ids(lane.name)
	if c and c.bmSig ~= signature(spells) then
		drop(set, c)
		c = nil
	end
	if not c then
		c = laneFor(b, set, lane)
		if c then
			set.list[#set.list + 1] = c
			pcall(c.SetEnabled, c, not set.off and not set.paused)
		end
		set.timers[key] = c
	end
	if c then
		place(c, b, lane.slot, set.kind, lane.which)
		c:Show()
	end
end

-- every button, after the plates go on or off or a new rank
function T.Rebuild()
	if inCombat() then
		afterFight()
		return
	end
	ids = nil
	for b in pairs(wearing) do
		T.Build(b)
	end
end

-- called by Auras.Attach, once a button has its rows
function T.Attach(b)
	return T.Build(b)
end

-- the target frame's damage, out of sight while your target's plate wears
-- ours with lanes on it (F.TargetOnPlate, Modules/Nameplates) and in sight
-- otherwise; by alpha, so in a fight too. True when the plate has them.
function T.PaintTargetDots()
	local onPlate = T.OnPlates() and F.TargetOnPlate and F.TargetOnPlate() or false
	for b in pairs(wearing) do
		local set = b.bmAuras
		local c = set and set.kind == "target" and set.timers and set.timers.dot
		if c then
			pcall(c.SetAlpha, c, onPlate and 0 or 1)
		end
	end
	return onPlate and true or false
end

-- Over-time bars, on the Testing page: where the lanes got to, from the
-- spells found to the blink
local function say(...)
	BT.Util.Print(...)
end

function T.Report()
	local class = myClass()
	say(("Over-time bars: %s"):format(tostring(class)))
	for _, which in ipairs({ "hot", "cc", "dot" }) do
		for _, name in ipairs(T.Spells(which, class)) do
			local list = {}
			for id in pairs(T.Ids(name) or {}) do
				list[#list + 1] = tostring(id)
			end
			table.sort(list)
			say(("  %s lane · spell IDs %s"):format(name,
				#list > 0 and table.concat(list, ",") or "|cffff6b6bnone found|r"))
		end
	end
	local frames = 0
	for b in pairs(wearing) do
		frames = frames + 1
		local set = b.bmAuras
		if set and set.timers and (set.unit == "player" or set.kind == "target") then
			local who = set.unit == set.kind and (set.kind .. " frame")
				or ("%s frame (%s)"):format(set.kind, tostring(set.unit))
			for key, c in pairs(set.timers) do
				local kids = c.GetNumChildren and c:GetNumChildren() or 0
				local lane = key == "dot" and "damage lanes" or ((key:match(":(.+)$") or key) .. " lane")
				local seen = c:IsVisible() and (c:GetAlpha() or 1) > 0
				say(("  %s · %s · on screen %s · buttons %d"):format(who, lane, seen and "yes" or "no", kids))
			end
		end
	end
	local s = T.seen
	say(("  frames with lanes %d · buttons dressed %d · duration bars taken %d · flashes taken %d")
		:format(frames, s.inits, s.bars, s.texts))
	if s.barRefused then
		say("  |cffff6b6bduration bar refused|r " .. s.barRefused:sub(1, 120))
	end
	if s.textRefused then
		say("  |cffff6b6bflash refused|r " .. s.textRefused:sub(1, 120))
	end
	if not (T.BlinkCurve("hot") and T.BlinkCurve("dot")) then
		say("  |cffff6b6bno colour curve|r, so BeebMod can't draw the flash")
	end
end

-- a new rank learned, or the book read for the first time at login
local watch = CreateFrame and CreateFrame("Frame")
if watch then
	watch:RegisterEvent("SPELLS_CHANGED")
	watch:RegisterEvent("PLAYER_ENTERING_WORLD")
	watch:SetScript("OnEvent", function()
		T.Rebuild()
	end)
end

-- ---------------------------------------------------------------------------
-- The made-up frames: bars drawn by us, part run down, the last one blinking
-- ---------------------------------------------------------------------------

local FAKE_LEFT = { 0.8, 0.45, 0.6, 0.3 }

-- `d` is the made-up unit's data, whose reaction says friend or enemy
function T.Show(b, kind, d)
	b.bmFakeTimers = b.bmFakeTimers or {}
	local lanes = T.Kinds(kind) and T.Lanes(kind) or {}
	-- a made-up friend shows your heals, a made-up enemy your damage (by its
	-- reaction, 2026-10-17, audit: the hostile made-up target wore a heal)
	local friendly = kind ~= "boss" and kind ~= "focus"
	if d and d.reaction then
		friendly = d.reaction == "friendly"
	end
	-- and one lane of crowd control at most: an enemy is seldom held twice
	-- and four lanes of damage at most: a made-up enemy shows the look, and
	-- a class has up to seven with the debuffs it keeps up (T.MARKS)
	local mine, held, dots = {}, false, 0
	for _, lane in ipairs(lanes) do
		if (lane.which == "hot") == friendly and not (lane.which == "cc" and held)
			and not (lane.which == "dot" and dots >= T.FAKE_LANES) then
			mine[#mine + 1] = lane
			held = held or lane.which == "cc"
			dots = dots + (lane.which == "dot" and 1 or 0)
		end
	end
	local n = 0
	for _, lane in ipairs(mine) do
		do
			n = n + 1
			local f = b.bmFakeTimers[n]
			if not f then
				f = CreateFrame("StatusBar", nil, b)
				f:SetStatusBarTexture(BLANK)
				f.bg = f:CreateTexture(nil, "BACKGROUND")
				f.bg:SetAllPoints()
				f.bg:SetColorTexture(0, 0, 0, 0.5)
				f:SetMinMaxValues(0, 1)
				b.bmFakeTimers[n] = f
			end
			-- the lane's height (its picture's) and its bar's
			local h, barH = T.LaneHeight(kind, lane.which), T.Height(kind, lane.which)
			local above = T.Above(lane.which)
			-- the spell's picture at the lane's left, the bar after it in the
			-- middle of the lane, as on a real one (laneButton)
			local left = T.IconRoom(h, above)
			f:SetFrameLevel((b:GetFrameLevel() or 1) + 4)
			f:SetSize(T.LaneWidth(b) - left, barH)
			place(f, b, n, kind, lane.which, left, math.floor((h - barH) / 2))
			if above then
				if not f.icon then
					f.edge = f:CreateTexture(nil, "BACKGROUND", nil, 1)
					f.edge:SetColorTexture(0, 0, 0, 0.85)
					f.icon = f:CreateTexture(nil, "ARTWORK")
					f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				end
				f.edge:ClearAllPoints()
				f.edge:SetPoint("RIGHT", f, "LEFT", -1, 0)
				f.edge:SetSize(h, h)
				f.icon:ClearAllPoints()
				f.icon:SetPoint("TOPLEFT", f.edge, "TOPLEFT", 1, -1)
				f.icon:SetSize(h - 2, h - 2)
				local ids = T.Ids(lane.name)
				local id = ids and next(ids)
				f.icon:SetTexture(id and F.Auras.SpellIcon(id) or 134400)
				f.edge:Show()
				f.icon:Show()
			elseif f.icon then
				f.edge:Hide()
				f.icon:Hide()
			end
			f.bg:SetColorTexture(0, 0, 0, above and T.DOT_BACK or 0.5)
			f:SetStatusBarColor(lane.colour[1], lane.colour[2], lane.colour[3], above and T.DOT_ALPHA or 1)
			-- the last one nearly run out, and blinking, as it would with a
			-- second or two left
			local last = n == #mine
			f:SetValue(last and 0.12 or FAKE_LEFT[((n - 1) % #FAKE_LEFT) + 1])
			f:SetAlpha(1)
			-- the flash: between the track and the bar, as on a real lane
			if not f.cover then
				f.cover = f:CreateTexture(nil, "BORDER")
				f.cover:SetAllPoints()
				f.cover:SetColorTexture(T.COVER[1] / 255, T.COVER[2] / 255, T.COVER[3] / 255, 1)
			end
			f:SetScript("OnUpdate", last and function(self, elapsed)
				self.t = (self.t or 0) + elapsed
				self.cover:SetAlpha(math.floor(self.t / 0.18) % 2 == 0 and 1 or 0)
			end or nil)
			f.cover:SetAlpha(0)
			f:Show()
		end
	end
	for i = n + 1, #b.bmFakeTimers do
		b.bmFakeTimers[i]:Hide()
	end
	return n
end

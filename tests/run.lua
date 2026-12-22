-- Headless tests for the parts that are pure Lua: names and keys, sightings,
-- guild history, notes and tags, search and prune.
--   lua tests/run.lua
-- first, before any addon file: string.format as the game's Lua 5.1 does it,
-- and the client's secrets (tests/strict.lua)
local Strict = dofile("tests/strict.lua")
local failures = 0
local function check(ok, what)
	print((ok and "ok   " or "FAIL ") .. what)
	if not ok then failures = failures + 1 end
end

-- 0b. THE TEXT COLOURS, ONCE (2026-11-06, audit): text takes its shade from
-- BT.TEXT (Core/Init.lua). A grey written out by hand is a new near-copy of
-- one already there. White, black and the colours that mean something are
-- the ones allowed, each where it is.
do
	local ALLOWED = {
		["1, 1, 1"] = true, ["0, 0, 0"] = true,
		["0.03, 0.06, 0.05"] = true, -- a dark word on a light button (UI/Welcome.lua)
		["0.95, 0.72, 0.30"] = true, -- a warning (Modules/Ledger/Find.lua)
		["0.86, 0.82, 0.58"] = true, -- a buff's time, in the timers' gold (Modules/UnitFrames/Buffs.lua)
		["1, 0.80, 0.78"] = true, -- a charmed name (Modules/UnitFrames/Unit.lua)
		["0.95, 0.90, 0.80"] = true, -- a card's name (Modules/Expedition/Card.lua)
		["0.66, 0.59, 0.49"] = true, -- a card's faded line (Modules/Expedition/Card.lua)
	}
	local hits = {}
	for line in io.lines("BeebMod.toc") do
		line = line:gsub("%s+$", "")
		if line ~= "" and not line:match("^#") then
			local path = line:gsub("\\", "/")
			local n = 0
			for src in io.lines(path) do
				n = n + 1
				local code = src:gsub("%-%-.*$", "")
				for args in code:gmatch("SetTextColor%(%s*([%d%.]+%s*,%s*[%d%.]+%s*,%s*[%d%.]+)") do
					if not ALLOWED[args] then
						hits[#hits + 1] = ("%s:%d (%s)"):format(path, n, args)
					end
				end
			end
		end
	end
	check(#hits == 0, "no text colour picked by hand where BT.TEXT has its shade"
		.. (#hits > 0 and (":\n     " .. table.concat(hits, "\n     ")) or ""))
end

-- 0. WHAT LUA 5.1 HAS NOT GOT (2026-10-17, audit). The tests run on 5.4 and
-- the game on 5.1, so a `//`, a `goto` or a bare table.unpack runs here and
-- breaks there. Every file the TOC lists is read for them.
do
	local hits, n = {}, 0
	for line in io.lines("BeebMod.toc") do
		line = line:gsub("%s+$", "")
		if line ~= "" and not line:match("^#") and not line:match("^Data\\Live\\") then
			n = n + 1
			for _, h in ipairs(Strict.Scan51((line:gsub("\\", "/")))) do
				hits[#hits + 1] = h
			end
		end
	end
	check(n > 50 and #hits == 0, ("no file of the %d the TOC lists uses what Lua 5.1 has not got%s")
		:format(n, #hits > 0 and (":\n     " .. table.concat(hits, "\n     ")) or ""))
	-- and the scan does find them: one of each, written out
	local found = Strict.Scan51("sample.lua", table.concat({
		"local a = 7 // 2", "local b = x & y | z ~ w", "goto done", "::done::", "local c <const> = 1",
		"local s = \"\\x41\"", "local t = table.unpack(x)", "local u = unpack(x)", "local v = utf8.char(1)",
		"local fine = unpack or table.unpack", "local w = { warn = 1 } -- table.unpack", "",
	}, "\n"))
	local said = table.concat(found, "\n")
	check(#found >= 10 and said:find("floor division", 1, true) and said:find("goto (", 1, true)
		and said:find("<const>", 1, true) and said:find("\\x escape", 1, true) and said:find("table.unpack (Lua 5.2)", 1, true)
		and said:find("bare global unpack", 1, true) and said:find("utf8", 1, true) and not said:find(":10:", 1, true)
		and not said:find(":11:", 1, true), "the scan finds each of them, and passes a guarded unpack: " .. #found)
	-- string.format: what 5.1 refuses is refused, and what it truncates is truncated
	check(not pcall(string.format, "%s", nil) and not pcall(string.format, "%s", true)
		and not pcall(string.format, "%s", {}), "string.format refuses %s of a nil, a boolean or a table, as 5.1 does")
	check(string.format("%d", 2.7) == "2" and string.format("%d", -2.7) == "-2" and string.format("%s", 5.0) == "5",
		"and writes %d of 2.7 as 2, and %s of 5.0 as 5, as 5.1 does")
end

-- the few globals these files touch
-- (a frame answers its methods, names with a capital, and no other field:
-- one that answered every key made `frame.anything` true, 2026-10-17, audit)
_G.CreateFrame = function()
	return setmetatable({}, { __index = function(_, k)
		if type(k) == "string" and k:match("^%u") then
			return function() return nil end
		end
	end })
end
_G.GetRealmName = function() return "Whitemane" end
_G.RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
_G.time = os.time
_G.date = os.date
_G.GetAddOnMetadata = function() return "0.1.0" end

local BT = {}
-- the pure-Lua half of the toolkit: the core's book, and the two modules'
-- arithmetic. No frames, so no UI files.
for _, f in ipairs({ "Core/Init.lua", "Core/Rename.lua", "Core/Cpu.lua", "Core/Util.lua", "Core/Session.lua", "Core/Pack.lua", "Core/DB.lua",
	-- the widget kit comes along for the surface it defines; it draws nothing
	-- until something asks it to
	"UI/Pill.lua", "UI/Widgets.lua",
	"Modules/Ledger/Store.lua", "Modules/Ledger/Tags.lua", "Modules/Census/Stats.lua",
	-- the Ledger's ranks and points, and the journals' small notices' arithmetic
	"Modules/Ledger/Ranks.lua", "UI/Notice.lua",
	-- the modules themselves: they register the hooks that do the migrating,
	-- and a sweep that only runs for an enabled module has to be tested with
	-- one actually registered
	-- Core/Tooltip.lua comes with them: it is where a module says it wants a
	-- say in the tooltip, and two of them do that as they load
	"Core/Tooltip.lua",
	"Modules/Ledger/Ledger.lua", "Modules/Census/Census.lua", "Modules/Tooltips/Tooltips.lua",
	-- the rest of the tooltips, in the TOC's order (M.shared, Tooltips.lua)
	"Modules/Tooltips/Quests.lua", "Modules/Tooltips/Unit.lua", "Modules/Tooltips/Items.lua",
	"Modules/Tooltips/ItemCard.lua", "Modules/Tooltips/Spells.lua", "Modules/Tooltips/Others.lua",
	"Modules/Tracker/Quests.lua", "Modules/Tracker/Tracker.lua",
	-- the Expedition's book and its kill rules: no frames in either
	"Modules/Expedition/Journal.lua", "Modules/Expedition/Kills.lua" }) do
	assert(loadfile(f), "cannot load " .. f)("BeebMod", BT)
end
local U, DB, N = BT.Util, BT.DB, BT.Notes
-- the UI parts the modules here reach for when they are switched on or off,
-- which this file does not load: the window's search, the dock, and the
-- tracker's drawing in it (tests/load.lua builds those for real)
BT.Find = BT.Find or { CloseEditor = function() end }
BT.Dock = BT.Dock or setmetatable({}, { __index = function() return function() end end })
do
	local tracker = BT.GetModule("tracker")
	tracker.Build, tracker.Update = function() end, function() end
end

-- EVERY ERROR THE ADDON CATCHES IS LOOKED AT (2026-10-17, audit): a module's
-- hook runs under pcall and its error goes to BT.Err's log while the test goes
-- on green. Each one is kept here, whatever a test does to the log, and the
-- last check in this file fails on any but those made on purpose.
local caught = {}
do
	local logErr = BT.Err
	for _, msg in ipairs(BT.moduleErrors or {}) do
		caught[#caught + 1] = msg
	end
	BT.Err = function(msg)
		caught[#caught + 1] = tostring(msg)
		return logErr(msg)
	end
end

-- A note or a tag written straight onto the census's row, the way every
-- version before the Ledger's own book did (Josh 2026-09-26): what the census
-- must still keep until it is moved, and what the Ledger moves across once.
local function oldNote(db, key, text)
	local p = DB.Get(db, key)
	p.note, p.noted = text, 1000
	DB.rev = DB.rev + 1
	return p
end
local function oldTag(db, key, tag)
	local p = DB.Get(db, key)
	p.tags = p.tags or {}
	p.tags[tag] = true
	DB.rev = DB.rev + 1
	return p
end

-- a fresh book, the way BT.Bind builds one for a realm and faction
local function newdb()
	_G.BeebModDB = nil
	-- and the second variable with it: what you wrote is put back into an
	-- empty book at login, so a "fresh" one that still has it is not fresh
	_G.BeebModKeep = nil
	_G.BeebModChar = nil
	BT.boot = nil -- a fresh login takes a fresh witness
	return BT.Bind("Whitemane", "Alliance")
end

-- 1. Two-part names (Josh 2026-09-18). "Beeb Bob" is one character: the space
-- is part of the name, and the realm is what follows the LAST hyphen - but
-- only when that tail is a realm we have actually met.
do
	U.realm = nil
	U.realms = nil
	local a = U.Key("Beeb Bob")
	local b = U.Key("Beeb Bob", "Whitemane")
	local typed = U.Key("Beeb-Bob")
	check(a == "Beeb Bob" and a == b, ("a full name keys once (%s / %s)"):format(a, b))
	check(typed == a, ("a name typed with a hyphen is the same character (%s)"):format(typed))
	U.LearnRealm("Whitemane")
	U.LearnRealm("Faerlina")
	check(U.Key("Beeb Bob-Whitemane") == a, "the realm suffix of a known realm is stripped")
	-- ONE BOOK A REALM, AND NO REALM IN A KEY (Josh 2026-09-30: "There should
	-- just be a single realm, and if not, we need to just combine them")
	check(U.Key("Beeb Bob-Faerlina") == a and U.Key("Beeb Bob", "Faerlina") == a,
		"a character named with another realm is the same row")
	local given, surname = U.SplitName("Beeb Bob")
	check(given == "Beeb" and surname == "Bob", "a name splits into its two halves")
	local only = select(2, U.SplitName("Beeb"))
	check(only == nil, "a one-word name has no surname")
	check(U.Key("") == nil and U.Key(nil) == nil, "an empty name is not a character")
	check(U.Key("Beeb Bob", "White mane") == a, "a realm written with a space keys the same")
end

-- 2. A sighting merges: what we know now never erases what we knew.
do
	local db = newdb()
	DB.Note(db, "Beeb Bob", nil, { class = "WARRIOR", level = 60, guild = "Nightwatch" }, 1000)
	-- a unit sighting hands over faction and sex as well, and both are kept
	-- (Josh 2026-09-30)
	DB.Note(db, "Beeb Bob", nil, { zone = "Orgrimmar", faction = "Alliance", sex = 2 }, 2000)
	local p = DB.Get(db, "Beeb Bob")
	check(p.class == "WARRIOR" and p.level == 60 and p.guild == "Nightwatch",
		"a bare sighting does not erase class, level or guild")
	check(p.zone == "Orgrimmar" and p.seen == 2 and p.last == 2000 and p.first == 1000,
		"...but it does move the zone, the count and the clock")
	-- WHAT IS NOT STORED (Josh 2026-09-20). Both halves of the name were kept
	-- on the row, and they are `name` split on a space - a hundred and twenty
	-- kilobytes of the file saying again what another field already said. The
	-- row carries the name; the search index splits it.
	check(p.given == nil and p.surname == nil, "the halves are not stored on the row")
	check(p.srcName == nil and p.src == nil, "nor which handler wrote it")
	check(p.faction == "Alliance", "the faction is kept: a book can hold the other side too")
	check(p.sex == 2, "and the sex is kept too (Josh 2026-09-30: \"Are we able to track gender as well?\")")
	check(U.SplitName(p.name) == "Beeb", "the name still splits when it is asked to")

	-- and rows written by an older version are slimmed once, on the login
	-- after this one: six hundred kilobytes of a file this client will not
	-- read back if it is too big (Josh 2026-09-20)
	p.given, p.surname, p.srcName = "Beeb", "Bob", "Beeb Bob"
	p.src, p.faction, p.sex = "unit:target", "Alliance", 2
	check(DB.Slim(db) == 1, "an old row is found")
	check(p.given == nil and p.srcName == nil and p.src == nil,
		"and stripped of every one of them")
	check(p.faction == "Alliance" and p.sex == 2, "but not of the faction or the sex, which are kept again")
	check(p.name == "Beeb Bob" and p.class == "WARRIOR",
		"while everything that says something is left alone")
	check(DB.Slim(db) == 0, "and it only happens once")
	DB.Note(db, "Beeb Bob", nil, { level = 12 }, 3000)
	check(DB.Get(db, "Beeb Bob").level == 60, "a stale level never walks a character backwards")
end

-- 3. Guild history, which is the thing a census knows that an armory does not.
do
	local db = newdb()
	DB.Note(db, "Astralux Vane", nil, { guild = "First" }, 1000)
	DB.Note(db, "Astralux Vane", nil, { guild = "First" }, 2000)
	DB.Note(db, "Astralux Vane", nil, { guild = "Second" }, 3000)
	local p = DB.Get(db, "Astralux Vane")
	check(#p.guilds == 2 and p.guild == "Second", "a guild change adds a row, a repeat does not")
	local former, when = DB.FormerGuild(p)
	check(former == "First" and when == 2000, ("the tooltip can say where they were (%s)"):format(tostring(former)))
	DB.Note(db, "Astralux Vane", nil, { guild = "" }, 4000)
	check(p.guild == "" and DB.FormerGuild(p) == "Second",
		"leaving a guild is recorded, and the last guild is still nameable")
end

-- 4. Your half: notes, tags, ratings - in the Ledger's own book, not on the
-- census's rows (Josh 2026-09-26).
do
	local db = newdb()
	local key = "Grimshade Ash"
	DB.Note(db, "Grimshade Ash", nil, { class = "PRIEST", level = 30 }, 1000)
	check(N.Get(key) == nil, "a stranger is not yours")
	N.SetNote(key, "  good healer, slow to res  ")
	local p = N.Get(key)
	check(p and p.note == "good healer, slow to res", "a note is trimmed and kept")
	check(p.class == "PRIEST" and p.level == 30 and p.name == "Grimshade Ash",
		"with the face the census had for them")
	check(DB.Get(db, key).note == nil, "and nothing written on the census's row")
	local _, on = N.ToggleTag(key, "bad")
	check(on and N.Get(key).tags.bad, "a tag toggles on")
	local _, off = N.ToggleTag(key, "bad")
	check(not off and N.Get(key).tags == nil, "...and off again, leaving nothing behind")
	check(N.SetTag(key, "nonsense", true) == nil, "an unknown tag is refused")
	N.SetRating(key, 4)
	N.SetRating(key, 9)
	check(N.Get(key).rating == nil, "a rating outside 1-5 clears rather than lies")
	N.SetNote(key, "")
	check(N.Get(key) == nil, "clearing the note gives the row back")
	-- NO CENSUS NEEDED: someone neither book has, written on from what the
	-- unit in front of you says
	check(N.SetNote("Never Seen", "hello") == nil, "nobody known and nothing said: nothing to write on")
	local q = N.SetNote("Just Met", "friendly", { name = "Just Met", class = "MAGE", level = 12, race = "Gnome" })
	check(q and N.Get("Just Met").class == "MAGE" and DB.Get(db, "Just Met") == nil,
		"a stranger's face comes from the unit, and the census is not asked to file them")
	-- a level only rises
	N.Seen("Just Met", { level = 10 })
	check(N.Get("Just Met").level == 12, "a stale level never walks a row backwards")
	N.Seen("Just Met", { level = 14, guild = "Night Watch" })
	check(N.Get("Just Met").level == 14 and N.Get("Just Met").guild == "Night Watch",
		"seen again, the face is brought up to date")
	-- the Ledger's own search: names, guilds, notes, tags
	N.SetTag("Just Met", "good", true)
	check(#N.Search({ text = "just" }) == 1 and #N.Search({ text = "friendly" }) == 1
		and #N.Search({ text = "night" }) == 1 and #N.Search({ tag = "good" }) == 1
		and #N.Search({ text = "nobody" }) == 0, "the Ledger finds its own by name, note, guild and tag")
	check(N.Count() == 1, "and counts them")
	-- ESCAPED FIRST (Josh 2026-09-30, review): a bracket typed in the search
	-- was a malformed pattern, and a Lua error from the search's timer
	local okBracket, found = pcall(N.Search, { text = "[" })
	check(okBracket and #found == 0, "a bracket in the search is a character, not an error")
	local okMid, mid = pcall(N.Search, { text = "j[u" })
	check(okMid and #mid == 0, "and matches only what it says")
	check(("Ju[st"):find("^" .. N.Caseless("ju[s")) == 1 and not ("Just"):find("^" .. N.Caseless("j.st")),
		"a caseless pattern escapes brackets and dots before it maps letters")
	-- WRITTEN ON, NOT ONLY GROUPED WITH (Josh 2026-09-30, review): a row that
	-- only counts your groups is kept, but it is not a note
	local people = N.People()
	people["Grouped Once"] = { name = "Grouped Once", grouped = { n = 1 } }
	check(N.IsMine(people["Grouped Once"]) and not N.Noted(people["Grouped Once"]),
		"a row that only says you grouped is kept, and is not noted")
	check(#N.Search({ mineOnly = true }) == 1 and #N.Search({}) == 2,
		"\"My notes\" leaves it out; a plain search still finds it")
	check(N.CountNoted() == 1 and N.Count() == 2, "and \"you've noted\" does not count it")
	people["Grouped Once"] = nil
	-- THE NAME BEFORE THE GUILD (Josh 2026-10-18, on "kitten"): a Nightjar
	-- written on long ago comes before Just Met of Night Watch
	N.SetNote("Nightjar Fell", "x", { name = "Nightjar Fell", class = "MAGE", level = 5 })
	people["Nightjar Fell"].noted = 1
	local night = N.Search({ text = "night" })
	check(#night == 2 and night[1].key == "Nightjar Fell" and night[1].named and not night[2].named,
		"the Ledger's own: a name match first, then a guild's")
	N.SetNote("Nightjar Fell", "")
end

-- 5. Search: a prefix of EITHER half of the name, substrings in guilds and
-- notes, and anything you have written on first.
do
	local db = newdb()
	DB.Note(db, "Beeb Bob", nil, { class = "WARRIOR", level = 60, guild = "Nightwatch" }, 1000)
	DB.Note(db, "Beebles Ann", nil, { class = "MAGE", level = 42 }, 3000)
	DB.Note(db, "Corwin Bob", nil, { class = "MAGE", level = 60, guild = "Nightwatch" }, 2000)
	oldNote(db, "Beeb Bob", "tanked Molten Core")
	oldTag(db, "Beeb Bob", "troll")
	local r = DB.Search(db, { text = "beeb" })
	check(#r == 2 and r[1].key == "Beeb Bob",
		("a given-name prefix finds both Beebs, the noted one first (%d)"):format(#r))
	local s = DB.Search(db, { text = "bob" })
	check(#s == 2, ("a surname is searchable on its own (%d)"):format(#s))
	check(#DB.Search(db, { surname = "Bob" }) == 2, "and filterable, so a family reads as a family")
	check(#DB.Search(db, { text = "nightwatch" }) == 2, "a guild name is searchable")
	check(#DB.Search(db, { text = "molten" }) == 1, "so is the text of your own note")
	check(#DB.Search(db, { class = "MAGE" }) == 2 and #DB.Search(db, { tag = "troll" }) == 1,
		"class and tag filters")
	check(#DB.Search(db, { minLevel = 60 }) == 2 and #DB.Search(db, { mineOnly = true }) == 1,
		"level range and only-mine")
	check(#DB.Search(db, { limit = 1 }) == 1, "a limit truncates")
	local all = DB.Search(db, {})
	check(all[1].key == "Beeb Bob" and all[2].key == "Beebles Ann",
		"yours first, then most recently seen")
	-- THE NAME BEFORE THE GUILD (Josh 2026-10-18: "not sure how some of these
	-- show as results for "kitten""): yours first, then a name the words
	-- begin, and only then Corwin Bob of Nightwatch, though seen later
	DB.Note(db, "Nightingale Sky", nil, { class = "MAGE", level = 20 }, 500)
	local night = DB.Search(db, { text = "night" })
	check(#night == 3 and night[1].key == "Beeb Bob" and night[2].key == "Nightingale Sky" and night[3].key == "Corwin Bob",
		"yours, then a name, then a guild")
	local two = DB.Search(db, { text = "night", limit = 2 })
	check(#two == 2 and two[2].key == "Nightingale Sky", "and so with a limit")
end

-- 5b. A SEARCH OF A PACKED BOOK (2026-10-17, audit): the rows it does not
-- return stay strings, the best few come in the same order as every match
-- sorted, and the last answer is kept until the book changes under it.
do
	local db = newdb()
	local T = BT.Pack.EPOCH + 40 * 86400
	for i = 1, 40 do
		DB.Note(db, "Nightly Walk" .. string.char(97 + (i - 1) % 26, 97 + math.floor((i - 1) / 26)), nil,
			{ class = i % 2 == 0 and "MAGE" or "ROGUE", level = i, guild = i % 3 == 0 and "Night Watch" or "" }, T + i * 60)
	end
	DB.Note(db, "Quiet Stranger", nil, { class = "MAGE", guild = "Old Guard" }, T)
	DB.PackAll(db)
	local whole = DB.Search(db, { text = "night" })
	local few = DB.Search(db, { text = "night", limit = 6 })
	local same = #few == 6
	for i = 1, 6 do
		same = same and few[i].key == whole[i].key
	end
	check(#whole == 40 and same, ("the best six are the first six of every match, in order (%d)"):format(#whole))
	local strings = 0
	for _, row in pairs(db.players) do
		if type(row) == "string" then strings = strings + 1 end
	end
	check(strings == 41 - 40, ("a search with no limit unpacks what it returns, and nothing else (%d)"):format(strings))
	DB.PackAll(db)
	DB.Search(db, { text = "night", limit = 2 })
	strings = 0
	for _, row in pairs(db.players) do
		if type(row) == "string" then strings = strings + 1 end
	end
	check(strings == 39, ("with a limit of two, two rows are unpacked (%d strings left)"):format(strings))
	check(#DB.Search(db, { text = "night watch", class = "ROGUE", limit = 50 }) == 7
		and #DB.Search(db, { guild = "Night Watch", minLevel = 30, limit = 50 }) == 4
		and #DB.Search(db, { text = "old", limit = 50 }) == 1,
		"a packed row's guild, class and level are read off the string")

	-- the kept answer: counted by how often a guild is read off a string
	local P = BT.Pack
	local real, reads = P.GuildCode, 0
	P.GuildCode = function(s) reads = reads + 1 return real(s) end
	local q = { text = "watch", limit = 6 }
	local first = DB.Search(db, q)
	local fresh = reads
	reads = 0
	local again = DB.Search(db, q)
	check(fresh > 0 and reads == 0 and #again == #first and again[1].key == first[1].key and again[1].p,
		"the same question again is answered from what was kept")
	DB.Note(db, "Quiet Stranger", nil, { level = 5 }, T + 5000)
	DB.Search(db, q)
	check(reads == 0, "a sighting of someone not in the answer keeps it")
	DB.Note(db, first[2].key, nil, { level = 50 }, T + 6000)
	DB.Search(db, q)
	check(reads > 0, "a sighting of someone in the answer asks the book again")
	reads = 0
	DB.Note(db, "Brand Newface", nil, { guild = "Night Watch" }, T + 7000)
	local withNew = DB.Search(db, q)
	check(reads > 0 and withNew[1].key == "Brand Newface", "and so does a new row, which is in the answer")
	reads = 0
	DB.rev = DB.rev + 1 -- any other write: a purge, a merge, a fold
	DB.Search(db, q)
	check(reads > 0, "and so does any other write")
	reads = 0
	DB.Search(newdb(), q)
	check(#DB.Search(db, q) == #withNew and reads > 0, "and so does another book")
	P.GuildCode = real
	-- a packed name match before the packed guild matches seen since
	DB.Note(db, "Watchet Low", nil, { class = "MAGE", level = 3 }, T)
	DB.PackAll(db)
	local watch = DB.Search(db, { text = "watch", limit = 3 })
	check(#watch == 3 and watch[1].key == "Watchet Low" and watch[2].p.guild == "Night Watch",
		"a packed row found by name comes before one found by guild")
end

-- 6. Prune drops noise and never touches what you wrote.
do
	local db = newdb()
	local now = 10 * 86400
	DB.Note(db, "Stranger One", nil, {}, now - 9 * 86400)
	DB.Note(db, "Friend Two", nil, {}, now - 9 * 86400)
	DB.Note(db, "Recent Three", nil, {}, now - 86400)
	oldNote(db, "Friend Two", "shared a dungeon")
	check(DB.Prune(db, 7, now) == 1, "one stale stranger dropped")
	check(DB.Get(db, "Friend Two") and DB.Get(db, "Recent Three")
		and not DB.Get(db, "Stranger One"),
		"the noted one and the recent one stay")
	check(DB.Prune(db, 0, now) == 0, "pruning is off at zero days")

	-- a packed book is pruned by the age in the string, without unpacking it
	-- (Josh 2026-09-30, review): only the last sighting is wanted
	local packed = newdb()
	local t = BT.Pack.EPOCH + 200 * 86400
	DB.Note(packed, "Old Packed", nil, { class = "MAGE" }, t - 120 * 86400)
	DB.Note(packed, "New Packed", nil, { class = "PRIEST" }, t - 86400)
	DB.PackAll(packed)
	check(type(packed.players["Old Packed"]) == "string" and type(packed.players["New Packed"]) == "string",
		"both rows are packed")
	check(DB.Prune(packed, 90, t) == 1 and packed.players["Old Packed"] == nil,
		"the one not seen in the window goes")
	check(type(packed.players["New Packed"]) == "string", "and the one kept is still a string")
	check(BT.Pack.HasClass(packed.players["New Packed"]), "a packed row says it has a class")
	DB.Note(packed, "No Class", nil, {}, t)
	DB.PackAll(packed)
	check(not BT.Pack.HasClass(packed.players["No Class"]), "and one without says so too")
end

-- 6b. Nothing refreshes an observation but meeting the character again, so
-- every field carries its age and the display decides what is still true.
do
	local db = newdb()
	local t0 = 1000000
	DB.Note(db, "Kalles Kalleborg", nil, { level = 3, guild = "Inner Sanctum", zone = "Teldrassil" }, t0)
	local p = DB.Get(db, "Kalles Kalleborg")
	check(p.levelAt == t0 and p.guildAt == t0 and p.zoneAt == t0, "each observed field stamps its own moment")
	check(U.LevelText(p, t0) == "3", "fresh: say it plainly")
	check(U.LevelText(p, t0 + 2 * 86400) == "3+", "a day-old level is a floor, not a fact")
	DB.Note(db, "Kalles Kalleborg", nil, { level = 9 }, t0 + 4 * 86400)
	check(U.LevelText(p, t0 + 4 * 86400) == "9", "meeting them again is the only refresh there is")
end

-- 6c. One character, one row: a source that gives only "Arch" and one that
-- gives "Arch Droob" are the same person, and the GUID proves it.
do
	local db = newdb()
	-- a half-named row as older versions left behind: written straight in,
	-- because DB.Note will not create one any more
	db.players["Arch"] = { name = "Arch", realm = "Whitemane", given = "Arch",
		guid = "Player-70-0001", class = "ROGUE", seen = 1, first = 1000, last = 1000 }
	DB.Guids(db)["Player-70-0001"] = "Arch"
	oldNote(db, "Arch", "ganked me in Ashenvale")
	DB.Note(db, "Arch Droob", nil, { guid = "Player-70-0001", level = 12 }, 2000)
	check(DB.Get(db, "Arch") == nil, "the half-named row is gone")
	local p = DB.Get(db, "Arch Droob")
	check(p and p.note == "ganked me in Ashenvale" and p.class == "ROGUE" and p.level == 12 and p.seen >= 2,
		"the full name keeps the note, the class, the level and the count")
	-- and the short name from then on lands on the same row
	local before = DB.Get(db, "Arch Droob").seen
	DB.Note(db, "Arch", nil, { guid = "Player-70-0001" }, 3000)
	check(DB.Get(db, "Arch") == nil and DB.Get(db, "Arch Droob").seen > before,
		"a later short-named sighting files itself under the full name")
	-- two different characters who share a given name stay apart
	DB.Note(db, "Arch Vale", nil, { guid = "Player-70-0002" }, 4000)
	check(DB.Get(db, "Arch Vale") and DB.Get(db, "Arch Droob"),
		"a different GUID is a different character")
end

-- 6d. One book per realm and faction (Josh 2026-09-18). Every character on
-- the same side of the same realm shares what you wrote; another realm or the
-- other side is a different population and a different book.
do
	_G.BeebModDB = nil
	local ally = BT.Bind("Whitemane", "Alliance")
	DB.Note(ally, "Beeb Straffe", nil, { class = "DRUID" }, 1000)
	N.SetNote("Beeb Straffe", "my main")
	-- an alt on the same realm and side opens the same book
	local alt = BT.Bind("Whitemane", "Alliance")
	check(alt == ally and N.Get("Beeb Straffe").note == "my main",
		"an alt on the same realm and faction reads the same notes")
	-- ONE BOOK FOR BOTH SIDES (Josh 2026-09-30: "combine the alliance and
	-- horde books"): the other side reads the same book; another realm does not
	local horde = BT.Bind("Whitemane", "Horde")
	check(horde == ally and DB.Get(horde, "Beeb Straffe") and N.Get("Beeb Straffe").note == "my main",
		"the other faction reads the same book, and the same notes")
	local other = BT.Bind("Faerlina", "Alliance")
	check(DB.Get(other, "Beeb Straffe") == nil, "so does another realm")
	check(#BT.OtherBooks() == 1, ("the book you are not in is listed (%d)"):format(#BT.OtherBooks()))
	-- settings are account-wide, not per book
	local hadDays = BT.settings.pruneDays
	BT.settings.pruneDays = 7
	BT.Bind("Whitemane", "Alliance")
	check(BT.settings.pruneDays == 7, "settings follow the account, not the book")
	BT.settings.pruneDays = hadDays
end

-- 6e2. THE MOVE (Josh 2026-09-26): every note, tag and rating an older version
-- wrote on the census's rows goes into the Ledger's own book, once, and off
-- the census's rows - and anything the keep (BeebModKeep, the copy kept while
-- this client lost saved files) has that neither had.
do
	_G.BeebModDB = nil
	_G.BeebModKeep = { realms = { ["Whitemane|Alliance"] = { players = {
		["Only Kept"] = { name = "Only Kept", class = "HUNTER", note = "from the keep", noted = 500 },
		["Kept One"] = { name = "Kept One", note = "an older copy", noted = 10 },
	} } } }
	BT.boot = nil
	local db = BT.Bind("Whitemane", "Alliance")
	BT.SetEnabled("ledger", false)
	DB.Note(db, "Kept One", nil, { class = "MAGE", level = 12 })
	DB.Note(db, "Lost Two", nil, { class = "ROGUE", level = 9 })
	oldNote(db, "Kept One", "held the door")
	oldTag(db, "Kept One", "good")
	DB.Get(db, "Kept One").rating = 5
	-- another book's notes move too
	local horde = BT.Bind("Whitemane", "Horde")
	DB.Note(horde, "Horde Pal", nil, { class = "SHAMAN" })
	oldNote(horde, "Horde Pal", "for the horde")
	-- as the file an older version left: no Ledger book in it yet
	BeebModDB.ledger = nil
	db = BT.Bind("Whitemane", "Alliance")
	check(N.Get("Kept One") == nil and DB.Get(db, "Kept One").note == "held the door",
		"with the Ledger off, what an older version wrote stays where it is")
	-- switched on, the Ledger binds, and moves what it finds
	BT.SetEnabled("ledger", true)
	local p = N.Get("Kept One")
	check(p and p.note == "held the door" and p.tags and p.tags.good and p.rating == 5
		and p.class == "MAGE" and p.level == 12, "the Ledger takes the note, the tag, the rating and the face")
	local row = DB.Get(db, "Kept One")
	check(row.note == nil and row.tags == nil and row.rating == nil and row.class == "MAGE",
		"and the census's row keeps only what the census saw")
	check(N.Get("Lost Two") == nil, "someone only walked past is not the Ledger's")
	check(N.Get("Only Kept") and N.Get("Only Kept").note == "from the keep",
		"what only the keep had comes across")
	check(N.People("Whitemane|Horde")["Horde Pal"].note == "for the horde", "every book moves, not only this one")
	-- once
	oldNote(db, "Lost Two", "written later by an old copy")
	BT.Bind("Whitemane", "Alliance")
	check(N.Get("Lost Two") == nil, "the move happens once")
	_G.BeebModKeep = nil
end

-- 6e3. A STALE COPY NEVER BEATS THE REAL ONE (Josh 2026-09-22). A snapshot
-- of the settings rode along in the per-character file, and at login it
-- filled in every module with no answer - which was every module switched
-- ON, since on used to be written as no answer at all. Metrics, switched on,
-- came back off after every reload.
-- AN OLD STASH LET GO (2026-10-17, audit): the per-character file also kept
-- a copy of the whole book until 2026-09-22, and nothing reads it now.
do
	newdb()
	_G.BeebModChar = { book = { key = BT.scope.key, at = 1, db = { players = {} } },
		settings = { modules = { metrics = false, chat = false } } }
	_G.BeebModKeep = { realms = {}, settings = { modules = { metrics = false } } }
	_G.BeebModDB.settings.modules = { metrics = true }
	BT.boot = nil
	BT.boot = BT.BootReport()
	BT.Bind("Whitemane", "Alliance")
	check(BT.settings.modules.metrics == true,
		"a module switched on stays on, whatever an older copy says")
	check(BT.settings.modules.chat == nil, "and the old copy fills nothing in")
	check(_G.BeebModChar.settings == nil and _G.BeebModKeep.settings == nil,
		"and is dropped, so it cannot do it on a later login")
	check(_G.BeebModChar.book == nil, "and the old copy of the whole book goes, so it is not saved again")
	check(BT.StashBook == nil and BT.TakeStashed == nil and BT.TakeBaked == nil and BT.Adopt == nil,
		"nothing makes or reads such a copy any more")
	_G.BeebModChar, _G.BeebModKeep = nil, nil
end

-- 6f. The census charts, and how old the book is.
do
	local db = newdb()
	local now = 100 * 86400
	DB.Note(db, "Ally One", nil, { class = "WARRIOR", race = "NightElf", level = 7 }, now - 3600)
	DB.Note(db, "Ally Two", nil, { class = "WARRIOR", race = "Dwarf", level = 24 }, now - 2 * 86400)
	DB.Note(db, "Ally Three", nil, { class = "MAGE", race = "Dwarf", level = 60 }, now - 40 * 86400)
	DB.Note(db, "Ally Four", nil, {}, now - 40 * 86400) -- class and level unknown
	N.SetTag("Ally One", "troll", true)
	local c = BT.Stats.Census(db, now)
	check(c.total == 4 and c.class[1].key == "WARRIOR" and c.class[1].n == 2,
		"the commonest class leads the class chart")
	-- the chat-only characters are a row of their own, always last
	local lastClass = c.class[#c.class]
	check(lastClass.key == BT.Stats.UNKNOWN and lastClass.n == 1,
		"the unidentified are a visible row on the class chart, at the end")
	local classCounted = 0
	for _, r in ipairs(c.class) do classCounted = classCounted + r.n end
	check(classCounted == c.total, "so the class chart accounts for every character in the book")
	check(c.unknown.class == 1 and c.unknown.level == 1 and c.unknown.race == 1,
		"what we could not see is counted, not guessed")
	for _, r in ipairs(c.race) do
		check(r.key ~= BT.Stats.UNKNOWN, "race has no unknown row - those characters are simply not in it")
		break
	end
	check(c.race[1].key == "Dwarf" and c.race[1].n == 2, "races count the same way")
	check(#c.level == 7 and c.level[1].key == "1-10" and c.level[1].n == 1 and c.level[3].n == 1,
		"level bands stay in level order, not popularity order")
	-- max level is its own band: "51-60" hides how many are actually done
	check(c.level[6].key == "51-59" and c.level[7].key == "60" and c.level[7].n == 1,
		("sixty stands alone (%s = %d)"):format(c.level[7].key, c.level[7].n))
	DB.Note(db, "Ally Five", nil, { level = 58 }, now - 3600)
	local c2 = BT.Stats.Census(db, now)
	check(c2.level[6].n == 1 and c2.level[7].n == 1, "a fifty-eight is not a sixty")
	check(c.tag[1].key == "troll" and c.tag[1].n == 1, "your tags are the fourth chart")
	-- ELEVEN AND THE REST (2026-10-17, audit): fifteen tags on a chart of
	-- twelve rows, the smallest summed into one
	do
		local d = newdb()
		local marks = 0
		for i = 1, 15 do
			for j = 1, i do
				local key = ("Tagged %sx%s"):format(string.char(64 + i), string.char(96 + j))
				DB.Note(d, key, nil, {}, now)
				oldTag(d, key, "t" .. i)
				marks = marks + 1
			end
		end
		local tags = BT.Stats.Census(d, now).tag
		local sum = 0
		for _, r in ipairs(tags) do
			sum = sum + r.n
		end
		check(#tags == 12 and tags[1].key == "t15" and tags[12].key == BT.Stats.OTHER and tags[12].n == 1 + 2 + 3 + 4,
			("the four smallest are one row (%d rows)"):format(#tags))
		check(sum == marks, "and the rows still add up to every mark")
	end
	check(c.age.buckets[1].key == "today" and c.age.buckets[1].n == 1
		and c.age.buckets[2].n == 1 and c.age.buckets[3].n == 0 and c.age.buckets[4].n == 2,
		"sightings fall into today, this week, this month, older")
	check(BT.Stats.AgeLine(c):find("^Half were last seen in the past") ~= nil, "the age line reads as a sentence")
	-- ROUNDED UP, AND COUNTED BY STEPS (2026-10-17, audit): a middle of 1.9
	-- days is "the past 2 days", and the steps the count keeps say what the
	-- middle age itself would
	do
		local S = BT.Stats
		local function line(ages)
			local d = newdb()
			for i, a in ipairs(ages) do
				DB.Note(d, "Aged " .. string.char(64 + i) .. "x", nil, {}, now - a)
			end
			local census = S.Census(d, now)
			table.sort(ages)
			local exact = S.AgeLine({ book = #ages, age = { median = ages[math.floor((#ages + 1) / 2)] } })
			return S.AgeLine(census), exact
		end
		local got = line({ 1.9 * 86400, 1.9 * 86400, 5 * 86400 })
		check(got == "Half were last seen in the past 2 days", "1.9 days rounds up: " .. got)
		got = line({ 1800 })
		check(got == "Half were last seen in the past 30 minutes", "half an hour, to five minutes: " .. got)
		got = line({ 100, 400, 3000 })
		check(got == "Half were last seen in the past 10 minutes", "the middle of three, rounded up to five minutes: " .. got)
		got = line({ 3500, 3590 })
		check(got == "Half were last seen in the past hour", "58 minutes is the past hour: " .. got)
		got = line({ 20.5 * 3600 })
		check(got == "Half were last seen in the past 21 hours", "20.5 hours: " .. got)
		got = line({ 23.5 * 3600 })
		check(got == "Half were last seen in the past day", "23.5 hours is the past day: " .. got)
		local same = true
		math.randomseed(7)
		for _ = 1, 40 do
			local ages = {}
			for i = 1, math.random(1, 9) do
				ages[i] = math.random(0, 60 * 86400)
			end
			local stepped, exact = line(ages)
			same = same and stepped == exact
		end
		check(same, "the line from the steps is the line from the middle age itself")
	end
	-- the line under a chart says how many are not on it: the census
	-- redesign's "Class unknown for 1" (Modules/Census/Chart.lua)
	check(c.unknown.class == 1, "the class chart owns up to its gap")
	check(c.unknown.race == 1, "a chart that leaves people out says how many")
	check(c.shown == c.total, "and the count is everybody every filter keeps")

	-- with brackets switched off, the chart says what it is leaving out
	local db2 = newdb()
	DB.Note(db2, "Low One", nil, { class = "MAGE", level = 4 }, 1000)
	DB.Note(db2, "High Two", nil, { class = "DRUID", level = 60 }, 1000)
	DB.Note(db2, "No Level", nil, { class = "ROGUE" }, 1000)
	local only60 = BT.Stats.Census(db2, 1000, { bands = { ["60"] = true } })
	check(only60.class[1].key == "DRUID" and #only60.class == 1,
		"a bracket filter narrows the class chart to those levels")
	check(only60.level[7].n == 1 and only60.level[1].n == 1,
		"but the level chart still counts everybody, filter or no filter")
	check(only60.filtered and only60.shown == 1, "and the count is the one at those levels")
	check(only60.unknown.level == 1, "with who has no level to filter by counted apart")
	check(BT.Stats.AgeLine(BT.Stats.Census(newdb(), now)) == "Nobody seen yet. Characters you see show up here.",
		"an empty book says so")
end

-- 6g. Auto-purge is on by default and never touches what you wrote.
do
	check(BT.settings.pruneDays == 90, "auto-purge defaults to 90 days")
	local db = newdb()
	local now = 200 * 86400
	DB.Note(db, "Ghost One", nil, {}, now - 120 * 86400)
	DB.Note(db, "Kept Two", nil, {}, now - 120 * 86400)
	oldTag(db, "Kept Two", "troll")
	check(DB.Prune(db, BT.settings.pruneDays, now) == 1 and DB.Get(db, "Kept Two"),
		"the stranger goes, the tagged one stays")
end

-- 6i. Every write bumps a revision, which is what the open window watches.
do
	local db = newdb()
	local before = DB.rev
	DB.Note(db, "Watched One", nil, {}, 1000)
	check(DB.rev > before, "a sighting counts as a change")
	local afterNote = N.rev
	N.SetNote("Watched One", "hello")
	check(N.rev > afterNote and N.noteRev > 0, "so does writing a note, in the Ledger's own count")
	local afterTag = N.rev
	N.SetTag("Watched One", "troll", true)
	check(N.rev > afterTag, "and a tag")
	local afterRead = DB.rev
	DB.Search(db, { text = "watched" })
	DB.Stats(db)
	check(DB.rev == afterRead, "reading the book changes nothing")
end

-- 6j. Cleanup: the residue of the lineID bug is a name and nothing else.
do
	local db = newdb()
	DB.Note(db, "Only Name", nil, {}, 1000)                                  -- goes
	DB.Note(db, "Known Class", nil, { class = "MAGE" }, 1000)                  -- stays
	DB.Note(db, "Guid Haver", nil, { guid = "Player-70-0004" }, 1000)          -- stays: askable
	DB.Note(db, "Noted Stranger", nil, {}, 1000)
	oldNote(db, "Noted Stranger", "the one who ninja'd the belt") -- stays: yours, not yet moved
	db.players["Nature"] = { name = "Nature", realm = "Whitemane", seen = 1, last = 1000 }
	check(DB.Cleanup(db) == 2, "the nameless row and the pet go")
	check(DB.Get(db, "Only Name") == nil
		and DB.Get(db, "Paws") == nil
		and DB.Get(db, "Known Class")
		and DB.Get(db, "Guid Haver")
		and DB.Get(db, "Noted Stranger"),
		"a two-part name, a GUID or a note each save a record")
	-- text a parser mistook for a person goes, vouched or not
	DB.Note(db, "[1. General - Teldrassil] [3. LocalDefense - Teldrassil]", nil,
		{ vouch = true, src = "channel" }, 1000)
	check(DB.Cleanup(db) == 1, "a line of channel names is not a character")
	-- an accent is a letter, and a length is counted in letters (Josh
	-- 2026-09-30, review)
	check(U.LooksLikeName("Zo\195\171 Ashfall") and U.LooksLikeName("\195\137lune Moon")
		and U.LooksLikeName(("\195\137"):rep(10) .. " Bob")
		and not U.LooksLikeName(("\195\137"):rep(15) .. " Bob")
		and not U.LooksLikeName("[1. General - Teldrassil] [3. LocalDefense - Teldrassil]")
		and not U.LooksLikeName("\195\137"),
		"a name with accents is a name; the channel list still is not")
	check(U.LooksLikeName("Beeb Straffe") and U.LooksLikeName("Totem")
		and not U.LooksLikeName("1. General - Teldrassil")
		and not U.LooksLikeName("Three Word Name") and not U.LooksLikeName("x"),
		"a name is one or two words of letters, and nothing else")

	-- a one-word name is half a name, whatever vouches for it: you cannot
	-- create a character without a surname, so nobody is called just "Totem"
	check(DB.Note(db, "Totem", nil, { guid = "Player-4620-0068DFC4", class = "SHAMAN" }, 1000) == nil,
		"a half-named sighting cannot create a character")
	check(DB.Get(db, "Totem") == nil, "so no such row appears")
	-- but it can still update the right person, found by GUID
	DB.Note(db, "Totem Caller", nil, { guid = "Player-4620-0068DFC4" }, 1000)
	local before = DB.Get(db, "Totem Caller").seen
	DB.Note(db, "Totem", nil, { guid = "Player-4620-0068DFC4", class = "SHAMAN" }, 2000)
	local p = DB.Get(db, "Totem Caller")
	check(p.seen > before and p.class == "SHAMAN",
		"half a name still updates the row its GUID belongs to")
	check(DB.Cleanup(db) == 0, "and a clean book cleans to nothing")
end

-- 6k. The upgrade to schema 3 runs that cleanup once, by itself.
do
	_G.BeebModDB = {
		schema = 2,
		settings = { collect = true },
		realms = { ["Whitemane|Alliance"] = {
			players = {
				["Ghost Name"] = { name = "Ghost Name", realm = "Whitemane", seen = 2, last = 10 },
				["Real One"] = { name = "Real One", realm = "Whitemane", class = "DRUID", seen = 1, last = 10 },
			},
			guids = {}, stats = { sightings = 3 },
		} },
	}
	local db = BT.Bind("Whitemane", "Alliance")
	check(DB.Get(db, "Ghost Name") == nil and DB.Get(db, "Real One"),
		"logging in after the upgrade sweeps the nameless out")
	check(BT.cleanedOnLoad == 1 and _G.BeebModDB.schema == BT.SCHEMA, "and says how many it took")
	BT.cleanedOnLoad = nil
end

-- 6l. A name may gain a surname, never lose one. Sources disagree about how
-- much of a name they know, and the fullest spelling is the true one.
do
	local db = newdb()
	DB.Note(db, "Apol Winterbrew", nil, { guid = "Player-70-0100", class = "SHAMAN" }, 1000)
	-- the same character, from a source that only knows the given name
	DB.Note(db, "Apol", nil, { guid = "Player-70-0100" }, 2000)
	check(DB.Get(db, "Apol Winterbrew") and DB.Get(db, "Apol Winterbrew").name == "Apol Winterbrew",
		"a half-named sighting does not cut the record down")
	check(DB.Get(db, "Apol") == nil, "and does not open a second row")
	check(U.HasSurname("Apol Winterbrew") and not U.HasSurname("Apol"), "one name is half a name")
end

-- 6m. Three tags are built in; the rest are yours (Josh 2026-09-19).
do
	local db = newdb()
	local keys = {}
	for _, t in ipairs(BT.TAGS) do keys[#keys + 1] = t.key end
	check(table.concat(keys, ",") == "good,bad,troll",
		("three built in, and no more (%s)"):format(table.concat(keys, ",")))
	local labels = {}
	for _, t in ipairs(BT.TAGS) do labels[#labels + 1] = t.label end
	check(table.concat(labels, ",") == "Good,Bad,Troll",
		("one word each, so a pill stays a pill (%s)"):format(table.concat(labels, ",")))

	local tag, why = BT.AddTag("Ninja", 5)
	check(tag and tag.key and tag.label == "Ninja", ("a tag of your own (%s)"):format(tostring(why)))
	check(#BT.AllTags() == 4, "which joins the three on every list")
	check(select(2, BT.AddTag("ninja")) ~= nil, "the same name twice is refused")
	check(select(2, BT.AddTag("   ")) ~= nil, "and so is no name at all")
	-- LETTERS, NOT BYTES (2026-10-17, audit)
	local accented = BT.AddTag("Érudit Âgé Fiévreux")
	check(accented and accented.label == "Érudit Âgé Fiévreux", "a name of 19 letters is taken, accents and all")
	check(select(2, BT.AddTag(string.rep("x", 21))) == "a tag name can be 20 letters at most.",
		"and one of 21 is refused, with the limit said")
	BT.RemoveTag(accented.key)

	DB.Note(db, "Sticky Fingers", nil, {}, 1000)
	N.SetTag("Sticky Fingers", tag.key, true)
	check(N.Get("Sticky Fingers").tags[tag.key], "it marks a character like any other")
	check(#N.Search({ tag = tag.key }) == 1, "and filters like any other")
	check(BT.TagUsage(tag.key) == 1, "and says how many carry it before it goes")

	-- deleting a tag takes it off everybody: a mark you cannot see or filter
	-- by is worse than no mark
	check(BT.RemoveTag("Ninja") == true, "a tag can be deleted by name")
	check(N.Get("Sticky Fingers") == nil, "and it leaves every character it was on - a row of only it, whole")
	check(#BT.AllTags() == 3, "leaving the built-ins")
end

-- 6n. The upgrade: the old built-ins move where they still mean something,
-- and the ones I retired become tags rather than being thrown away.
do
	_G.BeebModDB = {
		schema = 8,
		settings = { collect = true },
		realms = { ["Whitemane|Alliance"] = {
			players = {
				["Old Note"] = { name = "Old Note", realm = "Whitemane", seen = 1, last = 10,
					class = "DRUID", tags = { great = true, terrible = true, watch = true,
						friendly = true, tank = true, avoid = true, tag7 = true } },
			},
			guids = {}, stats = { sightings = 1 },
		} },
	}
	local db = BT.Bind("Whitemane", "Alliance")
	local f = N.Get("Old Note").tags -- moved to the Ledger, then swept there
	check(f.good and f.bad and f.troll,
		"very good becomes Good player, terrible becomes Bad player, keep-an-eye becomes Troll")
	check(f.friendly and U.TagByKey("friendly") and U.TagByKey("friendly").label == "Good company",
		"a retired tag you used survives as a tag of your own")
	check(f.tank and U.TagByKey("tank"), "even the roles, rather than deleting what you judged")
	-- except the ones dropped outright, which leave the book entirely
	check(BT.TAG_DROPPED.avoid and not U.TagByKey("avoid"), "a dropped tag is not a tag either")
	check(not f.great and not f.terrible and not f.watch, "and the old keys are gone")
	check(not f.avoid, "and a dropped tag leaves the characters it was on")
	-- A TAG WHOSE DEFINITION IS MISSING KEEPS ITS MARKS (the audit): it used to
	-- be swept off every character, for good
	check(f.tag7, "a mark of a tag the settings have lost is kept, not swept away")
end


-- 7. The sighting throttle: one write per player per window.
do
	local pass = U.Throttle(60)
	check(pass("a", 100) and not pass("a", 130) and pass("b", 130), "a repeat inside the window is skipped")
	check(pass("a", 200), "the window reopens")
end

-- 7b. A file's C_Timer is made once, not at every read (Josh 2026-09-30,
-- review): the usual guard reads it twice for every timer it sets.
do
	local wasTimer = _G.C_Timer
	local asked = 0
	_G.C_Timer = { After = function(_, fn) asked = asked + 1 fn() end }
	local _, T = BT.Cpu.For("Tests/Timer.lua")
	check(T.After ~= nil and T.After == T.After, "two reads are the same function")
	local ran = false
	T.After(0, function() ran = true end)
	check(asked == 1 and ran, "and it still calls the client's, with the callback")
	_G.C_Timer.After = function(_, fn) asked = asked + 10 end
	T.After(0, function() end)
	check(asked == 11, "the client's function as it is now, if a test swaps it")
	_G.C_Timer = {}
	check(T.After == nil, "and nothing when the client has none")
	_G.C_Timer = wasTimer
	-- HOOKS TOO (Josh 2026-11-09): the client's hooksecurefunc, the hook
	-- timed while measuring, and false when there is none to place it with
	local wasHook = _G.hooksecurefunc
	local placed
	_G.hooksecurefunc = function(obj, name, fn) placed = { obj, name, fn } end
	local _, _, H = BT.Cpu.For("Tests/Hook.lua")
	local obj, ran = {}, 0
	check(H(obj, "Update", function() ran = ran + 1 end) == true and placed[1] == obj and placed[2] == "Update",
		"a hook goes to the client's hooksecurefunc")
	placed[3]()
	BT.Cpu.on = true
	placed[3]()
	BT.Cpu.on = false
	local s = BT.Cpu.stats["Tests/Hook hook Update"]
	check(ran == 2 and s and s.calls == 1, "it runs either way, and is timed only while measuring")
	BT.Cpu.stats["Tests/Hook hook Update"] = nil
	_G.hooksecurefunc = nil
	check(H(obj, "Update", function() end) == false, "and says so when the client has none")
	_G.hooksecurefunc = wasHook
end

-- 8. Ago, which is the only thing the tooltip says about time.
do
	check(U.Ago(1000, 1030) == "just now" and U.Ago(1000, 2200) == "20 min"
		and U.Ago(1000, 8200) == "2 hours" and U.Ago(1000, 1000 + 86400) == "1 day"
		and U.Ago(nil) == "never", "every span reads in two words")
	-- the live tooltip said "last just now ago" (Josh 2026-09-18)
	check(U.Since(1000, 1030) == "just now" and U.Since(1000, 2200) == "20 min ago"
		and U.Since(nil) == "never", "and reads as a sentence with 'ago' only where it belongs")
end

-- 9. THE MORNING THE BOOK WAS EMPTY (Josh 2026-09-19). A session saved 1,913
-- characters; the next login showed eleven, and the file on disk was intact.
-- Whatever did that, the addon has to be able to SAY what it was handed, and
-- to get the characters back without meeting them all again.
do
	-- a file that holds a book under a key this character does not bind to
	_G.BeebModDB = {
		schema = BT.SCHEMA,
		settings = {},
		realms = {
			["OldRealm|Alliance"] = {
				players = {
					["Beeb Bob@OldRealm"] = { name = "Beeb Bob", first = 10, last = 20, seen = 3,
						class = "WARRIOR", guid = "Player-1-AAA", note = "held the door" },
					["Arch Droob@OldRealm"] = { name = "Arch Droob", first = 11, last = 21, seen = 1 },
				},
				guids = { ["Player-1-AAA"] = "Beeb Bob@OldRealm" },
				stats = { sightings = 40 },
			},
		},
	}
	-- what the FILE held, and nothing carried in from the second variable
	_G.BeebModKeep = nil
	_G.BeebModChar = nil
	BT.boot = nil
	local db = BT.Bind("Whitemane", "Alliance")
	check(BT.boot.type == "table" and BT.boot.total == 2 and #BT.boot.books == 1,
		"the witness reports what the file held, before we touched it")
	check(BT.boot.bound == "Whitemane|All" and BT.boot.boundCount == 0,
		"and that this login bound an empty book")

	-- the other book, as the Testing page lists it to move in (BT.Books, with
	-- yours in it too, went with /bt books on 2026-10-18)
	local books = BT.OtherBooks()
	check(#books == 1 and books[1].key == "OldRealm|Alliance" and books[1].name == "OldRealm Alliance"
		and books[1].n == 2, "the other book is listed, with its key, its name and its characters")
	check(BT.Books == nil, "and the list with yours in it is gone")

	-- something of our own in the new book, to prove adopting does not trample it
	DB.Note(db, "Beeb Bob", "Whitemane", { guid = "Player-1-BBB" }, 100)
	oldNote(db, "Beeb Bob", "met again")

	-- (2026-10-17, audit) the Ledger's count of the book, wrong on purpose:
	-- adopting counts it again
	BT.LedgerRanks.characters = 0
	local oldBook = _G.BeebModDB.realms["OldRealm|Alliance"]
	local done = BT.AdoptBook("OldRealm Alliance")
	check(BT.LedgerRanks.characters == (DB.Count(db)) and BT.LedgerRanks.characters > 0,
		("the Ledger counts the characters that came across (%d)"):format(BT.LedgerRanks.characters))
	-- MOVED, NOT SHARED (2026-10-17, audit)
	check(next(oldBook.players) == nil and (oldBook.stats.sightings or 0) == 0,
		"the adopted book's characters and sightings leave it")
	local sightings, seen = db.stats.sightings, DB.Get(db, "Arch Droob").seen
	local again = BT.AdoptBook("OldRealm Alliance")
	check(again and again.added == 0 and again.folded == 0 and db.stats.sightings == sightings
		and DB.Get(db, "Arch Droob").seen == seen, "adopting it again adds nothing twice")
	check(DB.Adopt(db, db) == 0 and DB.Get(db, "Arch Droob"), "and a book is not adopted into itself")
	-- ONE BOOK A REALM, AND NO REALM IN A KEY (Josh 2026-09-30): another
	-- realm's book comes across by name, and a name already here is one row
	check(done and done.added == 1 and done.folded == 1,
		"adopting brings the characters across under their names, one of them folded into its row here")
	check(DB.Get(db, "Arch Droob") and not DB.Get(db, "Arch Droob@OldRealm"), "and they are in this book now")
	check(DB.ByGuid(db, "Player-1-BBB") == "Beeb Bob", "with their GUIDs indexed here")
	check(DB.Get(db, "Beeb Bob").note == "met again", "and what was already here is untouched")
	check(db.stats.sightings >= 40, "the sightings count carries over too")
	check(BT.AdoptBook("no such book") == nil, "a book that is not there is not adopted")

	-- the same character in both books: one row, both halves of what we know
	local other = { players = { ["Arch Droob@OldRealm"] = { name = "Arch Droob", first = 5, last = 500,
		seen = 2, class = "MAGE", note = "ninja" } } }
	local added, folded = DB.Adopt(db, other)
	check(added == 0 and folded == 1, "a character in both books is folded, not duplicated")
	local arch = DB.Get(db, "Arch Droob")
	check(arch.first == 5 and arch.last == 500 and arch.seen == 3 and arch.class == "MAGE",
		"the better informed half of each field wins")
	check(arch.note == "ninja", "and the note comes with it")

	-- THE BOOK THAT TURNS UP LATE. The client handed the addon nothing at
	-- ADDON_LOADED and the probes that sort after it got theirs, so the addon
	-- has to be able to take delivery afterwards instead of writing the rest
	-- of the session into an orphan.
	_G.BeebModDB = nil
	BT.boot = nil
	local empty = BT.Bind("Whitemane", "Alliance")
	DB.Note(empty, "Seen Whilewaiting", "Whitemane", { guid = "Player-1-CCC" }, 200)
	check(BT.AcceptLateBook() == false, "nothing has arrived, so there is nothing to take")
	-- the client delivers, late, straight over the global
	_G.BeebModDB = {
		schema = BT.SCHEMA,
		settings = {},
		realms = { ["Whitemane|Alliance"] = {
			players = { ["Old Timer"] = { name = "Old Timer", first = 1, last = 2, seen = 9 } },
			guids = {},
			stats = { sightings = 99 },
		} },
	}
	check(BT.AcceptLateBook() == true, "a book that lands late is taken")
	check(DB.Get(BT.db, "Old Timer"), "its characters are the ones we write in now")
	check(DB.Get(BT.db, "Seen Whilewaiting"), "and what we saw while waiting is kept")
	check(BT.db == _G.BeebModDB.realms["Whitemane|All"] and _G.BeebModDB.realms["Whitemane|Alliance"] == nil,
		"and the delivered side's book is folded into the realm's one book")
	check(BT.AcceptLateBook() == false, "taking it twice does nothing")

	-- THE REALM THAT GREW A "2". Same people, two spellings, counted twice.
	_G.BeebModDB = nil
	BT.boot = nil
	local two = BT.Bind("ClassicBetaPvE2", "Alliance")
	two.players = {
		["Ola Bard@ClassicBetaPvE"] = { name = "Ola Bard", first = 5, last = 50, seen = 2,
			class = "MAGE", guid = "Player-9-AAA", note = "good healer" },
		["Ola Bard@ClassicBetaPvE2"] = { name = "Ola Bard", first = 80, last = 90, seen = 1, level = 32 },
		["Solo Act@ClassicBetaPvE"] = { name = "Solo Act", first = 1, last = 2, seen = 1 },
		["Far Away@Faerlina"] = { name = "Far Away", first = 1, last = 2, seen = 1 },
	}
	-- the old spelling AND this realm's own name come off the key: a
	-- character of the book's realm is keyed by name alone (Josh 2026-09-24)
	check(DB.FoldRealms(two, "ClassicBetaPvE2") == 4, "every row of this realm, either spelling, is folded")
	check(DB.Get(two, "Ola Bard@ClassicBetaPvE") == nil and DB.Get(two, "Ola Bard@ClassicBetaPvE2") == nil,
		"the old keys are gone")
	local ola = DB.Get(two, "Ola Bard")
	check(ola and ola.seen == 3 and ola.first == 5 and ola.last == 90 and ola.level == 32
		and ola.note == "good healer" and ola.class == "MAGE",
		"and the two halves of what we knew are one character, under the name alone")
	check(DB.Get(two, "Solo Act"), "a row with nothing to merge into just moves")
	check(DB.Get(two, "Solo Act").realm == "ClassicBetaPvE2", "and is told where it lives")
	-- ONE BOOK A REALM, AND NO REALM IN A KEY (Josh 2026-09-30: "if not, we
	-- need to just combine them")
	check(DB.Get(two, "Far Away") and not DB.Get(two, "Far Away@Faerlina"), "and another realm's, into the one book")
	check(two.realm == "ClassicBetaPvE2", "and the book knows its realm")
	check(DB.FoldRealms(two, "ClassicBetaPvE2") == 0, "and running it again does nothing")

	-- nothing arrived at all: the witness says so rather than shrugging
	_G.BeebModDB = nil
	BT.boot = nil
	BT.Bind("Whitemane", "Alliance")
	check(BT.boot.type == "nil" and BT.boot.total == 0, "an empty login is reported as an empty login")
end

-- 9a. THE BETA'S RECORDS GO AT LAUNCH (Josh 2026-10-17: "When the game
-- releases, we need to make sure we reset all ledger and expedition data").
-- A saved file copied from the beta's game folder: a login to a beta realm
-- keeps every record, and the first login to a launch realm drops what was
-- filed under a beta realm and keeps the settings and everything else.
do
	local function betaFile()
		_G.BeebModKeep, _G.BeebModChar = nil, nil
		BT.boot, BT.betaDropped = nil, nil
		_G.BeebModDB = {
			schema = BT.SCHEMA,
			settings = {
				dockPos = { point = "TOPLEFT", rel = "TOPLEFT", x = 12, y = -300 },
				nextTag = 4,
				tags = { { key = "tag3", label = "Friendly", short = "Friendly", color = { 0.31, 0.82, 0.48 } } },
				-- every other module's records, one character each
				xp = { ["Beeb Bob@ClassicBetaPvE2"] = { start = 1 }, ["Ola Bard@Whitemane"] = { start = 2 } },
				-- and two a beta character filed under its name alone, before
				-- 2026-09-22 (2026-10-17, audit)
				rep = { ["Beeb Bob"] = { start = 1 }, ["Ola Bard@Whitemane"] = { start = 2 } },
				clock = { ["Ola Bard"] = { played = 9 } },
				xpPace = { ["Beeb Bob@ClassicBetaPvE2"] = { { t = 1, xp = 10 } } },
				pickpocket = { ["Beeb Bob@ClassicBetaPvE2"] = { copper = 500 } },
				expedition = {
					chars = {
						["Beeb Bob@ClassicBetaPvE2"] = { kills = { [101] = 3, [102] = 1 }, first = { [101] = 1, [102] = 2 } },
						["Ola Bard@Whitemane"] = { kills = { [102] = 1 }, first = { [102] = 5 } },
					},
					sessions = { ["Beeb Bob@ClassicBetaPvE2"] = { last = 1 }, ["Ola Bard@Whitemane"] = { last = 2 } },
					enemies = { [101] = { name = "Beta Boar" }, [102] = { name = "Shared Wolf" } },
					same = { [201] = 101, [202] = 102 },
					quests = { [9] = { id = 9 } }, questOrder = { 9 },
				},
			},
			realms = {
				["ClassicBetaPvE2|All"] = { players = {
					["Seen Once"] = { name = "Seen Once", first = 1, last = 2, seen = 1 },
					["Seen Twice"] = { name = "Seen Twice", first = 1, last = 2, seen = 2 },
				}, stats = { sightings = 3 } },
				["Whitemane|All"] = { players = {
					["Home Body"] = { name = "Home Body", first = 1, last = 2, seen = 1 },
				}, stats = { sightings = 1 } },
			},
			ledger = {
				moved = 1,
				realms = {
					["ClassicBetaPvE2|All"] = { people = { ["Seen Once"] = { name = "Seen Once", note = "beta note" } },
						earned = { ["notes:1"] = 1 }, rank = 4 },
					["Whitemane|All"] = { people = { ["Home Body"] = { name = "Home Body", note = "launch note" } } },
				},
				group = { me = "Beeb Bob@ClassicBetaPvE2", at = 1, members = {} },
			},
		}
		return _G.BeebModDB
	end

	-- on the beta: the realm's name says so, and nothing goes
	local saved = betaFile()
	BT.Bind("Classic Beta PvE 2", "Alliance")
	check(BT.betaCheck.realm and not BT.betaDropped and saved.realms["ClassicBetaPvE2|All"]
		and saved.ledger.realms["ClassicBetaPvE2|All"] and saved.settings.expedition.chars["Beeb Bob@ClassicBetaPvE2"]
		and saved.settings.rep["Beeb Bob"],
		"on a beta realm every beta record is kept")

	-- (what the encounter notes keep by character is filed under a GUID,
	-- 2026-11-11, audit: it says no realm, so all of it goes with the rest)
	saved.settings.encounter = { collapsed = true, runs = { ["Player-1-0000000A"] = { key = "deadmines" } },
		shut = { ["Player-1-0000000A"] = true }, roles = { ["Player-1-0000000A"] = "tank" } }

	-- the same file on a launch realm
	local said, realPrint = {}, _G.print
	_G.print = function(...) said[#said + 1] = table.concat({ ... }, " ") end
	BT.Bind("Whitemane", "Alliance")
	_G.print = realPrint
	local gone = BT.betaDropped
	check(gone and gone.books == 1 and gone.characters == 2 and gone.ledger == 1 and gone.people == 1
		and gone.journals == 1 and gone.enemies == 1 and gone.records == 8,
		("on a launch realm the beta's records go, and are counted (%s)"):format(
			gone and ("%d %d %d %d %d %d %d"):format(gone.books, gone.characters, gone.ledger, gone.people,
				gone.journals, gone.enemies, gone.records) or "nothing dropped"))
	check(saved.settings.xp["Beeb Bob@ClassicBetaPvE2"] == nil and saved.settings.xp["Ola Bard@Whitemane"]
		and next(saved.settings.xpPace) == nil and next(saved.settings.pickpocket) == nil,
		"a beta character's XP and pickpocket records go, a launch character's stay")
	check(saved.settings.rep["Beeb Bob"] == nil and saved.settings.rep["Ola Bard@Whitemane"]
		and saved.settings.clock["Ola Bard"] == nil,
		"and so do the ones filed under a name alone, so no launch character of that name takes them over")
	check(saved.settings.encounter.runs == nil and saved.settings.encounter.shut == nil
		and saved.settings.encounter.roles == nil and saved.settings.encounter.collapsed == true,
		"the encounter notes' run, shut panel and role go, and its own setting stays")
	check(#said == 1 and said[1]:find("Cleared the Ledger, Expedition and character records from the beta realms.", 1, true),
		"and one line in chat says so: " .. table.concat(said, " | "))
	check(saved.realms["ClassicBetaPvE2|All"] == nil and DB.Get(BT.db, "Home Body") ~= nil,
		"the census's beta book goes, and this realm's stays")
	check(saved.ledger.realms["ClassicBetaPvE2|All"] == nil and N.Get("Home Body")
		and N.Get("Home Body").note == "launch note" and saved.ledger.group == nil,
		"the Ledger's beta book goes with its notes, commendations and group, and this realm's notes stay")
	local ex = saved.settings.expedition
	check(ex.chars["Beeb Bob@ClassicBetaPvE2"] == nil and ex.sessions["Beeb Bob@ClassicBetaPvE2"] == nil
		and ex.chars["Ola Bard@Whitemane"] and ex.sessions["Ola Bard@Whitemane"],
		"a beta character's kills and session go, a launch character's stay")
	check(ex.enemies[101] == nil and ex.enemies[102] and ex.same[201] == nil and ex.same[202] == 102
		and ex.quests[9],
		"an enemy only beta characters killed goes, one a launch character killed stays, and so do the quests")
	check(BT.settings.dockPos.point == "TOPLEFT" and BT.Util.TagByKey("tag3") ~= nil,
		"the settings stay, and the tags you made with them")
	check(BT.DropBeta("Whitemane") == nil, "and the next login finds nothing to drop")

	-- only beta characters: the journal is empty, the quests read for lore too
	saved = betaFile()
	saved.settings.expedition.chars["Ola Bard@Whitemane"] = nil
	BT.Bind("Whitemane", "Alliance")
	ex = saved.settings.expedition
	check(next(ex.chars) == nil and next(ex.enemies) == nil and next(ex.same) == nil and ex.quests == nil,
		"with no launch character the Expedition starts empty")

	-- the client says it is the beta: nothing goes, whatever the realm
	saved = betaFile()
	_G.IsBetaBuild = function() return true end
	BT.Bind("Whitemane", "Alliance")
	_G.IsBetaBuild = nil
	check(BT.betaCheck.client and not BT.betaDropped and saved.realms["ClassicBetaPvE2|All"]
		and saved.settings.expedition.chars["Beeb Bob@ClassicBetaPvE2"],
		"on a beta client every beta record is kept")

	-- no realm known yet is no answer
	check(BT.DropBeta(nil) == nil and BT.DropBeta("?") == nil and BT.DropBeta("") == nil
		and saved.realms["ClassicBetaPvE2|All"],
		"without a realm's name nothing goes")
	_G.BeebModDB, BT.betaDropped = nil, nil
end

-- 9b. FEATURES (Josh 2026-09-27: "each of those modules should work
-- independently... Entire modules should have a toggle switch"). Five since
-- 2026-10-04, the Census a part of the Ledger: each a switch over every
-- module in it.
do
	newdb()
	check(BT.FeatureOf("tracker") == "dock" and BT.FeatureOf("ledger") == "ledger"
		and BT.FeatureOf("census") == "ledger" and BT.FeatureOf("tooltips") == "interface",
		"every module is part of a feature (an older group reads as one, the Census the Ledger's)")
	check(#BT.FEATURES == 5 and BT.Feature("census") == nil and BT.Feature("interface").title == "Game frames",
		"five features, Interface called Game frames")
	-- PLAIN WORDS (Josh 2026-10-18: "let's ditch the tongue in cheek style")
	local plainWords = true
	for _, f in ipairs(BT.FEATURES) do
		plainWords = plainWords and type(f.blurb) == "string" and f.line == nil and f.quote == nil
	end
	check(plainWords and not BT.Feature("dock").blurb:find("seventeen", 1, true),
		"each feature's page says plainly what it is, and nothing more")
	check(type(BT.settings.features) == "table" and BT.FeatureOn("dock") and BT.FeatureOn("ledger"),
		"a fresh install's features are on")
	-- an install from before features: its switches say what it had on
	BT.settings.features = nil
	BT.settings.modules.tracker, BT.settings.modules.tooltips = false, false
	check(BT.SeedFeatures() and not BT.FeatureOn("interface") and not BT.FeatureOn("dock")
		and BT.FeatureOn("ledger"),
		"seeded once from the modules you had on: a feature with none of them on starts off")
	check(not BT.SeedFeatures(), "and only once")
	-- THE CENSUS JOINS THE LEDGER (Josh 2026-10-04): once, the Ledger on if
	-- either was, and recording off if the Census was off
	local hadFeatures, hadCensus = BT.settings.features, BT.settings.modules.census
	BT.settings.features = { ledger = true, census = false }
	check(BT.MergeCensus() and BT.settings.features.ledger == true and BT.settings.features.census == nil
		and BT.settings.modules.census == false, "a Census switched off: the Ledger on, recording off")
	check(not BT.MergeCensus(), "and only once")
	local hadLedgerModule = BT.settings.modules.ledger
	BT.settings.features = { ledger = false, census = true }
	BT.settings.modules.census, BT.settings.modules.ledger = true, false
	check(BT.MergeCensus() and BT.settings.features.ledger == true and BT.settings.modules.census == true,
		"a Census on and a Ledger off: the Ledger on, recording on")
	-- and the Ledger's own switch with it (2026-10-05, audit): its page read
	-- Off while the census recorded
	check(BT.settings.modules.ledger == true, "the Ledger's own switch on too, so its page is not Off")
	BT.settings.features, BT.settings.modules.census = hadFeatures, hadCensus
	BT.settings.modules.ledger = hadLedgerModule
	-- THE ANSWERS NOBODY ASKS ANY MORE (2026-10-04): taken out once, the
	-- dock's size kept as everyone's
	local hadCut = BT.settings.cutSettingsDropped
	BT.settings.cutSettingsDropped = nil
	BT.settings.dockScale, BT.settings.scale = 1.1, nil
	BT.settings.tracker = { hereOnly = true, collapsed = true }
	BT.settings.hideClientXP = false
	check(BT.DropCutSettings() == 3 and BT.settings.scale == 1.1 and BT.settings.dockScale == nil
		and BT.settings.tracker.hereOnly == nil and BT.settings.tracker.collapsed == true
		and BT.settings.hideClientXP == nil, "the cut answers taken out, the dock's size kept, state left alone")
	check(BT.DropCutSettings() == 0, "and only once")
	BT.settings.cutSettingsDropped, BT.settings.scale, BT.settings.tracker = hadCut, nil, nil
	BT.settings.modules.tracker, BT.settings.modules.tooltips = true, true
	BT.SetFeature("dock", true)
	BT.SetFeature("interface", true)
	check(BT.Enabled("tracker") and BT.Enabled("tooltips"), "switched on, they run")
	-- off takes everything in it, and remembers each one's own switch
	local disabled = {}
	local tracker = BT.GetModule("tracker")
	local wasDisable = tracker.OnDisable
	tracker.OnDisable = function(...) disabled[#disabled + 1] = "tracker" if wasDisable then return wasDisable(...) end end
	BT.SetFeature("dock", false)
	check(not BT.Enabled("tracker") and BT.Switched("tracker") and #disabled == 1,
		"a feature off: its modules stop, told once, their own switches kept")
	BT.SetEnabled("tracker", false)
	BT.SetFeature("dock", true)
	check(not BT.Enabled("tracker"), "back on, a module you switched off meanwhile stays off")
	BT.SetEnabled("tracker", true)
	check(BT.Enabled("tracker"), "and on once you switch it on")
	tracker.OnDisable = wasDisable
	-- a feature of one page IS its module
	BT.SetEnabled("ledger", false)
	BT.SetFeature("ledger", false)
	BT.SetFeature("ledger", true)
	check(BT.Enabled("ledger") and BT.Switched("ledger"), "switched on, a one-page feature's module is on too")
	check(not BT.SetFeature("nonsense", true), "there is no feature called nonsense")
end

-- 9c. ONE NAME FOR EACH THING (Josh 2026-09-29: "I'd like to get everything
-- in alignment"). A file written under the old module keys comes back under
-- the new ones with every value intact; running it twice changes nothing; and
-- a file that holds both names keeps the new one and loses nothing.
do
	local function copy(t)
		if type(t) ~= "table" then
			return t
		end
		local out = {}
		for k, v in pairs(t) do
			out[k] = copy(v)
		end
		return out
	end
	local function same(a, b)
		if type(a) ~= "table" or type(b) ~= "table" then
			return a == b
		end
		for k, v in pairs(a) do
			if not same(v, b[k]) then
				return false
			end
		end
		for k in pairs(b) do
			if a[k] == nil then
				return false
			end
		end
		return true
	end

	-- every old name there was: the switches, the order, a feature, four
	-- modules' own options and seven records
	local sessions = { char = { start = 100, earned = 5000 } }
	-- written within the day, or the load drops them as old (BT.DropOldRecords)
	local at = BT.Util.Now() - 100
	_G.BeebModDB = {
		schema = BT.SCHEMA,
		settings = {
			modules = { gold = false, bagspace = true, perf = false, prd = false, tips = false,
				menu = true, menus = false, frames = false, ilevel = false, census = true },
			order = { "ledger", "gold", "bagspace", "perf", "prd", "tips", "menu", "menus", "frames", "ilevel" },
			features = { frames = false, dock = true },
			gold = { sessions = sessions },
			prd = { combo = false },
			tips = { scale = 0.9, anchor = "cursor" },
			frames = { pos = { raid = { x = 10, y = -20 } }, scale = 1.1 },
			-- the Dock's, from when the code called it the bar
			bar = false,
			barPos = { point = "TOPLEFT", rel = "TOPLEFT", x = 40, y = -120 },
			-- (about the moving: the cut answers are left in it)
			cutSettingsDropped = true,
		},
		realms = {},
		prdDump = { at = at + 1 }, menuDump = { at = at + 2 }, menusDump = { at = at + 3 }, framesDump = { at = at + 4 },
		bagDump = { at = at + 5 }, sheetDump = { at = at + 6 }, meterDump = { at = at + 7 },
	}
	BT.boot = nil
	BT.Bind("Whitemane", "Alliance")
	local s = BT.settings
	check(s.modules.currency == false and s.modules.bags == true and s.modules.performance == false
		and s.modules.resourcedisplay == false and s.modules.tooltips == false and s.modules.gamemenu == true
		and s.modules.dropdowns == false and s.modules.unitframes == false and s.modules.itemlevel == false
		and s.modules.census == true,
		"every module's switch is under its new key, on or off as it was")
	local oldLeft = false
	for _, key in ipairs({ "gold", "bagspace", "perf", "prd", "tips", "menu", "menus", "frames", "ilevel" }) do
		if s.modules[key] ~= nil or s[key] ~= nil then
			oldLeft = true
		end
	end
	check(not oldLeft, "and nothing is left under an old one")
	check(table.concat(s.order, ",")
		== "ledger,currency,bags,performance,resourcedisplay,tooltips,gamemenu,dropdowns,unitframes,itemlevel",
		("the tab order keeps every place, under the new names (%s)"):format(table.concat(s.order, ",")))
	check(s.features.unitframes == false and s.features.frames == nil and s.features.dock == true,
		"the Unit frames feature's switch moves too")
	check(s.currency and s.currency.sessions == sessions and sessions.char.earned == 5000,
		"the Currency line's sessions are the same table, moved")
	check(s.resourcedisplay and s.resourcedisplay.combo == false
		and s.tooltips and s.tooltips.scale == 0.9 and s.tooltips.anchor == "cursor"
		and s.unitframes and s.unitframes.pos.raid.x == 10 and s.unitframes.scale == 1.1,
			"and every module's own options, value for value")
	check(s.targetRow == false and s.bar == nil,
		"the Target row stays hidden, under the name of its switch")
	check(s.dockPos and s.dockPos.x == 40 and s.dockPos.y == -120 and s.barPos == nil,
		"and the dock stays where you dragged it")
	local db = _G.BeebModDB
	check(db.resourcedisplayDump.at == at + 1 and db.gamemenuDump.at == at + 2 and db.dropdownsDump.at == at + 3
		and db.unitframesDump.at == at + 4 and db.bagwindowDump.at == at + 5 and db.charsheetDump.at == at + 6
		and db.damagemeterDump.at == at + 7 and db.prdDump == nil and db.framesDump == nil,
		"the Testing page's records take their modules' names")
	check(s.renamed == #BT.Rename.STEPS and BT.renamedOnLoad ~= nil,
		"and the file says which step ran")

	-- twice is once
	local before = copy(_G.BeebModDB)
	check(BT.Rename.Run(_G.BeebModDB) == 0 and same(before, _G.BeebModDB), "running it again changes nothing")
	BT.boot = nil
	BT.Bind("Whitemane", "Alliance")
	check(same(before.settings, BT.settings), "and neither does the next login")
	-- the flag is a note, not a gate: a file that lost it still comes out right
	s.renamed = nil
	s.modules.tooltips, s.modules.tips = nil, true
	BT.Rename.Run(_G.BeebModDB)
	check(s.modules.tips == nil and s.modules.tooltips == true and s.modules.bags == true,
		"without the note, an old name still moves and nothing else changes")
	s.modules.tooltips = false

	-- both names: the new one wins, the old one is left exactly as it was
	-- (the log starts empty so its line is written afresh; what it held is in
	-- `caught` already, for the last check)
	BT.moduleErrors, BT.errorCounts = nil, nil
	local oldTips, newTips = { scale = 0.7 }, { scale = 0.9 }
	local both = {
		settings = {
			renamed = #BT.Rename.STEPS,
			modules = { tips = false, tooltips = true, bagspace = false, bags = true },
			order = { "tips", "ledger", "tooltips" },
			features = { frames = false, unitframes = true },
			tips = oldTips, tooltips = newTips,
		},
		menuDump = { at = 1 }, gamemenuDump = { at = 2 },
	}
	local was = copy(both)
	check(BT.Rename.Run(both) == 0, "a file with both names moves nothing")
	check(same(was, both), "and keeps every value: the new ones used, the old ones left as they were")
	check(both.settings.tooltips == newTips and both.settings.tips == oldTips and both.settings.modules.bags == true,
		"so the new names are what the modules read")
	local logged = false
	for _, line in ipairs(BT.moduleErrors or {}) do
		if line:find("Rename", 1, true) and line:find("tooltips", 1, true) then
			logged = true
		end
	end
	check(logged, "and the log says both were there")

	-- TAGS (step 3): a row of yours kept its tags in a field called flags, in
	-- the Ledger's book and in every older copy that can still hold one
	local keepRow = { name = "Kept", flags = { bad = true } }
	local stashRow = { name = "Stashed", flags = { troll = true } }
	local tagged = {
		settings = { renamed = 2 },
		ledger = { realms = { ["Whitemane|Alliance"] = { people = {
			["Beeb Bob"] = { name = "Beeb Bob", note = "tanked", flags = { good = true, tag3 = true } },
			["Both"] = { name = "Both", flags = { good = true }, tags = { bad = true } },
			["Plain"] = { name = "Plain", note = "no tags" },
		} } } },
		realms = { ["Whitemane|Alliance"] = { players = {
			["Old Row"] = { name = "Old Row", flags = { troll = true } },
			["Packed"] = "IFU0000",
		} } },
	}
	local keep = { realms = { ["Whitemane|Alliance"] = { players = { Kept = keepRow } } } }
	local char = { book = { key = "Whitemane|Alliance", db = { players = { Stashed = stashRow } } } }
	check(BT.Rename.Run(tagged, keep, char) == 5, "five rows carried tags under the old name")
	local people = tagged.ledger.realms["Whitemane|Alliance"].people
	check(people["Beeb Bob"].tags.good and people["Beeb Bob"].tags.tag3 and people["Beeb Bob"].flags == nil
		and people["Beeb Bob"].note == "tanked", "a Ledger row's tags arrive, and its note stays")
	check(people.Both.tags.good and people.Both.tags.bad and people.Both.flags == nil,
		"a row with both keeps every tag of the two")
	check(people.Plain.tags == nil and people.Plain.flags == nil, "a row with no tags gets none")
	check(tagged.realms["Whitemane|Alliance"].players["Old Row"].tags.troll
		and tagged.realms["Whitemane|Alliance"].players.Packed == "IFU0000",
		"a census row not yet moved to the Ledger is renamed too; a packed row is left alone")
	check(keepRow.tags.bad and keepRow.flags == nil and stashRow.tags.troll and stashRow.flags == nil,
		"and so are the copies in BeebModKeep and the per-character stash")
	check(BT.Rename.Run(tagged, keep, char) == 0, "and a second run finds nothing to move")

	-- THE EXPEDITION (step 4): a file from when it was the Menagerie
	local enemies = { [251918] = { name = "Defias Bandit", kind = "Humanoid" } }
	local me = { kills = { [251918] = 12 }, earned = { ["kinds:10"] = 500, ["total:10"] = 600 },
		earnedBy = { ["kinds:10"] = 251918 } }
	local old = {
		settings = {
			modules = { menagerie = false }, features = { menagerie = true },
			order = { "ledger", "menagerie", "minimap" },
			menagerie = { mobs = enemies, chars = { ["Beeb@Whitemane"] = me } },
			menagerieUI = { view = "bestiary", achPick = "kinds", achShow = "todo", sort = "mastery" },
			menagerieDiscover = true, menagerieShows = "points", menagerieToasts = false, menagerieSound = false,
			menagerieEdge = "show", menagerieSceneReport = { at = 1 },
		},
	}
	BT.Rename.Run(old)
	local s4 = old.settings
	check(s4.modules.expedition == false and s4.features.expedition == true
		and table.concat(s4.order, ",") == "ledger,expedition,minimap" and s4.modules.menagerie == nil,
		"the Expedition's switch, feature and place keep their values under its name")
	check(s4.expedition and s4.expedition.enemies == enemies and s4.expedition.mobs == nil and s4.menagerie == nil,
		"its journal is the same table, and its enemies are under enemies")
	check(me.earned["uniques:10"] == 500 and me.earned["kinds:10"] == nil and me.earned["total:10"] == 600
		and me.earnedBy["uniques:10"] == 251918 and me.earnedBy["kinds:10"] == nil,
		"a commendation earned for unique kills keeps its date and its kill")
	local ui4 = s4.expeditionUI
	check(ui4 and ui4.view == "journal" and ui4.commendationPick == "uniques" and ui4.commendationShow == "todo"
		and ui4.sort == "mastery" and ui4.achPick == nil,
		"the window opens where it was, on the Field Journal")
	check(s4.expeditionDiscover == true and s4.expeditionShows == "points" and s4.expeditionToasts == false
		and s4.expeditionSound == false, "and its switches keep their values")
	check(s4.menagerieEdge == nil and s4.menagerieSceneReport == nil, "settings nothing reads are taken out")
	ui4.view = "achievements"
	BT.Rename.Run(old)
	check(ui4.view == "commendations", "the Commendations view is renamed too")

	-- Clear on the Testing page takes a record under its old name too
	_G.BeebModDB.prdDump, _G.BeebModDB.framesDump = { at = 1 }, { at = 2 }
	BT.ClearRecords()
	check(_G.BeebModDB.prdDump == nil and _G.BeebModDB.framesDump == nil, "Clear takes the old names too")
	BT.moduleErrors, BT.errorCounts = nil, nil
end

-- 10. THE TOOLKIT ITSELF: modules, and what switching one off is allowed to
-- do. The Ledger owning the tag sweep is the load-bearing part - a utility you
-- have switched off must not be walking your book removing marks from it.
do
	_G.BeebModDB = nil
	BT.boot = nil
	local db = BT.Bind("Whitemane", "Alliance")

	local keys = {}
	for _, m in ipairs(BT.Modules()) do
		keys[#keys + 1] = m.key
	end
	check(table.concat(keys, ",") == "ledger,census,tooltips,tracker", ("tabs come in module order (%s)"):format(table.concat(keys, ",")))
	check(BT.Enabled("ledger") and BT.Enabled("census"), "a new module arrives switched on")
	check(BT.Enabled("nonesuch") == false, "and something that is not a module is not enabled")

	BT.SetEnabled("census", false)
	check(not BT.Enabled("census"), "switching one off takes")
	local live = {}
	for _, m in ipairs(BT.Live()) do
		live[#live + 1] = m.key
	end
	check(table.concat(live, ",") == "ledger,tooltips,tracker", "and it leaves the tab order")
	BT.SetEnabled("census", true)
	check(#BT.Live() == 4, "and back on again")

	-- NO COMMANDS AFTER /bt (Josh 2026-10-18: "I actually never use the slash
	-- commands..."): nothing registers one, so the registry is gone
	check(BT.Command == nil and BT.Commands == nil and BT.RunCommand == nil,
		"there is no command registry")

	-- THE SWEEP. "tank" is a retired tag: with the Ledger on it becomes a tag
	-- of your own, and with the Ledger off nothing touches it at all.
	DB.Note(db, "Tagged Person", "Whitemane", {}, 100)
	-- written straight onto the row: "tank" is retired, so DB.SetTag rightly
	-- refuses it, and what we are testing is what happens to a mark that is
	-- already in a book written by an older version
	DB.Get(db, "Tagged Person").tags = { tank = true }
	BT.SetEnabled("ledger", false)
	-- as an older version's book: nothing moved into the Ledger yet
	BeebModDB.ledger = nil
	BT.Bind("Whitemane", "Alliance")
	check(DB.Get(BT.db, "Tagged Person").tags.tank == true,
		"a switched-off Ledger does not sweep the marks it is not showing")
	BT.SetEnabled("ledger", true)
	BT.Bind("Whitemane", "Alliance")
	local p = N.Get("Tagged Person")
	check(p and p.tags.tank == true and BT.Util.TagByKey("tank") ~= nil,
		"and with it back on, the mark moves to the Ledger and the retired tag becomes a tag of your own")

	-- the census reads the book whatever the ledger is doing
	BT.SetEnabled("ledger", false)
	check(BT.Stats.Census(BT.db).total > 0, "the Census still counts a book the Ledger is not watching")
	BT.SetEnabled("ledger", true)
end

-- 11. SEARCHING A BIG BOOK. The lowercase of every name is cached beside the
-- row, so the answers have to stay right when the row changes underneath it.
do
	_G.BeebModDB = nil
	BT.boot = nil
	local db = BT.Bind("Whitemane", "Alliance")
	DB.Note(db, "Searcher One", "Whitemane", { class = "MAGE" }, 100)
	DB.SetGuild(DB.Get(db, "Searcher One"), "Old Guard", 100)
	oldNote(db, "Searcher One", "ninja looter")

	local function find(text)
		return #DB.Search(db, { text = text })
	end
	check(find("searcher") == 1, "a given name matches by prefix")
	check(find("one") == 1, "and so does a surname")
	check(find("old guard") == 1, "a guild matches anywhere in it")
	check(find("ninja") == 1, "and so does a note")
	check(find("nobody") == 0, "and nothing matches nothing")

	-- the cache has to notice each of those changing
	oldNote(db, "Searcher One", "actually fine")
	check(find("ninja") == 0 and find("actually") == 1, "an edited note is searched as edited")
	DB.SetGuild(DB.Get(db, "Searcher One"), "New Guard", 200)
	check(find("old guard") == 0 and find("new guard") == 1, "and a guild they have left is not searched")

	-- and the counts are cached the same way, by revision
	local before = DB.Stats(db).total
	DB.Note(db, "Searcher Two", "Whitemane", {}, 100)
	check(DB.Stats(db).total == before + 1, "a new character is counted straight away")
end

-- 12. READING THE QUEST LOG. The tracker draws what this says, so this is the
-- half worth testing without a single frame: the words on the left, the count
-- on the right, and only the quests you are actually following.
do
	local words, have, need = BT.Quests.SplitObjective("Stoneanvil's Rifle: 0/1")
	check(words == "Stoneanvil's Rifle" and have == 0 and need == 1,
		("a count is split off the words (%s %s/%s)"):format(tostring(words), tostring(have), tostring(need)))
	-- the other shape this build writes: the count in FRONT, and no colon
	local lw, lh, ln = BT.Quests.SplitObjective("0/6 Ice Claw Bear slain")
	check(lw == "Ice Claw Bear slain" and lh == 0 and ln == 6,
		("a leading count is taken off the words too (%s %s/%s)")
			:format(tostring(lw), tostring(lh), tostring(ln)))
	check(BT.Quests.SplitObjective("0/6 Ice Claw Bear slain", 0, 6) == "Ice Claw Bear slain",
		"and when the client already gave us the numbers")
	check(BT.Quests.SplitObjective("Explore Frostmane Hold") == "Explore Frostmane Hold",
		"an objective with no count is left alone")
	local w2, h2, n2 = BT.Quests.SplitObjective("Rifle: 2/4", 2, 4)
	check(w2 == "Rifle" and h2 == 2 and n2 == 4, "and the newer API's numbers win when it has them")

	-- the vanilla globals, which is what this client answers to
	_G.GetNumQuestLogEntries = function() return 4 end
	_G.GetQuestLogTitle = function(i)
		if i == 1 then return "Dun Morogh", 0, nil, true, nil, nil, nil, nil end
		if i == 2 then return "Treacherous Cold", 8, nil, false, nil, nil, nil, 1234 end
		if i == 3 then return "Not followed", 9, nil, false, nil, nil, nil, 5678 end
		return "Camping 101", 6, nil, false, nil, nil, nil, 91011
	end
	_G.IsQuestWatched = function(i) return i == 2 or i == 4 end
	_G.GetNumQuestLeaderBoards = function(i) return i == 2 and 2 or 1 end
	_G.GetQuestLogLeaderBoard = function(j, i)
		if i == 2 and j == 1 then return "Stoneanvil's Rifle: 0/1", "item", false end
		if i == 2 then return "Sunhammer's Rifle: 1/1", "item", true end
		return "Raise your herbalism skill to 20", "event", false
	end

	local quests = BT.Quests.Watched()
	check(#quests == 2, ("only the quests you follow (%d)"):format(#quests))
	check(quests[1].title == "Treacherous Cold" and quests[1].level == 8, "with their titles and levels")
	check(quests[1].zone == "Dun Morogh", "and the zone header they sit under")
	check(#quests[1].objectives == 2 and quests[1].objectives[1].text == "Stoneanvil's Rifle",
		"objectives, with the count taken off the words")
	check(quests[1].objectives[2].done == true, "and a finished one knows it is finished")
	check(quests[2].title == "Camping 101" and #quests[2].objectives == 1, "each quest reads its own")

	-- A QUEST ITEM SOLD OR DESTROYED (Josh 2026-11-10: "If quest items are sold
	-- or destroyed, we need to make sure the objectives get un-completed").
	-- The client still says 1/1 and complete; the bags say none.
	_G.GetQuestLogTitle = function(i)
		if i == 1 then return "Dun Morogh", 0, nil, true, nil, nil, nil, nil end
		if i == 2 then return "Treacherous Cold", 8, nil, false, nil, nil, 1, 1234 end
		if i == 3 then return "Not followed", 9, nil, false, nil, nil, nil, 5678 end
		return "Camping 101", 6, nil, false, nil, nil, nil, 91011
	end
	local bags = { ["Sunhammer's Rifle"] = 1 }
	_G.GetItemCount = function(name) return bags[name] or 0 end
	BT.Quests.seenItems = {}
	local q = BT.Quests.Watched()[1]
	check(q.objectives[2].have == 1 and q.objectives[2].done and q.complete,
		"an item still in the bags is left as the client says")
	bags["Sunhammer's Rifle"] = 0
	q = BT.Quests.Watched()[1]
	check(q.objectives[2].have == 0 and not q.objectives[2].done,
		"an item gone from the bags is not done any more")
	check(not q.complete, "and the quest is not ready to hand in")
	check(q.objectives[1].have == 0 and not q.objectives[1].short,
		"a name never seen in the bags is left as the client says")
	_G.GetQuestLogLeaderBoard = function(j, i)
		if i == 2 and j == 1 then return "Stoneanvil's Rifle: 0/1", "item", false end
		if i == 2 then return "Find Sunhammer's Rifle: 1/1", "event", true end
		return "Raise your herbalism skill to 20", "event", false
	end
	q = BT.Quests.Watched()[1]
	check(q.objectives[2].done and q.complete, "an objective that is not an item is left alone")
	_G.GetItemCount, BT.Quests.seenItems = nil, {}

	_G.GetNumQuestLogEntries, _G.GetQuestLogTitle = nil, nil
	_G.IsQuestWatched, _G.GetNumQuestLeaderBoards, _G.GetQuestLogLeaderBoard = nil, nil, nil
end

-- 13. A FAILED QUEST IS NOT AN UNFINISHED ONE, and a tag has to be readable.
do
	_G.GetNumQuestLogEntries = function() return 2 end
	_G.GetQuestLogTitle = function(i)
		if i == 1 then return "Dun Morogh", 0, nil, true, nil, nil, nil, nil end
		-- the seventh return is the vanilla client's way of saying it: 1 for
		-- complete, -1 for failed
		return "Escort the Drunk", 12, nil, false, nil, nil, -1, 4242
	end
	_G.IsQuestWatched = function() return true end
	_G.GetNumQuestLeaderBoards = function() return 1 end
	_G.GetQuestLogLeaderBoard = function() return "Keep him alive: 0/1", "event", false end

	local quests = BT.Quests.Watched()
	check(#quests == 1 and quests[1].failed == true, "a failed quest knows it failed")
	check(quests[1].complete == false, "and is not mistaken for a finished one")
	_G.GetQuestLogTitle = function(i)
		if i == 1 then return "Dun Morogh", 0, nil, true, nil, nil, nil, nil end
		return "Escort the Drunk", 12, nil, false, nil, nil, 1, 4242
	end
	check(BT.Quests.Watched()[1].failed == false, "and a finished one has not failed")
	_G.GetNumQuestLogEntries, _G.GetQuestLogTitle = nil, nil
end

-- THE QUEST'S ITEM (Josh 2026-09-22): read with the quest, and held back
-- until the quest is complete when it is only for handing in.
do
	_G.GetNumQuestLogEntries = function() return 2 end
	_G.GetQuestLogTitle = function(i)
		if i == 1 then return "Dun Morogh", 0, nil, true, nil, nil, nil, nil end
		return "Treacherous Cold", 8, nil, false, nil, nil, nil, 1234
	end
	_G.IsQuestWatched = function(i) return i == 2 end
	_G.GetNumQuestLeaderBoards = function() return 0 end
	_G.GetQuestLogSpecialItemInfo = function(i)
		if i == 2 then return "item:6948", 134414, 3, false end
	end
	local q = BT.Quests.Watched()[1]
	check(q.item and q.item.link == "item:6948" and q.item.charges == 3 and q.item.index == 2,
		"a quest reads its item, its charges and where it is in the log")
	_G.GetQuestLogSpecialItemInfo = function(i)
		if i == 2 then return "item:6948", 134414, 1, true end
	end
	check(BT.Quests.Watched()[1].item == nil, "an item for handing in is held back while the quest is unfinished")
	_G.GetQuestLogTitle = function(i)
		if i == 1 then return "Dun Morogh", 0, nil, true, nil, nil, nil, nil end
		return "Treacherous Cold", 8, nil, false, nil, nil, 1, 1234
	end
	check(BT.Quests.Watched()[1].item ~= nil, "and handed over once it is complete")
	_G.GetQuestLogSpecialItemInfo = nil
	check(BT.Quests.Watched()[1].item == nil, "a client without the call has no items")
	-- A TIMED QUEST'S CLOCK (Josh 2026-09-28: "timed quests don't have a timer")
	local hadTime = _G.GetTime
	_G.GetTime = function() return 1000 end
	_G.GetQuestTimers = function() return 272 end
	_G.GetQuestIndexForTimer = function(n) return n == 1 and 2 or nil end
	check(BT.Quests.Watched()[1].endsAt == 1272, "a timed quest knows when its clock runs out")
	local tracker = BT.GetModule("tracker")
	check(tracker.TimeLeft(1272, 1000) == "4:32 left" and tracker.TimeLeft(1000 + 3729, 1000) == "1:02:09 left"
		and tracker.TimeLeft(900, 1000) == "0:00 left", "and says how long is left: " .. tracker.TimeLeft(1272, 1000))
	_G.GetQuestTimers, _G.GetQuestIndexForTimer = nil, nil
	check(BT.Quests.Watched()[1].endsAt == nil, "a quest with no timer has no clock")
	_G.GetTime = hadTime
	_G.GetNumQuestLogEntries, _G.GetQuestLogTitle = nil, nil
	_G.IsQuestWatched, _G.GetNumQuestLeaderBoards = nil, nil
	_G.IsQuestWatched, _G.GetNumQuestLeaderBoards, _G.GetQuestLogLeaderBoard = nil, nil, nil

	-- a tag colour chosen for a tinted pill can be unreadable as plain text
	local r, g, b = BT.Util.Bright({ 0.20, 0.10, 0.30 })
	check(math.max(r, g, b) > 0.8, "a dark tag colour is lifted until it reads")
	check(r < g * 10 and b > r, "and keeps the hue it was picked for")
	local br, bg, bb = BT.Util.Bright({ 1, 0.83, 0.25 })
	check(br == 1 and bg == 0.83, "a colour that already reads is left alone")
end

-- WHAT KIND OF QUEST (Josh 2026-10-08: "We should add those quest labels"):
-- the quest's tag, in the client's own words where it has them, for the four
-- kinds the client's own tracker names
do
	local hadLog, hadConsts = _G.C_QuestLog, _G.Constants
	local hadElite, hadDungeon = _G.ELITE, _G.CALENDAR_TYPE_DUNGEON
	_G.Constants = { QuestConsts = { QUEST_INFO_ELITE_ID = 1, QUEST_INFO_DUNGEON_ID = 81,
		QUEST_INFO_PVP_ID = 41, QUEST_INFO_RAID_ID = 62 } }
	local tags = { [1234] = 1, [5678] = 81, [91011] = 109 }
	_G.C_QuestLog = { GetQuestTagInfo = function(id) return tags[id] and { tagID = tags[id] } or nil end }
	_G.ELITE, _G.CALENDAR_TYPE_DUNGEON = "Élite", nil
	check(BT.Quests.Tag(1234) == "Élite", "an elite quest, in the client's word for it")
	check(BT.Quests.Tag(5678) == "Dungeon", "a dungeon quest, in ours where the client has no word")
	check(BT.Quests.Tag(91011) == nil, "a tag the client's tracker does not name gets no label")
	check(BT.Quests.Tag(4242) == nil, "and a quest with no tag none")
	_G.GetNumQuestLogEntries = function() return 2 end
	_G.GetQuestLogTitle = function(i)
		if i == 1 then return "Dun Morogh", 0, nil, true, nil, nil, nil, nil end
		return "Treacherous Cold", 8, nil, false, nil, nil, nil, 1234
	end
	_G.IsQuestWatched = function() return true end
	_G.GetNumQuestLeaderBoards = function() return 0 end
	check(BT.Quests.Watched()[1].tag == "Élite", "a followed quest carries its label")
	_G.C_QuestLog = nil
	check(BT.Quests.Watched()[1].tag == nil, "and a client that cannot say gives none")
	_G.C_QuestLog, _G.Constants = hadLog, hadConsts
	_G.ELITE, _G.CALENDAR_TYPE_DUNGEON = hadElite, hadDungeon
	_G.GetNumQuestLogEntries, _G.GetQuestLogTitle = nil, nil
	_G.IsQuestWatched, _G.GetNumQuestLeaderBoards = nil, nil
end

-- 14. ONE SURFACE. The window, the dock, the note panel and the tooltip used
-- to carry four near-blacks with four alphas, which drifted apart every time
-- one of them was touched.
do
	local fill = BT.Widgets and BT.Widgets.FILL
	check(type(fill) == "table" and fill[4] and fill[4] < 1,
		"the shared surface is see-through")
	check(fill[4] > 0.7, "but not so much that text on it stops reading")
end

-- 15. A NOTE IS SOMEBODY'S. The book is shared by every character on the realm
-- and the side, so a note without a name on it is a note from nobody.
do
	_G.GetUnitName = function(unit) return unit == "player" and "Beeb Magus" or nil end
	local db = newdb()
	DB.Note(db, "Told About", "Whitemane", {}, 100)
	N.SetNote("Told About", "solid tank")
	local p = N.Get("Told About")
	check(p.notedBy == "Beeb Magus", ("the note remembers who wrote it (%s)"):format(tostring(p.notedBy)))
	check((p.noted or 0) > 0, "and when")

	-- a different character writing over it takes the note over with it
	_G.GetUnitName = function(unit) return unit == "player" and "Beeb Straffe" or nil end
	N.SetNote("Told About", "actually a rogue")
	check(N.Get("Told About").notedBy == "Beeb Straffe", "whoever wrote it last owns it")

	-- clearing a note clears the row, and its source with it
	N.SetNote("Told About", "")
	check(N.Get("Told About") == nil, "and an empty note is nobody's")

	check(BT.Util.ShortDate(1789828852):find("%d+/%d+/%d+") ~= nil,
		("a short date reads as a date (%s)"):format(tostring(BT.Util.ShortDate(1789828852))))
	_G.GetUnitName = nil
end

-- THE AUDIT (Josh 2026-09-23): listed is not seen; a guild seen again is the
-- same stretch in it; the only guild someone left still shows.
do
	local db = newdb()
	DB.Note(db, "Guild Mate", nil, { guild = "Nightwatch" }, 1000)
	local p = DB.Get(db, "Guild Mate")
	local seen, last = p.seen, p.last
	DB.Note(db, "Guild Mate", nil, { guild = "Nightwatch", listed = true }, 5000)
	check(p.seen == seen and p.last == last, "an offline member listed by the roster is not a sighting")
	DB.SetGuild(p, "", 6000)
	DB.SetGuild(p, "Nightwatch", 7000)
	check(#p.guilds == 1 and p.guilds[1].last == 7000, "the same guild again is the same stretch, not a new row")
	DB.SetGuild(p, "", 8000)
	check(DB.FormerGuild(p) == "Nightwatch", "someone who left their only guild was in it")
	-- (2026-10-17, audit) a later /who that says no guild again is not a
	-- sighting in the old one
	DB.SetGuild(p, "", 9000)
	local former, at = DB.FormerGuild(p)
	check(former == "Nightwatch" and at == 7000 and p.guildAt == 9000,
		("still unguilded keeps when they were last in it (%s)"):format(tostring(at)))
end

-- SESSIONS, ONCE (Josh 2026-09-24): the rules Currency, Experience, Reputation
-- and Pick Pocket share (Core/Session.lua)
do
	local S = BT.Session
	local now = 100000
	local s = { start = now - 30, last = now - 30 }
	check(S.CarriesOn(s, false, true, now), "a reload carries the session on")
	check(not S.CarriesOn(s, true, false, now), "a login starts a new one")
	check(not S.CarriesOn(s, false, false, now), "and so does a loading screen the client says is neither")
	check(S.CarriesOn(s, nil, nil, now), "untold, one touched half a minute ago carries on")
	check(not S.CarriesOn({ last = now - 600 }, nil, nil, now), "one ten minutes old does not")
	check(not S.CarriesOn(nil, false, true, now), "and there is nothing to carry without one")
	check(S.Rate(500, now - 30, now) == nil, "no pace in the first minute")
	check(math.abs(S.Rate(500, now - 1800, now) - 1000) < 1e-6, "500 in half an hour is 1000 an hour")
	check(S.Duration(20) == "<1m" and S.Duration(25 * 60) == "25m" and S.Duration(125 * 60) == "2h 05m",
		"times read the same everywhere: " .. S.Duration(125 * 60))
	-- this character's, moved from an older bare-name entry
	local hadKey, hadMe = U.MeKey, U.Me
	U.MeKey = function() return "Beeb Bob@Whitemane" end
	U.Me = function() return "Beeb Bob" end
	local all = { ["Beeb Bob"] = { start = 1, last = 1 } }
	local mine = S.Mine(all)
	check(mine and all["Beeb Bob@Whitemane"] == mine and all["Beeb Bob"] == nil,
		"an entry filed under the name alone comes across")
	local fresh = S.Open(all, true, false, function(t) return { start = t, n = 0 } end)
	check(fresh ~= mine and all["Beeb Bob@Whitemane"] == fresh and fresh.last == fresh.start,
		"a login opens a fresh one in its place")
	U.MeKey, U.Me = hadKey, hadMe
end

-- A CENSUS A SLICE AT A TIME (Josh 2026-09-24) counts exactly what one in a
-- go counts
do
	local db = newdb()
	for i = 1, 25 do
		DB.Note(db, "Walker " .. string.char(64 + i) .. "x", nil,
			{ class = (i % 2 == 0) and "MAGE" or "ROGUE", level = i * 2 }, 1000 + i)
	end
	local S = BT.Stats
	local whole = S.Census(db, 5000)
	local step, census, calls = S.CensusJob(db, 5000, nil, 4), nil, 0
	repeat
		census = step()
		calls = calls + 1
	until census or calls > 100
	check(census and calls > 1, "counted over several steps: " .. calls .. " of " .. tostring(whole.total))
	check(census.total == whole.total and census.age.median == whole.age.median
		and #census.class == #whole.class and census.class[1].n == whole.class[1].n,
		"and the same charts as counting it in one go")
	-- and the same filter, counted in slices
	local filter = { seen = "today", pick = { mode = "class", key = "MAGE" } }
	local picked = S.Census(db, 1030, filter)
	step, census, calls = S.CensusJob(db, 1030, filter, 4), nil, 0
	repeat
		census = step()
		calls = calls + 1
	until census or calls > 100
	check(census and census.matched == picked.matched and census.total == picked.total
		and census.level[1].n == picked.level[1].n, "a filtered job counts what the filter says")
	-- A FEW MILLISECONDS A FRAME (Josh 2026-09-29): given a budget and a
	-- clock, a step counts until the time is gone and says how far it got
	for i = 26, 400 do
		DB.Note(db, "Walker " .. i, nil, { class = "MAGE", level = 10 }, 1000 + i)
	end
	whole = S.Census(db, 5000)
	local clock = 0
	_G.debugprofilestop = function() clock = clock + 2; return clock end
	local size
	step, size = S.CensusJob(db, 5000, nil, 4)
	local first, share = step(3)
	check(first == nil and share and share > 0 and share < 1 and size == 400,
		("a step stops when its time is gone: %s of %s"):format(tostring(share), tostring(size)))
	calls = 1
	repeat
		census = step(3)
		calls = calls + 1
	until census or calls > 1000
	_G.debugprofilestop = nil
	check(census and census.total == whole.total and census.class[1].n == whole.class[1].n and calls >= 2,
		"and counted by the clock, it comes out the same: " .. calls .. " steps")
	-- THE CENSUS'S SIX, READ STRAIGHT FROM A PACKED ROW (Core/Pack.lua,
	-- P.CensusReader): the book packed, the census is the same
	-- (a book of its own, seen this year: only a time after 2026 packs)
	local pdb = newdb()
	-- on a whole minute: a packed sighting is kept to the minute
	local T = BT.Pack.EPOCH + 60 * 400000
	for i = 1, 30 do
		DB.Note(pdb, "Guilded " .. i, nil, { class = (i % 2 == 0) and "PRIEST" or "MAGE", race = "Dwarf",
			level = 30 + (i % 20), guild = (i % 3 == 0) and "" or ("Guild " .. (i % 4)),
			zone = "Zone " .. (i % 5) }, T + i * 60)
	end
	local before = S.Census(pdb, T + 100000)
	local packed = DB.PackAll(pdb)
	local after = S.Census(pdb, T + 100000)
	local function rowsOf(rows)
		local out = {}
		for _, r in ipairs(rows or {}) do
			out[#out + 1] = tostring(r.key) .. "=" .. r.n
		end
		table.sort(out)
		return table.concat(out, ",")
	end
	check(packed > 0 and after.total == before.total, ("packed %d, and every character still counted"):format(packed))
	check(rowsOf(after.class) == rowsOf(before.class) and rowsOf(after.race) == rowsOf(before.race)
		and rowsOf(after.guild) == rowsOf(before.guild) and rowsOf(after.zone) == rowsOf(before.zone)
		and rowsOf(after.level) == rowsOf(before.level) and after.age.median == before.age.median,
		"and each chart the same, read from the packed rows: " .. rowsOf(after.guild) .. " / " .. rowsOf(before.guild))
end

-- SEEN WITHIN, CLICK A BAR, GUILD AND ZONE (Josh 2026-09-24): the census
-- narrowed to who is about lately, and to one bar of another chart
do
	local db = newdb()
	local S, DAY = BT.Stats, 86400
	local now = 100 * DAY
	local function put(name, p)
		db.players[name] = p
		p.name = name
		p.first = p.first or 0
	end
	put("Ann Arrow", { class = "HUNTER", race = "Dwarf", level = 60, guild = "Vanguard", zone = "Ironforge", last = now - 3600 })
	put("Bob Bow", { class = "HUNTER", race = "Night Elf", level = 30, guild = "", zone = "Darnassus", last = now - 2 * DAY })
	put("Cal Cast", { class = "MAGE", race = "Gnome", level = 60, guild = "Vanguard", zone = "Ironforge", last = now - 3600 })
	put("Dee Dusk", { class = "MAGE", race = "Human", level = 12, last = now - 40 * DAY })
	put("Eve Edge", { class = "ROGUE", race = "Human", level = 60, guild = "Vanguard", last = now - 3600,
		tags = { healer = true } })
	put("Fay Fog", { class = "HUNTER", level = 5 }) -- never seen: has no `last`

	local all = S.Census(db, now)
	check(all.book == 6 and all.total == 6 and all.matched == 6, "with no filter, everybody counts")
	local today = S.Census(db, now, { seen = "today" })
	check(today.book == 6 and today.total == 3, "seen today counts the three seen in the last day")
	check(today.seen == "today" and today.shown == today.total,
		"and the count is those seen today (its chip says so: Modules/Census/Chart.lua)")
	local week = S.Census(db, now, { seen = "week" })
	check(week.total == 4, "this week adds the one seen two days ago")
	check(S.Census(db, now, { seen = "month" }).total == 4, "the month leaves out forty days ago and never")
	-- DOWN TO THE HOUR (Josh 2026-11-12): 12, 6, 3 and 1 hours
	check(S.Census(db, now, { seen = "h12" }).total == 3 and S.Census(db, now, { seen = "h3" }).total == 3,
		"three hours keeps the three seen an hour ago")
	check(S.Census(db, now, { seen = "h1" }).total == 0 and S.Census(db, now - 60, { seen = "h1" }).total == 3,
		"one hour is under an hour: a whole hour ago is out, 59 minutes is in")
	check(S.AgeLine(S.Census(db, now, { seen = "h1" })) == "Nobody was seen in the past hour."
		and S.AgeLine(S.Census(db, now + DAY, { seen = "h6" })) == "Nobody was seen in the past 6 hours.",
		"and each says who it found nobody among")
	local keys = {}
	for i, s in ipairs(S.SEEN) do
		keys[i] = s.key
	end
	check(table.concat(keys, " ") == "all month week today h12 h6 h3 h1", "the choices, longest first: " .. table.concat(keys, " "))
	-- EVERY GUILD FOR A SEARCH (Josh 2026-11-12): the chart keeps its largest,
	-- and the whole list is there to look through
	do
		local big = newdb()
		for i = 1, 30 do
			for k = 1, i do
				DB.Note(big, ("G%dn%dx Member"):format(i, k), nil, { class = "MAGE", guild = "Guild " .. i }, now - 60)
			end
		end
		local c = S.Census(big, now)
		local all = S.AllRows(c, "guild")
		check(#c.guild == S.TOP + 1 and c.guild[#c.guild].key == S.OTHER, "the guild chart is its ten largest and the rest")
		check(#all == 30 and all[1].key == "Guild 30" and all[30].key == "Guild 1" and all[30].n == 1,
			("every guild, largest first (%d)"):format(#all))
		check(S.AllRows(c, "guild") == all and S.AllRows(c, "class") == c.class, "sorted once; a short chart is itself")
		-- A CHART THAT SCROLLS (Josh 2026-11-12): the hundred largest, the
		-- rest as one row, No guild last
		check(#S.LongRows(c, "guild") == 30 and S.LongRows(c, "class") == c.class, "thirty guilds are all shown")
		for i = 31, 130 do
			DB.Note(big, ("G%dx Member"):format(i), nil, { class = "MAGE", guild = "Small " .. i }, now - 60)
		end
		DB.Note(big, "Lone Wolf", nil, { class = "MAGE", guild = "" }, now - 60)
		local long = S.LongRows(S.Census(big, now), "guild")
		local sum = 0
		for _, r in ipairs(long) do
			sum = sum + r.n
		end
		check(#long == S.LONG + 2 and long[1].key == "Guild 30" and long[S.LONG + 1].key == S.OTHER
			and long[S.LONG + 1].n == 30 and long[S.LONG + 2].key == S.UNGUILDED,
			("130 guilds: a hundred, the other thirty as one row, then No guild (%d rows)"):format(#long))
		check(sum == 30 * 31 / 2 + 100 + 1, "and the rows still add up to everyone")
	end
	-- THE PEOPLE YOU GROUPED WITH (Josh 2026-11-12): the Ledger's rows, read
	-- with what the census knows, under the same filters
	do
		local people = {
			["Ann Arrow"] = { name = "Ann Arrow", class = "HUNTER", level = 58, grouped = 2, groupedAt = now - 5 * DAY },
			["Bob Bow"] = { name = "Bob Bow", grouped = 5, groupedAt = now - 2 * DAY, groupedWhere = "Gnomeregan" },
			["Not Booked"] = { name = "Not Booked", class = "PRIEST", level = 20, faction = "Horde", grouped = 2, groupedAt = now - 60 },
			["Eve Edge"] = { name = "Eve Edge", note = "a note and no group" },
		}
		local function names(filter)
			local out = {}
			for i, r in ipairs(S.Grouped(people, db, now, filter)) do
				out[i] = r.name
			end
			return table.concat(out, ", ")
		end
		check(names() == "Bob Bow, Not Booked, Ann Arrow", "most groups first, then the latest: " .. names())
		local rows = S.Grouped(people, db, now)
		check(rows[1].n == 5 and rows[1].class == "HUNTER" and rows[1].where == "Gnomeregan" and rows[3].level == 60,
			"a face from the census where it has one")
		check(names({ seen = "today" }) == "Not Booked, Ann Arrow", "Seen: the census saw Ann an hour ago: " .. names({ seen = "today" }))
		check(names({ seen = "h1" }) == "Not Booked", "and a group a minute ago is a sighting")
		check(names({ bands = { ["60"] = true } }) == "Ann Arrow", "a bracket")
		check(names({ faction = "Horde" }) == "Not Booked", "a side, from the Ledger's own row when the census has none")
		check(names({ pick = { mode = "class", key = "HUNTER" } }) == "Bob Bow, Ann Arrow", "a bar picked on another chart")
		check(#S.Grouped(nil, db, now) == 0, "and no Ledger is nobody")
	end
	check(S.Census(db, now, { seen = "nonsense" }).total == 6, "a seen that is not one of ours is no filter")
	check(S.AgeLine(S.Census(db, now + 100 * DAY, { seen = "today" })) == "Nobody was seen today.",
		"a Seen filter that leaves nobody says so, not that the book is empty")
	check(S.AgeLine(S.Census(db, now, { pick = { mode = "class", key = "WARLOCK" } }))
		== "Nobody matches the filter.", "and so does a picked bar that leaves nobody")

	-- the guild chart: guilds, then the unguilded; the never-seen are a caveat
	check(all.guild[1].key == "Vanguard" and all.guild[1].n == 3, "the largest guild first")
	check(all.guild[#all.guild].key == S.UNGUILDED and all.guild[#all.guild].n == 1,
		"then those seen with no guild, last")
	check(all.unknown.guild == 2, "and no guild line at all is not the same as no guild")
	check(all.zone[1].key == "Ironforge" and all.zone[1].n == 2 and all.unknown.zone == 3,
		"the zone chart counts where each was last seen")

	-- a long guild chart keeps its top and sums the rest
	local long = newdb()
	for i = 1, S.TOP + 5 do
		long.players["Guild Member" .. i] = { name = "Guild Member" .. i, guild = "Guild " .. i, last = now }
	end
	long.players["Lone Wolf"] = { name = "Lone Wolf", guild = "", last = now }
	local lc = S.Census(long, now)
	check(#lc.guild == S.TOP + 2 and lc.guild[S.TOP + 1].key == S.OTHER and lc.guild[S.TOP + 1].n == 5
		and lc.guild[S.TOP + 2].key == S.UNGUILDED, "the top guilds, the other guilds summed, then no guild")

	-- a bar picked: every other chart counts only what it picked
	local hunters = S.Census(db, now, { pick = { mode = "class", key = "HUNTER" } })
	check(hunters.matched == 3 and hunters.total == 6, "three hunters out of six")
	local classes = 0
	for _, r in ipairs(hunters.class) do classes = classes + 1 end
	check(classes == 3, "the class chart it was picked on still counts every class")
	local races = {}
	for _, r in ipairs(hunters.race) do races[r.key] = r.n end
	check(races.Dwarf == 1 and races["Night Elf"] == 1 and races.Gnome == nil and races.Human == nil,
		"the race chart counts only the hunters")
	check(hunters.unknown.race == 1, "and the hunter with no race is its caveat")
	check(hunters.shown == 3, ("the count is the hunters, not the realm (%d)"):format(hunters.shown))
	check(hunters.level[7].n == 1 and hunters.level[1].n == 1 and hunters.level[3].n == 1,
		"the level chart counts only the hunters")

	local unguilded = S.Census(db, now, { pick = { mode = "guild", key = S.UNGUILDED } })
	check(unguilded.matched == 1 and unguilded.class[1].key == "HUNTER", "no guild can be picked like a guild")
	local healers = S.Census(db, now, { pick = { mode = "tag", key = "healer" } })
	check(healers.matched == 1 and healers.class[1].key == "ROGUE", "and so can a tag")
	local zoned = S.Census(db, now, { pick = { mode = "zone", key = "Ironforge" } })
	check(zoned.matched == 2 and #zoned.race == 2, "and so can a zone")
	check(S.Census(db, now, { pick = { mode = "level", key = "60" } }).matched == 6,
		"the level chart has its brackets, not a pick")

	-- all three at once: brackets, seen and a pick
	local both = S.Census(db, now, { bands = { ["60"] = true }, seen = "today",
		pick = { mode = "guild", key = "Vanguard" } })
	check(both.total == 3 and both.matched == 3 and #both.class == 3, "they stack")
end

-- THE BOOK, PACKED (Josh 2026-09-24): a character at rest is one short
-- string, and comes back the same character (Core/Pack.lua)
do
	local db = newdb()
	local P = BT.Pack
	local T = P.EPOCH + 200 * 86400 + 3 * 3600 + 17 * 60 + 42 -- mid-July, 03:17:42
	DB.Note(db, "Drae Moreweth", nil, { guid = "Player-4620-007246A3", class = "WARLOCK", race = "Gnome",
		level = 20, guild = "House Fortemps", zone = "Stormwind City", vouch = true }, T - 5 * 86400)
	DB.Note(db, "Drae Moreweth", nil, { guild = "Night Watch", level = 24 }, T)
	DB.Note(db, "Far Away", "Faerlina", { class = "MAGE" }, T)
	DB.Note(db, "Lone Wolf", nil, { class = "ROGUE", guild = "" }, T)
	DB.Note(db, "Old Timer", nil, { class = "DRUID" }, 1000) -- before 2026: cannot be said
	DB.Note(db, "Noted Person", nil, { class = "PRIEST" }, T)
	oldNote(db, "Noted Person", "kind")
	DB.Note(db, "Odd Field", nil, { class = "PRIEST" }, T)
	DB.Get(db, "Odd Field").someday = 1
	local before = BT.Stats.Census(db, T + 60)

	local n = DB.PackAll(db)
	check(n == 3, "three rows pack: " .. n)
	local s = db.players["Drae Moreweth"]
	check(type(s) == "string" and #s == P.HEAD + 2 * P.STINT,
		("a character is a %d-letter string, and two guild stints"):format(type(s) == "string" and #s or -1))
	check(type(db.players["Old Timer"]) == "table", "a time before 2026 stays a table")
	check(type(db.players["Noted Person"]) == "table", "so does a character you wrote on")
	check(type(db.players["Odd Field"]) == "table", "and one with a field the packing does not know")
	check(type(db.players["Far Away"]) == "string", "a visitor from another realm is one of the book's, and packs too")
	local guilds = table.concat(db.words and db.words.guild or {}, ",")
	check(#db.words.guild == 2 and guilds:find("House Fortemps", 1, true) and guilds:find("Night Watch", 1, true),
		"the words are listed once, on the book: " .. guilds)

	-- the same census, read straight out of the strings
	local after = BT.Stats.Census(db, T + 60)
	check(after.total == before.total and after.class[1].n == before.class[1].n
		and #after.guild == #before.guild and after.zone[1].key == "Stormwind City",
		"the census reads a packed book the same")

	-- THE PVP CHART (2026-11-25): a rank kept by GUID is matched to a packed
	-- row by the seven letters the row keeps its GUID in
	do
		local packed = db.players["Drae Moreweth"]
		check(type(packed) == "string" and P.GuidCoder(db)("Player-4620-007246A3") == P.GuidPart(packed),
			"a GUID comes out as the letters its packed row holds")
		check(P.GuidCoder(db)("Player-9999-007246A3") == nil and P.GuidCoder(db)("Creature-0-1") == nil
			and P.GuidCoder(db)(nil) == nil, "and a GUID no row could have as nothing")
		-- (the ranks handed in as the PvP module hands them: M.RankCodes)
		local hadGet = BT.GetModule
		local by = { ["Player-4620-007246A3"] = 3 }
		BT.GetModule = function(key)
			if key == "pvp" then
				return { RankCodes = function(d)
					local coder, codes = P.GuidCoder(d), {}
					for guid, rank in pairs(by) do
						codes[coder(guid) or false] = rank
					end
					return { code = codes, guid = by }
				end }
			end
			return hadGet and hadGet(key)
		end
		local c = BT.Stats.Census(db, T + 60)
		check(#c.pvp == 1 and c.pvp[1].key == 3 and c.pvp[1].n == 1 and c.unknown.pvp == c.total - 1,
			"the census counts a packed character at their rank, and the rest as unknown")
		by["Player-4620-007246A3"] = nil
		c = BT.Stats.Census(db, T + 60)
		check(#c.pvp == 0 and c.unknown.pvp == c.total, "no ranks learned: an empty chart")
		BT.GetModule = hadGet
	end

	-- and back into a table when somebody asks
	local p = DB.Get(db, "Drae Moreweth")
	check(type(db.players["Drae Moreweth"]) == "table" and p == db.players["Drae Moreweth"],
		"asked for, it is unpacked and stays unpacked")
	check(p.name == "Drae Moreweth" and p.realm == "Whitemane" and p.class == "WARLOCK" and p.race == "Gnome"
		and p.level == 24 and p.guild == "Night Watch" and p.zone == "Stormwind City" and p.vouch == true
		and p.seen == 2 and p.guid == "Player-4620-007246A3", "every field comes back")
	check(p.last == T - 42 and p.first == T - 5 * 86400 - 17 * 60 - 42 and p.levelAt == T - 17 * 60 - 42,
		"the last sighting to the minute, the rest to the hour")
	check(p.guilds and #p.guilds == 2 and p.guilds[1].name == "House Fortemps" and p.guilds[2].name == "Night Watch",
		"and the guild history, in order")
	check(p.zoneAt == nil, "a zone keeps no time of its own")
	check(DB.ByGuid(db, "Player-4620-007246A3") == "Drae Moreweth", "and its GUID is known this session")
	check(P.Pack(db, "Drae Moreweth", p) == s, "packed again, it is the same string")
	local far = DB.Get(db, "Far Away")
	check(far.name == "Far Away" and far.realm == "Whitemane", "the visitor is filed as the book's own")
	local lone = DB.Get(db, "Lone Wolf")
	check(lone.guild == "" and lone.guilds == nil, "no guild is not an unknown guild")

	-- a sighting of a packed character lands on the same row
	DB.PackAll(db)
	DB.Note(db, "Drae Moreweth", nil, { level = 25 }, T + 3600)
	check(type(db.players["Drae Moreweth"]) == "table" and DB.Get(db, "Drae Moreweth").seen == 3
		and DB.Get(db, "Drae Moreweth").level == 25, "a sighting of a packed character unpacks it and counts")

	-- walking the book reads a packed row without unpacking it
	DB.PackAll(db)
	local seenNames = {}
	for key, row in DB.Each(db) do
		seenNames[#seenNames + 1] = row.name
	end
	check(#seenNames == 6 and type(db.players["Drae Moreweth"]) == "string", "a walk leaves the strings as they are")

	-- search: either half of the name, any case, a guild; only what is shown
	-- is unpacked
	local hits = DB.Search(db, { text = "MORE" })
	check(#hits == 1 and hits[1].key == "Drae Moreweth" and hits[1].p.class == "WARLOCK",
		"a surname finds a packed character, whatever the case")
	check(#DB.Search(db, { text = "night w" }) == 1, "and so does their guild")
	check(#DB.Search(db, { text = "o" }) == 2, "a given name too")
	check(#DB.Search(db, { text = "[" }) == 0, "and a pattern character is only a character")
	check(#DB.Search(db, { surname = "moreweth" }) == 1, "the family filter matches the whole surname")

	-- two packed rows made one: the later sighting's zone (2026-12-21, review)
	do
		local two = newdb()
		local function put(key, zone, last)
			two.players[key] = P.Pack(two, key, { name = key, realm = "Whitemane", zone = zone, first = last,
				last = last, seen = 1 })
			check(type(two.players[key]) == "string", key .. " is packed")
		end
		put("Arch", "Duskwood", T)
		put("Arch Droob", "Westfall", T - 86400)
		check(DB.Merge(two, "Arch", "Arch Droob").zone == "Duskwood", "the newer zone wins")
		put("Side", "Westfall", T - 86400)
		put("Side Kick", "Duskwood", T)
		check(DB.Merge(two, "Side", "Side Kick").zone == "Duskwood", "and an older one does not replace it")
		put("Lost", "Westfall", T - 86400)
		put("Lost Soul", nil, T)
		check(DB.Merge(two, "Lost", "Lost Soul").zone == "Westfall", "an old zone is better than none")
	end

	-- a row with a broken GUID is left a table, not guessed at
	local odd = { name = "Bad Guid", realm = "Whitemane", guid = "Player-1-abc", first = T, last = T, seen = 1 }
	check(P.Pack(db, "Bad Guid", odd) == nil, "a GUID that would not come back the same stays a table")

	-- THE BOOK HAS A SIZE: past the cap, whole days go, oldest first, and
	-- what you wrote on stays
	local capped = newdb()
	for i = 1, 10 do
		DB.Note(capped, "Day" .. i .. " Person", nil, { class = "MAGE" }, T - i * 86400)
	end
	DB.Note(capped, "Ancient Friend", nil, { class = "MAGE" }, T - 400 * 86400)
	oldNote(capped, "Ancient Friend", "old pal")
	DB.PackAll(capped)
	check(DB.Cap(capped, 20) == 0, "under the cap, nothing goes")
	local gone, lowGone, from = DB.Cap(capped, 6)
	check(gone == 5 and lowGone == 0 and DB.Get(capped, "Day5 Person") and not DB.Get(capped, "Day6 Person"),
		("the five seen longest ago go (%s)"):format(tostring(gone)))
	check(DB.Get(capped, "Ancient Friend") ~= nil, "and someone you wrote on stays, whatever their age")
	check(from and from <= T - 5 * 86400 and from > T - 6 * 86400, "and it says from which day it kept")

	-- LOW LEVELS FIRST (Josh 2026-09-25): bank alts and throwaways go before
	-- anyone else, however recently seen; then the oldest of the rest
	local alts = newdb()
	for i = 1, 4 do
		DB.Note(alts, "Bank Alt" .. string.char(64 + i), nil, { class = "ROGUE", level = i + 1 }, T - i * 3600)
	end
	for i = 1, 4 do
		DB.Note(alts, "Real Main" .. string.char(64 + i), nil, { class = "MAGE", level = 50 + i }, T - i * 86400)
	end
	DB.Note(alts, "Chat Only", nil, { class = "PRIEST" }, T - 30 * 86400)
	DB.PackAll(alts)
	local g, lowG = DB.Cap(alts, 7)
	check(g == 2 and lowG == 2 and not DB.Get(alts, "Bank AltD") and not DB.Get(alts, "Bank AltC")
		and DB.Get(alts, "Bank AltA") and DB.Get(alts, "Chat Only"),
		("two over: the two least recently seen low levels go, not the old main (%s, %s)"):format(tostring(g), tostring(lowG)))
	g, lowG = DB.Cap(alts, 3)
	check(lowG == 2 and not DB.Get(alts, "Bank AltA") and not DB.Get(alts, "Chat Only")
		and not DB.Get(alts, "Real MainD") and DB.Get(alts, "Real MainA") and DB.Get(alts, "Real MainC"),
		"the low levels all gone, the rest go oldest first - no level on file is one of the rest")

	-- a packed row crosses to another book as the character it is, words and all
	local other = newdb()
	DB.Note(other, "Zed Zoo", "OldRealm", { class = "HUNTER", guild = "Far Guild" }, T)
	other.realm = "OldRealm"
	DB.FoldRealms(other, "OldRealm")
	DB.PackAll(other)
	check(type(other.players["Zed Zoo"]) == "string", "the other book's row is packed, under its name alone")
	local into = newdb()
	into.realm = "Whitemane"
	DB.Note(into, "Some One", nil, { class = "PRIEST", guild = "Home Guild" }, T)
	DB.PackAll(into)
	local added = DB.Adopt(into, other)
	local zed = DB.Get(into, "Zed Zoo")
	check(added == 1 and zed and zed.class == "HUNTER" and zed.guild == "Far Guild" and zed.realm == "Whitemane",
		"adopted, it keeps its class and guild, filed under its name in this book")
	check(DB.Get(into, "Some One").guild == "Home Guild", "and this book's own words are untouched")
end

-- THE MENAGERIE (Josh 2026-09-25): a page per kind of enemy, points for
-- milestones, and a kill counted once however many witnesses there are.
do
	local J, K = BT.Expedition, BT.ExpeditionKills
	newdb()
	_G.GetUnitName = function(unit) return unit == "player" and "Beeb Drood" or nil end
	local T = 1000
	local function bandit(extra)
		local info = { npc = 251918, name = "Highlands Bandit", kind = "Humanoid", rank = "normal", level = 7,
			zone = "Zephras Isle", myLevel = 7 }
		for k, v in pairs(extra or {}) do info[k] = v end
		return info
	end
	local new, news = J.Kill(bandit({ guid = "g1" }), T)
	check(new and #news == 0, "the first bandit is a new page, and earns nothing yet")
	new = J.Kill(bandit({ guid = "g2" }), T + 1)
	local kills = J.Counts("char")
	check(not new and kills[251918] == 2, "the second is the same page, counted twice")
	-- THE SPOT ON THE MAP (Josh 2026-09-26): the first one kept, and an enemy met
	-- before spots were kept takes its next
	J.Learn({ npc = 251918, map = 2991, mx = 0.4, my = 0.6 })
	J.Learn({ npc = 251918, map = 2991, mx = 0.9, my = 0.1 })
	local spot = J.Store().enemies[251918]
	check(spot.map == 2991 and spot.mx == 0.4 and spot.my == 0.6, "an enemy's spot on the map is where it was first met")
	-- an enemy with no spot borrows the middle of its zone's map, until a kill
	J.Learn({ npc = 777, name = "Old Kill", zone = "Zephras Isle" })
	check(J.GuessSpots("Zephras Isle", 2991) >= 1 and J.Store().enemies[777].mx == 0.5 and J.Store().enemies[777].spotGuess,
		"an enemy met before spots were kept borrows the middle of its zone's map")
	J.Learn({ npc = 777, map = 2991, mx = 0.2, my = 0.3 })
	check(J.Store().enemies[777].mx == 0.2 and not J.Store().enemies[777].spotGuess, "and its next kill puts the real spot in")
	J.Store().enemies[777] = nil
	-- LORE FROM QUESTS (Josh 2026-09-26): the game's own words about an enemy
	check(J.LoreSentence("The isle is quiet. Prideclaws stalk the ridge at dusk! Bring me eight pelts.", "Prideclaw")
		== "Prideclaws stalk the ridge at dusk!", "the sentence that names the enemy")
	check(J.LoreSentence("Nothing here names it. At all.", "Vuldren") == "Nothing here names it.",
		"or the quest's first sentence")
	local long = ("word "):rep(60) .. "end."
	check(#J.LoreSentence(long, "x") <= 150 and J.LoreSentence(long, "x"):find("%.%.%.$"),
		"a long sentence is cut short at a word")
	J.Learn({ npc = 5001, name = "Prideclaw", kind = "Beast" })
	J.Learn({ npc = 5002, name = "Galestrider", kind = "Beast" })
	local gave = J.QuestSeen({ id = 900, title = "Pride of the Isle",
		text = "The isle is quiet. The prideclaws stalk the ridge at dusk. Bring me eight pelts.",
		objectives = { "Galestrider slain: 0/6" } })
	local pc, gs = J.Store().enemies[5001], J.Store().enemies[5002]
	check(gave == 2 and gs.lore and gs.lore.quest == "Pride of the Isle", "a quest that names an enemy in its objectives gives it lore")
	check(pc.lore and pc.lore.line == "The prideclaws stalk the ridge at dusk.", "and one that names it in the story, plural and all")
	check(J.LoreLine(pc) == "The prideclaws stalk the ridge at dusk.", "the card's line is the quest's")
	-- THE QUEST'S TEXT ONCE, NOT ONCE AN ENEMY (2026-11-06, audit): two
	-- enemies from one quest, one copy of its story, read by both
	check(pc.lore.text == nil and gs.lore.text == nil and J.Store().loreTexts[900]
		and J.LoreText(pc) == J.Store().loreTexts[900] and J.LoreText(gs) == J.LoreText(pc),
		"one copy of the story, read by every enemy it names")
	do
		-- an older book, the story on each enemy, is moved over once
		local old = { enemies = {
			[1] = { lore = { questID = 77, text = "Old story.", line = "Old story." } },
			[2] = { lore = { questID = 77, text = "Old story.", line = "Old story." } },
			[3] = { lore = { text = "No number.", line = "No number." } },
		} }
		check(J.PackLore(old) == 2 and old.loreTexts[77] == "Old story." and old.enemies[1].lore.text == nil
			and old.enemies[2].lore.text == nil and old.enemies[3].lore.text == "No number.",
			"an older book's stories move to one place; one with no quest number stays")
		check(J.LoreText(old.enemies[3]) == "No number.", "and is still read where it is")
	end
	-- A NAME AT THE START OF A WORD (2026-10-17, audit): a rat is not in a
	-- pirate's quest, nor a cow in a coward's
	J.Learn({ npc = 5004, name = "Rat", kind = "Critter" })
	J.Learn({ npc = 5005, name = "Cow", kind = "Critter" })
	J.QuestSeen({ id = 902, title = "Pirate Trouble", text = "A pirate cove lies south. Only a coward stays home.",
		objectives = { "Bloodsail Pirate slain: 0/8" } })
	check(J.Store().enemies[5004].lore == nil and J.Store().enemies[5005].lore == nil,
		"a name inside another word is not the enemy's")
	J.QuestSeen({ id = 903, title = "Vermin", text = "The cellar is full of them. Rats everywhere!" })
	check(J.Store().enemies[5004].lore and J.Store().enemies[5004].lore.line == "Rats everywhere!",
		"and at the start of one, plural and all, it is")
	J.Store().enemies[5004], J.Store().enemies[5005] = nil, nil
	J.Store().quests[902], J.Store().quests[903] = nil, nil
	-- an enemy met after the quest still finds it
	J.Learn({ npc = 5003, name = "Ridge Stalker" })
	J.QuestSeen({ id = 901, title = "Up the Ridge", text = "Something hunts on the ridge. Find the Ridge Stalker and end it." })
	J.Store().enemies[5003].lore = nil
	J.Learn({ npc = 5003, name = "Ridge Stalker" })
	check(J.Store().enemies[5003].lore and J.Store().enemies[5003].lore.questID == 901, "an enemy met after its quest still finds it")
	-- ONCE, NOT EVERY KILL (Josh 2026-09-30, review): an enemy no quest
	-- names is looked for once, and again only under another name or once
	-- another quest is kept
	do
		local book = J.Store()
		local kept, looks = book.quests, 0
		book.quests = setmetatable({}, { __index = function(_, k) looks = looks + 1 return kept[k] end })
		J.Learn({ npc = 5006, name = "Lonely Boar" })
		check(looks > 0 and not book.enemies[5006].lore, "an enemy new to the book looks through the quests kept")
		looks = 0
		J.Learn({ npc = 5006, name = "Lonely Boar" })
		J.Learn({ npc = 5006, name = "Lonely Boar" })
		check(looks == 0, "and a kill of it after that does not search them again")
		J.Learn({ npc = 5006, name = "Lonely Sow" })
		check(looks > 0, "but a new name is looked for")
		book.quests = kept
		book.enemies[5006] = nil
	end
	-- and one no quest names keeps the journal's own line, made only of facts
	J.Learn({ npc = 5004, name = "Vuldren", kind = "Beast", family = "Fox", zone = "Zephras Isle", level = 6 })
	check(J.LoreLine(J.Store().enemies[5004]) == "A level 6 fox of Zephras Isle.", "with no quest, a line of facts")
	check(J.LoreLine({ kind = "Elemental" }) == "An elemental.", "with the right article")
	for _, npc in ipairs({ 5001, 5002, 5003, 5004 }) do J.Store().enemies[npc] = nil end
	-- LORE FROM THE WIKI (Josh 2026-09-28: "I think we need an exact match on
	-- enemy name"): its own page by its whole name, then what its model is, its
	-- family and its type. Nothing is found by a word of its name.
	local hadData, hadBodies = BT.ExpeditionLoreData, BT.ExpeditionBodies
	BT.ExpeditionLoreData = {
		["trogg"] = { "race", "Trogg", "The troggs are a race of brutish, cave-dwelling humanoids." },
		["rockjaw"] = { "group", "Rockjaw tribe", "The Rockjaw tribe is a tribe of troggs found in Dun Morogh." },
		["rockjaw tribe"] = { "group", "Rockjaw tribe", "The Rockjaw tribe is a tribe of troggs found in Dun Morogh." },
		["rockjaw trogg"] = { "npc", "Rockjaw Trogg", "Rockjaw Troggs were troggs found in Dun Morogh." },
		["burly rockjaw trogg"] = { "npc", "Burly Rockjaw Trogg", "Burly Rockjaw Troggs were troggs in Coldridge Valley." },
		["frostmane"] = { "group", "Frostmane tribe", "The Frostmane tribe is a tribe of ice trolls in Dun Morogh." },
		["frostmane troll"] = { "npc", "Frostmane Troll", "Frostmane Trolls are ice trolls in Dun Morogh." },
		["troll"] = { "race", "Troll", "Trolls are a race of tall humanoids." },
		["sethir the ancient"] = { "npc", "Sethir the Ancient", "Sethir the Ancient is a satyr on a branch of Teldrassil." },
		["ancient"] = { "race", "Ancient", "Ancients are giant, sentient trees." },
		["timber wolf"] = { "npc", "Timber Wolf (mob)", "Timber Wolves were wolves in Northshire Valley." },
		["wolf"] = { "family", "Wolf", "Wolves are furry, carnivorous canines." },
		["deer"] = { "beast", "Deer", "Deer are hoofed, plant-eating mammals." },
		["harpy"] = { "race", "Harpy", "Harpies are vicious, flying creatures." },
		["bloodfeather sorceress"] = { "npc", "Bloodfeather Sorceress", "Bloodfeather Sorceresses are harpies found in Teldrassil." },
		["cat"] = { "family", "Cat", "Cats are carnivorous predators." },
		["humanoid"] = { "type", "Humanoid", "A humanoid usually has two arms." },
		["beast"] = { "type", "Beast", "Beasts are animals." },
		["critter"] = { "type", "Critter", "Critters are small animals." },
		["hogger"] = { "npc", "Hogger", "Hogger is a gnoll found atop Hogger Hill." },
		["death's head acolyte"] = { "npc", "Death's Head Acolyte", "Death's Head Acolytes are members of the Death's Head." },
	}
	-- the model files of a troll, a trogg, a harpy, a deer and a wolf
	BT.ExpeditionBodies = { [1022938] = "troll", [126239] = "trogg", [124329] = "harpy", [123362] = "deer", [126487] = "wolf" }
	local function titlesOf(m)
		local t = {}
		for _, e in ipairs(J.WikiLore(m)) do t[#t + 1] = e.title end
		return table.concat(t, " > ")
	end
	-- the five cards Josh sent (2026-09-28)
	check(titlesOf({ name = "Sethir the Ancient", kind = "Humanoid" }) == "Sethir the Ancient > Humanoid",
		"a title in a name is not a race: " .. titlesOf({ name = "Sethir the Ancient", kind = "Humanoid" }))
	local whelp = { name = "Frostmane Troll Whelp", kind = "Humanoid", body = 1022938 }
	check(titlesOf(whelp) == "Troll > Humanoid",
		"no page by its whole name: no tribe or other enemy by part of it, only its model and type: " .. titlesOf(whelp))
	local trogg = { name = "Burly Rockjaw Trogg", kind = "Humanoid", body = 126239 }
	check(titlesOf(trogg) == "Burly Rockjaw Trogg > Trogg > Humanoid", "its own page, its model, its type: " .. titlesOf(trogg))
	check(J.LoreLine(trogg) == "Burly Rockjaw Troggs were troggs in Coldridge Valley."
		.. " The troggs are a race of brutish, cave-dwelling humanoids.",
		"a short page on the card is followed by its model's")
	local wolf = { name = "Ragged Timber Wolf", kind = "Beast", family = "Wolf", body = 126487 }
	check(titlesOf(wolf) == "Wolf > Beast", "another enemy's page is not reached by part of a name: " .. titlesOf(wolf))
	local deer = { name = "Sickly Deer", kind = "Critter", body = 123362 }
	check(titlesOf(deer) == "Deer > Critter", "a critter drawn as a deer is a deer: " .. titlesOf(deer))
	-- and the rest of the rule
	check(titlesOf({ name = "Timber Wolf", kind = "Beast", family = "Wolf" }) == "Timber Wolf (mob) > Wolf > Beast",
		"a page whose title adds \"(mob)\" is still the enemy's own")
	check(titlesOf({ name = "Death's Head Acolyte", kind = "Humanoid" }) == "Death's Head Acolyte > Humanoid",
		"a name with 's in it finds its page")
	check(titlesOf({ name = "Prideclaw", kind = "Beast", family = "Cat" }) == "Cat > Beast",
		"a name the wiki does not know falls to its family, then its type")
	check(titlesOf({ name = "Hogger", kind = "Humanoid" }) == "Hogger > Humanoid", "an enemy with a page of its own has it")
	check(titlesOf({ name = "Bloodfeather Sorceress", kind = "Humanoid" }) == "Bloodfeather Sorceress > Humanoid",
		"what a page says is not read for a race")
	check(titlesOf({ name = "Riverpaw Gnoll", kind = "Humanoid" }) == "Humanoid", "nor is a word of the name")
	-- WHAT ITS MODEL IS (Josh 2026-09-28): a name that says nothing is a
	-- harpy once its portrait has drawn a harpy's model
	J.Learn({ npc = 6002, name = "Witchmother Arysa", kind = "Humanoid" })
	local arysa = J.Store().enemies[6002]
	check(titlesOf(arysa) == "Humanoid", "with no model known, only her type")
	check(J.Body(6002, 124329) and not J.Body(6002, 124329), "a model is learnt once")
	check(titlesOf(arysa) == "Harpy > Humanoid", "then she is a harpy: " .. titlesOf(arysa))
	J.Learn({ npc = 6002, name = "Witchmother Arysa", kind = "Humanoid" })
	check(J.Store().enemies[6002].body == 124329, "and learning her again keeps her model")
	check(not J.Body(6003, 5), "a model for an enemy the journal has not met is not kept")
	J.Store().enemies[6002] = nil
	BT.ExpeditionBodies = { [999] = "nothing here" }
	check(titlesOf({ name = "Nobody", kind = "Humanoid", body = 999 }) == "Humanoid", "a model whose page is gone adds nothing")
	BT.ExpeditionBodies = hadBodies
	-- a quest's line only when it names the enemy
	BT.ExpeditionLoreData = {}
	check(J.LoreLine({ name = "Burly Rockjaw Trogg", kind = "Humanoid", zone = "Dun Morogh",
		lore = { line = "I hope you're here to lend us a hand, shaman.", named = nil } })
		== "A humanoid of Dun Morogh.", "a quest giver's greeting is not a trogg's lore")
	check(J.LoreLine({ name = "Prideclaw", lore = { line = "Prideclaws stalk the ridge.", named = true } })
		== "Prideclaws stalk the ridge.", "but a quest line that names it is")
	BT.ExpeditionLoreData = hadData
	-- a rank the client hid is not a rank of "nothing"
	J.Learn({ npc = 1, name = "Silverback", rank = "rare" })
	J.Learn({ npc = 1, name = "Silverback" })
	check(J.Store().enemies[1].rank == "rare", "a hidden rank keeps the one read before")

	-- ten unique kills: the first commendation, earned once and dated
	local earned = {}
	for npc = 100, 108 do
		local _, got = J.Kill({ npc = npc, name = "Mob " .. npc, kind = "Beast", family = "Cat" }, T + npc)
		for _, a in ipairs(got) do earned[#earned + 1] = a.id end
	end
	-- the fifth beast was Beast Hunter I on the way
	check(table.concat(earned, ",") == "type:Beast:5,uniques:10",
		"five beasts earn Beast Hunter I, and the tenth kind First Pages: " .. table.concat(earned, ","))
	local _, again = J.Kill({ npc = 100, name = "Mob 100", kind = "Beast" }, T + 200)
	check(#again == 0, "and neither is earned a second time")
	local points, count, _, uniquePoints = J.Score("char")
	check(points == 20 and count == 2 and uniquePoints == 10,
		("five points each, and a point for each of the ten unique kills (%d, %d from them)"):format(points, uniquePoints))
	-- digits with commas from 1,000 (2026-10-17, audit)
	do
		local texts = {}
		for _, a in ipairs(J.List(J.Stats({}, {}))) do
			texts[a.id] = a.text
		end
		check(texts["total:1000"] == "Kill 1,000 enemies" and texts["uniques:1000"] == "Reach 1,000 unique kills"
			and texts["total:100"] == "Kill 100 enemies", "a commendation's number has its commas: "
			.. tostring(texts["total:1000"]))
	end
	-- the ranks: Novice at nothing, Polymath at the top, each from its own points
	local r0, t0 = J.Rank(0)
	local r1, t1, at1, nextAt, nextTitle = J.Rank(49)
	local r2, t2 = J.Rank(50)
	local rTop, tTop, _, beyond = J.Rank(99999)
	check(r0 == 1 and t0 == "Greenhorn" and r1 == 1 and nextAt == 50 and nextTitle == "Tracker" and at1 == 0,
		"49 points is still a Greenhorn, with Tracker at 50")
	check(r2 == 2 and t2 == "Tracker", "50 is a Tracker")
	check(rTop == 10 and tTop == "Expedition Leader" and beyond == nil, "the top rank is Expedition Leader, with nothing after it")
	-- a rarer kind is worth more, and a rank read later is worth it from then
	J.Kill({ npc = 1, name = "Silverback" }, T + 250)
	local _, _, _, withRare = J.Score("char")
	check(withRare == 15, ("a rare is five points of its own (%d)"):format(withRare))
	J.Learn({ npc = 104, rank = "elite" })
	local _, _, _, withElite = J.Score("char")
	check(withElite == 17, ("a rank read after the kill counts from then (%d)"):format(withElite))
	-- facts read after a kill: the count J.Check kept is of the old ones
	check(J.kept == nil, "facts read after a kill throw the kept count away")

	-- MASTERIES (Josh 2026-09-25): the 150th bandit is Gold, and the kill
	-- that makes it is the hundredth of anything, Blooded, as well
	J.Mine().kills[251918] = 149
	local _, got150 = J.Kill(bandit({ guid = "g3" }), T + 300)
	local gold, blooded
	for _, a in ipairs(got150) do
		if a.mastery then gold = a end
		blooded = blooded or a.id == "total:100"
	end
	check(gold and gold.name == "Gold" and gold.tier == 3 and gold.points == 5
		and J.Mine().earned["mastery:251918:3"] and blooded,
		"the 150th bandit is Gold mastery, and the hundredth kill is Blooded")
	-- ONE MORE OF THE SAME IS ONE MORE (Josh 2026-10-03, the level 60
	-- simulation): another bandit, as it was, moves the kept count by one and
	-- builds nothing again; the total's commendations still come on time
	do
		local c = J.Mine()
		local had, hadEarned = c.kills[251918], c.earned["total:500"]
		local kept = J.kept
		J.Kill(bandit({ guid = "g4a" }), T + 301)
		check(J.kept == kept and J.kept.st.total == J.Stats(J.Mine().kills, J.Mine().feats).total,
			"a bandit more is the kept count plus one, the same as counting it all")
		-- a count written another way: two short of Hunter's 500
		c.kills[251918] = c.kills[251918] + (498 - J.kept.st.total)
		J.Kill(bandit({ guid = "g5" }), T + 302)
		check(J.kept ~= kept and J.kept.st.total == 499, "a count written another way is counted again, not trusted")
		local before = J.kept
		local _, got = J.Kill(bandit({ guid = "g6" }), T + 303)
		local hunter
		for _, a in ipairs(got) do
			hunter = hunter or a.id == "total:500"
		end
		check(J.kept == before and hunter and c.earned["total:500"],
			"and the 500th, one more of the same, earns Hunter on time")
		c.kills[251918], c.earned["total:500"], J.kept = had, hadEarned, nil
	end
	local _, got151 = J.Kill(bandit({ guid = "g3b" }), T + 301)
	local again151 = false
	for _, a in ipairs(got151) do again151 = again151 or a.mastery end
	check(not again151, "the 151st is not Gold again")
	-- A METAL IS NEWS ONCE (2026-10-17, audit): an enemy found to be harder
	-- takes more kills a metal, and climbs back through one it had
	do
		local c = J.Mine()
		local function metals(news)
			local out = {}
			for _, a in ipairs(news) do
				if a.mastery then out[#out + 1] = a.name end
			end
			return table.concat(out, ",")
		end
		local said = {}
		for i = 1, 4 do
			local _, news = J.Kill({ npc = 90080, name = "Twice Silver", rank = "rareelite", guid = "ts" .. i }, T + 310 + i)
			said[#said + 1] = metals(news)
		end
		check(table.concat(said, "|") == "|Bronze||Silver", "a rare elite is Bronze at 2 and Silver at 4: "
			.. table.concat(said, "|"))
		-- found to be a dungeon's boss: Silver is 5 kills now, and the 4 are Bronze
		J.Learn({ npc = 90080, instance = "party", boss = true })
		check(J.Mastery(4, J.Store().enemies[90080]) == 1, "a dungeon boss's 4 kills are Bronze")
		local _, fifth = J.Kill({ npc = 90080, name = "Twice Silver", guid = "ts5" }, T + 316)
		check(metals(fifth) == "", "and the fifth reaches Silver again, which is not said twice: " .. metals(fifth))
		check(J.KeptScore() == J.Score(), "the kept score follows the enemy's new category")
		J.Store().enemies[90080], c.kills[90080], c.first[90080] = nil, nil, nil
		for tier = 1, 4 do
			c.earned["mastery:90080:" .. tier] = nil
			if c.earnedBy then c.earnedBy["mastery:90080:" .. tier] = nil end
		end
		J.kept = nil
	end
	-- THE HIGHEST RANK REACHED, KEPT (2026-10-17, audit): points that fall
	-- and climb back are no new rank, and a character from before this was
	-- kept takes the rank it has, without a toast
	do
		local c = J.Mine()
		local hadBest = c.bestRank
		c.bestRank = nil
		local now = J.Rank((J.Score()))
		check(J.BestRank() == now and c.bestRank == now and J.RankUp((J.Score())) == nil,
			"a character with no rank kept takes the one it has, with no toast")
		c.bestRank = 4
		check(J.RankUp(160) == nil and c.bestRank == 4, "points fallen back to Trapper are no new rank")
		check(J.RankUp(300) == nil, "nor is climbing back to Stalker")
		local up, title = J.RankUp(500)
		check(up == 5 and title == "Pathfinder" and c.bestRank == 5 and J.RankUp(500) == nil,
			"Pathfinder is, once")
		c.bestRank = hadBest
	end
	-- a Gold enemy has been worth Bronze, Silver and Gold: 2 + 3 + 5
	local masteryTotal, byTier = J.Masteries({ [90001] = 150, [90002] = 10, [90003] = 9 })
	check(masteryTotal == 12 and byTier[3].enemies == 1 and byTier[1].enemies == 1 and byTier[1].points == 4,
		("each tier is earned on the way to the next (%d)"):format(masteryTotal))
	check(J.EnemyPoints({ rank = "rare" }, 10) == 15 and J.EnemyPoints({}, 9) == 1,
		"an enemy is worth its kind and its masteries: a Gold rare is 5 + 2 + 3 + 5")
	local next = J.NextMasteries({ [90001] = 44, [90002] = 9, [90003] = 1 }, 2)
	check(#next == 2 and next[1].npc == 90002 and next[1].need == 10 and next[2].npc == 90001 and next[2].need == 50,
		"the nearest masteries come first")
	-- THE ENEMIES KILLED LAST (Josh 2026-10-17): the dock's tooltip lists
	-- them, latest first, each once, from the GUIDs counted
	check(J.GuidNpc("Creature-0-4618-1-12-90001-0000AB") == 90001 and J.GuidNpc("Vehicle-0-1-1-1-90002-1") == 90002
		and J.GuidNpc("Player-4618-0002BFB2") == nil and J.GuidNpc("Pet-0-1-1-1-90001-1") == nil,
		"an enemy's npc id is read from its GUID, and nothing else's")
	local sameWas = J.Store().same
	J.Store().same = { [90009] = 90003 }
	J.Store().enemies[90003] = J.Store().enemies[90003] or { name = "Merged Into" }
	local lately = { kills = { [90001] = 44, [90002] = 9, [90003] = 500 }, recent = {
		"Creature-0-1-1-1-90002-1", "Creature-0-1-1-1-90001-1", "Creature-0-1-1-1-90002-2",
		"Player-1-ABC", "Creature-0-1-1-1-90009-1", "Creature-0-1-1-1-90001-2" } }
	local last = J.LastKilled(lately, 3)
	check(#last == 3 and last[1].npc == 90001 and last[2].npc == 90003 and last[3].npc == 90002,
		"the last enemies killed, latest first, each once, a merged one on its page")
	check(last[1].have == 44 and last[1].tier == 1 and last[1].need == 50 and last[2].need == nil and last[2].tier == 4
		and last[3].need == 10,
		"each with its kills and the next mastery, or none past Platinum")
	check(#J.LastKilled(lately, 1) == 1, "as many as asked for")
	check(#J.LastKilled({ kills = { [90002] = 9 }, recent = {}, last = { npc = 90002 } }) == 1,
		"with no GUIDs kept, the last kill")
	J.Store().same = sameWas
	-- FEWER KILLS FOR THE RARER KINDS (Josh 2026-09-26): an elite's Platinum
	-- is 250, a rare's 20 and a world boss's 5; the metals pay the same
	check(J.Mastery(100, { rank = "elite" }) == 4 and J.Mastery(99, { rank = "elite" }) == 3
		and J.Mastery(15, { rank = "rare" }) == 4 and J.Mastery(2, { rank = "rareelite" }) == 1
		and J.Mastery(1, { rank = "worldboss" }) == 1 and J.Mastery(499) == 3,
		"elites, rares and world bosses reach each mastery in fewer kills")
	check(J.EnemyPoints({ rank = "worldboss" }, 5) == 20 + 20, "a Platinum world boss is 20 + 20")
	-- BY HOW HARD IT IS AND HOW OFTEN YOU MEET ONE (Josh 2026-09-27): nine
	-- categories, from the rank, the type, where it was met and whether it
	-- was a boss there
	local cats = {
		{ { rank = "normal", kind = "Critter" }, "critter" },
		{ { rank = "normal", kind = "Beast" }, "normal" },
		{ { rank = "trivial" }, "normal" },
		{ { rank = "elite", zone = "Elwynn Forest" }, "elite" },
		{ { rank = "elite", zone = "The Deadmines" }, "dungeonelite" },
		{ { rank = "elite", instance = "raid", zone = "?" }, "dungeonelite" },
		{ { rank = "elite", instance = "party", boss = true }, "dungeonboss" },
		{ { rank = "elite", zone = "Molten Core", boss = true }, "raidboss" },
		{ { rank = "worldboss", zone = "Molten Core" }, "raidboss" },
		{ { rank = "worldboss", zone = "Azshara" }, "worldboss" },
		{ { rank = "elite", boss = true, zone = "Elwynn Forest" }, "elite" },
		{ { rank = "rare" }, "rare" },
		{ { rank = "rareelite", zone = "Stratholme" }, "rareelite" },
	}
	for _, t in ipairs(cats) do
		check(J.Category(t[1]) == t[2], ("%s: %s, not %s"):format(tostring(t[1].rank), t[2], J.Category(t[1])))
	end
	check(J.Mastery(1000, { rank = "normal", kind = "Critter" }) == 4 and J.Mastery(500, { kind = "Critter" }) == 3,
		"a critter takes twice an ordinary enemy's kills")
	check(J.EnemyPoints({ rank = "elite", zone = "The Deadmines" }, 0) == 2
		and J.EnemyPoints({ rank = "elite", instance = "party", boss = true }, 0) == 6,
		"a dungeon's trash is worth less than an elite met alone, its boss more")
	-- a boss fight won marks the enemy of that name; a kill notes where it was
	J.Learn({ npc = 90090, name = "Edwin VanCleef", rank = "elite", instance = "party" })
	-- WHAT THE GAME WOULD NOT SAY (2026-11-11, audit): an enemy counted from
	-- its loot in a dungeon has no name; the dungeon list and the encounter
	-- notes' bosses fill in what the journal lacks, and nothing it has
	do
		local hadDungeon, hadNotes = BT.ExpeditionDungeon, BT.EncounterNotes
		BT.ExpeditionDungeon = { [70001] = { "Listed Miner", "Humanoid", "elite", 17, 18, "party" },
			[70002] = { "Listed Boss", "Beast", nil, 20, 20, "party" } }
		BT.EncounterNotes = { somewhere = { name = "Somewhere", bosses = {
			{ name = "The Boss's Fight", npc = { 70002 } }, { name = "New Boss", npc = { 70003 } } } } }
		J.BossNames()[70002], J.BossNames()[70003] = "The Boss's Fight", "New Boss"
		local s = J.Store()
		s.enemies[70001], s.enemies[70002], s.enemies[70003], s.enemies[70004] = {}, {}, { name = "Seen Alive" }, {}
		check(J.FillAll() == 3, "three of the four can be filled in")
		local a, b, c, d = s.enemies[70001], s.enemies[70002], s.enemies[70003], s.enemies[70004]
		check(a.name == "Listed Miner" and a.kind == "Humanoid" and a.rank == "elite" and a.lo == 17 and a.hi == 18
			and a.instance == "party" and not a.boss and J.Category(a) == "dungeonelite",
			"a dungeon's enemy takes its name, type, rank and levels from the list")
		check(b.name == "Listed Boss" and b.boss == true and J.Category(b) == "dungeonboss",
			"a boss takes the list's name and the notes' word that it is a boss")
		check(c.name == "Seen Alive" and c.boss == true and c.instance == "party",
			"what the journal already has is kept, and a boss in the notes alone is still marked")
		check(d.name == nil and J.FillAll() == 0, "one in neither list stays as it was, and nothing is filled twice")
		s.enemies[70001], s.enemies[70002], s.enemies[70003], s.enemies[70004] = nil, nil, nil, nil
		J.BossNames()[70002], J.BossNames()[70003] = nil, nil
		BT.ExpeditionDungeon, BT.EncounterNotes = hadDungeon, hadNotes
		J.kept = nil
	end
	check(J.Category(J.Store().enemies[90090]) == "dungeonelite" and J.EncounterWon("Edwin VanCleef")
		and J.Category(J.Store().enemies[90090]) == "dungeonboss" and not J.EncounterWon("The Seven"),
		"a won encounter makes its enemy a dungeon boss")
	-- A BOSS NOT IN THE BOOK YET (2026-10-17, audit): the fight's end came
	-- before the death was counted, so the kill that makes its page marks it
	do
		local c = J.Mine()
		check(not J.EncounterWon("Fresh Boss", T + 700) and J.won and J.won.name == "Fresh Boss",
			"a fight won before its boss has a page is kept for a moment")
		J.Kill({ npc = 90097, name = "Fresh Boss", rank = "elite", instance = "party", guid = "fb1" }, T + 705)
		check(J.Store().enemies[90097].boss and J.Category(J.Store().enemies[90097]) == "dungeonboss" and J.won == nil,
			"and the kill that makes the page marks it a boss")
		J.EncounterWon("Late Boss", T + 800)
		J.Kill({ npc = 90098, name = "Late Boss", rank = "elite", instance = "party", guid = "lb1" }, T + 800 + J.WON_FOR + 1)
		check(not J.Store().enemies[90098].boss, "but not a kill long after the fight")
		-- a page marked after its kill: the kept score is thrown away, not stale
		J.Kill({ npc = 90099, name = "Marked Later", rank = "elite", instance = "party", guid = "ml1" }, T + 900)
		local before = J.KeptScore()
		check(J.EncounterWon("Marked Later") and J.kept == nil and J.KeptScore() == before + 4
			and J.KeptScore() == J.Score() and not J.EncounterWon("Marked Later"),
			"a boss marked after its kill moves the score by its 4 points, once")
		for _, npc in ipairs({ 90097, 90098, 90099 }) do
			J.Store().enemies[npc], c.kills[npc], c.first[npc] = nil, nil, nil
		end
		for id, by in pairs(c.earnedBy or {}) do
			if by == 90097 or by == 90098 or by == 90099 then
				c.earned[id], c.earnedBy[id] = nil, nil
			end
		end
		J.won, J.kept = nil, nil
	end
	-- LAZY MATCHING (Josh 2026-09-27): every word found somewhere, loosely
	do
		local rag = { name = "Ragnaros", rank = "worldboss", kind = "Elemental", zone = "Molten Core", skull = true }
		local mor = { name = "Mor'Ladim", rank = "rareelite", kind = "Undead", zone = "Duskwood", lo = 35, hi = 35 }
		local wolf = { name = "Young Wolf", rank = "normal", kind = "Beast", family = "Wolf", zone = "Elwynn Forest", lo = 2 }
		local function hits(q, m) return J.Match(q, m) ~= nil end
		check(hits("ragnaros", rag) and hits("RAGNAROS", rag) and hits("rag", rag), "a name, in any case, or its start")
		check(hits("ragnoros", rag) and hits("ragnarso", rag) and hits("rgnrs", rag), "one letter wrong or swapped, or letters in order")
		check(hits("morladim", mor) and hits("mor'ladim", mor) and hits("ladim", mor), "apostrophes do not matter")
		check(hits("raid boss", rag) and hits("rare elite", mor) and hits("molten", rag) and hits("wolf elwynn", wolf),
			"the category, the zone and the family, any words together")
		check(hits("lv 35", mor) and not hits("lv 36", mor), "a level")
		check(not hits("ragnaros wolf", rag) and not hits("zzz", wolf) and not hits("xy", rag),
			"every word has to be found, and short nonsense finds nothing")
		check(J.Match("", wolf) == 0, "an empty search is everything")
		local found = J.Search({ { npc = 1, m = wolf }, { npc = 2, m = rag }, { npc = 3, m = mor } }, "ragnaros")
		check(#found == 1 and found[1].npc == 2, "a search keeps what matches")
		local ranked = J.Search({ { npc = 1, m = { name = "Duskwood Stalker" } }, { npc = 2, m = mor } }, "mor")
		check(ranked[1].npc == 2, "the start of the name before a letter in order elsewhere")
	end
	J.Learn({ npc = 90090, name = "Edwin VanCleef", rank = "elite", instance = "none" })
	check(J.Store().enemies[90090].instance == "party", "and a kill in the open world does not undo where it was met")
	J.Learn({ npc = 90004, name = "Old Rare", rank = "rare" })
	local _, rareNews = J.Kill({ npc = 90004, name = "Old Rare", guid = "r1" }, T + 350)
	local _, rareNews2 = J.Kill({ npc = 90004, name = "Old Rare", guid = "r2" }, T + 351)
	local rareBronze
	for _, a in ipairs(rareNews2) do
		if a.mastery then rareBronze = a end
	end
	local firstRare = false
	for _, a in ipairs(rareNews) do firstRare = firstRare or a.mastery end
	check(not firstRare and rareBronze and rareBronze.name == "Bronze" and rareBronze.need == 2,
		"the second kill of a rare is its Bronze")
	-- a skull is a feat
	local _, feat = J.Kill({ npc = 900, name = "Big One", level = -1, myLevel = 7 }, T + 400)
	local skull = false
	for _, a in ipairs(feat) do skull = skull or a.id == "feat:skull" end
	check(skull and J.Store().enemies[900].skull, "a skull-level kill is Skull and Bones")
	-- ONLY UNTIL A LEVEL IS READ (2026-10-17, audit): -1 is "ten or more
	-- levels above you", so a level read later is the page's
	do
		J.Learn({ npc = 90096, name = "High One", level = -1 })
		local m = J.Store().enemies[90096]
		check(m.skull and m.lo == nil, "a level the client hides is a skull")
		J.Learn({ npc = 90096, level = 35 })
		check(m.skull == nil and m.lo == 35, "a level read puts the skull away")
		J.Learn({ npc = 90096, level = -1 })
		check(m.skull == nil and m.lo == 35, "and a skull after it does not hide the level again")
		local old = { name = "Old Skull", skull = true, lo = 35, hi = 35 }
		check(J.Match("lv 35", old) ~= nil and J.LoreLine(old):find("level 35", 1, true),
			"a page from before keeps its level in the search and the lore line")
		J.Store().enemies[90096] = nil
	end

	-- another character: its own count, and none of the other's (JUST THIS
	-- CHARACTER, Josh 2026-09-29: "I'd like to keep this addon personal")
	_G.GetUnitName = function(unit) return unit == "player" and "Beeb Alt" or nil end
	J.Kill(bandit({ guid = "g4" }), T + 500)
	check(J.Counts()[251918] == 1, "a character counts only its own kills")
	_G.GetUnitName = function(unit) return unit == "player" and "Beeb Drood" or nil end
	local all = J.Counts()
	check(all[251918] == 151, "and the first character's are its own still")
	local pages = J.Pages(all)
	check(pages[1].kind == "Beast" and pages[2].kind == "Humanoid",
		"the journal files by type, in the client's usual order")
	-- VIEWS (Josh 2026-09-25): by zone, A to Z with the unknown last; by mastery
	local zones = J.Pages(all, "zone", "mastery")
	check(zones[1].kind == "Zephras Isle" and zones[#zones].kind == J.NOWHERE,
		"by zone: the zones A to Z, and the enemies with none on record last")
	local unknown = zones[#zones].enemies
	-- the rare's two kills are Bronze, so it leads the ordinary enemy's two
	check(unknown[1].npc == 90004 and unknown[2].npc == 100 and unknown[2].n == 2 and unknown[3].n == 1
		and (unknown[3].m.name or "") <= (unknown[4].m.name or ""),
		"by mastery: the highest mastery first, then the most killed, then A to Z")
	_G.GetUnitName = function(unit) return unit == "player" and "Beeb Drood" or nil end

	-- ONE NAME, ONE PAGE (Josh 2026-09-28: "Getting duplicates", two cards
	-- called Skyhopper - one of them the quest's Enchanted Skyhopper)
	-- THE SCORE FROM WHAT A KILL'S CHECK KEPT (2026-10-05, audit) is the full
	-- count's, through new kinds and repeat kills; the kills are taken back
	-- out after, so nothing below counts them
	do
		local book, me = J.Store(), J.Mine()
		local hadEarned, hadLast = {}, me.last
		for id in pairs(me.earned) do
			hadEarned[id] = true
		end
		for i, npc in ipairs({ 7700, 7700, 7701, 7700, 7702 }) do
			J.Kill({ npc = npc, name = "Kept " .. npc, kind = "Beast", family = "Cat" }, T + 450 + i)
			local kept, keptCount = J.KeptScore()
			local full, fullCount = J.Score()
			check(kept == full and keptCount == fullCount,
				("after kill %d the kept score is the full one (%s, %s)"):format(i, tostring(kept), tostring(full)))
		end
		for _, npc in ipairs({ 7700, 7701, 7702 }) do
			book.enemies[npc], me.kills[npc], me.first[npc] = nil, nil, nil
		end
		for id in pairs(me.earned) do
			if not hadEarned[id] then
				me.earned[id] = nil
				if me.earnedBy then
					me.earnedBy[id] = nil
				end
			end
		end
		me.last, J.kept = hadLast, nil
	end
	-- AND THE POINTS (2026-10-17, audit): the unique kills' and masteries'
	-- points J.Check keeps are the full count's too, over a long career of
	-- kills of every kind, with pages made one, bosses marked and ranks read
	-- late along the way. In a book of its own, put back after.
	do
		local saved, keptWas = BT.settings.expedition, J.kept
		BT.settings.expedition = {}
		local seed = 7
		local function rand(n)
			seed = (seed * 1103515245 + 12345) % 2147483648
			return 1 + math.floor(seed / 2147483648 * n)
		end
		local ranks = { "normal", "normal", "normal", "elite", "rare", "rareelite", "worldboss", false }
		local kinds = { "Beast", "Humanoid", "Undead", "Critter", "Not specified", false }
		local zones = { "Elwynn Forest", "Westfall", "The Deadmines", "Molten Core", false }
		local bad, fellBack = 0, 0
		local realScore = J.Score
		for k = 1, 1500 do
			local npc = 95000 + rand(160)
			local info = {
				npc = npc, guid = "Creature-0-1-1-1-" .. npc .. "-" .. k,
				name = rand(20) > 1 and ("Career " .. (npc % 140)) or nil,
				kind = kinds[npc % 6 + 1] or nil, rank = (rand(10) > 2) and ranks[npc % 8 + 1] or nil,
				zone = zones[npc % 5 + 1] or nil, level = rand(62) - 2, myLevel = 30,
				instance = (npc % 10 == 0) and "party" or nil, boss = npc % 97 == 0,
			}
			J.Kill(info, T + 2000 + k)
			if rand(100) == 1 then
				J.MergeSame()
			end
			if rand(200) == 1 then
				J.EncounterWon("Career " .. rand(140))
			end
			local used = false
			J.Score = function(...) used = true return realScore(...) end
			local kept, keptCount = J.KeptScore()
			J.Score = realScore
			if used then
				fellBack = fellBack + 1
			end
			local full, fullCount = J.Score()
			if kept ~= full or keptCount ~= fullCount then
				bad = bad + 1
			end
		end
		check(bad == 0, ("over 1,500 kills the kept score is the full one every time (%d wrong)"):format(bad))
		check(fellBack < 50, ("and it is the kept one nearly every time, not the full count (%d)"):format(fellBack))
		BT.settings.expedition, J.kept, J.won = saved, keptWas, nil
	end
	do
		local book, me = J.Store(), J.Mine()
		local first = J.Kill({ npc = 251314, name = "Skyhopper", kind = "Beast", guid = "s1" }, T + 500)
		local second = J.Kill({ npc = 251400, name = "Skyhopper", kind = "Beast", guid = "s2" }, T + 501)
		check(first and not second and me.kills[251314] == 2 and me.kills[251400] == nil and book.enemies[251400] == nil,
			"a second enemy of the same name and type is the same page, not a new one")
		local other = J.Kill({ npc = 251500, name = "Skyhopper", kind = "Humanoid", guid = "s3" }, T + 502)
		check(other and book.enemies[251500] ~= nil, "the same name on another type of creature is a page of its own")
		-- a book that has the two already, from before: made one at login
		book.enemies[251401] = { name = "Skyhopper", kind = "Beast", lo = 9, hi = 9 }
		me.kills[251401], me.first[251401], me.earned["mastery:251401:1"] = 3, T - 50, T - 40
		check(J.MergeSame() == 1 and book.enemies[251401] == nil and me.kills[251314] == 5
			and me.first[251314] == T - 50 and me.earned["mastery:251314:1"] == T - 40
			and me.earned["mastery:251401:1"] == nil and book.enemies[251314].hi == 9,
			"two pages for one enemy become one: kills added, the first kill and the mastery kept")
		check(J.PageOf({ npc = 251401, name = "Skyhopper", kind = "Beast" }) == 251314,
			"and the merged id goes on that page from then on")
		for _, npc in ipairs({ 251314, 251500 }) do
			book.enemies[npc], me.kills[npc], me.first[npc] = nil, nil, nil
		end
		me.earned["mastery:251314:1"], book.same = nil, nil
		-- ONE NAME AT A TIME (Josh 2026-09-30, review): only pages of one name
		-- are compared, any case, the lowest id keeping the page - and every
		-- mastery earned on the other comes across
		book.enemies[251601] = { name = "Gloomwing", kind = "Beast" }
		book.enemies[251602] = { name = "gloomwing", kind = "Beast" }
		book.enemies[251603] = { name = "Gloomwing", kind = "Humanoid" }
		book.enemies[251604] = { name = "Duskwing", kind = "Beast" }
		book.enemies[251605] = { kind = "Beast" }
		me.kills[251601], me.kills[251602] = 4, 30
		for tier = 1, 2 do
			me.earned["mastery:251602:" .. tier] = T - 10 * tier
		end
		check(J.MergeSame() == 1 and book.enemies[251602] == nil and me.kills[251601] == 34
			and book.enemies[251603] and book.enemies[251604] and book.enemies[251605],
			"one name's pages are made one, another type and another name are not")
		check(me.earned["mastery:251601:1"] == T - 10 and me.earned["mastery:251601:2"] == T - 20
			and me.earned["mastery:251602:1"] == nil and me.earned["mastery:251602:2"] == nil,
			"and both masteries it had earned come across")
		for npc = 251601, 251605 do
			book.enemies[npc], me.kills[npc], me.first[npc] = nil, nil, nil
		end
		for tier = 1, 2 do
			me.earned["mastery:251601:" .. tier] = nil
		end
		book.same = nil
	end

	-- A WORLD BOSS IS ONE MET IN THE WORLD (Josh 2026-09-30, review): a raid's
	-- bosses wear the same skull, and are raid bosses - not Worldbreaker
	do
		J.Learn({ npc = 777101, name = "Ragnaros", rank = "worldboss", instance = "raid", zone = "Molten Core" })
		J.Learn({ npc = 777102, name = "Azuregos", rank = "worldboss", zone = "Azshara" })
		check(J.Stats({ [777101] = 1 }).bosses == 0, "a raid boss is not a world boss")
		check(J.Stats({ [777101] = 1, [777102] = 1 }).bosses == 1, "a world boss met in the world is")
		J.Store().enemies[777101], J.Store().enemies[777102] = nil, nil
	end

	-- MADE ONCE, NOT EVERY DRAW (Josh 2026-09-30, review): an enemy's search
	-- fields are kept, and made again when the enemy changes
	do
		local made, real = 0, J.SearchFields
		J.SearchFields = function(m)
			made = made + 1
			return real(m)
		end
		local fox = { name = "Ridge Fox", kind = "Beast", zone = "Elwynn Forest" }
		local list = { { npc = 1, m = fox } }
		check(#J.Search(list, "ridge") == 1 and #J.Search(list, "elwynn fox") == 1 and made == 1,
			"two searches of one enemy make its fields once: " .. made)
		fox.zone = "Duskwood"
		check(J.Match("duskwood", fox) and not J.Match("elwynn", fox) and made == 2,
			"and a zone moved is searched by the new one")
		check(#J.Search(list, "") == 1, "an empty search is still everything")
		J.SearchFields = real
	end

	-- WHERE IT WAS KILLED, NOT ONLY FIRST (Josh 2026-09-28), EVERY KILL (Josh
	-- 2026-10-03: "I should see one for each kill"): the last J.SPOTS kills,
	-- the first spot where there is no more
	do
		local m = { map = 1438, mx = 0.5, my = 0.5 }
		check(#J.Spots(m) == 1 and J.Spots(m)[1].x == 0.5, "an enemy from before keeps its first spot")
		check(J.AddSpot(m, 1438, 0.30, 0.40) and J.AddSpot(m, 1438, 0.305, 0.404),
			"a kill a few steps from another is a kill of its own")
		check(J.AddSpot(m, 1439, 0.30, 0.40) and #J.Spots(m) == 3 and #J.Spots(m, 1439) == 1,
			"a spot on another map is its own, and each map's spots are its own")
		-- THE FIRST KILL FIRST (Josh 2026-09-28): the first spot leads the list
		-- begun after it
		local spots = J.Spots(m)
		check(spots[1].x == 0.5 and math.abs(spots[2].x - 0.30) < J.SAME, "the first kill's spot first, then the kills since")
		-- the first kill's own entry, when the list has it, is not drawn twice;
		-- a second kill on that very spot is
		local n = #J.Spots(m)
		J.AddSpot(m, 1438, 0.5, 0.5)
		check(#J.Spots(m) == n, "the first kill's own entry is not drawn twice")
		J.AddSpot(m, 1438, 0.5, 0.5)
		check(#J.Spots(m) == n + 1, "but another kill on the same spot is")
		for k = 1, J.SPOTS + 20 do
			J.AddSpot(m, 1438, (k % 20) / 20, math.floor(k / 20) / 9)
		end
		local list = J.SpotList(m)
		check(#list == J.SPOTS and m.spotN == J.SPOTS, "no more than " .. J.SPOTS .. " kills kept")
		local last = list[#list]
		check(math.abs(last[2] - ((J.SPOTS + 20) % 20) / 20) < J.SAME, "the newest kept, the oldest given way")
		-- PACKED (Josh 2026-10-03, the level 60 simulation): one string, the
		-- map said where it changes, eight digits a pin
		local p = { map = 1, mx = 0.5, my = 0.5 }
		J.AddSpot(p, 1438, 0.1234, 0.5678)
		J.AddSpot(p, 1438, 0.9, 0.05)
		J.AddSpot(p, 1439, 0, 1)
		check(p.spots == "@1438,12345677,89990500,@1439,00009999", "pins are one short string: " .. tostring(p.spots))
		local back = J.SpotList(p)
		check(#back == 3 and back[3][1] == 1439 and math.abs(back[1][2] - 0.1234) < J.SAME
			and math.abs(back[1][3] - 0.5678) < J.SAME, "and read back to the same places")
		-- the oldest off the front takes its map's mark when it was the last there
		local q = { spots = "@1438,10002000,@1439,30004000", spotN = 2 }
		local was = J.SPOTS
		J.SPOTS = 2
		J.AddSpot(q, 1439, 0.5, 0.6)
		J.SPOTS = was
		check(q.spots == "@1439,30004000,50005999", "the oldest goes, and the map it was alone on: " .. tostring(q.spots))
		-- an older book's tables are packed at load, and read either way
		local old = { map = 1438, mx = 0.5, my = 0.5, spots = { { 1438, 0.2, 0.3 }, { 1438, 0.6, 0.7 } } }
		check(#J.Spots(old) == 3, "a table of pins from before is still read")
		check(J.PackAll({ enemies = { [1] = old } }) == 1 and type(old.spots) == "string" and old.spotN == 2
			and #J.Spots(old) == 3, "and packed once, the same pins")
		check(#J.Spots({ map = 1438, mx = 0.5, my = 0.5, spotGuess = true }) == 0, "a guessed spot is not a kill")
		-- a kill keeps its spot as it learns the enemy
		J.Learn({ npc = 777001, name = "Spot Test", map = 1438, mx = 0.2, my = 0.3 })
		J.Learn({ npc = 777001, map = 1438, mx = 0.6, my = 0.7 })
		local learnt = J.Store().enemies[777001]
		check(#J.Spots(learnt) == 2 and learnt.mx == 0.2, "each kill's place is kept, and the first stays the first")
		J.Store().enemies[777001] = nil
	end

	-- THE KILL RULES, with a client that answers from a table of units
	_G.GetTime = function() return T end
	_G.strsplit = _G.strsplit or function(sep, s)
		local out = {}
		for part in (s .. sep):gmatch("(.-)%" .. sep) do out[#out + 1] = part end
		return (table.unpack or unpack)(out)
	end
	local units = {}
	local function enemy(guid, name, over)
		local u = { guid = guid, name = name, dead = false, denied = false, threat = 3, combat = true }
		for k, v in pairs(over or {}) do u[k] = v end
		return u
	end
	_G.UnitExists = function(t) return units[t] ~= nil end
	_G.UnitGUID = function(t) return units[t] and units[t].guid end
	_G.UnitName = function(t) return units[t] and units[t].name end
	_G.UnitCreatureType = function() return "Humanoid" end
	_G.UnitClassification = function() return "normal" end
	_G.UnitLevel = function() return 7 end
	_G.UnitPlayerControlled = function() return false end
	_G.UnitIsDead = function(t) return units[t].dead end
	_G.UnitIsTapDenied = function(t) return units[t].denied end
	_G.UnitThreatSituation = function(_, t) return units[t] and units[t].threat end
	_G.UnitAffectingCombat = function(t) return t == "player" or (units[t] and units[t].combat) end
	local got = {}
	K.onKill = function(info, how) got[#got + 1] = info.guid .. ":" .. how end
	K.Reset({})
	local A = "Creature-0-1-2-3-251918-A"
	local B = "Creature-0-1-2-3-251918-B"
	-- two bandits of one name in view, both ours
	units.target = enemy(A, "Highlands Bandit")
	units.nameplate1 = enemy(B, "Highlands Bandit")
	K.plates.nameplate1 = true
	K.Scan(T)
	-- B dies, and the XP line comes before the look that sees its corpse
	units.nameplate1.dead = true
	K.XP("Highlands Bandit dies, you gain 67 experience.", T)
	check(#got == 0, "the XP line is held, not matched at once")
	K.Scan(T + 0.2)
	T = T + 1.5
	K.Scan(T)
	check(table.concat(got, ",") == B .. ":dead",
		"the corpse is counted once, and the bandit still standing is not: " .. table.concat(got, ","))
	check(K.stats.confirmed == 1, "the XP line was its receipt")

	-- somebody else's tag, then dead: not ours, and no XP comes
	units.nameplate1 = enemy("Creature-0-1-2-3-251918-C", "Highlands Bandit", { denied = true })
	K.Scan(T)
	units.nameplate1.dead = true
	K.Scan(T + 0.2)
	check(#got == 1, "an enemy somebody else tagged is not counted")
	-- a corpse we never saw standing is nobody's we can name
	units.mouseover = enemy("Creature-0-1-2-3-251918-D", "Highlands Bandit", { dead = true })
	K.Scan(T + 0.4)
	units.mouseover = nil
	check(#got == 1, "a corpse never seen alive is not counted")
	-- A FRIEND IS NOT A KILL (2026-10-05, audit): a unit you cannot attack is
	-- not watched, and is the moment it turns on you
	local wasAttack = _G.UnitCanAttack
	_G.UnitCanAttack = function(_, t) return not (units[t] and units[t].friend) end
	local watched = K.stats.watched
	units.mouseover = enemy("Creature-0-1-2-3-68-F", "Stormwind City Guard", { friend = true, combat = false })
	K.Scan(T + 0.5)
	check(K.stats.watched == watched, "a guard you cannot attack is not watched")
	units.mouseover.friend = nil
	K.Scan(T + 0.6)
	check(K.stats.watched == watched + 1, "and is, the moment it turns on you")
	units.mouseover = nil
	_G.UnitCanAttack = wasAttack
	-- seen alive, then out of sight when it died: the XP line counts it
	units.nameplate1 = enemy("Creature-0-1-2-3-251661-E", "Galestrider")
	K.Scan(T + 1)
	units.nameplate1 = nil
	K.plates.nameplate1 = nil
	T = T + 5
	K.XP("Galestrider dies, you gain 35 experience.", T)
	K.Scan(T + 1.1)
	check(got[2] == "Creature-0-1-2-3-251661-E:xp", "a death out of sight is counted by its XP line")

	-- the loot window: a corpse counts, a pocket does not
	_G.GetNumLootItems = function() return 2 end
	local sources = { "Creature-0-1-2-3-3098-F", "Creature-0-1-2-3-3098-G" }
	_G.GetLootSourceInfo = function(slot) return sources[slot], 1 end
	_G.UnitTokenFromGUID = function(guid) return guid == sources[2] and "target" or nil end
	units.target = enemy(sources[2], "Mottled Boar")
	K.Loot(T + 2)
	check(got[3] == sources[1] .. ":loot" and #got == 3, "a looted corpse is a kill; a living pocket is not")
	K.Loot(T + 3)
	check(#got == 3, "looting it again counts nothing")
	-- ITS OWN EYE ON PICK POCKET (2026-09-27): the pocket's window, just after
	-- the cast, is no corpse - the Expedition watches for the cast itself, with
	-- the Dock's readout off or not there at all
	sources[1] = "Creature-0-1-2-3-3098-H"
	check(K.Cast(921, T + 4) and not K.Cast(133, T + 4), "Pick Pocket is seen, a fireball is not")
	K.Loot(T + 5)
	check(#got == 3, "the loot window right after it is a pocket, not a kill")
	K.Loot(T + 9)
	check(got[4] == sources[1] .. ":loot", "and a loot window later on is a corpse again")
	-- A SKINNED CORPSE IS NOT A KILL (Josh 2026-09-28): the window after a
	-- Skinning cast, any rank, is the skinning's, even on a corpse not yet counted
	sources[1] = "Creature-0-1-2-3-3098-J"
	check(not K.Cast(8617, T + 10), "a Skinning cast is not Pick Pocket")
	K.Loot(T + 11)
	check(#got == 4, "a corpse you skin is not counted as your kill")
	K.Cast(2575, T + 20)
	K.Loot(T + 21)
	check(#got == 4, "nor one you mine")
	K.Loot(T + 30)
	check(got[5] == sources[1] .. ":loot", "a loot window long after the skinning is a corpse's again")
	-- a reload: what was counted stays counted
	local set = { [B] = true }
	K.Reset(set)
	units.target = nil
	units.nameplate1 = enemy(B, "Highlands Bandit", { dead = true })
	K.plates.nameplate1 = true
	K.Scan(T + 4)
	check(#got == 5, "a corpse counted before a reload is not counted again")
	-- A CORPSE NOBODY WATCHED HAS A NAME TOO (Josh 2026-09-30, review): one
	-- counted from its loot alone is named from its token, where it has one
	local named = {}
	K.onKill = function(info, how)
		got[#got + 1] = info.guid .. ":" .. how
		named[info.guid] = info.name
	end
	sources[1] = "Creature-0-1-2-3-3099-K"
	units.mouseover = enemy(sources[1], "Tusked Boar", { dead = true })
	_G.UnitTokenFromGUID = function(guid) return guid == sources[1] and "mouseover" or nil end
	K.Loot(T + 40)
	check(got[6] == sources[1] .. ":loot" and named[sources[1]] == "Tusked Boar",
		"a corpse counted from its loot alone is named from its token: " .. tostring(named[sources[1]]))
	units.mouseover = nil
	-- INSIDE A DUNGEON THE GAME HIDES THE ENEMY (2026-11-11, audit): a kill
	-- there is counted from its loot with no unit to ask. It still says where
	-- it was, and a boss whose fight was won is counted then, once.
	do
		local hadZone, hadInst = _G.GetRealZoneText, _G.IsInInstance
		local placed = {}
		K.onKill = function(info, how)
			got[#got + 1] = info.guid .. ":" .. how
			placed[info.npc] = info
		end
		_G.GetRealZoneText = function() return "The Deadmines" end
		_G.IsInInstance = function() return true, "party" end
		_G.UnitTokenFromGUID = function() return nil end
		_G.GetNumLootItems = function() return 1 end
		sources[1] = "Creature-0-1-2-3-634-L"
		local before = #got
		K.Loot(T + 50)
		check(#got == before + 1 and placed[634] and placed[634].zone == "The Deadmines"
			and placed[634].instance == "party" and placed[634].name == nil,
			"a corpse with no unit to ask still says its zone and that it is a dungeon's")
		check(K.BossDown(639, T + 60) and placed[639] and placed[639].boss == true
			and placed[639].instance == "party" and got[#got]:find(":boss$") ~= nil,
			"a boss fight won is a kill, counted then")
		check(not K.BossDown(639, T + 61), "once for one fight")
		sources[1] = "Creature-0-1-2-3-639-M"
		before = #got
		K.Loot(T + 90)
		check(#got == before, "and looting its corpse afterwards is the same kill")
		K.Loot(T + 90 + K.BOSS_ONCE + 1)
		check(#got == before, "a corpse passed over as the boss's stays passed over")
		check(K.BossDown(639, T + 90 + K.BOSS_ONCE + 100), "another run's fight is another kill")
		check(not K.BossDown(nil), "no enemy known, nothing counted")
		_G.GetRealZoneText, _G.IsInInstance = hadZone, hadInst
	end
	check(K.XPName("Vuldren dies, you gain 50 experience. (25 exp Rested bonus)") == "Vuldren",
		"the rested form of the XP line names the enemy too")
	K.plates.nameplate1 = nil

	-- A KILL IN ONE BLOW (2026-10-17, audit): an enemy that dies to its first
	-- hit never had you on its threat. Your target, its tag not somebody
	-- else's, with a spell or a swing of yours just before it fell, is yours;
	-- nothing less is
	do
		local struck = {}
		local wasKill = K.onKill
		K.onKill = function(info, how) struck[#struck + 1] = info.guid:match("%-(%w+)$") .. ":" .. how end
		local function rabbit(tag, over)
			local u = enemy("Creature-0-1-2-3-721-" .. tag, "Rabbit", { combat = false })
			u.threat = nil
			for k, v in pairs(over or {}) do u[k] = v end
			return u
		end
		K.castAt, K.swinging, K.swungAt = nil, nil, nil
		local t0 = T + 100
		-- your target, killed by one spell between two looks
		units.target = rabbit("S1")
		K.Scan(t0)
		K.Cast(133, t0 + 0.1)
		units.target.dead = true
		K.Scan(t0 + 0.2)
		check(table.concat(struck, ",") == "S1:struck",
			"a critter on your target, killed by one spell, is yours: " .. table.concat(struck, ","))
		-- by one swing: the auto-attack goes off as it dies, before the look
		units.target = rabbit("S2")
		K.Scan(t0 + 5)
		K.Swing(true, t0 + 5.1)
		K.Swing(false, t0 + 5.2)
		units.target.dead = true
		K.Scan(t0 + 5.3)
		check(struck[2] == "S2:struck", "and so is one killed by one swing")
		-- a critter that dies in view, not your target, with a spell of yours
		units.target = nil
		units.mouseover = rabbit("S3")
		K.Scan(t0 + 10)
		K.Cast(133, t0 + 10.1)
		units.mouseover.dead = true
		K.Scan(t0 + 10.2)
		units.mouseover = nil
		check(#struck == 2, "a critter you never targeted is not")
		-- your target, dead with no spell or swing of yours
		units.target = rabbit("S4")
		K.Scan(t0 + 20)
		units.target.dead = true
		K.Scan(t0 + 20.2)
		check(#struck == 2, "nor your target, dead with nothing of yours just before")
		-- another player's kill: tagged before you hit it
		units.target = rabbit("S5", { denied = true })
		K.Scan(t0 + 30)
		K.Cast(133, t0 + 30.1)
		units.target.dead = true
		K.Scan(t0 + 30.2)
		check(#struck == 2, "nor another player's kill, whose tag is theirs")
		check(K.misses[1] and K.misses[1].name == "Rabbit" and K.misses[1].why == "somebody else's tag",
			"and the miss says why: " .. tostring(K.misses[1] and K.misses[1].why))
		-- THE CORPSE'S TAG IS NOT ASKED (Josh 2026-10-18, the squirrel): untagged
		-- while alive, it is yours, whatever its corpse says; what the corpse
		-- said is kept with any miss
		units.target = rabbit("S6")
		K.Scan(t0 + 40)
		K.Cast(133, t0 + 40.1)
		units.target.dead, units.target.denied = true, true
		K.Scan(t0 + 40.2)
		check(struck[3] == "S6:struck", "a corpse saying another's tag is still yours when it was untagged alive")
		-- THREE SECONDS, FOR WHAT FLIES: Wrath cast from 30 yards lands about
		-- a second and a half after the cast ends
		units.target = rabbit("S8")
		K.Scan(t0 + 45)
		K.Cast(5176, t0 + 45.1)
		units.target.dead = true
		K.Scan(t0 + 45.1 + 1.9)
		check(struck[4] == "S8:struck", "a spell still flying when the cast ended is the blow")
		-- a spell four seconds before it died is not the blow
		units.target = rabbit("S7")
		K.Scan(t0 + 50)
		K.Cast(133, t0 + 50)
		K.Scan(t0 + 50 + K.STRUCK)
		units.target.dead = true
		K.Scan(t0 + 50 + K.STRUCK + 1)
		check(#struck == 4, "nor a death seconds after your last spell")
		check(K.misses[1].why:find("no spell or swing", 1, true) and K.misses[1].corpseTag == false,
			"and the miss says so: " .. tostring(K.misses[1].why))
		-- a death not of your target is not kept as a miss
		local kept = #K.misses
		units.target = nil
		units.mouseover = rabbit("S9")
		K.Scan(t0 + 60)
		units.mouseover.dead = true
		K.Scan(t0 + 60.2)
		units.mouseover = nil
		check(#K.misses == kept, "somebody else's fight is not a miss of yours")

		units.target = nil
		K.onKill, K.castAt, K.swungAt = wasKill, nil, nil
	end

	-- WHICH LOOK (Josh 2026-10-03: "male/female icons to switch between
	-- male/female models (if they exist)"): a man and a woman of one enemy,
	-- learnt from the units met, each once, and kept on its page
	do
		local function convert(tag)
			return "Creature-0-1-2-3-1506-" .. tag
		end
		local looksOf = { [convert("M1")] = 3021, [convert("M2")] = 3023, [convert("F1")] = 3022 }
		local sexOf = { M1 = 2, M2 = 2, M3 = 2, F1 = 3, W1 = 1 }
		local shown = 0
		local wasFrame = _G.CreateFrame
		-- the hidden model the look is read from: shown a unit, it says its look
		_G.CreateFrame = function(kind, ...)
			if kind ~= "PlayerModel" then
				return wasFrame(kind, ...)
			end
			local m = {}
			for _, k in ipairs({ "SetSize", "SetPoint", "SetAlpha", "ClearModel" }) do
				m[k] = function() end
			end
			m.SetUnit = function(self, u)
				self.unit = u
				shown = shown + 1
			end
			m.GetDisplayInfo = function(self)
				local u = units[self.unit]
				return u and looksOf[u.guid] or 0
			end
			return m
		end
		_G.UnitSex = function(t)
			local u = units[t]
			return u and sexOf[u.guid:match("%-(%w+)$")] or nil
		end
		K.KnowsLook = J.HasLook
		K.onKill = function(info)
			J.Kill(info, T + 600)
		end
		_G.UnitTokenFromGUID = function() return nil end
		_G.GetNumLootItems = function() return 1 end
		local looted
		_G.GetLootSourceInfo = function() return looted, 1 end
		local function meet(tag, at)
			units.target = enemy(convert(tag), "Scarlet Convert")
			K.Scan(at)
			return K.watch[convert(tag)]
		end
		local function loot(tag, at)
			looted = convert(tag)
			units.target = nil
			K.Loot(at)
		end

		local w = meet("M1", T + 50)
		check(w.sex == 2 and w.look == 3021 and shown == 1, "a man met is learnt as one, his look read from a hidden model")
		w = meet("M2", T + 51)
		check(w.look == 3021 and shown == 1, "the next man of that enemy takes that look, and no model is shown")
		loot("M1", T + 60)
		local page = J.Store().enemies[1506]
		check(page and page.looks and page.looks[2] == 3021 and J.Looks(page) == nil,
			"killed, his look is on the page; one look is not a pair")
		w = meet("F1", T + 70)
		check(w.sex == 3 and w.look == 3022 and shown == 2, "a woman of the same enemy is learnt as one")
		loot("F1", T + 80)
		check(J.Looks(page) and page.looks[3] == 3022, "and with her, the page has both")
		-- a look the journal has is not read again, in a session that never saw it
		J.Store().enemies[1507] = { name = "Scarlet Initiate", looks = { [2] = 5000 } }
		units.target = enemy("Creature-0-1-2-3-1507-M3", "Scarlet Initiate")
		K.Scan(T + 90)
		check(K.watch["Creature-0-1-2-3-1507-M3"].look == false and shown == 2, "a look already on file is not read again")
		-- a creature with no sex to show is never shown to the model
		units.target = enemy("Creature-0-1-2-3-1508-W1", "Rotting Ghoul")
		K.Scan(T + 91)
		check(K.watch["Creature-0-1-2-3-1508-W1"].sex == false and shown == 2, "a creature that is neither is left alone")
		-- A MODEL'S FILE SAYS ITS SEX (Josh 2026-10-03): by SexData.lua, a
		-- man's 2 and a woman's 3, nothing for a wolf
		local hadSexes = BT.ExpeditionSexes
		BT.ExpeditionSexes = { [119940] = 2, [119563] = 3 }
		check(J.SexOfFile(119940) == 2 and J.SexOfFile(119563) == 3 and J.SexOfFile(123388) == nil
			and J.SexOfFile(nil) == nil, "a model file is a man's, a woman's, or neither")
		BT.ExpeditionSexes = hadSexes
		-- a look seen with no id is kept as seen, and an id put in its place;
		-- the first id stays
		local seen = {}
		check(J.AddLook(seen, 2, nil) and seen.looks[2] == true, "a look seen with no id is kept as seen")
		check(not J.AddLook(seen, 2, 3021) and seen.looks[2] == 3021, "its id goes in its place, and is no news")
		check(not J.AddLook(seen, 2, 3099) and seen.looks[2] == 3021, "the first id stays")
		check(not J.AddLook(seen, 1, 7) and seen.looks[1] == nil, "a creature that is neither has no look to keep")
		-- two pages made one keep both looks
		local book = J.Store()
		book.enemies[1600] = { name = "Defias Pillager", kind = "Humanoid", looks = { [3] = 61 } }
		book.enemies[1601] = { name = "Defias Pillager", kind = "Humanoid", looks = { [2] = 60 } }
		J.MergeSame()
		check(J.Looks(book.enemies[1600]) and book.enemies[1600].looks[2] == 60, "two pages made one keep both looks")
		for _, npc in ipairs({ 1506, 1507, 1508, 1600 }) do
			book.enemies[npc] = nil
		end
		_G.CreateFrame, _G.UnitSex, K.KnowsLook = wasFrame, nil, nil
		units.target = nil
	end
	for _, g in ipairs({ "GetTime", "UnitExists", "UnitGUID", "UnitName", "UnitCreatureType", "UnitClassification",
		"UnitLevel", "UnitPlayerControlled", "UnitIsDead", "UnitIsTapDenied", "UnitThreatSituation",
		"UnitAffectingCombat", "GetNumLootItems", "GetLootSourceInfo", "UnitTokenFromGUID", "GetUnitName" }) do
		_G[g] = nil
	end
end

-- ONE REALM, AND WHICH SIDE (Josh 2026-09-30). A version read the realm
-- number in a GUID, and the game's other spelling of this realm, as other
-- realms, and filed nearly everyone under "Name@ClassicBetaPvE": "there is
-- only a single realm per ruleset". Its rows fold back, and the faction it
-- began keeping stays.
do
	local P = BT.Pack
	-- (a packed time is from 2026 on: anything older stays a table)
	local T = 1790000000
	-- A SURNAME IS NOT A REALM (Josh 2026-09-30): the game began handing back
	-- "Scotty", "Forever" for Scotty Forever
	check(U.Key("Scotty Forever", "Forever") == "Scotty Forever", "a surname in the realm's place keys as home")
	local hadGUN, hadUFN = _G.GetUnitName, _G.UnitFullName
	_G.GetUnitName = function() return "Scotty Forever" end
	_G.UnitFullName = function() return "Scotty", "Forever" end
	local fn, fr = U.UnitFullName("target")
	check(fn == "Scotty Forever" and fr == nil, "and a unit whose realm is its surname has none")
	-- a secret name is no answer, and is never compared (Josh 2026-11-09)
	_G.GetUnitName = function() return Strict.Secret("Febbys Stormseeker") end
	_G.UnitFullName = function() return "Febbys", Strict.Secret("Forever") end
	local okS, sn, sr = pcall(U.UnitFullName, "target")
	check(okS and sn == "Febbys" and sr == nil, "a secret name or realm from the client is passed over")
	_G.UnitFullName = function() return Strict.Secret("Febbys") end
	okS, sn = pcall(U.UnitFullName, "target")
	check(okS and sn == nil, "and with only secret names, there is no name")
	_G.GetUnitName, _G.UnitFullName = hadGUN, hadUFN

	-- what the split left in a saved file: rows and people under a realm
	-- name it had written down, and the list of those names
	_G.BeebModDB = { schema = 14, settings = {}, servers = { ["4620"] = "Whitemane", ["4618"] = "Elsewhere" },
		realms = { ["Whitemane|Alliance"] = { players = {
			["Erisa Moonblade@Elsewhere"] = { name = "Erisa Moonblade", realm = "Elsewhere", class = "DRUID",
				first = T, last = T, seen = 2 },
			["Hanz Cout@Elsewhere"] = { name = "Hanz Cout", realm = "Elsewhere", class = "PALADIN", level = 18, first = T, last = T, seen = 1 },
			["Hanz Cout"] = { name = "Hanz Cout", realm = "Whitemane", class = "PALADIN", level = 12, first = T - 60, last = T - 60, seen = 3 },
			["Scotty Forever@Forever"] = { name = "Scotty Forever", realm = "Forever", class = "MAGE", first = T, last = T, seen = 1 },
			["Scotty Forever"] = { name = "Scotty Forever", realm = "Whitemane", race = "Human", first = T - 60, last = T - 60, seen = 2 },
		}, stats = { sightings = 0 } } },
		ledger = { realms = { ["Whitemane|Alliance"] = { people = {
			["Rend Mcgoon@Elsewhere"] = { name = "Rend Mcgoon", realm = "Elsewhere", note = "owes me 5g", grouped = 1 },
			["Rend Mcgoon"] = { name = "Rend Mcgoon", grouped = 2, tags = { friend = true } },
		} } } } }
	_G.BeebModKeep, _G.BeebModChar = nil, nil
	BT.boot = nil
	local db = BT.Bind("Whitemane", "Alliance")
	local players = DB.Players(db)
	check(players["Erisa Moonblade"] and not players["Erisa Moonblade@Elsewhere"], "a row the split moved comes home")
	check(not players["Hanz Cout@Elsewhere"] and DB.Get(db, "Hanz Cout").level == 18 and DB.Get(db, "Hanz Cout").seen == 4,
		"two rows of one character become one")
	local scotty = DB.Get(db, "Scotty Forever")
	check(not players["Scotty Forever@Forever"] and scotty.class == "MAGE" and scotty.race == "Human" and scotty.seen == 3,
		"a row filed under its own surname comes home, into the row already there")
	check(BeebModDB.servers == nil, "and the list of names it kept is gone")
	local rend = N.People()["Rend Mcgoon"]
	check(rend and not N.People()["Rend Mcgoon@Elsewhere"] and rend.note == "owes me 5g" and rend.grouped == 3
		and rend.tags.friend, "a Ledger row comes home too: the note kept, the groups added, the tags joined")
	local n = DB.Count(db)
	local stray = 0
	for key in pairs(players) do
		if key:find("@", 1, true) then stray = stray + 1 end
	end
	check(n == 3 and stray == 0, "one book, no realm in any key: " .. n .. " rows, " .. stray .. " with a realm")

	-- THE FACTION, packed in the flags: no letter more
	local row = P.Pack(db, "Side Kick", { name = "Side Kick", realm = "Whitemane", race = "Orc", faction = "Horde",
		last = T, first = T, seen = 1, vouch = true })
	check(#row == P.HEAD and P.Unpack(db, "Side Kick", row).faction == "Horde" and P.Unpack(db, "Side Kick", row).vouch,
		"a faction is packed with the flags, and the row is no longer")
	check(P.Unpack(db, "Side Kick", P.WithFaction(row, "Alliance")).faction == "Alliance", "and can be written in alone")
	-- the rows already on file, from the race; a Skyborne waits for a sighting
	local back = { players = {} }
	back.players["Old Orc"] = P.Pack(back, "Old Orc", { name = "Old Orc", race = "Orc", last = T, first = T, seen = 1 })
	back.players["Old Sky"] = P.Pack(back, "Old Sky", { name = "Old Sky", race = "Skyborne", last = T, first = T, seen = 1 })
	back.players["Old Gnome"] = { name = "Old Gnome", race = "Gnome" }
	check(DB.BackfillFaction(back) == 2, "two of the three are settled by their race")
	check(P.Faction(back.players["Old Orc"]) == "Horde" and back.players["Old Gnome"].faction == "Alliance"
		and P.Faction(back.players["Old Sky"]) == nil, "the Orc Horde, the Gnome Alliance, the Skyborne unknown")

	check(U.Commas(26210) == "26,210" and U.Commas(999) == "999" and U.Commas(1234567) == "1,234,567",
		"big numbers have commas")

	-- the realm as a player calls it (Josh 2026-11-05)
	check(U.RealmLabel("CAMWOWUS2Realm1PvE") == "Forever PvE"
		and U.RealmLabel("CAMWOWUS2Realm1PVP") == "Forever PvP"
		and U.RealmLabel("CAMWOWUS2Realm3Hardcore") == "Forever Hardcore",
		"a server's name for a realm reads as its ruleset")
	check(U.RealmLabel("Whitemane") == "Whitemane" and U.RealmLabel("Classic Beta PvE 2") == "Classic Beta PvE 2"
		and U.RealmLabel(nil) == nil, "a realm with a real name keeps it")
end

-- ONE BOOK FOR BOTH SIDES, AND A CENSUS BY SIDE AND SEX (Josh 2026-09-30:
-- "combine the alliance and horde books, and add alliance/horde/all faction
-- filters", "We should also add a gender filter as part of this")
do
	local T = 1790000000
	local function row(name, race, extra)
		local r = { name = name, realm = "Whitemane", race = race, first = T, last = T, seen = 1 }
		for k, v in pairs(extra or {}) do r[k] = v end
		return r
	end
	_G.BeebModDB = { schema = BT.SCHEMA, settings = {}, realms = {
		["Whitemane|Alliance"] = { players = {
			["Ally Gnome"] = row("Ally Gnome", "Gnome", { sex = 3 }),
			["Sky Ally"] = row("Sky Ally", "Skyborne"),
			["Both Sides"] = row("Both Sides", "Human", { seen = 2 }),
		}, stats = { sightings = 3 } },
		["Whitemane|Horde"] = { players = {
			["Sky Horde"] = row("Sky Horde", "Skyborne", { sex = 2 }),
			["Both Sides"] = row("Both Sides", "Human", { first = T - 60 }),
		}, stats = { sightings = 2 } },
		["Faerlina|Horde"] = { players = { ["Far Orc"] = row("Far Orc", "Orc") } },
	}, ledger = { moved = 1, realms = {
		["Whitemane|Alliance"] = { people = { ["Both Sides"] = { name = "Both Sides", note = "ally note" } } },
		["Whitemane|Horde"] = { people = { ["Both Sides"] = { name = "Both Sides", grouped = 1 },
			["Sky Horde"] = { name = "Sky Horde", note = "horde note" } } },
	} } }
	_G.BeebModKeep, _G.BeebModChar = nil, nil
	BT.boot = nil
	local db = BT.Bind("Whitemane", "Horde")
	check(BT.scope.key == "Whitemane|All" and BT.scope.faction == "Horde",
		"one book for the realm, and your own side still known")
	check(BeebModDB.realms["Whitemane|Alliance"] == nil and BeebModDB.realms["Whitemane|Horde"] == nil
		and BeebModDB.realms["Faerlina|Horde"] ~= nil, "the realm's two books are one; another realm's is its own")
	check(DB.Count(db) == 4 and db.stats.sightings == 5, "every character of both, and both counts of sightings")
	check(DB.Get(db, "Sky Ally").faction == "Alliance" and DB.Get(db, "Sky Horde").faction == "Horde",
		"a Skyborne takes the side of the book it was in")
	local both = DB.Get(db, "Both Sides")
	check(both.faction == "Alliance" and both.seen == 3 and both.first == T - 60,
		"a race says the side first, and one character in both books is one row")
	check(N.Get("Both Sides").note == "ally note" and N.Get("Both Sides").grouped == 1
		and N.Get("Sky Horde").note == "horde note", "and the Ledger's two books are one, nothing lost")
	check(N.People("Whitemane|Alliance") == N.People(), "a key that names a side is the realm's one book")
	-- the census, by side and by sex, from tables and then from strings
	local function counts()
		local now = T + 60
		return BT.Stats.Census(db, now).total, BT.Stats.Census(db, now, { faction = "Alliance" }).total,
			BT.Stats.Census(db, now, { faction = "Horde" }).total, BT.Stats.Census(db, now, { sex = 3 }).total,
			BT.Stats.Census(db, now, { sex = 2, faction = "Horde" }).total
	end
	local all, ally, horde, women, hordeMen = counts()
	check(all == 4 and ally == 3 and horde == 1 and women == 1 and hordeMen == 1,
		("all, Alliance, Horde, female, Horde male: %d %d %d %d %d"):format(all, ally, horde, women, hordeMen))
	DB.PackAll(db)
	local all2, ally2, horde2, women2, hordeMen2 = counts()
	check(all2 == all and ally2 == ally and horde2 == horde and women2 == women and hordeMen2 == hordeMen,
		"and the same, read straight from the packed book")
end

-- THE LEDGER'S RANKS (Josh 2026-10-04: "achievements for hitting breakpoints
-- on number of characters scanned, number of tags given, number of notes";
-- the Ravenholdt Ledger since 2026-10-05). The canvas's sums: 34,172
-- characters, six notes and twelve tags are 460 points, an Informant.
do
	local L = BT.LedgerRanks
	newdb()
	BT.settings.tags = {}
	L.characters = 0
	local p0 = L.Score()
	check(p0 == 0 and L.Rank(p0) == 1 and select(2, L.Rank(p0)) == "Fledgling", "an empty book: a Fledgling, no points")
	check(L.RankBadge(11) == L.BADGES[10] and L.BADGES[10]:find("Art\\Ravenholdt\\rank10", 1, true),
		"ten badges, in Art/Ravenholdt")
	for i = 1, 10 do
		local f = io.open(("Art/Ravenholdt/rank%d.tga"):format(i), "rb")
		check(f ~= nil, ("the badge's file is there: rank%d"):format(i))
		if f then f:close() end
	end
	check(L.QUOTES == nil, "no line from Jorach for each rank (Josh 2026-10-18)")
	-- the book as the canvas had it
	L.characters = 34172
	BT.settings.tags = { { key = "tag3", label = "Healer", color = { 0.45, 0.75, 0.99 } } }
	local people = N.People()
	local tags = { { "good" }, { "good" }, { "good", "tag3" }, { "good", "tag3" }, { "good", "tag3" }, { "good", "bad" },
		{ "bad" }, { "troll" } }
	for i, list in ipairs(tags) do
		local p = { name = "Spy " .. i, tags = {} }
		for _, t in ipairs(list) do p.tags[t] = true end
		if i <= 6 then p.note = "seen" end
		people["Spy " .. i] = p
	end
	local points, count, c, characters, entries = L.Points()
	check(c.notes == 6 and c.tags == 12 and c.mixed == 3 and c.own, "six notes, twelve tags, all three kinds and one of yours")
	check(characters == 341 and entries == 24, ("a point a hundred characters, two a note, one a tag: %d, %d")
		:format(characters, entries))
	check(points == 460 and count == 11 and select(2, L.Rank(points)) == "Informant",
		("460 points from 11 commendations, an Informant: %d from %d"):format(points, count))
	-- THE FIRST LOOK IS QUIET: what the book already has is written down,
	-- with no date, and nothing is said about it
	local news, up = L.Check(1000)
	check(#news == 0 and up == nil and L.EarnedAt("characters:100") == 0 and L.EarnedAt("notes:10") == nil,
		"the first look writes down what is there, without a date and without a word")
	-- four more notes: Fine Print, dated, and no new rank
	for i = 1, 4 do people["Spy Extra " .. i] = { name = "Spy Extra " .. i, note = "seen" } end
	news, up = L.Check(2000)
	check(#news == 1 and news[1].title == "Fine Print" and L.EarnedAt("notes:10") == 2000 and up == nil,
		"ten notes is Fine Print, dated when it came")
	-- fifty thousand characters: Nobody Slips By, and a Shadow
	L.characters = 50000
	news, up = L.Check(3000)
	check(#news == 1 and news[1].title == "Nobody Slips By" and up == 5,
		("fifty thousand is Nobody Slips By, and a new rank: %s"):format(tostring(up)))
	news, up = L.Check(4000)
	check(#news == 0 and up == nil, "and said once")
	-- a new character in the census's book is one more counted
	local before = L.characters
	DB.Note(BT.db, "Newcomer Face", nil, { class = "MAGE" })
	check(L.characters == before + 1, "a new character recorded is one more counted")
	-- the commendations' words
	local byId = {}
	for _, a in ipairs(L.List(c)) do byId[a.id] = a end
	check(byId["characters:125000"].text == "Record 125,000 characters" and byId["notes:1"].text == "Write a note on a character"
		and byId["tags:own"].title == "Code Name", "each says what it takes, in plain words")
	-- UNDER THE BOOK'S SIZE (2026-10-17, audit): a book cut to its size at
	-- login keeps every characters commendation it reached
	local most = 0
	for _, a in ipairs(L.List(c)) do
		if a.group == "characters" then most = math.max(most, a.need) end
	end
	check(byId["characters:125000"].title == "Eyes Everywhere" and most < BT.SETTINGS.bookCap,
		("the last characters commendation is under the default size limit (%d)"):format(most))
end

-- SEVERAL AT ONCE ARE ONE NOTICE (Josh 2026-10-05: "I worry about
-- achievements being too spammy")
do
	local Nt = BT.Notice
	local one = Nt.Merge({ { name = "First Pages", kind = "commendation", points = 5 } })
	check(one.name == "First Pages", "one notice is itself")
	local open = function() end
	local three = Nt.Merge({ { name = "A", kind = "commendation", points = 5, onClick = open },
		{ name = "B", kind = "commendation", points = 10 }, { name = "C", kind = "commendation", points = 20 } })
	check(three.name == "3 commendations" and three.points == 35 and three.onClick == open,
		"three commendations are one, with all their points, opening the first")
	local mixed = Nt.Merge({ { kind = "mastery", points = 2 }, { kind = "commendation", points = 5 } })
	check(mixed.name == "2 earned" and mixed.points == 7, "of two kinds, they are said as earned")
	local four = Nt.Merge({ three, { name = "D", kind = "commendation", points = 5 } })
	check(four.name == "4 commendations" and four.points == 40, "and three waiting with one more are four: " .. four.name)
end

-- A PLAYER'S COPY HAS NO TESTING PAGE (Josh 2026-10-05: "is there a way to
-- disable it in production builds so normal users don't see it?"). What the
-- BigWigs packager does to a @debug@ block in a Lua file, done here to
-- Core/Init.lua: the block becomes a comment, and BT.DEV stays false.
do
	local file = assert(io.open("Core/Init.lua", "rb"))
	local src = file:read("a")
	file:close()
	check(src:find("%-%-@debug@") and src:find("%-%-@end%-debug@"), "Core/Init.lua marks its debug lines for the packager")
	local packaged = src:gsub("%-%-@debug@", "--[===[@debug@"):gsub("%-%-@end%-debug@", "--@end-debug@]===]")
	local fresh, plain = {}, {}
	assert(load(packaged, "@Core/Init.lua (packaged)"))("BeebMod", fresh)
	check(fresh.DEV == false, "a packaged copy is not a copy to work on")
	assert(load(src, "@Core/Init.lua"))("BeebMod", plain)
	check(plain.DEV == true, "this folder, run as it is, is one")
	-- THE CLIENT'S OWN NAME FOR IT (2026-10-17, audit): the version comes
	-- from C_AddOns when there is no old global
	local wasMeta, wasAddOns = _G.GetAddOnMetadata, _G.C_AddOns
	_G.GetAddOnMetadata = nil
	_G.C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and "9.9.9-beta.1" or nil end }
	local versioned = {}
	assert(load(src, "@Core/Init.lua"))("BeebMod", versioned)
	_G.GetAddOnMetadata, _G.C_AddOns = wasMeta, wasAddOns
	check(versioned.VERSION == "9.9.9-beta.1", "the version is read with C_AddOns: " .. tostring(versioned.VERSION))
	check(select(2, src:gsub('GetAddOnMetadata%(ADDON, "Version"%) or "[^"]*"', "")) == 1,
		"and the line the release script rewrites is there once")
end

-- WHAT WAS CAUGHT (2026-10-17, audit): the last check. Every error the addon
-- wrote to its log here, except the ones a test makes on purpose, by exact
-- message; one listed that nothing made any more fails too.
do
	-- a file holding both a setting's old name and its new one (test 9)
	local ON_PURPOSE = {}
	for _, msg in ipairs({
		"Rename: settings.modules holds both bagspace and bags. Kept bags; bagspace is left as it was.",
		"Rename: settings.modules holds both tips and tooltips. Kept tooltips; tips is left as it was.",
		"Rename: settings.order holds both tips and tooltips. Kept tooltips; tips is left as it was.",
		"Rename: settings.features holds both frames and unitframes. Kept unitframes; frames is left as it was.",
		"Rename: settings holds both tips and tooltips. Kept tooltips; tips is left as it was.",
		"Rename: BeebModDB holds both menuDump and gamemenuDump. Kept gamemenuDump; menuDump is left as it was.",
	}) do
		ON_PURPOSE[msg] = true
	end
	local unexpected, seen = {}, {}
	for _, msg in ipairs(caught) do
		if ON_PURPOSE[msg] then
			seen[msg] = true
		else
			unexpected[#unexpected + 1] = msg
		end
	end
	local stale = {}
	for msg in pairs(ON_PURPOSE) do
		if not seen[msg] then
			stale[#stale + 1] = msg
		end
	end
	check(#unexpected == 0, "the addon caught no error but those the tests make on purpose"
		.. (#unexpected > 0 and (":\n     " .. table.concat(unexpected, "\n     ")) or ""))
	check(#stale == 0, "and each made on purpose was made" .. (#stale > 0 and (": " .. table.concat(stale, " | ")) or ""))
end

-- THE BOSS NOTES (Josh 2026-11-06): every line a known role or skill, and
-- written the way the rest of BeebMod is (docs/writing-style.md). Each
-- dungeon is keyed the way the quest log and the instance are matched.
do
	local notesBT = {}
	assert(loadfile("Modules/Encounter/Data.lua"))("BeebMod", notesBT)
	assert(loadfile("Modules/Encounter/Classes.lua"))("BeebMod", notesBT)
	local E, all = notesBT.Encounter, notesBT.EncounterNotes
	local function key(name)
		local k = name:lower():gsub("^the%s+", ""):gsub("[^%w]", "")
		return k
	end
	local bad, lines, dungeons = {}, 0, 0
	for k, d in pairs(all) do
		dungeons = dungeons + 1
		if type(d.name) ~= "string" or key(d.name) ~= k then
			bad[#bad + 1] = ("%s is keyed apart from its name %s"):format(k, tostring(d.name))
		end
		if type(d.bosses) ~= "table" or #d.bosses == 0 then
			bad[#bad + 1] = k .. " has no bosses"
		end
		for _, b in ipairs(d.bosses or {}) do
			if type(b.name) ~= "string" or type(b.lines) ~= "table" or #b.lines == 0 then
				bad[#bad + 1] = ("%s: a boss with no name or no lines (%s)"):format(k, tostring(b.name))
			end
			for _, id in ipairs(b.npc or {}) do
				if type(id) ~= "number" then
					bad[#bad + 1] = ("%s: %s has an npc id that is not a number"):format(k, tostring(b.name))
				end
			end
			for _, l in ipairs(b.lines or {}) do
				lines = lines + 1
				local t = l[1]
				local where = ("%s, %s: %s"):format(k, tostring(b.name), tostring(t))
				if type(t) ~= "string" or not t:find("%.$") then
					bad[#bad + 1] = where .. " (a full sentence, with its full stop)"
				elseif #t > 140 then
					bad[#bad + 1] = where .. " (too long for the dock)"
				end
				if l.role and l.need then
					bad[#bad + 1] = where .. " (a role or a skill, not both)"
				end
				if l.role and not E.ROLES[l.role] then
					bad[#bad + 1] = where .. " (no role called " .. tostring(l.role) .. ")"
				end
				if l.need and not E.SKILLS[l.need] then
					bad[#bad + 1] = where .. " (no skill called " .. tostring(l.need) .. ")"
				end
				if type(t) == "string" then
					-- (a spell named with a colon, "Shadow Word: Pain", is a name, not a reveal)
					local plainT = t:lower():gsub("shadow word: ", "shadow word ")
					for _, smudge in ipairs({ ", and ", " — ", " - ", "!", ": ", "?", "simply", "just " }) do
						if plainT:find(smudge, 1, true) then
							bad[#bad + 1] = ("%s (dirty glass: %q)"):format(where, smudge)
						end
					end
				end
			end
		end
	end
	check(#bad == 0 and dungeons > 0 and lines > 0,
		("every boss note is a known role or skill, in plain words (%d dungeons, %d lines)"):format(dungeons, lines)
			.. (#bad > 0 and (":\n     " .. table.concat(bad, "\n     ")) or ""))
end

-- the Upgrades module's math, against what the game itself reported
-- (tests/upgrades.lua)
print("")
failures = failures + assert(loadfile("tests/upgrades.lua"))("from run.lua")

-- the gold farming sum, and the data it runs on (tests/farm.lua)
print("")
failures = failures + assert(loadfile("tests/farm.lua"))("from run.lua")

print("")
if failures == 0 then
	print("ALL TESTS PASSED")
else
	print(failures .. " FAILURES")
	os.exit(1)
end

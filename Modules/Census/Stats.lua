-- What the book adds up to (Josh 2026-09-18). Pure Lua, so the headless tests
-- can check the arithmetic.
--
-- No SPEC here, and there cannot be: this game has no API that tells you a
-- stranger's talents, and inspecting needs them targeted and in range. Your
-- own tags stand in - they are the roles you actually care about.
local _, BT = ...
local CreateFrame, C_Timer = BT.Cpu.For("Modules/Census/Stats.lua")

-- Chat hands over a name and nothing else, so a large part of any book has no
-- class, race or level. Hiding that would make every chart a lie about its own
-- sample. So: the CLASS chart carries "Unknown" as a row of its own, because
-- "how much of the realm have I actually identified" is worth seeing; the race
-- and level charts leave those characters out and say how many they left out,
-- because an "unknown" bar in both would be the same people counted twice and
-- would drown the data we do have (Josh 2026-09-18).

local U, DB = BT.Util, BT.DB
local S = {}
BT.Stats = S

S.UNKNOWN = "__unknown"
-- a guild of "" is a character we have seen with no guild, which is not the
-- same as one we have never seen a guild line for (nil, UNKNOWN)
S.UNGUILDED = "__unguilded"
-- the rest of a long chart, summed into one row so its percentages still add up
S.OTHER = "__other"
-- SIXTY IS ITS OWN BAND (Josh 2026-09-19). "51-60" answers the wrong question:
-- what a raid leader wants to know is how many are DONE levelling, and a 54 is
-- not that. So the last stretch splits, and 60 stands alone.
S.BANDS = {
	{ min = 1,  max = 10, key = "1-10" },
	{ min = 11, max = 20, key = "11-20" },
	{ min = 21, max = 30, key = "21-30" },
	{ min = 31, max = 40, key = "31-40" },
	{ min = 41, max = 50, key = "41-50" },
	{ min = 51, max = 59, key = "51-59" },
	{ min = 60, max = 60, key = "60" },
}
S.AGE_BUCKETS = {
	{ key = "today", within = 86400 },
	{ key = "this week", within = 7 * 86400 },
	{ key = "this month", within = 30 * 86400 },
	{ key = "older", within = math.huge },
}

-- SEEN WITHIN (Josh 2026-09-24). A book kept for weeks remembers everyone who
-- ever passed through; "who plays here NOW" is the characters seen lately. The
-- window narrows every chart to one of these, and nil is the whole book.
--
-- DOWN TO THE HOUR (Josh 2026-11-12: "add more options? Month, Week, Day, 12h,
-- 6h, 3h, 1h"), the longest first, as a dropdown lists them. `as` is how a
-- sentence or a chip says it: "seen today", "Nobody was seen in the past hour."
S.SEEN = {
	{ key = "all",   label = "All" },
	{ key = "month", label = "Month",    within = 30 * 86400, as = "seen this month" },
	{ key = "week",  label = "Week",     within = 7 * 86400,  as = "seen this week" },
	{ key = "today", label = "Day",      within = 86400,      as = "seen today" },
	{ key = "h12",   label = "12 hours", within = 12 * 3600,  as = "seen in the past 12 hours" },
	{ key = "h6",    label = "6 hours",  within = 6 * 3600,   as = "seen in the past 6 hours" },
	{ key = "h3",    label = "3 hours",  within = 3 * 3600,   as = "seen in the past 3 hours" },
	{ key = "h1",    label = "1 hour",   within = 3600,       as = "seen in the past hour" },
}
local seenWithin = {}
S.SEEN_AS = {}
for _, s in ipairs(S.SEEN) do
	seenWithin[s.key] = s.within
	S.SEEN_AS[s.key] = s.as
end

-- Guild and zone are long charts - a realm has hundreds of guilds - so each
-- shows its largest and sums the rest into one row.
S.TOP = 10

local function sorted(counts)
	local rows = {}
	for key, n in pairs(counts) do
		rows[#rows + 1] = { key = key, n = n }
	end
	table.sort(rows, function(a, b)
		if a.n ~= b.n then
			return a.n > b.n
		end
		return a.key < b.key
	end)
	return rows
end

-- Which band a level falls in, or nil for a character we have never seen.
-- (Looked up rather than searched for the whole levels: the census asks for
-- every character in the book each time it is drawn - Josh 2026-09-24.)
local bandAt = {}
for _, b in ipairs(S.BANDS) do
	for level = b.min, b.max do
		bandAt[level] = b.key
	end
end

function S.BandOf(level)
	if type(level) ~= "number" then
		return nil
	end
	local key = bandAt[level]
	if key then
		return key
	end
	for _, b in ipairs(S.BANDS) do
		if level >= b.min and level <= b.max then
			return b.key
		end
	end
	return nil
end

-- Every chart the window can draw, plus how old the book is.
--
-- `bands` is a set of band keys to count, or nil for all of them. It filters
-- the class, race and tag charts - who you are looking at - but never the
-- LEVEL chart, which is a chart OF the bands and would be nonsense filtered by
-- itself; there the selection is a highlight (Josh 2026-09-19). A character
-- with no level on file cannot be in a band, so a filter excludes them and the
-- footer says how many.
--
-- IN THREE STEPS (Josh 2026-09-24): a tally is begun, every character is
-- counted into it, and it is finished into the charts. S.Census does all of
-- it at once; S.CensusJob does the counting a slice at a time, so the window
-- open in a city never spends one frame on fourteen thousand characters.
--
-- THE FILTER (Josh 2026-09-24) is a table, every part of it optional:
--   bands   the brackets above
--   seen    a key of S.SEEN: only characters seen that recently count at all
--   pick    { mode = "class", key = "HUNTER" } - a bar clicked in the window.
--           Every OTHER chart counts only the characters it picks; its own
--           chart still counts everybody, with the bar lit, so you can see
--           what you picked from and pick again.

-- The key a character is filed under on each chart that can be picked from.
local function guildKey(p)
	local g = p.guild
	if g == nil then
		return S.UNKNOWN
	end
	return g == "" and S.UNGUILDED or g
end

local keyOf = {
	class = function(p) return p.class or S.UNKNOWN end,
	race = function(p) return p.race or S.UNKNOWN end,
	guild = guildKey,
	zone = function(p) return p.zone or S.UNKNOWN end,
}
S.PICKABLE = { class = true, race = true, guild = true, zone = true, tag = true }

local function picks(pick, p, tags)
	if pick.mode == "tag" then
		return tags ~= nil and tags[pick.key] ~= nil
	end
	local of = keyOf[pick.mode]
	return of ~= nil and of(p) == pick.key
end

local function begin(now, filter, db)
	filter = filter or {}
	local bands = filter.bands
	local filtering = false
	if bands then
		for _ in pairs(bands) do
			filtering = true
			break
		end
	end
	local pick = filter.pick
	if pick and not (S.PICKABLE[pick.mode] and pick.key ~= nil) then
		pick = nil
	end
	local t = {
		now = now, bands = bands, filtering = filtering,
		seen = seenWithin[filter.seen] and filter.seen or nil,
		within = seenWithin[filter.seen], pick = pick,
		-- FACTION AND SEX (Josh 2026-09-30: "add alliance/horde/all faction
		-- filters", "We should also add a gender filter"): like Seen, a
		-- character of the other one is on no chart at all, and one whose side
		-- or sex is not on file yet only counts under All
		faction = (filter.faction == "Alliance" or filter.faction == "Horde") and filter.faction or nil,
		sex = (filter.sex == 2 or filter.sex == 3) and filter.sex or nil,
		class = {}, race = {}, band = {}, tag = {}, guild = {}, zone = {},
		-- how many have an age, their sum, and how many at each step of the
		-- age line (S.AgeStep)
		ageN = 0, ageSum = 0, ageSteps = {}, ageBuckets = {},
		-- book: every character; total: those seen recently enough; matched:
		-- those of them the pick picks (all of them with no pick)
		book = 0, total = 0, matched = 0, mine = 0,
		-- the tiles over the charts (Josh 2026-09-30, the census redesign):
		-- seen today, of the whole book; everyone every filter keeps; and the
		-- side and sex splits, each of everyone the OTHER filters keep
		today = 0, shown = 0, sides = {}, sexes = {},
		unknownClass = 0, unknownLevel = 0, unknownRace = 0,
		unknownGuild = 0, unknownZone = 0,
		-- PVP RANKS (Josh 2026-11-25: "Can we add a pvp graph?"): how many at
		-- each rank, 1 to 14, of the characters whose rank BeebMod has learned
		-- (Modules/PvP/PvP.lua, M.RankCodes). The rest are `unknownRank`.
		rank = {}, unknownRank = 0,
		-- characters carrying at least one tag: the tag chart's rows count
		-- marks, and a character with three tags is one character
		tagged = 0,
		-- the Ledger's people, looked up once for the whole count
		people = BT.Notes and BT.Notes.People and BT.Notes.People() or nil,
	}
	for _, b in ipairs(S.AGE_BUCKETS) do
		t.ageBuckets[b.key] = 0
	end
	local pvp = db and BT.GetModule and BT.GetModule("pvp")
	if pvp and pvp.RankCodes then
		local ok, ranks = pcall(pvp.RankCodes, db)
		t.ranks = ok and ranks or nil
	end
	return t
end

-- ONE CHARACTER, NOTHING MADE (Josh 2026-09-24, /bt cpu: the census window's
-- redraw was a 48 ms frame in a city). Fourteen thousand characters each made
-- an empty table to walk their tags when they had none, and searched the
-- bands and the age buckets in order.
local AGE = S.AGE_BUCKETS
-- YOUR TAGS ARE THE LEDGER'S (Josh 2026-09-26): what you wrote on someone is
-- in its own book (Modules/Ledger/Store.lua), looked up by the key; a row an
-- older version wrote on, not moved yet, still carries its own
local function yours(t, key, p)
	local mine = key and t.people and t.people[key]
	if mine then
		-- a row that only says you grouped with them is not one you wrote on
		return BT.Notes.Noted(mine), mine.tags
	end
	return DB.IsMine(p), p.tags
end

local DAY = 86400

-- THE AGE LINE'S STEPS, NOT EVERY AGE (2026-10-17, audit). The median was
-- found by keeping every character's age and sorting them all in the last
-- frame of the count: 150,000 numbers in one frame. The line only says it to
-- the hour under a day and to the day after that, rounded up (S.AgeLine), so
-- each age is counted at its step instead: 1 to 24 hours, then 24 + days.
-- The middle step is the line the middle age would give.
--
-- AND FIVE MINUTES AT A TIME INSIDE THE FIRST HOUR (Josh 2026-11-12: "They
-- all seem to say 'Half were seen in the past hour'"). With Seen at a few
-- hours, most of who it keeps you saw in the last hour, so the line said the
-- same thing whichever you chose. The first hour's steps are twelfths of one.
function S.AgeStep(age)
	if age < 3600 then
		return math.max(1, math.ceil(age / 300)) / 12
	elseif age < DAY then
		return math.ceil(age / 3600)
	end
	return 24 + math.ceil(age / DAY)
end

-- the age at the top of a step: what the line says for anyone in it
local function stepAge(step)
	if step <= 24 then
		return step * 3600
	end
	return (step - 24) * DAY
end

local function count(t, p, key, row)
	t.book = t.book + 1
	local age = t.now - (p.last or t.now)
	if p.last and age < DAY then
		t.today = t.today + 1
	end
	-- not seen lately: on no chart at all (never seen has no age, so it is
	-- as old as the book)
	if t.within and (p.last == nil or age >= t.within) then
		return
	end
	local pick = t.pick
	local isMine, tags = yours(t, key, p)
	local matched = pick == nil or picks(pick, p, tags)
	local myBand = S.BandOf(p.level)
	local bandOK = (not t.filtering) or (myBand ~= nil and t.bands[myBand] == true)
	local sideOK = not t.faction or p.faction == t.faction
	local sexOK = not t.sex or p.sex == t.sex
	-- EACH TILE LEAVES OUT ITS OWN FILTER (Josh 2026-09-30, the census
	-- redesign), as the level chart always has: the faction bar shows both
	-- sides of whoever else is counted, so a click on the other side shows
	-- what it would be before it is made
	if matched and bandOK and sexOK then
		local f = p.faction or S.UNKNOWN
		t.sides[f] = (t.sides[f] or 0) + 1
	end
	if matched and bandOK and sideOK then
		local x = p.sex or 0
		t.sexes[x] = (t.sexes[x] or 0) + 1
	end
	if not (sideOK and sexOK) then
		return
	end
	t.total = t.total + 1
	if matched and bandOK then
		t.shown = t.shown + 1
	end
	-- a chart counts a character the pick picks - or anybody, if the pick
	-- was made on that chart
	local pickMode = pick and pick.mode
	-- the level chart counts everybody the brackets would leave out
	if matched then
		t.matched = t.matched + 1
		if myBand then
			t.band[myBand] = (t.band[myBand] or 0) + 1
		else
			t.unknownLevel = t.unknownLevel + 1
		end
	end
	if not bandOK then
		matched, pickMode = false, nil
	end
	if isMine then
		t.mine = t.mine + 1
	end
	if matched then
		local ranks, r = t.ranks, nil
		if ranks then
			if type(row) == "string" then
				r = ranks.code[string.sub(row, 25, 31)]
			elseif type(row) == "table" and row.guid then
				r = ranks.guid[row.guid]
			end
		end
		if r then
			t.rank[r] = (t.rank[r] or 0) + 1
		else
			t.unknownRank = t.unknownRank + 1
		end
	end
	if matched or pickMode == "class" then
		local c = p.class
		if c then
			t.class[c] = (t.class[c] or 0) + 1
		else
			t.unknownClass = t.unknownClass + 1
		end
	end
	if matched or pickMode == "race" then
		local r = p.race
		if r then
			t.race[r] = (t.race[r] or 0) + 1
		else
			t.unknownRace = t.unknownRace + 1
		end
	end
	if matched or pickMode == "guild" then
		local g = guildKey(p)
		if g == S.UNKNOWN then
			t.unknownGuild = t.unknownGuild + 1
		else
			t.guild[g] = (t.guild[g] or 0) + 1
		end
	end
	if matched or pickMode == "zone" then
		local z = p.zone
		if z then
			t.zone[z] = (t.zone[z] or 0) + 1
		else
			t.unknownZone = t.unknownZone + 1
		end
	end
	if matched or pickMode == "tag" then
		if tags and next(tags) then
			t.tagged = t.tagged + 1
			for key in pairs(tags) do
				t.tag[key] = (t.tag[key] or 0) + 1
			end
		end
	end
	if pick and not picks(pick, p, tags) then
		return
	end
	t.ageN, t.ageSum = t.ageN + 1, t.ageSum + age
	local step = S.AgeStep(age)
	t.ageSteps[step] = (t.ageSteps[step] or 0) + 1
	for i = 1, #AGE do
		local b = AGE[i]
		if age < b.within then
			t.ageBuckets[b.key] = t.ageBuckets[b.key] + 1
			break
		end
	end
end

-- THE PEOPLE YOU GROUPED WITH, ONE ROW EACH (Josh 2026-11-12: "a new left
-- chart to show all the people the player has grouped with"). Not a count of
-- the book: the Ledger keeps how often you grouped with each person
-- (Modules/Ledger/Groups.lua), on a row with the face they had then. `people`
-- is that book. Each person is read with what the census knows of them where
-- it knows more (their sex, where they were last), and the window's filters
-- apply as they do to a chart: Seen, side, sex, brackets, and a bar picked on
-- another chart. Being in a group with someone is a sighting of them.
-- Most groups first; then the latest; then by name.
local FACE = { "class", "race", "guild", "zone", "level", "faction", "sex" }
function S.Grouped(people, db, now, filter)
	filter = filter or {}
	now = now or U.Now()
	local within = seenWithin[filter.seen]
	local bands = filter.bands
	if bands and next(bands) == nil then
		bands = nil
	end
	local pick = filter.pick
	if pick and not (S.PICKABLE[pick.mode] and pick.key ~= nil) then
		pick = nil
	end
	local faction = (filter.faction == "Alliance" or filter.faction == "Horde") and filter.faction or nil
	local sex = (filter.sex == 2 or filter.sex == 3) and filter.sex or nil
	local rows, face = {}, {}
	for key, m in pairs(people or {}) do
		local n = tonumber(m.grouped)
		if n and n >= 1 then
			local c = db and DB.Get(db, key) or nil
			for _, f in ipairs(FACE) do
				local v = c and c[f]
				if v == nil then
					v = m[f]
				end
				face[f] = v
			end
			local last = math.max(tonumber(c and c.last) or 0, tonumber(m.last) or 0, tonumber(m.groupedAt) or 0)
			local band = S.BandOf(face.level)
			local keep = not (within and (last == 0 or now - last >= within))
				and not (faction and face.faction ~= faction)
				and not (sex and face.sex ~= sex)
				and not (bands and not (band and bands[band] == true))
				and not (pick and not picks(pick, face, m.tags))
			if keep then
				rows[#rows + 1] = { key = key, name = m.name or (c and c.name) or key, n = n, class = face.class,
					level = face.level, at = tonumber(m.groupedAt) or 0, where = m.groupedWhere }
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.n ~= b.n then
			return a.n > b.n
		elseif a.at ~= b.at then
			return a.at > b.at
		end
		return tostring(a.name) < tostring(b.name)
	end)
	return rows
end

-- the largest `top` rows, and everything after them as one OTHER row; the
-- rows kept last (Unguilded) go after that, whatever their size
local function topRows(counts, top, last)
	local rows = sorted(counts)
	local kept, tail = {}, {}
	local other = 0
	for _, r in ipairs(rows) do
		if last and last[r.key] then
			tail[#tail + 1] = r
		elseif #kept < top then
			kept[#kept + 1] = r
		else
			other = other + r.n
		end
	end
	if other > 0 then
		kept[#kept + 1] = { key = S.OTHER, n = other }
	end
	for _, r in ipairs(tail) do
		kept[#kept + 1] = r
	end
	return kept
end

-- the lower middle of the ages, as the top of its step (S.AgeStep)
local function median(t)
	local n = t.ageN
	if n == 0 then
		return nil
	end
	local steps = {}
	for step in pairs(t.ageSteps) do
		steps[#steps + 1] = step
	end
	table.sort(steps)
	local mid, upto = math.floor((n + 1) / 2), 0
	for _, step in ipairs(steps) do
		upto = upto + t.ageSteps[step]
		if upto >= mid then
			return stepAge(step)
		end
	end
end

local function finish(t)
	-- bands sort by level, not by size: a chart of 1-10 .. 51-60 out of order
	-- is unreadable however tall the bars are
	local bands = {}
	for _, b in ipairs(S.BANDS) do
		bands[#bands + 1] = { key = b.key, n = t.band[b.key] or 0 }
	end
	local buckets = {}
	for _, b in ipairs(S.AGE_BUCKETS) do
		buckets[#buckets + 1] = { key = b.key, n = t.ageBuckets[b.key] }
	end
	-- the ranks from the highest down, only those somebody holds
	local rankRows = {}
	for n = 14, 1, -1 do
		if t.rank[n] then
			rankRows[#rankRows + 1] = { key = n, n = t.rank[n] }
		end
	end
	local classRows = sorted(t.class)
	-- last row, whatever its size: it is not a class, it is the gap in the book
	if t.unknownClass > 0 then
		classRows[#classRows + 1] = { key = S.UNKNOWN, n = t.unknownClass }
	end
	return {
		book = t.book,
		total = t.total,
		today = t.today,
		shown = t.shown,
		sides = { Alliance = t.sides.Alliance or 0, Horde = t.sides.Horde or 0, unknown = t.sides[S.UNKNOWN] or 0 },
		sexes = { male = t.sexes[2] or 0, female = t.sexes[3] or 0, unknown = t.sexes[0] or 0 },
		matched = t.matched,
		mine = t.mine,
		filtered = t.filtering,
		seen = t.seen,
		pick = t.pick,
		class = classRows,
		race = sorted(t.race),
		level = bands,
		-- ELEVEN AND THE REST (2026-10-17, audit): there can be 15 tags and
		-- the chart has 12 rows, so the smallest went missing and the shares
		-- shown came up short of 100%
		tag = topRows(t.tag, S.TOP + 1),
		guild = topRows(t.guild, S.TOP, { [S.UNGUILDED] = true }),
		zone = topRows(t.zone, S.TOP + 1),
		pvp = rankRows,
		-- EVERY GUILD, ZONE AND TAG, NOT ONLY THE LARGEST (Josh 2026-11-12, the
		-- charts' search: "all the guilds with olympus in their names"): the
		-- counts as they were tallied, sorted only when somebody searches
		-- (S.AllRows)
		counts = { guild = t.guild, zone = t.zone, tag = t.tag },
		tagged = t.tagged,
		unknown = {
			class = t.unknownClass, level = t.unknownLevel, race = t.unknownRace, tag = 0,
			guild = t.unknownGuild, zone = t.unknownZone, pvp = t.unknownRank,
		},
		age = {
			mean = t.ageN > 0 and (t.ageSum / t.ageN) or nil,
			-- rounded up to the hour, or the day past one
			median = median(t),
			buckets = buckets,
		},
	}
end

-- Every row of a chart, largest first: the long charts' whole lists, which the
-- chart itself cuts to its largest (topRows), and the short charts as drawn.
-- Sorted once for a census and kept on it.
function S.AllRows(census, mode)
	local counts = census.counts and census.counts[mode]
	if not counts then
		return census[mode] or {}
	end
	census.all = census.all or {}
	if not census.all[mode] then
		census.all[mode] = sorted(counts)
	end
	return census.all[mode]
end

-- A CHART THAT SCROLLS (Josh 2026-11-12: "make the other charts scrollable,
-- same as Grouped. Maybe limit to 100 rows?"). The window's Guild and Zone
-- charts are their hundred largest, the rest as one row after them, and No
-- guild last as before; the short charts are themselves. A hundred because a
-- list is read, not because of the cost: the window draws twelve rows
-- wherever the list stands, and the one sort is the same for 100 as for all.
-- Sorted once for a census and kept on it.
S.LONG = 100
function S.LongRows(census, mode)
	local counts = census.counts and census.counts[mode]
	if not counts then
		return census[mode] or {}
	end
	census.long = census.long or {}
	if not census.long[mode] then
		census.long[mode] = topRows(counts, S.LONG, mode == "guild" and { [S.UNGUILDED] = true } or nil)
	end
	return census.long[mode]
end

-- a packed character is read into one borrowed table, only the six fields a
-- count wants (Core/Pack.lua, P.CensusReader); a table row is read as it is
local function reader(db)
	local read = BT.Pack and BT.Pack.CensusReader and BT.Pack.CensusReader(db)
	local lean = {}
	return function(key, row)
		if type(row) == "string" then
			return read and read(row, lean) or DB.View(db, key, row)
		end
		return row
	end
end

function S.Census(db, now, filter)
	local t = begin(now or U.Now(), filter, db)
	local view = reader(db)
	for key, row in DB.Rows(db) do
		count(t, view(key, row), key, row)
	end
	return finish(t)
end

-- The same census, a slice a call: each call of the step it returns counts
-- the next slice, and the last hands back the charts (nil until then, with
-- how far it has got, 0 to 1). A slice is `per` characters - or, given a
-- budget in milliseconds and a clock to hold it to, as many as fit in it:
-- the game's Lua ran a 2,000-character slice at 49 ms (Josh 2026-09-29).
-- The book's size comes back with the step, so a caller can tell whether a
-- slice at a time is worth it.
-- It counts the book as it was when it started (DB.Pieces), so characters
-- seen while it runs wait for the next one rather than upsetting the walk.
S.JOB_SLICE = 2000
function S.CensusJob(db, now, filter, per)
	-- a piece of the book at a time: each row and its key, since a packed row
	-- is read with its key (which is its name) and the book's words
	local nextPiece, total = DB.Pieces(db)
	local keys, list = nextPiece()
	local done, inPiece = 0, 0
	local t = begin(now or U.Now(), filter, db)
	local view = reader(db)
	per = per or S.JOB_SLICE
	-- WHAT IT COUNTED, AS IT WAS WHEN IT STARTED (Josh 2026-09-30, review).
	-- The census window's recount runs over many frames, and a bracket
	-- clicked meanwhile changed the filter under it. Its census came back
	-- with no key and was drawn as the new filter's. Each census now carries
	-- the key of the filter it began with (Modules/Census/Chart.lua), so a
	-- census of anything else is counted again.
	local key = BT.Census and BT.Census.FilterKey and BT.Census.FilterKey(filter or {}) or nil
	return function(budget)
		local clock = budget and type(debugprofilestop) == "function" and debugprofilestop or nil
		local started = clock and clock()
		local did = 0
		while keys do
			if inPiece >= #keys then
				keys, list = nextPiece()
				inPiece = 0
			else
				if not clock and did >= per then
					break
				end
				inPiece = inPiece + 1
				did = did + 1
				count(t, view(keys[inPiece], list[inPiece]), keys[inPiece], list[inPiece])
				-- the clock is asked every hundred: asking it is not free either
				if clock and did % 100 == 0 and clock() - started >= budget then
					break
				end
			end
		end
		done = done + did
		if not keys or done >= total then
			local census = finish(t)
			census.key = key
			return census
		end
		return nil, (total > 0 and done / total or 1)
	end, total
end

-- What a chart is a chart OF. The unidentified are mentioned only when there
-- ARE any: "0 of them unidentified" is a caveat about nothing (Josh 2026-09-18).
--
-- OUT OF WHOM (Josh 2026-09-24): with a bar picked, a chart counts the
-- characters it picked, so "of" is out of them and not out of the realm - and
-- the chart it was picked on is still out of everybody.
local SEEN_AS = S.SEEN_AS

-- "median 2 days, average 5 days" - how much of this book you should believe.
-- NOBODY TO COUNT (Josh 2026-09-28, "fix it"): an empty book, the Seen filter
-- and a picked bar all leave no ages, and only the first is an empty book, so
-- the line says which one it is.
function S.AgeLine(census)
	local a = census.age
	if not a.median then
		if (census.book or 0) == 0 then
			return "Nobody seen yet. Characters you see show up here."
		elseif (census.total or 0) == 0 and SEEN_AS[census.seen] then
			return ("Nobody was %s."):format(SEEN_AS[census.seen])
		end
		return "Nobody matches the filter."
	end
	-- IN PLAIN WORDS (Josh 2026-09-30, the census redesign): "Median 6 days
	-- old · average 5 days" needed decoding; the median is the half
	-- ROUNDED UP (2026-10-17, audit): U.Ago rounds down, and a middle of 1.9
	-- days read "the past 1 day", which fewer than half were. The counting
	-- keeps these same steps (S.AgeStep).
	local m = a.median
	if m < DAY then
		if m < 3600 then
			return ("Half were last seen in the past %d minutes"):format(math.max(1, math.ceil(m / 300)) * 5)
		end
		local hours = math.max(1, math.ceil(m / 3600))
		if hours == 1 then
			return "Half were last seen in the past hour"
		elseif hours < 24 then
			return ("Half were last seen in the past %d hours"):format(hours)
		end
		return "Half were last seen in the past day"
	end
	local days = math.ceil(m / DAY)
	if days == 1 then
		return "Half were last seen in the past day"
	end
	return ("Half were last seen in the past %s days"):format(U.Commas(days))
end

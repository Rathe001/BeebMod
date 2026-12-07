-- BeebMod: a set of small utilities behind one window and one button
-- (Josh 2026-09-19).
--
-- THE CORE OWNS THE PARTS EVERY UTILITY WOULD OTHERWISE REINVENT: the
-- settings window with its rail down the left, the dock, the look of a button
-- and a pill, and the book - every player this client has ever told us about,
-- kept once and shared. A utility is a MODULE: it has a row on its feature's
-- page, maybe a section of the dock and a slash command, and it can be
-- switched off without the rest noticing.
--
-- The Ledger (what you think of the people you meet) and its census (what
-- the realm is made of, recorded as you see it) read the same book, which is
-- why the book belongs to the core: switching the census off must not lose a
-- note.
--
-- ONE BOOK PER REALM. The saved file is account-wide, so every character you
-- play on a realm writes into the same book, whichever side they are on: the
-- alt you level tonight already knows the tank you flagged on your main last
-- week. Another realm gets its own book. (One book for both sides since
-- 2026-09-30, the side on each row: see BT.ScopeKey.)
--
-- BeebModDB = {
--   schema, settings,                         account-wide
--   realms = { ["Whitemane|All"] = { realm, players, words, stats } },
-- }
-- BT.db is the book for whoever is logged in; BT.settings is account-wide.
local ADDON, BT = ...

BT.NAME = ADDON
-- THE NAME, AND THE FOLDER IT LIVES IN (Josh 2026-09-20). The addon is called
-- BeebMod; the folder is still BeebMod and the saved variables are still
-- BeebModDB, because renaming either of those is renaming the file the
-- book lives in, and this client is already bad enough at handing that back.
BT.TITLE = "BeebMod"
-- THE CLIENT'S OWN NAME FOR IT (2026-10-17, audit): this client documents
-- C_AddOns.GetAddOnMetadata, and may not have the old global at all, which
-- left the version the fallback below. (Its shape is what
-- scripts/cut-release.ps1 rewrites.)
local GetAddOnMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
BT.VERSION = GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version") or "1.28.0"
BT.SCHEMA = 14
-- Bumped by hand whenever something changes that must be reloaded to take
-- effect. What loaded, on the Testing page, prints it, so "did the reload
-- take?" is never a guess.
BT.BUILD = "2026-12-07-december-patches-227"

-- A COPY TO WORK ON, OR A COPY TO PLAY WITH (Josh 2026-10-05: "is there a way
-- to disable it in production builds so normal users don't see it?"). The
-- Testing page is for working on BeebMod. The BigWigs packager that builds
-- the release zip (.github/workflows/release.yml) turns everything between
-- the two @debug@ markers below into a comment, so a player's copy has DEV
-- false. This folder, run as it is, has it true.
BT.DEV = false
--@debug@
BT.DEV = true
--@end-debug@

-- THE TEXT COLOURS, ONCE (2026-11-06, audit). Every module picked its own
-- greys: five near-copies of the quiet one, three golds. These are the
-- shades text comes in, brightest first, and every panel takes them from
-- here. A colour that means something - a class, a quality, a warning, the
-- journal's parchment, a note's ink - is not one of these and keeps its own.
-- Nothing writes into them: they are shared.
BT.TEXT = {
	ink = { 0.91, 0.93, 0.92 }, -- what a panel is about: names, values
	body = { 0.86, 0.88, 0.92 }, -- running text on the game's own windows
	soft = { 0.76, 0.80, 0.78 }, -- a second line, a value beside a name
	quiet = { 0.62, 0.68, 0.65 }, -- a label, a row that steps back
	muted = { 0.55, 0.62, 0.60 }, -- a tab or a heading not chosen
	dim = { 0.50, 0.55, 0.53 }, -- a small heading, something absent
	faint = { 0.42, 0.48, 0.45 }, -- a hint, a thing switched off
	ghost = { 0.35, 0.40, 0.38 }, -- nearly gone: there, but not about this
	lit = { 0.88, 0.96, 0.92 }, -- the chosen tab
	gold = { 1.00, 0.82, 0.00 }, -- the game's own gold, for its titles
	goldSoft = { 1.00, 0.82, 0.25 }, -- a lighter gold, for a heading of ours
}

-- a font string in one of BT.TEXT's shades
function BT.Ink(fs, shade)
	local c = BT.TEXT[shade]
	if fs and fs.SetTextColor and c then
		fs:SetTextColor(c[1], c[2], c[3])
	end
end

BT.SETTINGS = {
	modules = {},          -- module key -> false when you switch one off
	tooltip = true,        -- show notes and tags on unit tooltips
	-- NO SWITCH, AND KEPT AS SETTINGS (the review, 2026-12-01, found that
	-- nothing writes tooltipGuild, pruneDays or bookCap). The last two say
	-- how much of your book is kept. A value in an old saved file may be
	-- a choice somebody made when there was a switch, and making these
	-- constants would start deleting records for whoever chose 0.
	tooltipGuild = true,   -- ...and a guild change
	-- auto-purge: a character you saw once three months ago and never wrote on
	-- is noise, and the book gets slower and less true the more of them it
	-- keeps. Anything you have written on is never purged, at any age.
	pruneDays = 90,        -- 0 = keep everything
	-- the most characters a book keeps: past it, the ones seen longest ago
	-- go first (DB.Cap). About 9 MB of saved file, packed (Josh 2026-09-24).
	bookCap = 150000,      -- 0 = no limit
}

-- ---------------------------------------------------------------------------
-- MODULES
--
-- A module is a table with a key, a title, and whatever hooks it needs. It is
-- registered while the files load and never disappears: switching one off
-- hides its tab and its cells and calls OnDisable, so a module has exactly one
-- place to undo itself and nothing else has to know it exists.
--
--   BT.Module({
--     key = "ledger", title = "Ledger", order = 10,
--     blurb = "notes and tags on the people you meet",
--     OnEnable = function(m) end,        -- switched on: hook, register, dress
--     OnDisable = function(m) end,       -- and put them back
--     BuildTab = function(m, parent) end,-- the panel behind its tab
--     ShowTab = function(m) end,         -- called each time the tab is opened
--     OnBind = function(m, db) end,      -- a book was bound (login, loading
--                                        -- screen): set up again, migrate
--   })
--
-- Switching a module on calls its OnEnable, or its OnBind when it has none -
-- never both (see BT.SetEnabled).
-- ---------------------------------------------------------------------------
local modules, byKey = {}, {}

function BT.Module(def)
	assert(type(def) == "table" and def.key, "a module needs a key")
	assert(not byKey[def.key], "two modules called " .. tostring(def.key))
	def.order = def.order or 100
	byKey[def.key] = def
	modules[#modules + 1] = def
	table.sort(modules, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.key < b.key
	end)
	return def
end

-- WHO WANTS THE BOOK (Josh 2026-09-20). Collecting used to be a switch of its
-- own on the Settings tab, which asked the player a question they had already
-- answered: the book exists for the Ledger and the Census, and switching both
-- of those off and leaving the collector running writes a book nobody reads.
--
-- So it follows them. Nothing to set, and no way to end up with the Ledger on
-- and an empty book.
-- THE CENSUS ALONE (Josh 2026-09-26): the Ledger keeps what you write in a
-- book of its own, and needs nobody collected to write on someone - so the
-- census's book is filled for the census, and only while it is on.
-- NOT INTO THE MADE-UP BOOK (2026-10-17, audit): while the census's made-up
-- realm is shown (Modules/Census/Demo.lua) BT.db is that book, and everyone
-- seen went into it and was thrown away with it, counted for the Ledger's
-- points on the way. Nobody is written down while it is shown.
function BT.Collecting()
	return BT.db ~= nil and not BT.db.demo and BT.Enabled("census")
end

function BT.Modules()
	return modules
end

-- MODULES THAT ARE GONE (Josh 2026-09-24): their switch, their place in your
-- tab order and their own settings, so the saved file stops carrying them.
-- "bags" was the Bag bar restyle; the Bags line in Metrics owns the client's
-- bag bar now, and since 2026-09-29 its key as well (Core/Rename.lua), so
-- "bags" is off this list: every release until then dropped the restyle's
-- leftovers at each bind, and from here on the name is a live module's.
BT.RETIRED = {}

function BT.DropRetired()
	local s = BT.settings
	if type(s) ~= "table" then
		return 0
	end
	local n = 0
	for _, key in ipairs(BT.RETIRED) do
		if not byKey[key] then
			if s[key] ~= nil then
				s[key], n = nil, n + 1
			end
			if type(s.modules) == "table" and s.modules[key] ~= nil then
				s.modules[key], n = nil, n + 1
			end
			if type(s.order) == "table" then
				for i = #s.order, 1, -1 do
					if s.order[i] == key then
						table.remove(s.order, i)
						n = n + 1
					end
				end
			end
		end
	end
	return n
end

-- FOR ONE CLASS (Josh 2026-09-22). A module may say `class = "ROGUE"`: it
-- is then only for that class - no tab on the rail and no line in the dock
-- for anyone else. With the class not known yet, it is not shown.
function BT.ClassFits(m)
	if not (m and m.class) then
		return true
	end
	if type(UnitClass) ~= "function" then
		return false
	end
	local ok, _, token = pcall(UnitClass, "player")
	return ok and token == m.class
end

-- YOUR ORDER, NOT OURS (Josh 2026-09-22). The tabs can be dragged into any
-- order, and the dock stacks its sections in the same one - so the order is a
-- setting, a list of module keys, and the module list itself is sorted by it.
-- Everything that walks the modules (the rail, the dock, the cells on the row)
-- follows without knowing there is an order at all.
-- A NEW MODULE GOES WHERE IT BELONGS (Josh 2026-09-29: the PvP line came in at
-- the foot of the dock, "It should be with the other meters"). One the list
-- has not heard of yet - added in a later version - goes straight after the
-- module that comes before it by default, so PvP joins Level and Reputation
-- rather than the end of everything.
function BT.SortModules()
	local order = BT.settings and BT.settings.order
	local rank = {}
	if type(order) == "table" then
		for i, key in ipairs(order) do
			if byKey[key] then
				rank[key] = i
			end
		end
	end
	if next(rank) then
		local byDefault = {}
		for i, m in ipairs(modules) do
			byDefault[i] = m
		end
		table.sort(byDefault, function(a, b)
			if a.order ~= b.order then
				return a.order < b.order
			end
			return a.key < b.key
		end)
		local after, step = 0, 0
		for _, m in ipairs(byDefault) do
			if rank[m.key] then
				after, step = rank[m.key], 0
			else
				step = step + 1
				rank[m.key] = after + step / 1000
			end
		end
	end
	table.sort(modules, function(a, b)
		local ra = rank[a.key] or (1000 + a.order)
		local rb = rank[b.key] or (1000 + b.order)
		if ra ~= rb then
			return ra < rb
		end
		return a.key < b.key
	end)
	return modules
end

-- Put one module just before another, or just after one (the rail's drop:
-- the rail shows only some modules, so a position is named by a neighbour
-- rather than counted). With neither, it goes last.
function BT.MoveModuleNextTo(key, beforeKey, afterKey)
	if not (BT.settings and byKey[key]) then
		return nil
	end
	local keys = {}
	for _, m in ipairs(modules) do
		if m.key ~= key then
			keys[#keys + 1] = m.key
		end
	end
	local at = #keys + 1
	for i, k in ipairs(keys) do
		if beforeKey and k == beforeKey then
			at = i
			break
		elseif afterKey and k == afterKey then
			at = i + 1
			break
		end
	end
	table.insert(keys, at, key)
	BT.settings.order = keys
	BT.SortModules()
	return keys
end

function BT.GetModule(key)
	return byKey[key]
end

-- Off only when it has been deliberately switched off: a module added in a
-- later version arrives switched on, like a new utility should.
-- Its own switch, and nothing else.
function BT.Switched(key)
	local s = BT.settings and BT.settings.modules
	return byKey[key] ~= nil and not (s and s[key] == false)
end

-- PARTS (Josh 2026-09-22). A module can belong to another - `part = "metrics"`
-- - and is then on only while its owner is on as well: the owner's tab has
-- the switches, and switching the owner off puts all of its parts away.
function BT.Enabled(key)
	local m = byKey[key]
	if not m then
		return false
	end
	if m.part and not BT.Switched(m.part) then
		return false
	end
	-- and a whole feature switched off takes everything in it (BT.SetFeature)
	local f = BT.FeatureOf(m)
	if f and not BT.FeatureOn(f) then
		return false
	end
	return BT.Switched(key)
end

-- ---------------------------------------------------------------------------
-- FEATURES (Josh 2026-09-27: "I'd like it to be a single addon, but each of
-- those modules should work independently... Entire modules should have a
-- toggle switch then, so users can easily turn on or off entire modules
-- instead of 1 option at a time").
--
-- Each is a switch of its own over every module in it. Switching a feature
-- off takes all of its modules with it and remembers each one's own switch,
-- so switching it back on brings back exactly what you had. A feature with
-- one page (the Ledger, the Expedition) IS its module: switched on, the
-- module is on too.
--
-- The dock's logo and cog are none of these: they are always there, the way
-- back into the settings whatever is switched off (UI/Dock.lua).
-- ---------------------------------------------------------------------------
-- THE SETTINGS CANVAS (Josh 2026-10-04, locked the same day): five
-- features in two groups - what changes your interface, and the two
-- journals - each with a line under its page's title that says plainly what
-- it is (`blurb`). Its keeper's words under it (`quote`, `by`) went on
-- 2026-10-18 (Josh: "The RP is a bit too cheesy I think").
-- NOT TONGUE IN CHEEK (Josh 2026-10-18: "Yes, let's ditch the tongue in
-- cheek style"): the interface features' lines were jokes ("Even the
-- seventeen quests you swear you'll finish") and are as plain as the
-- journals' now, the welcome window's words (UI/Welcome.lua, BT.Welcome.ABOUT).
-- The first login has its own words for each, and its pictures. The Census
-- is a part of the Ledger now (BT.MergeCensus), and Interface is called Game
-- frames.
BT.FEATURES = {
	{ key = "dock", title = "Dock", group = "interface", color = { 0.45, 0.75, 0.99 },
		blurb = "A panel at the side of your screen with your minimap, XP, quests and stats" },
	{ key = "unitframes", title = "Unit frames", group = "interface", color = { 0.49, 0.77, 0.48 },
		blurb = "Player, party, target and raid frames, plus nameplates" },
	{ key = "interface", title = "Game frames", group = "interface", color = { 0.88, 0.64, 0.29 },
		blurb = "The game's own bars, bags, chat and tooltips restyled to match" },
	-- THE RAVENHOLDT LEDGER (Josh 2026-10-05: "I don't think we can use the
	-- whole 'debt collector' theme, because we aren't actually collecting any
	-- gold. Is there something we could use that would be more of the 'big
	-- brother is watching' vibe, but still keep the WoW RP?"). The house of
	-- Lord Jorach Ravenholdt, neutral spies and assassins in the Alterac
	-- Mountains, keeping a file on everyone, as the Expedition is
	-- Nesingwary's. It was the Steamwheedle Ledger for a day (2026-10-04).
	-- "Ledger" where there is no room. Its colour is a raven's violet, not
	-- the Alliance's blue nor the Horde's red.
	{ key = "ledger", title = "Ravenholdt Ledger", short = "Ledger", group = "journals", color = { 0.61, 0.50, 0.82 },
		single = "ledger",
		blurb = "A record of every player you meet" },
	-- NESINGWARY'S EXPEDITION (Josh 2026-09-27: "make the player feel like
	-- they are part of the nesingwary expidition"). Its key, module, files and
	-- saved journal took the name too on 2026-09-29 (Core/Rename.lua).
	-- HEMET, NOT JUNIOR (Josh 2026-10-05: "I think we should drop Jr."): in
	-- 1.12 the camp in Stranglethorn is Hemet Nesingwary's own. His son took
	-- it over in The Burning Crusade.
	{ key = "expedition", title = "Nesingwary's Expedition", short = "Expedition", group = "journals",
		color = { 0.44, 0.64, 0.80 }, single = "expedition",
		blurb = "A journal of every enemy you kill" },
}
local featureByKey = {}
for _, f in ipairs(BT.FEATURES) do
	featureByKey[f.key] = f
end

function BT.Feature(key)
	return featureByKey[key]
end

-- a module that still says the group it used to be filed under (only the
-- tooltips do now)
local FROM_GROUP = { windows = "interface" }

-- the feature a module (or a module's key) is part of: its own word, its
-- owner's for a part, or what its older group meant
function BT.FeatureOf(m)
	if type(m) == "string" then
		m = byKey[m]
	end
	if not m then
		return nil
	end
	if m.feature then
		return m.feature
	end
	if m.part then
		return BT.FeatureOf(byKey[m.part])
	end
	return FROM_GROUP[m.group]
end

-- on unless switched off: a feature added later arrives on
function BT.FeatureOn(key)
	local s = BT.settings and BT.settings.features
	return not (s and s[key] == false)
end

-- the modules of a feature, parts included, in module order
function BT.FeatureModules(key)
	local out = {}
	for _, m in ipairs(modules) do
		if BT.FeatureOf(m) == key then
			out[#out + 1] = m
		end
	end
	return out
end

-- THE CENSUS JOINS THE LEDGER (Josh 2026-10-04: "let's update the settings
-- to reflect this"). Two features become one, once: the Ledger is on if
-- either was, and recording everyone you see - the Census's part of it -
-- stays off if the Census was.
function BT.MergeCensus()
	local s = BT.settings
	if not (s and type(s.features) == "table" and s.features.census ~= nil) then
		return false
	end
	local census = s.features.census ~= false
	local ledger = s.features.ledger ~= false
	if not census then
		s.modules = s.modules or {}
		s.modules.census = false
	end
	-- THE CENSUS BRINGS THE LEDGER ON WHOLE (2026-10-05, audit): with the
	-- Ledger off and the Census on, the merged feature came on but the
	-- Ledger's own switch stayed off - its page read Off while the census
	-- recorded and the Ledger's line showed in the dock
	if census and not ledger then
		s.modules = s.modules or {}
		s.modules.ledger = true
	end
	s.features.ledger = (ledger or census) and true or false
	s.features.census = nil
	return true
end

-- THE ANSWERS NOBODY ASKS ANY MORE (the settings canvas, Josh 2026-10-04:
-- "This addon is supposed to be an opinionated solution, not fully
-- customizable"). Each module now does what its old switch said by default,
-- and a saved answer to one of these is not read; so it is taken out of the
-- saved file, once, rather than kept there meaning nothing. The dock's old
-- size becomes the one Size first (BT.Settings.Scale).
BT.CUT_SETTINGS = {
	top = { "dockLocked", "dockWidth", "dockScale", "metricsCols", "censusButton", "censusLive", "hideClientXP",
		"hideClientRep", "hideClientBags", "expeditionShows",
		-- (a unique kill is the points going up on the dock's line now, Josh
		-- 2026-10-05, not a toast with a switch of its own)
		"expeditionDiscover",
		-- (the dock's target row went for the Ledger's entry in the game's
		-- right-click menu, Josh 2026-10-05)
		"targetRow" },
	tracker = { "byLevel", "zones", "hereOnly", "combatFold", "hideEmpty", "hideDone" },
	chat = { "buttons", "editOnTop", "flush", "shortChannels", "timestamps", "guilds", "links", "size" },
	bars = { "hotkeys", "macroNames" },
	charsheet = { "levels", "theme", "move" },
	minimap = { "zoneName", "coords", "controls", "alpha" },
	damagemeter = { "perSecond", "clock" },
	resourcedisplay = { "theme", "combo" },
	nameplates = { "dim" },
	unitframes = { "health", "fade", "animate", "targetBuffs", "timerOrder", "timersOff", "timerBlinkHot",
		"timerBlinkDot", "scale" },
	buffs = { "scale", "timeText" },
	tooltips = { "guild", "faction", "healthBar", "footer", "itemLevel", "targetLine", "combatHide", "anchor", "scale" },
	micro = { "hidden" },
	bagwindow = { "rings", "bagSlots" },
}

function BT.DropCutSettings()
	local s = BT.settings
	-- the first login's answer, written and never read (2026-10-17, audit):
	-- dropped on every install, those that dropped the rest long ago too
	if type(s) == "table" then
		s.setup = nil
	end
	if type(s) ~= "table" or s.cutSettingsDropped then
		return 0
	end
	if s.scale == nil and type(s.dockScale) == "number" then
		s.scale = s.dockScale
	end
	local n = 0
	for group, keys in pairs(BT.CUT_SETTINGS) do
		local t = group == "top" and s or s[group]
		if type(t) == "table" then
			for _, key in ipairs(keys) do
				if t[key] ~= nil then
					t[key], n = nil, n + 1
				end
			end
		end
	end
	s.cutSettingsDropped = true
	return n
end

-- A FEATURE'S SWITCH, FOR AN INSTALL THAT NEVER HAD ONE (2026-09-27): on if
-- anything in it is switched on, off if you had switched all of it off - so
-- the switches start out saying what you already chose. Once.
function BT.SeedFeatures()
	local s = BT.settings
	if not s or type(s.features) == "table" then
		return false
	end
	s.features = {}
	for _, f in ipairs(BT.FEATURES) do
		local on = false
		for _, m in ipairs(BT.FeatureModules(f.key)) do
			if not m.part and BT.Switched(m.key) then
				on = true
			end
		end
		s.features[f.key] = on
	end
	return true
end

-- ONE LOG OF WHAT WENT WRONG (Josh 2026-09-23, audit). Six places appended to
-- BT.moduleErrors on every failure, so an error that repeats - a tooltip
-- contributor on every hover, a dress on every target - grew it without end,
-- and /bt debug printed every copy. The same message is written once and
-- counted after that, and the log stops at fifty different ones.
BT.ERRORS_MAX = 50
function BT.Err(msg)
	msg = tostring(msg)
	BT.errorCounts = BT.errorCounts or {}
	local n = BT.errorCounts[msg]
	if n then
		BT.errorCounts[msg] = n + 1
		return false
	end
	BT.moduleErrors = BT.moduleErrors or {}
	if #BT.moduleErrors >= BT.ERRORS_MAX then
		return false
	end
	BT.errorCounts[msg] = 1
	BT.moduleErrors[#BT.moduleErrors + 1] = msg
	return true
end

local function call(m, hook, ...)
	if m and m[hook] then
		local ok, err = pcall(m[hook], m, ...)
		if not ok then
			BT.Err(("%s.%s: %s"):format(m.key, hook, tostring(err)))
		end
	end
end
BT.CallHook = call

-- SWITCHED ON IS ONE PASS (Josh 2026-09-24). This called OnEnable and then
-- OnBind, and nearly every module's two are the same setup, so switching one
-- on dressed, laid out and restyled everything twice. OnEnable is the whole of
-- coming on; a module with only an OnBind (the Ledger's tag migration) has
-- that run instead, so its book is still seen to.
local function switchOn(m)
	if m.OnEnable then
		call(m, "OnEnable")
	elseif BT.db then
		call(m, "OnBind", BT.db)
	end
end

-- Turning one off has to take effect NOW rather than at the next login: a
-- setting you have to reload to see is a setting you do not trust.
function BT.SetEnabled(key, on)
	local m = byKey[key]
	if not (m and BT.settings) then
		return false
	end
	BT.settings.modules = BT.settings.modules or {}
	-- written out, because `on and nil or false` can never BE nil: `and nil`
	-- is false, so the `or` branch always wins and switching a module back ON
	-- would record it as off (Josh 2026-09-19, the same trap as the tag
	-- filters last week)
	-- ON IS WRITTEN DOWN TOO (Josh 2026-09-22). It used to be recorded as no
	-- entry at all, which is the same thing as never having been asked - so
	-- anything that fills unanswered settings from an older copy switched it
	-- straight back off. An answer is a value either way.
	BT.settings.modules[key] = on and true or false
	if on then
		-- a part of something switched off stays put away until its owner is on
		if BT.Enabled(key) then
			switchOn(m)
		end
	else
		call(m, "OnDisable")
	end
	-- an owner takes its parts with it, each as its own switch says - and
	-- on only where the part can run: an owner switched on inside a feature
	-- that is off stays put away, and so do its parts
	for _, part in ipairs(modules) do
		if part.part == key and BT.Switched(part.key) then
			if on then
				if BT.Enabled(part.key) then
					switchOn(part)
				end
			else
				call(part, "OnDisable")
			end
		end
	end
	if BT.Window then
		BT.Window.Rebuild()
	end
	-- REBUILD, NOT UPDATE (Josh 2026-09-19). Update repaints the cells that are
	-- there; Rebuild asks the live modules which cells there should BE. With
	-- Update, switching the Ledger off left its name, its dots and its note
	-- sitting on the dock with nothing behind them.
	if BT.Dock then
		BT.Dock.Rebuild()
	end
	return true
end

-- A whole feature on or off, now. Every module that goes from running to not
-- (or back) is told once, whatever its own switch or its owner's said; its
-- own switch is left as it was, to come back with the feature.
function BT.SetFeature(key, on)
	local f = featureByKey[key]
	if not (f and BT.settings) then
		return false
	end
	local before = {}
	for _, m in ipairs(modules) do
		before[m] = BT.Enabled(m.key)
	end
	BT.settings.features = BT.settings.features or {}
	BT.settings.features[key] = on and true or false
	-- a one-page feature is its module: switched on, it runs
	if on and f.single and byKey[f.single] and not BT.Switched(f.single) then
		BT.settings.modules = BT.settings.modules or {}
		BT.settings.modules[f.single] = true
	end
	for _, m in ipairs(modules) do
		local now = BT.Enabled(m.key)
		if now and not before[m] then
			switchOn(m)
		elseif before[m] and not now then
			call(m, "OnDisable")
		end
	end
	if BT.Window then
		BT.Window.Rebuild()
	end
	if BT.Dock then
		BT.Dock.Rebuild()
	end
	return true
end

-- Every enabled module, in tab order.
function BT.Live()
	local out = {}
	for _, m in ipairs(modules) do
		if BT.Enabled(m.key) then
			out[#out + 1] = m
		end
	end
	return out
end

function BT.EachLive(hook, ...)
	for _, m in ipairs(modules) do
		if BT.Enabled(m.key) then
			call(m, hook, ...)
		end
	end
end

-- RECORDS FOR CLAUDE (Josh 2026-09-28: "We don't need hundreds of slash
-- commands for debugging. I'd actually prefer to use the 'Testing' module
-- with buttons/toggles going forward"). Each module that can write down how
-- the game built its frames registers that here, under the key it writes in
-- BeebModDB, and the Testing page's Record button runs every one whose module
-- is on. Claude reads the saved file after a /reload, under the same keys the
-- old commands used.
--
-- `run` writes the record and returns what it wrote, or returns nothing when
-- it only waits for something to happen (the next menu you open). `later`
-- says in words what it waits for. A record with no `run` (the CPU
-- measurement, started from its own button) is only cleared.
local records = {}

function BT.Record(key, run, moduleKey, later)
	records[#records + 1] = { key = key, run = run, module = moduleKey, later = later }
end

function BT.Records()
	return records
end

-- every record whose module is on: how many were written now, and what the
-- rest wait for, in words
function BT.RecordAll()
	local wrote, waits = 0, {}
	for _, r in ipairs(records) do
		if r.run and (not r.module or BT.Enabled(r.module)) then
			local ok, n = pcall(r.run)
			if not ok then
				BT.Err(("record %s: %s"):format(r.key, tostring(n)))
			else
				if n ~= nil then
					wrote = wrote + 1
				end
				if r.later then
					waits[#waits + 1] = r.later
				end
			end
		end
	end
	return wrote, waits
end


-- every record out of the saved file; how many there were
function BT.ClearRecords()
	BT.EnsureBound()
	local n = 0
	for _, r in ipairs(records) do
		if BeebModDB[r.key] ~= nil then
			BeebModDB[r.key] = nil
			n = n + 1
		end
	end
	-- and a record still under the name it had before its module was renamed
	for _, key in ipairs(BT.Rename and BT.Rename.OldRecords() or {}) do
		if BeebModDB[key] ~= nil then
			BeebModDB[key] = nil
			n = n + 1
		end
	end
	return n
end

-- OLD RECORDS GO BY THEMSELVES (Josh 2026-10-03, the level 60 simulation:
-- records left in the saved file were 0.8 MB of its 3 MB). A record is read
-- from the saved file after the /reload that writes it, and a /reload is a
-- logout too, so a record cannot go at logout. It is kept for a day and
-- dropped at the first load after that; one with no time on it, at once.
BT.RECORD_KEEP = 86400

-- when a record was written: its own time, or a list of runs' newest
local function recordedAt(rec)
	if type(rec) ~= "table" then
		return nil
	end
	if type(rec.at) == "number" then
		return rec.at
	end
	local newest
	for _, run in ipairs(rec) do
		if type(run) == "table" and type(run.at) == "number" then
			newest = math.max(newest or 0, run.at)
		end
	end
	return newest
end

function BT.DropOldRecords(now)
	if type(BeebModDB) ~= "table" then
		return 0
	end
	now = now or BT.Util.Now()
	local keys = {}
	for _, r in ipairs(records) do
		keys[r.key] = true
	end
	for _, key in ipairs(BT.Rename and BT.Rename.OldRecords() or {}) do
		keys[key] = true
	end
	local n = 0
	for key in pairs(keys) do
		if BeebModDB[key] ~= nil then
			local at = recordedAt(BeebModDB[key])
			if not at or now - at > BT.RECORD_KEEP then
				BeebModDB[key] = nil
				n = n + 1
			end
		end
	end
	return n
end

-- THE BETA'S RECORDS GO AT LAUNCH (Josh 2026-10-17: "When the game releases,
-- we need to make sure we reset all ledger and expedition data. It will
-- probably be a different game client, so it might happen automatically,
-- but we should make sure"). A launch client in a game folder of its own
-- starts with an empty saved file, but a player who copies the old WTF
-- folder across brings the beta's file with it. Everything the census, the
-- Ledger and the Expedition keep is filed under a realm's name, and the beta
-- realms have "Beta" in theirs ("Classic Beta PvE 2"). So on the first login
-- to a realm without it, every record filed under a beta realm goes: the
-- characters seen, the notes, tags and commendations, each character's
-- kills, and the enemies only those characters had killed. And every other
-- record a beta character has (Josh, the same day: "all character records
-- should be dropped"): the XP, reputation, gold, clock, PvP and pickpocket
-- figures, each a table in the settings keyed "Name@Realm" (U.MeKey).
-- Settings stay, tags you made among them.
--
-- On the beta nothing is touched: the realm's name says so, and so does
-- IsBetaBuild (Blizzard_APIDocumentationGenerated/BuildDocumentation.lua)
-- where the client answers. Either one is enough. A realm not known yet is
-- no answer, and nothing goes.
function BT.IsBetaRealm(realm)
	return type(realm) == "string" and realm:find("Beta", 1, true) ~= nil
end

function BT.BetaClient()
	local ok, beta = pcall(function()
		return IsBetaBuild and IsBetaBuild()
	end)
	return ok and beta == true
end

function BT.DropBeta(realm)
	local known = type(realm) == "string" and realm:gsub("%s+", "") ~= "" and realm ~= "?"
	BT.betaCheck = { realm = BT.IsBetaRealm(realm), client = BT.BetaClient(), known = known }
	if not known or BT.betaCheck.realm or BT.betaCheck.client or type(BeebModDB) ~= "table" then
		return nil
	end
	local gone = BT.IsBetaRealm
	local out = { books = 0, characters = 0, ledger = 0, people = 0, journals = 0, enemies = 0, records = 0 }
	for key, book in pairs(type(BeebModDB.realms) == "table" and BeebModDB.realms or {}) do
		if gone(type(key) == "string" and key:match("^(.-)|") or key) then
			for _ in pairs(type(book) == "table" and type(book.players) == "table" and book.players or {}) do
				out.characters = out.characters + 1
			end
			BeebModDB.realms[key] = nil
			out.books = out.books + 1
		end
	end
	if BT.Notes and BT.Notes.DropRealms then
		out.ledger, out.people = BT.Notes.DropRealms(gone)
	end
	if BT.Expedition and BT.Expedition.DropRealms then
		out.journals, out.enemies = BT.Expedition.DropRealms(gone)
	end
	for _, store in pairs(type(BeebModDB.settings) == "table" and BeebModDB.settings or {}) do
		if type(store) == "table" then
			for who in pairs(store) do
				if type(who) == "string" and gone(who:match("@(.+)$")) then
					store[who] = nil
					out.records = out.records + 1
				end
			end
		end
	end
	if out.books == 0 and out.ledger == 0 and out.journals == 0 and out.records == 0 then
		return nil
	end
	-- AND WHAT A BETA CHARACTER FILED UNDER ITS NAME ALONE (2026-10-17,
	-- audit): before 2026-09-22 these were keyed by the name, with no realm,
	-- and a launch character of the same name took them over
	-- (BT.Session.Mine). Nothing has written one since, so on the login that
	-- finds the beta's records they go with the rest.
	for _, k in ipairs(BT.BETA_BARE) do
		local store = type(BeebModDB.settings) == "table" and BeebModDB.settings[k]
		if type(store) == "table" then
			for who in pairs(store) do
				if type(who) == "string" and not who:find("@", 1, true) then
					store[who] = nil
					out.records = out.records + 1
				end
			end
		end
	end
	-- AND WHAT THE ENCOUNTER NOTES KEEP BY CHARACTER (2026-11-11, audit): the
	-- dungeon run, the panel shut and the role picked are filed under a
	-- character's GUID, which says no realm, so the pass above never found
	-- them. A launch character has none yet on the login that finds the
	-- beta's records, so all of them go.
	local enc = type(BeebModDB.settings) == "table" and BeebModDB.settings.encounter
	if type(enc) == "table" then
		for _, k in ipairs(BT.BETA_BY_GUID) do
			if type(enc[k]) == "table" then
				for _ in pairs(enc[k]) do
					out.records = out.records + 1
				end
				enc[k] = nil
			end
		end
	end
	if out.books > 0 and BT.DB then
		BT.DB.rev = (BT.DB.rev or 0) + 1
	end
	BT.betaDropped = out
	-- SAID, ONCE (2026-10-17, audit): a player's copy has no Testing page,
	-- and the journals came up empty at launch with no word why
	if BT.Util and BT.Util.Print then
		BT.Util.Print("Cleared the Ledger, Expedition and character records from the beta realms. "
			.. "Your settings and tags stay.")
	end
	return out
end

-- the settings that hold one record a character, keyed "Name@Realm" now
BT.BETA_BARE = { "xp", "xpPace", "rep", "currency", "clock", "pvp", "pickpocket" }
-- the encounter notes' tables that hold one record a character, keyed by GUID
BT.BETA_BY_GUID = { "runs", "shut", "roles" }

-- ---------------------------------------------------------------------------
-- THE BOOK
-- ---------------------------------------------------------------------------

-- deep copy anything missing, so a setting added in a later version arrives
-- without wiping what is already saved
local function fill(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then
				dst[k] = {}
			end
			fill(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
end

local function newBook()
	return { players = {}, stats = { sightings = 0 } }
end

-- ONE BOOK FOR BOTH SIDES (Josh 2026-09-30: "I think I'd also like to go
-- ahead and combine the alliance and horde books, and add alliance/horde/all
-- faction filters"). A book was a realm and a side; it is a realm now, every
-- character on it whichever side they are on (the side is on the row, and
-- the census filters by it). The key keeps its "Realm|Side" shape, with "All"
-- for the side, so everything that reads one reads this. The third answer is
-- still your own side, for what is said about you.
BT.ALL_SIDES = "All"
function BT.ScopeKey(realm, faction)
	realm = (realm or "?"):gsub("%s+", "")
	return realm .. "|" .. BT.ALL_SIDES, realm, (faction or "?")
end

-- The realm's books of one side each, folded into its one book (BT.Bind),
-- the Ledger's with them. A row that says no side yet takes its book's, after
-- the race has had its say (DB.FillFaction). A book that cannot be read across
-- is left where it is. Returns how many characters came across.
function BT.JoinSides(realm)
	if not (BT.DB and BT.db and BT.scope and type(BeebModDB.realms) == "table") then
		return 0
	end
	local olds = {}
	for key, book in pairs(BeebModDB.realms) do
		local r, side = nil, nil
		if type(key) == "string" then
			r, side = key:match("^(.-)|(.+)$")
		end
		if r == realm and side ~= BT.ALL_SIDES and type(book) == "table" then
			olds[#olds + 1] = { key = key, book = book, side = side }
		end
	end
	table.sort(olds, function(a, b) return a.key < b.key end)
	local n = 0
	for _, o in ipairs(olds) do
		local ok, added, folded = pcall(function()
			o.book.players = o.book.players or {}
			o.book.realm = o.book.realm or realm
			BT.DB.BackfillFaction(o.book)
			BT.DB.FillFaction(o.book, o.side)
			return BT.DB.Adopt(BT.db, o.book)
		end)
		if ok then
			BeebModDB.realms[o.key] = nil
			n = n + (added or 0) + (folded or 0)
			if BT.Notes and BT.Notes.Join then
				BT.Notes.Join(o.key, BT.scope.key)
			end
		end
	end
	return n
end

-- WHAT THE CLIENT HANDED US (Josh 2026-09-19). A morning came where a book of
-- 1,913 characters came up empty and nothing in the addon could say why. This
-- is the witness: the state of the saved variables recorded BEFORE a single
-- line of ours has touched them. What loaded, on the Testing page, reads it
-- back.
function BT.BootReport()
	local r = { type = type(BeebModDB), books = {}, total = 0 }
	if type(BeebModDB) == "table" then
		r.schema = BeebModDB.schema
		r.settings = type(BeebModDB.settings) == "table"
		for key, book in pairs(BeebModDB.realms or {}) do
			local n = 0
			for _ in pairs(book.players or {}) do
				n = n + 1
			end
			r.books[#r.books + 1] = { key = key, n = n }
			r.total = r.total + n
		end
		table.sort(r.books, function(a, b) return a.n > b.n end)
	end
	return r
end

-- Point BT.db at the book for this character. Called once the realm and
-- faction are known, which is PLAYER_ENTERING_WORLD rather than ADDON_LOADED.
--
-- The core only binds. Anything that has to walk every character - migrating
-- tags, sweeping marks whose meaning has changed - belongs to the module that
-- owns that meaning, and arrives through OnBind. A module that is switched off
-- must never get the chance to tidy away data it is not currently displaying.
-- A LOADING SCREEN IS NOT A LOGIN (Josh 2026-09-23, audit). Binding ran on
-- every PLAYER_ENTERING_WORLD - every zone-in and instance - and each one
-- walked the whole book twice, re-applied the fonts and the theme (every
-- panel repainted, every module restyled), and moved the login figures /bt
-- boot reports. A zone-in with the same book already bound only tells the
-- modules again: the client re-lays some of its frames out on a loading
-- screen, and they put their dressing back. Anything else is a full Bind.
-- THE CENSUS UNSHARED (schema 13, Josh 2026-09-26: "kill the whole census
-- sharing concept"): what other copies told us is not ours, and nor are the
-- settings and the log the sharing kept. Once, on the login after it went.
function BT.Unshare()
	BT.heardDropped = BT.DB and BT.DB.DropHeard(BeebModDB.realms) or 0
	BeebModDB.commsProbe = nil
	local s = BeebModDB.settings
	if s then
		s.shareCensus, s.commsHello = nil, nil
	end
	return BT.heardDropped
end

-- YOUR BOOK UNDER THE MADE-UP ONE (2026-10-17, audit): while the census's
-- made-up realm is shown, BT.db is that book, so every zone-in found it was
-- not the bound book and ran a full Bind. The book it stands in for is the
-- one compared; it is put back for the modules, as a Bind would, and the
-- made-up one goes back in after the loading screen (Core/Demo.lua).
function BT.Rebind(realm, faction)
	local key = BT.ScopeKey(realm, faction)
	local held = (BT.CensusDemo and BT.CensusDemo.Real and BT.CensusDemo.Real()) or BT.db
	if held and BT.scope and BT.scope.key == key and type(BeebModDB) == "table"
		and type(BeebModDB.realms) == "table" and BeebModDB.realms[key] == held then
		BT.db = held
		BT.EachLive("OnBind", BT.db, BeebModDB.schema or BT.SCHEMA)
		return BT.db, true
	end
	return BT.Bind(realm, faction), false
end

function BT.Bind(realm, faction)
	BT.boot = BT.boot or BT.BootReport()
	if type(BeebModDB) ~= "table" then
		BeebModDB = {}
	end
	fill(BeebModDB, { schema = BT.SCHEMA, settings = BT.SETTINGS, realms = {} })
	local key, rname, fname = BT.ScopeKey(realm, faction)
	BeebModDB.realms[key] = BeebModDB.realms[key] or newBook()
	fill(BeebModDB.realms[key], newBook())
	BT.settings = BeebModDB.settings
	BT.db = BeebModDB.realms[key]
	BT.scope = { key = key, realm = rname, faction = fname }
	-- ONE BOOK A REALM, AND NO REALM IN A KEY (Josh 2026-09-30: "There should
	-- just be a single realm, and if not, we need to just combine them"). A
	-- version that split the book by realm left its list of realm names here
	-- and its rows under "Name@Realm"; every key of every book, the Ledger's
	-- too, is folded back to the name alone below, and the list goes.
	BeebModDB.servers = nil
	-- records more than a day old (BT.DropOldRecords). The record of enemy
	-- casts, from the abilities list that is gone, was dropped here at every
	-- load; it was older than a day long ago, and the key is the looks
	-- record's now.
	BT.DropOldRecords()
	-- and the beta's records, once the game has launched (BT.DropBeta)
	BT.DropBeta(rname)
	if BT.Notes and BT.Notes.FoldRealms then
		local n = BT.Notes.FoldRealms(rname)
		BT.unsplitOnLoad = n > 0 and n or nil
	end
	-- the same realm under two spellings is one realm
	local folded = BT.DB and BT.DB.FoldRealms(BT.db, rname) or 0
	-- and its two sides one book
	local joined = BT.JoinSides(rname)
	BT.joinedOnLoad = joined > 0 and joined or nil
	-- and what was filed under no realm, from 2026-11-20 on, back with the
	-- rest (Core/Home.lua)
	if BT.FoldNameless then
		local ok, records, characters = pcall(BT.FoldNameless, rname)
		if ok and (records > 0 or characters > 0) then
			BT.namelessOnLoad = { records = records, characters = characters }
		end
	end
	if folded > 0 then
		BT.foldedOnLoad = folded
	end
	-- EVERY BOOK IN ONE SHAPE (Josh 2026-09-24): the realm off the keys of
	-- the other books too (each by its own realm), and the GUID index no
	-- book saves any more (DB.ByGuid) off all of them - as well as off what
	-- you wrote, which is keyed the same way, before it is read back below
	if BT.DB then
		for otherKey, book in pairs(BeebModDB.realms) do
			if type(book) == "table" then
				book.guids = nil
				local r = type(otherKey) == "string" and otherKey:match("^(.-)|")
				if book ~= BT.db and r and r ~= "?" and type(book.players) == "table" then
					BT.DB.FoldRealms(book, r)
				end
			end
		end
	end
	-- THE BOOK'S OWN HYGIENE IS THE CORE'S (Josh 2026-09-19). Dropping rows
	-- that are a name and nothing else says nothing about what anybody thinks
	-- of them, so it belongs here rather than in a module - and it runs once,
	-- on the login after a version that could still create them.
	local wasSchema = BeebModDB.schema or 1
	BeebModDB.schema = BT.SCHEMA
	if wasSchema < BT.SCHEMA and BT.DB then
		local gone = BT.DB.Cleanup(BT.db)
		if gone > 0 then
			BT.cleanedOnLoad = gone
		end
		-- SIX FIELDS OFF EVERY ROW (Josh 2026-09-20). Written by a version
		-- that stored what it could compute, and worth about six hundred
		-- kilobytes of a file this client will not read back if it is too big.
		local slimmed = BT.DB.Slim(BT.db)
		if slimmed > 0 then
			BT.slimmedOnLoad = slimmed
		end
		if wasSchema < 13 then
			BT.Unshare()
		end
		-- THE FACTION, FROM THE RACE (schema 14, Josh 2026-09-30): every
		-- book's rows that one of the eight races of one side settles
		if wasSchema < 14 then
			local given = 0
			for _, book in pairs(BeebModDB.realms) do
				if type(book) == "table" then
					given = given + BT.DB.BackfillFaction(book)
				end
			end
			BT.factionsOnLoad = given > 0 and given or nil
		end
	end
	BT.boot.bound = key
	BT.boot.boundCount = 0
	for _ in pairs(BT.db.players or {}) do
		BT.boot.boundCount = BT.boot.boundCount + 1
	end

	-- AN OLD STASH LET GO (2026-10-17, audit): a copy of the whole book was
	-- kept in the per-character file until 2026-09-22. Nothing reads it, and
	-- left there it was written out again at every logout.
	if type(BeebModChar) == "table" then
		BeebModChar.book = nil
	end
	BT.TakeStashedSettings()
	-- THE OLD NAMES TO THE NEW (Josh 2026-09-29, Core/Rename.lua): after the
	-- stashes, which may carry the old ones, and before anything reads a
	-- module's switch, its place or its options
	if BT.Rename then
		local moved = BT.Rename.Run(BeebModDB, BeebModKeep, BeebModChar)
		BT.renamedOnLoad = moved > 0 and moved or nil
	end
	-- after the stashes, which would otherwise bring them back
	BT.DropRetired()
	-- a switch for each feature, once, from the modules you already have on
	BT.SeedFeatures()
	-- and the Census's into the Ledger's, once
	BT.MergeCensus()
	-- and the answers the settings canvas stopped asking, once
	BT.DropCutSettings()
	-- the modules in your order, before the rail or the dock is laid out
	BT.SortModules()
	-- BEFORE ANYTHING DRAWS (Josh 2026-09-21). The fill and the rim are a
	-- setting now, and the class preset cannot be read until there is a
	-- player to read it off - so the colours are put in place here, while the
	-- modules that use them are still being bound.
	-- the face the toolkit writes in is a setting too (Core/Fonts.lua)
	if BT.Fonts then
		pcall(BT.Fonts.Apply)
	end
	if BT.Theme then
		pcall(BT.Theme.Apply)
	end
	BT.EachLive("OnBind", BT.db, wasSchema)
	return BT.db
end

-- IF THE BOOK TURNS UP LATE (Josh 2026-09-19). The addon must not decide, at
-- one instant, that everything you collected is gone. If the saved variables
-- land after we have already bound an empty book - a client that delivers them
-- late, or out of order - this notices, takes the real one, and keeps what was
-- seen while we waited.
function BT.AcceptLateBook()
	local sc = BT.scope
	if not (sc and BT.db and type(BeebModDB) == "table" and type(BeebModDB.realms) == "table") then
		return false
	end
	-- NOT WHILE THE MADE-UP BOOK IS SHOWN (2026-10-17, audit): BT.db is not
	-- the bound book then, so it looked like a late one had come, and the
	-- made-up realm's characters went into your real book for good. The
	-- watch looks again a few times, and takes a late book if the switch is
	-- off by then.
	if BT.db.demo then
		return false
	end
	local live = BeebModDB.realms[sc.key]
	if live == BT.db then
		return false -- the same table we have been writing in: nothing arrived
	end
	-- this realm's books, either side's (BT.JoinSides folds them on the bind)
	local n = 0
	for key, book in pairs(BeebModDB.realms) do
		if type(key) == "string" and key:match("^(.-)|") == sc.realm and type(book) == "table" and book ~= BT.db then
			for _ in pairs(book.players or {}) do
				n = n + 1
			end
		end
	end
	if n == 0 then
		return false
	end
	local session = BT.db
	BT.Bind(sc.realm, sc.faction)
	local added = BT.DB.Adopt(BT.db, session)
	-- kept for What loaded rather than announced: nothing is printed at login
	BT.lateBook = { found = n, kept = added }
	return true
end

-- Keep looking for a while rather than once: the client's timing is the thing
-- we are least sure of.
function BT.WatchForBook()
	if not (C_Timer and C_Timer.After) then
		return
	end
	local tries = 0
	local function look()
		tries = tries + 1
		if BT.AcceptLateBook() then
			if BT.Window and BT.Window.Refresh then
				BT.Window.Refresh()
			end
			return
		end
		if tries < 6 then
			C_Timer.After(tries * 2, look)
		end
	end
	C_Timer.After(1, look)
end

-- Bind late if something ate PLAYER_ENTERING_WORLD: no command should fail
-- silently just because the event that normally binds never arrived.
function BT.EnsureBound()
	if BT.db and BT.settings then
		return true
	end
	BT.Bind(BT.RealmNow and BT.RealmNow() or (GetRealmName and GetRealmName()), UnitFactionGroup and UnitFactionGroup("player"))
	return BT.db ~= nil
end

-- OLD TEST DUMPS GO (Josh 2026-11-27: "I don't want to get too bloated").
-- A button on the Testing page writes what it found into the saved file, to
-- be read once, and it stayed for good: 22 of them were 1.4 MB of a 6.2 MB
-- file. A dump is any table of BeebModDB whose name ends in Dump or Probe.
-- Its age is its own "at", or the newest "at" of the runs in it; one that
-- carries neither is aged from the login that first met it. Past DUMP_DAYS
-- it is dropped. teamsDump is left: it holds whole battlegrounds written
-- down, which a button press does not bring back.
BT.DUMP_DAYS = 7
BT.DUMP_KEPT = { teamsDump = true }
function BT.SweepDumps(saved, now)
	saved = saved or BeebModDB
	if type(saved) ~= "table" then
		return 0
	end
	now = now or (time and time()) or 0
	local cutoff = now - BT.DUMP_DAYS * 86400
	local seen = type(saved.dumpSeen) == "table" and saved.dumpSeen or {}
	local old, met = {}, {}
	for key, dump in pairs(saved) do
		if type(key) == "string" and type(dump) == "table" and not BT.DUMP_KEPT[key]
			and (key:find("Dump$") or key:find("Probe$")) then
			local at = type(dump.at) == "number" and dump.at or nil
			if not at then
				for _, run in pairs(dump) do
					if type(run) == "table" and type(run.at) == "number" and run.at > (at or 0) then
						at = run.at
					end
				end
			end
			if not at then
				at = type(seen[key]) == "number" and seen[key] or now
				met[key] = at
			end
			if at < cutoff then
				old[#old + 1] = key
				met[key] = nil
			end
		end
	end
	for _, key in ipairs(old) do
		saved[key] = nil
	end
	saved.dumpSeen = next(met) and met or nil
	return #old
end

-- Move another book's characters into this one, from its row on the Testing
-- page. It takes the book's key ("Oldrealm|Horde") or the words the old /bt
-- adopt took ("Oldrealm Horde"), so case, spaces and the bar are not
-- compared.
function BT.AdoptBook(text)
	if not (BT.db and text and text ~= "") then
		return nil
	end
	local want = text:lower():gsub("[%s|]", "")
	for key, book in pairs(BeebModDB and BeebModDB.realms or {}) do
		if key ~= (BT.scope and BT.scope.key) and key:lower():gsub("[%s|]", "") == want then
			local added, folded = BT.DB.Adopt(BT.db, book)
			return { key = key, added = added, folded = folded }
		end
	end
	return nil
end

-- What your other books hold, for the Testing page: its Saved characters
-- report, and a row for each book with a button that moves it in. Each is
-- its key (what BT.AdoptBook takes), the name its row shows (the realm, and
-- the side for a book from before the two sides were one) and how many
-- characters it holds, the biggest first. BT.Books, the same list with
-- yours in it, went with /bt books (Josh 2026-10-18: "I actually never use
-- the slash commands...").
function BT.OtherBooks()
	local out = {}
	for key, book in pairs(BeebModDB and BeebModDB.realms or {}) do
		if key ~= (BT.scope and BT.scope.key) and type(book) == "table" then
			local n = 0
			for _ in pairs(book.players or {}) do
				n = n + 1
			end
			local realm, side = tostring(key):match("^(.-)|(.*)$")
			local name = realm and (side == BT.ALL_SIDES and realm or (realm .. " " .. side)) or tostring(key)
			out[#out + 1] = { key = key, name = name, n = n }
		end
	end
	table.sort(out, function(a, b)
		if a.n ~= b.n then
			return a.n > b.n
		end
		return a.name < b.name
	end)
	return out
end

-- ---------------------------------------------------------------------------
-- The Ledger keeps what you write in a book of its own now (Josh 2026-09-26,
-- Modules/Ledger/Store.lua), in the account file this client hands back
-- since build 70009. BeebModKeep is read once more, by the Ledger's move, and
-- written no longer.

-- THE SETTINGS WERE STASHED AND NEVER TAKEN BACK (Josh 2026-09-21). Logout
-- wrote them into the per-character file along with the book, which is the one
-- channel this client actually hands back - and then nothing read them. So
-- every choice on the Settings tab survived to disk and died at the next
-- login: the theme reverted, switched-off modules came back on, and it looked
-- as though nothing had been saved at all.
--
-- A setting the account file DID bring is the truth; this only fills in what
-- came back empty, which on this client is everything.
function BT.TakeStashedSettings()
	-- THE REAL SETTINGS ARRIVED, SO THE COPIES ARE STALE (Josh 2026-09-22).
	-- With the Data\Live link the account file comes back every launch, and
	-- an older copy filling its "gaps" undid what you had changed since. The
	-- copies are dropped so they cannot do it on some later login either.
	if BT.boot and BT.boot.settings then
		for _, store in ipairs({ BeebModChar, BeebModKeep }) do
			if type(store) == "table" then
				store.settings = nil
			end
		end
		return 0
	end
	local stash = type(BeebModChar) == "table" and BeebModChar.settings or nil
	if not (type(stash) == "table" and type(BT.settings) == "table") then
		return 0
	end
	local back = 0
	for key, value in pairs(stash) do
		if BT.settings[key] == nil then
			BT.settings[key] = value
			back = back + 1
		elseif key == "modules" and type(value) == "table" then
			-- the defaults create this table empty, so "already there" is not
			-- the same as "already answered": a module you switched OFF is a
			-- key inside it, and those have to come across one at a time
			for mod, on in pairs(value) do
				if BT.settings.modules[mod] == nil then
					BT.settings.modules[mod] = on
					back = back + 1
				end
			end
		end
	end
	BT.settingsTaken = back > 0 and back or nil
	return back
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
-- NO SECOND COPY AT LOGOUT (Josh 2026-09-22). The whole book used to be
-- stashed in the per-character file as well, in case that channel came back
-- when the account one did not. Neither did - and since build 70009 the
-- client reads saved variables back the ordinary way (Josh 2026-09-24) - so
-- the stash was 2.9 MB written at every logout for nothing. What was left
-- of it is let go at the next bind (BT.Bind).
loader:SetScript("OnEvent", function(_, event, addon)
	if addon ~= ADDON then
		return
	end
	-- before anything of ours runs: what actually arrived in the file
	BT.boot = BT.BootReport()
	-- DO NOT CREATE THE GLOBAL HERE (Josh 2026-09-19). It used to be created
	-- the moment the addon was told it had loaded, which is the one thing that
	-- could stop a late delivery from landing: a client that declines to
	-- overwrite a global the addon already made would leave us writing into an
	-- orphan for the rest of the session. BT.Bind makes it, later, and only if
	-- nothing has turned up by then.
	if BT.Collect and BT.Collect.Start then
		BT.Collect.Start() -- events only; nothing is written until BT.Bind runs
	end
	-- if the client kept the loading screen from us, log in now (Core/Boot.lua)
	if BT.Boot then
		BT.Boot.Fallback()
	end
end)

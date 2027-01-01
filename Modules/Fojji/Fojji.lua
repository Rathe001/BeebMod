-- FojjiCore's small windows, in the dock (Josh 2026-12-31: "Possible to add
-- the Fojji dungeon widget into the beebmod sidebar?").
--
-- FojjiCore draws two small windows in a dungeon: a bar with the dungeon's
-- name, which opens to its bosses and quests, and a speedrun timer with a
-- row for each boss. They float beside the dock. This gives them a section
-- of it, one above the other as FojjiCore stacks them: the bar, then the
-- timer.
--
-- THE GROUP XP WINDOW AND THE GUILD QUEUE TOO (Josh 2027-01-01, asked "add the
-- Group XP window and guild queue to the dock?": "Yes"). Group XP hangs two
-- more panels on itself: gold per hour under it, and the campfires off its
-- right side, which would be past the dock's edge. In the dock the campfires
-- go under the rest (arrange). The guild queue is there while you are queued
-- for a battleground.
--
-- THEY STAY FOJJICORE'S. It decides when each is shown and draws all that is
-- in it, and every click does what it did. BeebMod moves the frames into
-- the dock, sizes them to its width and puts away their own background, rim
-- and drag, since the dock has its own. FojjiCore's saved settings are not
-- written. What it asks of a frame while the frame is here - a place, a
-- width, a scale - is written down (`h.point`, `h.width`, `h.scale`) and
-- given to it when this is switched off.
--
-- None of them has a secure button in it, so the dock is no more protected
-- for holding them.
local _, BT = ...
local CreateFrame, C_Timer, hooksecurefunc = BT.Cpu.For("Modules/Fojji/Fojji.lua")
local unpack = unpack or table.unpack

local M = BT.Module({
	key = "fojji",
	feature = "dock",
	title = "FojjiCore",
	-- under the quests, right above the menu buttons (Josh 2026-12-31: "move
	-- the fojji panel to the bottom"). It stood over the quests at first
	order = 40.5,
	dock = true,
})
BT.Fojji = M

-- in from the dock's edge as its lines are, room above and below, and between
-- the two
local INSET, PAD, GAP = 4, 3, 2
M.INSET, M.PAD, M.GAP = INSET, PAD, GAP

-- what is hosted, top to bottom: { frame, kind, ... }
M.hosted = {}

-- FojjiCore's own table, where its parts are
local function core()
	local ns = rawget(_G, "FojjiCoreNS")
	return type(ns) == "table" and ns or nil
end

-- WHETHER ONE OF ITS ADDONS IS ON, for the parts of BeebMod that stand aside
-- for it: "FojjiCore" itself, or one of the folders beside it, which can be
-- switched off alone. Before you are in the world the ones after BeebMod in
-- the alphabet are not loaded yet, so until then it is whether the game is
-- going to load it.
function M.Has(part)
	local api = rawget(_G, "C_AddOns")
	local function ask(fn, ...)
		if type(fn) ~= "function" then
			return nil
		end
		local ok, v = pcall(fn, ...)
		return ok and v or nil
	end
	if type(api) ~= "table" then
		return false
	end
	if ask(api.IsAddOnLoaded, part) then
		return true
	end
	if ask(rawget(_G, "IsLoggedIn")) then
		return false
	end
	local me = ask(rawget(_G, "UnitName"), "player")
	local state = ask(api.DoesAddOnExist, part) and ask(api.GetAddOnEnableState, part, me)
	return type(state) == "number" and state > 0
end

-- FojjiCore's tables that make the panels, by the function of each that does
-- (M.Listen). The bar and the Group XP window are made the first time they
-- are wanted, the queue the first time you queue.
local function makers()
	local ns = core()
	if not ns then
		return {}
	end
	local dj = type(ns.DJ) == "table" and ns.DJ or {}
	local bg = type(ns.BG) == "table" and ns.BG or {}
	return {
		timer = { ns.SRUI, "Create" },
		bar = { dj.Pocket, "Apply" },
		group = { dj.Levelling, "Show" },
		queue = { type(bg.Queue) == "table" and bg or nil, "Place" },
	}
end

-- Whether FojjiCore is here with any of the panels. The row on the Dock's page
-- is there only then (UI/Window.lua, moduleSpec).
function M.Present()
	for _, m in pairs(makers()) do
		if type(m[1]) == "table" then
			return true
		end
	end
	return false
end

-- the frames, top to bottom
M.FRAMES = {
	{ kind = "bar", name = "FojjiCoreDungeonPocket" },
	{ kind = "timer", name = "FojjiSpeedrunFrame" },
	{ kind = "group", name = "FojjiCoreLevelAll" },
	{ kind = "queue", name = "FojjiCoreBattlegroundQueue" },
}

-- ---------------------------------------------------------------------------
-- Its background, its rim and its drag
-- ---------------------------------------------------------------------------

-- the regions and frames that are only its own look: the timer names its two,
-- and the others' own textures are their fill and their rim (what is on them
-- sits on frames inside them, but for the queue's note, which is words)
local function looks(h)
	local f, out = h.frame, {}
	if h.kind ~= "timer" then
		for _, panel in ipairs({ f, h.kind == "group" and f.gph or nil, h.kind == "group" and f.pop or nil }) do
			for _, r in ipairs({ panel:GetRegions() }) do
				if r:GetObjectType() ~= "FontString" then
					out[#out + 1] = r
				end
			end
		end
	else
		out[1] = f.bg
		for _, e in ipairs(f.edges or {}) do
			out[#out + 1] = e
		end
	end
	-- the game's own rim, with FojjiCore's Blizzard look on
	out[#out + 1] = f.nativeChrome
	return out
end

-- what drags it, one or two, and the corner that sizes it
local function handles(h)
	local f = h.frame
	if h.kind == "timer" then
		return { f.hit }, f.grip
	elseif h.kind == "queue" then
		return { f.head }
	elseif h.kind == "group" then
		-- its own heading, and the gold panel's, which drags them both
		return { f.title and f.title:GetParent(), f.gph and f.gph.rate and f.gph.rate:GetParent() }
	end
	local head, grip
	for _, c in ipairs({ f:GetChildren() }) do
		if c.rule and c.ruleTop then
			head = c
		elseif c.tex and c.IsObjectType and c:IsObjectType("Button") then
			grip = c
		end
	end
	return { head }, grip
end

local function strip(h)
	h.alphas = {}
	for _, r in ipairs(looks(h)) do
		h.alphas[r] = r:GetAlpha() or 1
		r:SetAlpha(0)
	end
	h.heads, h.grip = handles(h)
	for _, head in pairs(h.heads) do
		head:RegisterForDrag()
	end
	if h.grip then
		h.alphas[h.grip] = h.grip:GetAlpha() or 1
		h.grip:SetAlpha(0)
		h.grip:EnableMouse(false)
	end
end

local function dress(h)
	for r, a in pairs(h.alphas or {}) do
		r:SetAlpha(a)
	end
	h.alphas = nil
	for _, head in pairs(h.heads or {}) do
		head:RegisterForDrag("LeftButton")
	end
	if h.grip then
		h.grip:EnableMouse(true)
	end
end

-- ---------------------------------------------------------------------------
-- In and out of the dock
-- ---------------------------------------------------------------------------

-- the room across for a panel
local function across()
	local w = M.frame and M.frame:GetWidth() or 0
	if w < 1 then
		w = BT.Dock.Width()
	end
	return w - INSET * 2
end

-- THE CAMPFIRES UNDER THE REST, not off the side: FojjiCore hangs them on the
-- right of its Group XP window. Under the gold panel where that is up. They
-- are a little wider than the window, so they are scaled to it.
M.HANG = 4
local function arrange(h)
	local f = h.frame
	local gold, fires = f.gph, f.pop
	h.under = 0
	if gold and gold:IsShown() then
		h.under = M.HANG + (gold:GetHeight() or 0)
	end
	if fires then
		local own, room = fires:GetWidth() or 0, f:GetWidth() or 0
		local fit = own > room and room > 0 and room / own or 1
		fires:SetScale(fit)
		fires:ClearAllPoints()
		fires:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -(h.under + M.HANG) / fit)
		if fires:IsShown() then
			h.under = h.under + M.HANG + (fires:GetHeight() or 0) * fit
		end
	end
end

-- Its size in the dock. The bar follows a width. The others lay themselves out
-- to a width of their own and set it again at every update, so they are scaled
-- to fit in place of being widened.
local function size(h)
	local f, w = h.frame, across()
	if h.kind == "group" then
		arrange(h)
	end
	if h.kind ~= "bar" then
		local own = f:GetWidth() or 0
		h.fit = own > 0 and w / own or 1
		f:SetScale(h.fit)
	else
		h.fit = 1
		f:SetScale(1)
		f:SetWidth(w)
	end
end

local function tall(h)
	return ((h.frame:GetHeight() or 0) + (h.under or 0)) * (h.fit or 1)
end

-- The frames at their places in the section, and the section as tall as the
-- ones FojjiCore is showing. The dock is laid out again only when that
-- changed: the timer sets its height at every boss.
function M.Layout()
	local section = M.frame
	if not section or M.placing then
		return
	end
	M.placing = true
	local y, shown = PAD, false
	for _, h in ipairs(M.hosted) do
		if h.docked then
			size(h)
			h.frame:ClearAllPoints()
			-- (a scaled frame's offsets are in its own units)
			h.frame:SetPoint("TOPLEFT", section, "TOPLEFT", INSET / h.fit, -y / h.fit)
			if h.frame:IsShown() then
				y = y + tall(h) + GAP
				shown = true
			end
		end
	end
	M.placing = false
	local want = shown and math.ceil(y - GAP + PAD) or 0
	if want ~= section.wantHeight or shown ~= section:IsShown() then
		section.wantHeight = want
		section:SetShown(shown)
		BT.Dock.Relayout()
	end
end

-- what FojjiCore asks of a frame while it is here, kept for when it goes back
local KEEP = {
	SetPoint = function(h, ...) h.point = { ... } end,
	SetScale = function(h, n) h.scale = n end,
	SetWidth = function(h, w)
		h.width = w
	end,
	-- (the last thing Group XP does each time it is drawn, so its panels are
	-- placed again after any of them opens, folds or goes)
	SetHeight = function() end,
	SetSize = function(h, w)
		h.width = w
	end,
	Show = function() end,
	Hide = function() end,
	SetShown = function() end,
}

local function hook(h)
	for name, keep in pairs(KEEP) do
		hooksecurefunc(h.frame, name, function(_, ...)
			if M.placing then
				return
			end
			if h.docked then
				keep(h, ...)
				M.Layout()
			end
		end)
	end
end

local function dock(h)
	local f = h.frame
	if h.docked then
		return
	end
	h.point = { f:GetPoint(1) }
	h.scale, h.width = f:GetScale() or 1, f:GetWidth()
	h.parent, h.strata, h.level = f:GetParent(), f:GetFrameStrata(), f:GetFrameLevel()
	h.clamped = f:IsClampedToScreen()
	if h.kind == "group" and f.pop then
		h.fires = { f.pop:GetPoint(1) }
	end
	h.docked = true
	M.placing = true
	f:SetParent(M.frame)
	-- each names a strata of its own, which a new parent doesn't change
	f:SetFrameStrata(M.frame:GetFrameStrata())
	f:SetFrameLevel((M.frame:GetFrameLevel() or 1) + 1)
	f:SetClampedToScreen(false)
	strip(h)
	M.placing = false
end

local function undock(h)
	local f = h.frame
	if not h.docked then
		return
	end
	h.docked = false
	M.placing = true
	f:SetParent(h.parent or _G.UIParent)
	f:SetFrameStrata(h.strata or "MEDIUM")
	f:SetFrameLevel(h.level or 1)
	f:SetClampedToScreen(h.clamped and true or false)
	f:SetScale(h.scale or 1)
	if h.fires and h.fires[1] then
		f.pop:SetScale(1)
		f.pop:ClearAllPoints()
		f.pop:SetPoint(unpack(h.fires))
	end
	if h.width and h.width > 0 then
		f:SetWidth(h.width)
	end
	if h.point and h.point[1] then
		f:ClearAllPoints()
		f:SetPoint(unpack(h.point))
	end
	dress(h)
	M.placing = false
end

-- ---------------------------------------------------------------------------
-- Finding them
-- ---------------------------------------------------------------------------

-- Take in whichever of them there is by now
function M.Find()
	if not M.frame or not BT.Enabled("fojji") then
		return
	end
	for i, spec in ipairs(M.FRAMES) do
		local h = M[spec.kind]
		local f = rawget(_G, spec.name)
		-- (FojjiCore can throw the queue's window away and make another)
		if h and type(f) == "table" and h.frame ~= f then
			undock(h)
			for j = #M.hosted, 1, -1 do
				if M.hosted[j] == h then
					table.remove(M.hosted, j)
				end
			end
			h = nil
		end
		if not h and type(f) == "table" and f.SetParent then
			h = { frame = f, kind = spec.kind, place = i }
			M[spec.kind] = h
			M.hosted[#M.hosted + 1] = h
			table.sort(M.hosted, function(a, b) return a.place < b.place end)
			hook(h)
		end
		if h then
			dock(h)
		end
	end
	M.Layout()
end

-- Hear a function of FojjiCore's, and leave a plain one in its place.
-- A TIMER REFUSES A HOOKED FUNCTION (Josh 2026-12-31: "bad argument #2 to '?'
-- (Usage: C_Timer.After(seconds, callback))" at every reload). The client
-- won't call a function that hooksecurefunc has hooked from a timer, and
-- FojjiCore hands Pocket.Apply to one after a loading screen. So the hooked
-- one is called from an ordinary function, which a timer takes.
local function hear(owner, name)
	if not hooksecurefunc(owner, name, M.Find) then
		return false
	end
	local hooked = owner[name]
	owner[name] = function(...)
		return hooked(...)
	end
	return true
end

-- FojjiCore makes the timer at login and the others the first time each is
-- wanted, so BeebMod listens for the functions that make them (makers). It
-- may load after BeebMod, so they are asked for until they are there.
M.heard = {}
function M.Listen()
	for kind, m in pairs(makers()) do
		local owner, name = m[1], m[2]
		if not M.heard[kind] and type(owner) == "table" and type(owner[name]) == "function" then
			M.heard[kind] = hear(owner, name)
		end
	end
end

function M.Build()
	if M.frame then
		return M.frame
	end
	M.frame = BT.Dock.Section("fojji", M.order)
	M.frame.wantHeight = 0
	M.frame:SetScript("OnSizeChanged", function(_, w)
		if w and math.abs((M.lastWidth or 0) - w) > 0.5 then
			M.lastWidth = w
			M.Layout()
		end
	end)
	return M.frame
end

function M:OnEnable()
	M.Build()
	if not M.events then
		M.events = CreateFrame("Frame")
		M.events:SetScript("OnEvent", function(_, event)
			M.Listen()
			M.Find()
			if event == "PLAYER_ENTERING_WORLD" then
				-- (FojjiCore puts its bar up half a second after a loading
				-- screen)
				C_Timer.After(1, M.Find)
			end
		end)
	end
	M.events:RegisterEvent("ADDON_LOADED")
	M.events:RegisterEvent("PLAYER_ENTERING_WORLD")
	M.Listen()
	M.Find()
end
M.OnBind = M.OnEnable

function M:OnDisable()
	if M.events then
		M.events:UnregisterAllEvents()
	end
	for _, h in ipairs(M.hosted) do
		undock(h)
	end
	if M.frame then
		M.frame.wantHeight = 0
		M.frame:Hide()
		BT.Dock.Relayout()
	end
end

-- for the Testing page's What loaded
function M.Status()
	if not M.Present() then
		return "FojjiCore's panels are not here"
	end
	local said = {}
	for _, spec in ipairs(M.FRAMES) do
		local h = M[spec.kind]
		said[#said + 1] = spec.kind .. " " .. (not h and "not made yet" or h.docked
			and (h.frame:IsShown() and "shown" or "hidden") or "left to FojjiCore")
	end
	return "FojjiCore: " .. table.concat(said, " · ")
end

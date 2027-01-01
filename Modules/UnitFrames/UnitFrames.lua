-- Unit frames: every one of them, in the toolkit's clothes (Josh 2026-09-23).
--
-- Style A, in the corners: the player top left and the target beside it, the
-- target of target under the target, the pet and the focus under the player,
-- the party or the raid down the left side, the bosses to the left of the
-- dock. Class-coloured health on the toolkit's fill, no portraits, and next to
-- nothing to set: this is an opinion about unit frames, not a kit for making
-- them.
--
-- THE CLIENT'S OWN FRAMES ARE PUT AWAY, not dressed: given a parent that is
-- never shown, out of combat, because they are protected. They go on working
-- out of sight, so switching ours off - the whole module, or the switch for
-- one kind - moves them back and they are there as they were (M.STANDS_FOR).
--
-- THE GROUPS USE NO SNIPPETS. The client's secure snippets do not compile on
-- this build (forever-bugs #74, and the unit probe says so), and a group
-- header that is handed one fails. So each header is given attributes only,
-- makes its buttons from SecureUnitButtonTemplate, and they are dressed from
-- here - all of them at once while out of combat, so a player who joins in
-- the middle of a fight lands on a button that is already dressed.
--
-- AURAS ARE THE CLIENT'S TO DRAW. It will not let an addon read one in combat
-- at all (the second probe: "Auras cannot be accessed when secret while
-- tainted by 'BeebMod'"), so the debuff squares and dispel borders are its
-- aura containers, described and placed by Modules/UnitFrames/Auras.lua.
local _, BT = ...
local CreateFrame, C_Timer, hooksecurefunc = BT.Cpu.For("Modules/UnitFrames/UnitFrames.lua")

local U = BT.Util
local F = BT.UnitFrames
local unpack = unpack or table.unpack

local M = BT.Module({
	key = "unitframes",
	feature = "unitframes",
	title = "Unit frames",
	order = 45,
})

local function opt(name, fallback)
	local s = BT.settings and BT.settings.unitframes
	if not s or s[name] == nil then
		return fallback
	end
	return s[name]
end
M.Opt = opt

local function setOpt(name, value)
	BT.EnsureBound()
	BT.settings.unitframes = BT.settings.unitframes or {}
	BT.settings.unitframes[name] = value
	M.Apply()
	-- the made-up people show what the switches show: redrawn on a change
	if M.previewing then
		M.Preview(M.previewing)
	end
end
M.SetOpt = setOpt

local function inCombat()
	return InCombatLockdown and InCombatLockdown() or false
end

-- work that has to wait for the end of a fight, done once when it ends
--
-- DRAINED WHETHER OR NOT THE FRAMES ARE ON (Josh 2026-09-23, audit). The queue
-- used to be emptied by the module's own event handler, which steps aside
-- while the module is off - so switching the frames off in a fight queued the
-- "off" and nothing ever ran it (ours stayed up, the game's stayed away), and
-- a later switch back on left that stale "off" to fire after the next fight.
-- It has a frame of its own now, made as the file loads, and switching on
-- cancels a waiting "off" and the other way about.
local pending = {}
local function later(key, fn)
	if not inCombat() then
		fn()
		return true
	end
	pending[key] = fn
	return false
end
M.Pending = function() return pending end

local drain = CreateFrame("Frame")
pcall(drain.RegisterEvent, drain, "PLAYER_REGEN_ENABLED")
drain:SetScript("OnEvent", function()
	local todo = pending
	pending = {}
	for _, fn in pairs(todo) do
		pcall(fn)
	end
end)
M.drain = drain

-- ---------------------------------------------------------------------------
-- Where the blocks sit, and moving them
-- ---------------------------------------------------------------------------
--
-- SHIFT-DRAG TO MOVE (Josh 2026-09-23: "I tend to make location adjustments
-- based on the size of the raid"). The party, the raid and the bosses each
-- hang off a holder of their own - an invisible frame the size of the block -
-- and a shift-drag on any frame in the block moves the holder and everything
-- on it. Out of combat only: the headers and the boss frames are secure, and a
-- secure frame's anchor cannot move in a fight. Where each one is left is a
-- setting, written the way the dock writes its own: a TOPLEFT against the
-- screen, so a block that grows only ever grows downwards.

local RAID_W, RAID_H, RAID_GAP = F.KINDS.raid.w, F.KINDS.raid.h, 3
local GROUP_TOP = -190

-- from one party cell's top to the next: the cell, and its pet's room under it
local PARTY_PITCH = F.KINDS.party.h + 2 + F.KINDS.gpet.h + 6

local HOLDERS = {
	-- YOU, AND YOUR PARTY, EACH ITS OWN BLOCK (Josh 2026-11-15: "Can we
	-- decouple the party frame from the player's frame? ... when you use edit
	-- mode to move the player's frame, the party frame goes with it. The party
	-- frame edit mode is currently ignored"). You were the top cell of the
	-- party column (Josh 2026-09-23), so the two were one block and went by
	-- the game's player frame. Your cell is a block of its own now, in the
	-- corner the player frame had, and the party goes by the game's party
	-- frame. With no Edit Mode frame to go by, the party hangs under you, as
	-- the one column did.
	player = { w = F.KINDS.party.w + 4 + F.KINDS.gtarget.w, h = PARTY_PITCH,
		at = { "TOPLEFT", "TOPLEFT", 24, -24 } },
	party = { w = F.KINDS.party.w + 4 + F.KINDS.gtarget.w, h = 4 * PARTY_PITCH,
		follow = "player", at = { "TOPLEFT", "TOPLEFT", 0, -PARTY_PITCH } },
	raid = { w = 8 * (RAID_W + RAID_GAP), h = 5 * (RAID_H + 2), at = { "TOPLEFT", "TOPLEFT", 24, GROUP_TOP } },
	boss = { w = F.KINDS.boss.w, h = 5 * (F.KINDS.boss.h + 44), at = { "TOPRIGHT", "TOPRIGHT", -250, -300 } },
	-- THE MAIN TANKS, ON TOP OF THE RAID (Josh 2026-09-23: "place them above
	-- the raid frames on the left, so they aren't in the middle of the
	-- screen"). They stand on the raid's top edge, at its left, and go where
	-- it goes - until they are dragged somewhere of their own, which is then
	-- kept. The column grows upward from there (see buildGroups).
	tanks = { w = F.KINDS.tank.w + 4 + F.KINDS.gtarget.w, h = 5 * (F.KINDS.tank.h + 4),
		follow = "raid", at = { "BOTTOMLEFT", "TOPLEFT", 0, 14 } },
	-- your own cast bar, under the resource display
	cast = { w = 200, h = 18, at = { "BOTTOM", "BOTTOM", 0, 300 } },
}
M.holders = {}

local function holder(key)
	local h = M.holders[key]
	if h then
		return h
	end
	local spec = HOLDERS[key]
	h = CreateFrame("Frame", "BeebModHolder_" .. key, UIParent)
	h:SetSize(spec.w, spec.h)
	h:SetMovable(true)
	h:SetClampedToScreen(true)
	h.key = key
	-- the block's outline, shown while it is being moved and never otherwise
	h.ghost = CreateFrame("Frame", nil, h)
	h.ghost:SetAllPoints()
	h.ghost:SetFrameStrata("HIGH")
	h.ghost.fill = h.ghost:CreateTexture(nil, "BACKGROUND")
	h.ghost.fill:SetAllPoints()
	h.ghost.ring = BT.Pill.Ring(h.ghost, "OVERLAY", 1)
	BT.Pill.PlaceRing(h.ghost.ring, h.ghost, 0, 1, 0)
	h.ghost.label = h.ghost:CreateFontString(nil, "OVERLAY", "BeebModFontHighlightSmall")
	h.ghost.label:SetPoint("BOTTOMLEFT", h.ghost, "TOPLEFT", 2, 3)
	h.ghost.label:SetText(({ boss = "Bosses", raid = "Raid", party = "Party", player = "You", tanks = "Main tanks",
		cast = "Cast bar" })[key] or key)
	h.ghost:Hide()
	M.holders[key] = h
	return h
end
M.Holder = holder

-- where Edit Mode puts the game's frame it stands in for (M.EDIT_MODE); or
-- without one, where it was left, or where it starts
function M.PlaceHolder(key)
	local h = holder(key)
	if M.EDIT_MODE[key] and M.ToEditMode(key, h) then
		return h
	end
	local saved = opt("pos", {})[key]
	local at = (type(saved) == "table" and saved.point) and { saved.point, saved.rel or saved.point, saved.x or 0, saved.y or 0 }
		or HOLDERS[key].at
	h:ClearAllPoints()
	local follow = not (type(saved) == "table" and saved.point) and HOLDERS[key].follow
	h:SetPoint(at[1], follow and M.PlaceHolder(follow) or UIParent, at[2], at[3], at[4])
	return h
end

-- IN THE HOLDER'S OWN UNITS (2026-10-17, audit): a holder is scaled with the
-- Size, so its top is in its units and the screen's top in UIParent's. The
-- offset SetPoint takes is in the holder's, so the screen's top is converted
-- first, as the bag window does; at 120% the block jumped down on release.
local function savePlace(h)
	local num = BT.Pill.Number
	local left, top = num(h:GetLeft(), nil), num(h:GetTop(), nil)
	local parentTop = num(UIParent:GetTop(), nil)
	local scale = num(h:GetEffectiveScale(), 1)
	local parentScale = num(UIParent:GetEffectiveScale(), 1)
	if not (left and top and parentTop) or scale <= 0 then
		return false
	end
	BT.EnsureBound()
	BT.settings.unitframes = BT.settings.unitframes or {}
	BT.settings.unitframes.pos = BT.settings.unitframes.pos or {}
	BT.settings.unitframes.pos[h.key] = { point = "TOPLEFT", rel = "TOPLEFT", x = math.floor(left + 0.5),
		y = math.floor(top - parentTop * parentScale / scale + 0.5) }
	h:ClearAllPoints()
	h:SetPoint("TOPLEFT", UIParent, "TOPLEFT", BT.settings.unitframes.pos[h.key].x, BT.settings.unitframes.pos[h.key].y)
	return true
end

-- A frame in a block, made into a handle for it. Only with shift held, so a
-- plain drag off a raid frame still does whatever a drag did before.
function M.Handle(f, key)
	-- only the blocks that move: a made-up target, say, is not one of them
	-- (it named itself as the block to move and the drag found no holder)
	if f.bmHandle or not HOLDERS[key] then
		return f
	end
	if inCombat() then
		return f
	end
	f.bmHandle = key
	f:RegisterForDrag("LeftButton")
	f:HookScript("OnDragStart", function(self)
		if not (IsShiftKeyDown and IsShiftKeyDown()) then
			return
		end
		-- a block that goes where Edit Mode says is moved there (M.EDIT_MODE)
		if M.FollowsEditMode(self.bmHandle) then
			U.Print("Unit frames: move the default frames in Edit Mode. BeebMod's frames go wherever those go.")
			return
		end
		if inCombat() then
			U.Print("Unit frames: you can't move frames in combat.")
			return
		end
		local h = holder(self.bmHandle)
		local a = BT.Widgets.ACCENT
		h.ghost.fill:SetColorTexture(a[1], a[2], a[3], 0.10)
		BT.Pill.PaintRing(h.ghost.ring, { a[1], a[2], a[3], 0.9 })
		h.ghost:Show()
		h.moving = true
		h:StartMoving()
	end)
	f:HookScript("OnDragStop", function(self)
		local h = holder(self.bmHandle)
		if not h.moving then
			return
		end
		h.moving = false
		h:StopMovingOrSizing()
		h.ghost:Hide()
		savePlace(h)
	end)
	return f
end

-- every block back where it started
function M.ResetPlaces()
	BT.EnsureBound()
	if BT.settings.unitframes then
		BT.settings.unitframes.pos = nil
	end
	return later("places", function()
		for key in pairs(HOLDERS) do
			M.PlaceHolder(key)
		end
	end)
end

-- ---------------------------------------------------------------------------
-- The singles
-- ---------------------------------------------------------------------------

M.singles = {}
local GAP = 18

-- Where each one sits: the corners, as the client's own frames did.
-- NO PLAYER FRAME (Josh 2026-09-23: "we should just always use the group
-- frames there, with the player always on top"). Solo or in a party, the party
-- column is shown with you at the top of it - your pet under you, your target
-- beside you - so your frame and your party's can never look different. In a
-- raid you are in your group's column like everybody else. (Your cell is a
-- block of its own since 2026-11-15, see HOLDERS: the same cell, placed by the
-- game's player frame, and the party by the game's party frame.) The target sits
-- to the right of the party column and its targets, where the eye goes next.
M.TARGET_X = 24 + F.KINDS.party.w + 4 + F.KINDS.gtarget.w + GAP
-- room under a boss for its cast bar (10 and 14), and over the next one for
-- four of your damage-over-time lanes (Timers.lua: 4 of 5, a pixel apart)
M.BOSS_GAP = 50
-- the column beside the target: this far from it, and this far between the
-- target of target and the focus - which makes the two as tall as the target
-- (room for an elite's ornate border between the target and the column)
M.COLUMN_GAP = GAP
M.STACK_GAP = F.KINDS.target.h - F.KINDS.tot.h - F.KINDS.focus.h

local function place(key, f)
	f:ClearAllPoints()
	local s = M.singles
	if key == "target" then
		-- where Edit Mode puts the game's target frame (M.EDIT_MODE, below)
		if not M.ToEditMode("target", f) then
			f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", M.TARGET_X, -24)
		end
	-- A COLUMN BESIDE THE TARGET (Josh 2026-09-23): its target at the top,
	-- level with it, and the focus under that - the two together as tall as
	-- the target, so the three read as one block. The target's debuffs moved
	-- underneath it to make the room (Modules/UnitFrames/Auras.lua).
	elseif key == "targettarget" then
		f:SetPoint("TOPLEFT", s.target, "TOPRIGHT", M.COLUMN_GAP, 0)
	elseif key == "focus" then
		f:SetPoint("TOPLEFT", s.targettarget, "BOTTOMLEFT", 0, -M.STACK_GAP)
	elseif key:find("^boss") then
		local n = tonumber(key:match("%d+")) or 1
		if n == 1 then
			f:SetPoint("TOPLEFT", holder("boss"), "TOPLEFT", 0, 0)
		else
			-- a boss's cast bar and the border's corners under it, and the
			-- next boss's crest above it
			f:SetPoint("TOPLEFT", s["boss" .. (n - 1)], "BOTTOMLEFT", 0, -M.BOSS_GAP)
		end
	end
end

local SINGLES = {
	{ "target", "target" }, { "targettarget", "tot" }, { "focus", "focus" }, { "boss1", "boss" }, { "boss2", "boss" }, { "boss3", "boss" },
	{ "boss4", "boss" }, { "boss5", "boss" },
}

local function buildSingles()
	for _, pair in ipairs(SINGLES) do
		local unit, kind = pair[1], pair[2]
		local f = M.singles[unit]
		if not f then
			f = F.Build(UIParent, kind, "BeebModUnit_" .. unit, true)
			f.bmOwnsUnit = true
			F.Clicks(f)
			M.singles[unit] = f
		end
	end
	for key in pairs(HOLDERS) do
		M.PlaceHolder(key)
	end
	for _, pair in ipairs(SINGLES) do
		place(pair[1], M.singles[pair[1]])
		if pair[2] == "boss" then
			M.Handle(M.singles[pair[1]], "boss")
		end
	end
end

-- ---------------------------------------------------------------------------
-- Where Edit Mode puts the game's own
-- ---------------------------------------------------------------------------
--
-- EDIT MODE DECIDES (Josh 2026-10-18: "Doesn't seem like our unit frames
-- respect edit mode, which might actually be a bug we need to fix", then "I
-- think we should respect edit mode"). This client has Edit Mode, with a
-- layout of its own for a controller (the forever branch's
-- Blizzard_EditMode, EDIT_MODE_GAMEPAD_SYSTEM_MAP), and our frames sat where
-- they had been Shift-dragged whatever it said. Now each block of ours sits
-- where Edit Mode puts the game's frame it stands in for, by one corner:
--   your own frame                       the player frame's top left
--   the party                            the party frames' top left
--   the target, and its column beside it the target frame's top left
--   the raid                             the raid frames' top left
--   the bosses                           the boss frames' top right
--   your cast bar                        the cast bar's bottom
-- Moving one in Edit Mode moves ours, and so does a layout changing, the
-- controller's among them: Edit Mode places every frame of its own with
-- ApplySystemAnchor, which is hooked. While Edit Mode is open the game's
-- frames are back out, so they can be dragged, and ours are out of sight.
-- The main tanks have no frame of Edit Mode's: they go on following the raid,
-- and Shift-drag still moves them. With no Edit Mode frame to go by, a block
-- goes where it was Shift-dragged, or where it starts, as it did before.
-- BY THE ART, NOT THE BOX (Josh 2026-10-18: "It is offset a bit"). The
-- game's player and target frames are 232 by 100, and what is drawn starts
-- inside that: the player's portrait 24 in and 19 down, the target's health
-- bar 22 in and its portrait 19 down (the forever branch's
-- Blizzard_UnitFrame/Mainline/PlayerFrame.xml and TargetFrame.xml). `inset`
-- is that, in the frame's own units.
M.EDIT_MODE = {
	player = { index = "Player", corner = "TOPLEFT", inset = { 24, 19 } },
	-- the party's own (Josh 2026-11-15): its box, with no art to allow for
	party = { index = "Party", corner = "TOPLEFT" },
	target = { index = "Target", corner = "TOPLEFT", inset = { 22, 19 } },
	raid = { index = "Raid", corner = "TOPLEFT", byAnchor = true },
	boss = { index = "Boss", corner = "TOPRIGHT" },
	cast = { system = "CastBar", corner = "BOTTOM" },
}

-- the game's frame Edit Mode places for block `key`, or nil
function M.EditModeFrame(key)
	local spec = M.EDIT_MODE[key]
	local mgr = rawget(_G, "EditModeManagerFrame")
	local E = rawget(_G, "Enum")
	if not (spec and type(mgr) == "table" and type(mgr.GetRegisteredSystemFrame) == "function"
		and type(E) == "table" and type(E.EditModeSystem) == "table") then
		return nil
	end
	local system, index
	if spec.system then
		system = E.EditModeSystem[spec.system]
	else
		system = E.EditModeSystem.UnitFrame
		index = type(E.EditModeUnitFrameSystemIndices) == "table" and E.EditModeUnitFrameSystemIndices[spec.index] or nil
		if index == nil then
			return nil
		end
	end
	if system == nil then
		return nil
	end
	local ok, f = pcall(mgr.GetRegisteredSystemFrame, mgr, system, index)
	return ok and type(f) == "table" and f or nil
end

-- where on the screen, in pixels from its bottom left, Edit Mode puts the
-- corner block `key` goes by; nil without a frame or a rect to read
function M.EditModeSpot(key)
	local f = M.EditModeFrame(key)
	if not f then
		return nil
	end
	local num, call = BT.Pill.Number, BT.Furniture.Call
	local spec = M.EDIT_MODE[key]
	local corner = spec.corner
	-- THE RAID BY ITS ANCHOR, IN A RAID TOO (Josh 2026-11-04: "Raid frames dont
	-- respect the edit mode location"). The raid's container takes its size
	-- from the raid frames in it that can be seen (the forever branch's
	-- CompactRaidFrameContainerMixin:GetBounds). Put away, none can, and its
	-- size comes out as nonsense, so its box put ours at the top of the
	-- screen. Edit Mode always hangs it by its top left, so that is read.
	if spec.byAnchor then
		local x, y = M.AnchorSpot(f, corner)
		if x then
			return x, y
		end
	end
	local eff = num(call(f, "GetEffectiveScale"), nil)
	local l, r = num(call(f, "GetLeft"), nil), num(call(f, "GetRight"), nil)
	local t, b = num(call(f, "GetTop"), nil), num(call(f, "GetBottom"), nil)
	if not (eff and eff > 0 and l and r and t and b) then
		-- NO RECT, BY ITS ANCHOR (Josh 2026-10-18: "Raid frames are not
		-- tracking the edit mode raid frames"). The raid's container sizes
		-- itself to who is in it, and empty it has no rect to read. Edit Mode
		-- always anchors it by its top left (alwaysUseTopLeftAnchor), so that
		-- corner is the point it hangs from, plus the offset.
		return M.AnchorSpot(f, corner)
	end
	local x = corner:find("LEFT") and l or corner:find("RIGHT") and r or (l + r) / 2
	local y = corner:find("TOP") and t or corner:find("BOTTOM") and b or (t + b) / 2
	if spec.inset then
		x, y = x + spec.inset[1], y - spec.inset[2]
	end
	return x * eff, y * eff
end

-- how far across (0 left, 1 right) and up (0 bottom, 1 top) a point is
local function fractions(point)
	return point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5,
		point:find("BOTTOM") and 0 or point:find("TOP") and 1 or 0.5
end

-- a corner of `f` in pixels from the screen's bottom left, worked out from
-- its first anchor: the point of the frame it hangs from, plus its offset in
-- its own units, and from that point to the corner by its size (none for an
-- empty container, whose every corner is the one point); or nil.
-- ANY POINT (Josh 2026-10-18: "Boss frames are also not respecting edit
-- mode"): the bosses hang by their right side in the controller's layout,
-- not by the top right they are matched by
function M.AnchorSpot(f, corner)
	local num, call = BT.Pill.Number, BT.Furniture.Call
	local ok, point, rel, relPoint, x, y = pcall(f.GetPoint, f, 1)
	if not (ok and type(point) == "string") then
		return nil
	end
	if type(rel) == "string" then
		rel = _G[rel]
	end
	rel = rel or UIParent
	local eff, relEff = num(call(f, "GetEffectiveScale"), nil), num(call(rel, "GetEffectiveScale"), nil)
	local l, r = num(call(rel, "GetLeft"), nil), num(call(rel, "GetRight"), nil)
	local t, b = num(call(rel, "GetTop"), nil), num(call(rel, "GetBottom"), nil)
	if not (eff and relEff and l and r and t and b) then
		return nil
	end
	relPoint = type(relPoint) == "string" and relPoint or point
	local rx, ry = fractions(relPoint)
	local ax = (l + (r - l) * rx) * relEff + (num(x, 0) or 0) * eff
	local ay = (b + (t - b) * ry) * relEff + (num(y, 0) or 0) * eff
	-- from the anchored point to the corner wanted
	local w, h = num(call(f, "GetWidth"), 0) or 0, num(call(f, "GetHeight"), 0) or 0
	local px, py = fractions(point)
	local cx, cy = fractions(corner)
	return ax + (cx - px) * w * eff, ay + (cy - py) * h * eff
end

-- block `key` (a holder, or the target's frame `f`) put at its Edit Mode
-- spot; whether there was one. The offset is in `f`'s own units, so the
-- Size it is drawn at counts.
function M.ToEditMode(key, f)
	local x, y = M.EditModeSpot(key)
	local eff = x and BT.Pill.Number(BT.Furniture.Call(f, "GetEffectiveScale"), nil)
	if not (x and eff and eff > 0) then
		return false
	end
	local corner = M.EDIT_MODE[key].corner
	f:ClearAllPoints()
	f:SetPoint(corner, UIParent, "BOTTOMLEFT", x / eff, y / eff)
	return true
end

-- whether block `key` goes where Edit Mode says rather than where it is
-- dragged
function M.FollowsEditMode(key)
	return M.EDIT_MODE[key] ~= nil and M.EditModeSpot(key) ~= nil
end

-- every block put at its Edit Mode spot again, after a fight if in one; not
-- while Edit Mode is open (it is done as it closes)
local function followNow()
	if not M.live or F.editMode then
		return
	end
	for key in pairs(M.EDIT_MODE) do
		if key == "target" then
			if M.singles.target then
				place("target", M.singles.target)
			end
		elseif M.holders[key] then
			M.PlaceHolder(key)
		end
	end
	-- the main tanks stand on the raid
	if M.holders.tanks then
		M.PlaceHolder("tanks")
	end
end
-- AND AGAIN A MOMENT LATER (Josh 2026-10-18: in the controller's layout the
-- party column sat above the player frame, over the resource display). A
-- frame Edit Mode places against another one - the controller layout's cast
-- bar on its action bar, say - is only where it ends up once that one has
-- been placed too, so it is read once more when the layout has settled.
local SETTLE = 0.5
local settling = false
function M.FollowEditMode()
	if not M.live or F.editMode then
		return false
	end
	if not settling and C_Timer and C_Timer.After then
		settling = true
		C_Timer.After(SETTLE, function()
			settling = false
			later("editmode", followNow)
		end)
	end
	return later("editmode", followNow)
end

-- our frames faded out or back: the singles, every group cell and the cast bar
function M.Fade(a)
	local function set(f)
		if f and f.SetAlpha then
			f:SetAlpha(a)
		end
	end
	for _, f in pairs(M.singles) do set(f) end
	for _, f in ipairs(M.GroupCells()) do set(f) end
	set(M.cast)
	-- and the made-up people and bosses from the Testing page
	for _, f in ipairs(M.previews or {}) do set(f) end
end

-- EDIT MODE OPEN: the game's frames out from where they were put away, so
-- they can be seen and dragged, and ours out of sight (Unit.lua's range
-- paint keeps them so while F.editMode is set)
-- how often each was heard, for the Testing page (M.EditModeSaid)
M.editModeSeen = { enter = 0, exit = 0 }

function M.EditModeEnter()
	M.editModeSeen.enter = M.editModeSeen.enter + 1
	-- once: it is heard both from the registry and from the manager's own
	if not M.live or F.editMode then
		return
	end
	F.editMode = true
	-- (one closed in a fight and opened again before it ended keeps its list)
	M.editModeOut = M.editModeOut or {}
	for _, group in ipairs(M.STANDS_FOR) do
		for _, name in ipairs(group.names) do
			if F.Unstow(name) then
				M.editModeOut[#M.editModeOut + 1] = name
			end
		end
	end
	M.Fade(0)
end

-- EDIT MODE CLOSED: the game's put away again, and ours back where it left them
function M.EditModeExit()
	M.editModeSeen.exit = M.editModeSeen.exit + 1
	-- HEARD TWICE, OWED ONCE (2026-12-21, review): in a fight the second word's
	-- job took the place of the first's, with nothing on its list, and the
	-- game's frames stayed up after the fight. What is owed is kept here until
	-- the job has run.
	M.editModeOwed = M.editModeOwed or F.editMode
	F.editMode = false
	later("editmode-exit", function()
		-- opened again before the fight ended: its own closing does this
		if F.editMode then
			return
		end
		local was, out = M.editModeOwed, M.editModeOut or {}
		M.editModeOwed, M.editModeOut = nil, nil
		for _, name in ipairs(out) do
			F.Stow(name)
		end
		-- and every one still meant to be away that Edit Mode took out, even
		-- if its opening went unheard; and once more a moment later, for any
		-- the client puts back as Edit Mode finishes closing
		local function sweep()
			for _, group in ipairs(M.STANDS_FOR) do
				for _, name in ipairs(group.names) do
					F.Restow(name)
				end
			end
		end
		sweep()
		if C_Timer and C_Timer.After then
			C_Timer.After(SETTLE, function()
				if not F.editMode then
					later("editmode-restow", sweep)
				end
			end)
		end
		if was then
			M.Fade(1)
		end
		M.FollowEditMode()
		M.PaintAll()
	end)
end

-- what Edit Mode was heard to do, for the Testing page's What loaded
function M.EditModeSaid()
	local seen = M.editModeSeen
	-- each block: the game's frame it goes by, and where that says, in
	-- pixels; or what was missing
	local parts = {}
	for _, key in ipairs({ "player", "party", "target", "raid", "boss", "cast" }) do
		local f = M.EditModeFrame(key)
		local x, y = M.EditModeSpot(key)
		local name = f and BT.Furniture.Call(f, "GetName")
		parts[#parts + 1] = ("%s %s"):format(key, not f and "no frame"
			or x and ("by %s at %d,%d"):format(type(name) == "string" and name or "?", math.floor(x + 0.5), math.floor(y + 0.5))
			or ("by %s, no place read"):format(type(name) == "string" and name or "?"))
	end
	return ("Edit Mode: opened %d, closed %d · %s"):format(seen.enter, seen.exit, table.concat(parts, " · "))
end
M.Status = M.EditModeSaid

-- the hooks, once: each Edit Mode frame's placing, and Edit Mode opening and
-- closing (the client's EventRegistry callbacks, "EditMode.Enter" and
-- "EditMode.Exit")
local hookedFrames = {}
function M.HookEditMode()
	for key in pairs(M.EDIT_MODE) do
		local f = M.EditModeFrame(key)
		if f and not hookedFrames[f] and type(f.ApplySystemAnchor) == "function" and hooksecurefunc then
			hookedFrames[f] = true
			hooksecurefunc(f, "ApplySystemAnchor", function()
				M.FollowEditMode()
			end)
		end
	end
	local reg = rawget(_G, "EventRegistry")
	if not M.editModeHooked and type(reg) == "table" and type(reg.RegisterCallback) == "function" then
		M.editModeHooked = true
		pcall(reg.RegisterCallback, reg, "EditMode.Enter", M.EditModeEnter, M)
		pcall(reg.RegisterCallback, reg, "EditMode.Exit", M.EditModeExit, M)
	end
	-- AND THE MANAGER'S OWN (Josh 2026-10-18: ours stayed up in Edit Mode, and
	-- the game's player frame flashed, as if the registry's word never came):
	-- its EnterEditMode and ExitEditMode, hooked, say the same
	local mgr = rawget(_G, "EditModeManagerFrame")
	if not M.managerHooked and type(mgr) == "table" and hooksecurefunc
		and type(mgr.EnterEditMode) == "function" and type(mgr.ExitEditMode) == "function" then
		M.managerHooked = true
		hooksecurefunc(mgr, "EnterEditMode", function() M.EditModeEnter() end)
		hooksecurefunc(mgr, "ExitEditMode", function() M.EditModeExit() end)
	end
	-- and a layout loaded or swapped: once the client has placed its frames
	if not M.editModeEvents then
		M.editModeEvents = CreateFrame("Frame")
		pcall(M.editModeEvents.RegisterEvent, M.editModeEvents, "EDIT_MODE_LAYOUTS_UPDATED")
		M.editModeEvents:SetScript("OnEvent", function()
			if C_Timer and C_Timer.After then
				C_Timer.After(0, M.FollowEditMode)
			else
				M.FollowEditMode()
			end
		end)
	end
end

-- shown by the client while the unit exists: a secure frame cannot be shown
-- or hidden from here in a fight, and RegisterUnitWatch does it in the client
local function watch(unit, on)
	local f = M.singles[unit]
	if not f then
		return
	end
	if on then
		-- the aura rows first, so the bind below points them at the unit
		if F.Auras then
			F.Auras.Attach(f, f.bmKind)
		end
		F.Bind(f, unit)
		if unit ~= "player" and RegisterUnitWatch then
			RegisterUnitWatch(f)
		else
			f:Show()
		end
	else
		if UnregisterUnitWatch then
			UnregisterUnitWatch(f)
		end
		f:Hide()
	end
end

-- ---------------------------------------------------------------------------
-- The groups
-- ---------------------------------------------------------------------------

M.headers = {}

-- a header, given attributes and nothing else
local function header(name, kind, attrs)
	local h = CreateFrame("Frame", name, UIParent, "SecureGroupHeaderTemplate")
	h.bmKind = kind
	h:SetAttribute("template", "SecureUnitButtonTemplate")
	h:SetAttribute("templateType", "Button")
	h:SetAttribute("point", "TOP")
	h:SetAttribute("unitsPerColumn", 5)
	h:SetAttribute("maxColumns", 1)
	for k, v in pairs(attrs) do
		h:SetAttribute(k, v)
	end
	return h
end

-- A PET AND A TARGET FOR EVERY MEMBER (Josh 2026-09-23). The pet's room is
-- kept whether there is a pet or not, so the party is evenly spaced and a
-- temporary pet does not shove everyone down; the target sits beside the
-- member, a bar and a name, which is how you see who is hitting the wrong
-- thing. Both are secure buttons parented to the member's, told to use its
-- unit plus a suffix - "party2" and "pet" is "partypet2" - so the client's
-- own code clicks and shows them, in a fight and through a reshuffle, with
-- no snippet. The client's show-and-hide for a unit (RegisterUnitWatch)
-- reads the unit the same way.
local PET_GAP, PET_H = 2, F.KINDS.gpet.h
M.PARTY_STEP = PET_GAP + PET_H + 6

function M.Minis(child, noPet)
	if child.bmTarget or inCombat() then
		return child
	end
	local minis = {}
	local pet
	if not noPet then
		pet = F.Build(child, "gpet", nil, true)
		pet:SetPoint("TOPRIGHT", child, "BOTTOMRIGHT", 0, -PET_GAP)
		minis[pet] = "pet"
	end
	local target = F.Build(child, "gtarget", nil, true)
	target:SetPoint("TOPLEFT", child, "TOPRIGHT", 4, 0)
	minis[target] = "target"
	for mini, suffix in pairs(minis) do
		mini:SetAttribute("useparent-unit", true)
		mini:SetAttribute("unitsuffix", suffix)
		F.Clicks(mini)
		if RegisterUnitWatch then
			RegisterUnitWatch(mini)
		end
		mini.bmWatched = true
	end
	child.bmPet, child.bmTarget = pet, target
	return child
end

-- NOT YOUR OWN TARGET (Josh 2026-09-23: "redundant since we have a separate
-- target frame"). Everybody else's target beside them says who is on what;
-- yours is the target frame. The party puts you first and keeps you there -
-- the header sorts by index and you are index nought - so the cell that is
-- yours does not change in a fight, and its target is simply not shown,
-- set out of combat whenever the cells are sorted. Your pet stays.
function M.SyncMinis(child)
	local target = child.bmTarget
	if not target or inCombat() then
		return
	end
	local want = child.bmUnit ~= nil and child.bmUnit ~= "player"
	if want and not target.bmWatched then
		if RegisterUnitWatch then
			RegisterUnitWatch(target)
		end
		target.bmWatched = true
	elseif not want and target.bmWatched then
		if UnregisterUnitWatch then
			UnregisterUnitWatch(target)
		end
		target.bmWatched = false
		target:Hide()
	end
end

-- every button a header has made, dressed and listening to its unit
function M.Sweep()
	if inCombat() then
		pending.sweep = M.Sweep
		return 0
	end
	local n = 0
	for _, h in ipairs(M.headers) do
		local kids = { h:GetChildren() }
		local changed = false
		for _, child in ipairs(kids) do
			if type(child) == "table" and child.GetAttribute and not child.bmDressed then
				F.Dress(child, h.bmKind)
				F.Clicks(child)
				-- (an error in a cell's aura rows does not end the sweep: the
				-- cell is dressed already and would never be swept again)
				if F.Auras then
					local okA, errA = pcall(F.Auras.Attach, child, h.bmKind)
					if not okA then
						BT.Err("unitframes.auras: " .. tostring(errA))
					end
				end
				if h.bmRole == "party" then
					M.Minis(child)
				elseif h.bmRole == "tanks" then
					-- a tank's target, and no pet: who is on what is the point
					M.Minis(child, true)
				end
				-- your own cell moves your block, not the party's
				M.Handle(child, h.bmHolder or h.bmRole)
				child:HookScript("OnAttributeChanged", function(self, name, value)
					if name == "unit" then
						F.Bind(self, value)
						M.SyncMinis(self)
					end
				end)
				changed = true
				n = n + 1
			end
			if type(child) == "table" and child.bmDressed then
				local unit = child:GetAttribute("unit")
				if unit ~= child.bmUnit then
					F.Bind(child, unit)
				elseif unit then
					F.Paint(child, F.Source(unit))
				end
				M.SyncMinis(child)
			end
		end
		-- a button that was sized after the header placed it: place them again
		if changed then
			h:SetAttribute("bmSized", n)
		end
	end
	return n
end

-- THE GROUPS, PACKED (Josh 2026-09-23: "arranging the raid groups by the
-- actual number group they belong to. We can skip rendering completely empty
-- groups though"). Each column is a header for one group number, so a member
-- is always in their own group's column and the columns stay in group order;
-- a group with nobody in it gives up its column, and the ones after it close
-- up. Groups 1 and 2 full and one member in 7: three columns, the third
-- being group 7. Read from the roster, and moved out of combat only - the
-- headers are secure. A roster that cannot be read leaves every group its
-- own column, as before.
M.RAID_STEP = RAID_W + RAID_GAP

function M.Occupied()
	if not (IsInRaid and IsInRaid()) then
		return nil
	end
	local n = GetNumGroupMembers and GetNumGroupMembers() or 0
	if type(n) ~= "number" or (issecretvalue and issecretvalue(n)) then
		return nil
	end
	local used = {}
	for i = 1, n do
		local ok, _, _, sub = pcall(GetRaidRosterInfo, i)
		if not ok or type(sub) ~= "number" or (issecretvalue and issecretvalue(sub)) then
			return nil
		end
		used[sub] = true
	end
	return used
end

-- where the columns go, given which groups are in use (nil: all of them);
-- returns the column each group gets and how many columns there are
function M.Columns(used)
	local at, n = {}, 0
	for g = 1, 8 do
		at[g] = n
		if not used or used[g] then
			n = n + 1
		end
	end
	return at, n
end

function M.PackRaid()
	return later("pack", function()
		local at, n = M.Columns(M.Occupied())
		for _, h in ipairs(M.headers) do
			local g = h.bmRole == "raid" and tonumber(h:GetAttribute("groupFilter"))
			if g then
				h:ClearAllPoints()
				h:SetPoint("TOPLEFT", holder("raid"), "TOPLEFT", at[g] * M.RAID_STEP, 0)
			end
		end
		-- the block, as wide as what is in it, for the outline while moving it
		holder("raid"):SetWidth(math.max(1, n) * M.RAID_STEP)
	end)
end

local function buildGroups()
	if #M.headers > 0 then
		return
	end
	-- the party without you: your cell is M.me, made below
	local party = header("BeebModParty", "party", {
		showParty = true, showPlayer = false, showRaid = false, showSolo = false, yOffset = -M.PARTY_STEP,
	})
	party:SetPoint("TOPLEFT", holder("party"), "TOPLEFT", 0, 0)
	party.bmRole = "party"
	M.headers[#M.headers + 1] = party
	-- the raid: a column per group, side by side, groups in order
	for g = 1, 8 do
		local h = header("BeebModRaid" .. g, "raid", {
			showRaid = true, showParty = false, showPlayer = true, groupFilter = tostring(g), yOffset = -2,
		})
		h.bmRole = "raid"
		M.headers[#M.headers + 1] = h
	end
	M.PackRaid()
	-- THE MAIN TANKS (Josh 2026-09-23): whoever the raid has marked as main
	-- tank, in a column above the raid, each with its target - the raid's
	-- own roleFilter, so the client keeps the list
	-- The column grows up from the raid, so the first tank is listed last:
	-- the first is still at the top, and the last is nearest the raid.
	local tanks = header("BeebModTanks", "tank", {
		showRaid = true, showParty = false, showPlayer = true, roleFilter = "MAINTANK",
		point = "BOTTOM", yOffset = 4, sortDir = "DESC",
	})
	tanks:SetPoint("BOTTOMLEFT", holder("tanks"), "BOTTOMLEFT", 0, 0)
	tanks.bmRole = "tanks"
	M.headers[#M.headers + 1] = tanks
	-- YOUR OWN CELL, A BLOCK OF ITS OWN (Josh 2026-11-15). Not a header: it
	-- has one unit, always you. A plain frame with the one secure button on
	-- it, listed with the headers so it is swept, painted, scaled and switched
	-- with the party as their cells are. Its role is the party's - the same
	-- switch, the same cell - and its block is yours. It is up in a raid too
	-- (M.Visibility).
	local me = CreateFrame("Frame", "BeebModMe", UIParent)
	me:SetSize(F.KINDS.party.w, F.KINDS.party.h)
	me:SetPoint("TOPLEFT", holder("player"), "TOPLEFT", 0, 0)
	me.bmKind, me.bmRole, me.bmHolder = "party", "party", "player"
	local cell = CreateFrame("Button", "BeebModMeCell", me, "SecureUnitButtonTemplate")
	cell:SetPoint("TOPLEFT", me, "TOPLEFT", 0, 0)
	cell:SetAttribute("unit", "player")
	M.me = me
	M.headers[#M.headers + 1] = me
	-- MAKE THEM ALL NOW (the startingIndex trick): a header only makes a
	-- button when there is a unit to put in it, and one made in a fight cannot
	-- be sized. Asked to start five before the first, it makes all of them.
	for _, h in ipairs(M.headers) do
		pcall(function()
			h:SetAttribute("startingIndex", -4)
			h:Show()
			h:SetAttribute("startingIndex", 1)
			h:Hide()
		end)
	end
	M.Sweep()
end

-- which headers show when, handed to the client: [group:raid] and friends are
-- conditions the client resolves itself, in or out of a fight
--
-- YOUR OWN CELL, IN A RAID TOO (Josh 2026-11-23, a battleground: "Player frame
-- not showing in raids"). It took the party's rule and went down with the
-- party column in a raid, and the game's player frame is put away, so the
-- only you left was a small cell in the raid's grid. It is up always.
function M.Visibility(h)
	if h == M.me then
		return "show"
	end
	if h.bmRole == "raid" or h.bmRole == "tanks" then
		return "[group:raid] show; hide"
	end
	return "[group:raid] hide; show"
end

local function drive(h, on)
	if not RegisterStateDriver then
		h:SetShown(on)
		return
	end
	if on then
		RegisterStateDriver(h, "visibility", M.Visibility(h))
	else
		if UnregisterStateDriver then
			UnregisterStateDriver(h, "visibility")
		end
		h:Hide()
	end
end

-- ---------------------------------------------------------------------------
-- The client's own, put away
-- ---------------------------------------------------------------------------

-- WHICH OF THE GAME'S FRAMES EACH OF OURS STANDS IN FOR (Josh 2026-09-23:
-- "Disabling unit frames (or the sub options) should restore the default
-- blizzard version"). The target, its target and the focus go while unit
-- frames are on at all; the rest go with the switch that puts ours in their
-- place - the party column has you and your pet in it, so the game's player
-- and pet frames go with Party. Switched off, the game's own come back.
-- (The combo points go with the target: the game's ComboFrame hangs by the
-- target frame but is not inside it, so it stayed up on its own beside ours -
-- Josh 2026-09-24. Ours are the row under the target.)
M.STANDS_FOR = {
	{ names = { "TargetFrame", "TargetFrameToT", "FocusFrame", "FocusFrameToT", "ComboFrame",
		"ComboPointPlayerFrame" } },
	{ switch = "party", names = { "PlayerFrame", "PetFrame", "PartyFrame", "CompactPartyFrame" } },
	{ switch = "boss", names = { "Boss1TargetFrame", "Boss2TargetFrame", "Boss3TargetFrame",
		"Boss4TargetFrame", "Boss5TargetFrame" } },
	{ switch = "raid", names = { "CompactRaidFrameManager", "CompactRaidFrameContainer" } },
	{ switch = "cast", names = { "PlayerCastingBarFrame", "CastingBarFrame" } },
}

-- PUT AWAY, NOT TAKEN APART (Josh 2026-09-23). A frame of the game's used to
-- be unregistered from everything and hidden, which could not be undone
-- short of a /reload. Now it is only moved under a parent that is never
-- shown: it goes on hearing its events and keeping itself up to date, out of
-- sight, and moving it back under its own parent is all it takes to have it
-- back as it was. Protected ones are moved out of combat only.
local hider

function F.Stow(name)
	local f = _G[name]
	if type(f) ~= "table" or not f.SetParent or f.bmStowed then
		return false
	end
	-- UNDER UIPARENT, HIDDEN (2026-10-18, Edit Mode): a frame put away keeps
	-- the scale it would have had, so where Edit Mode puts it reads true
	-- (M.EditModeSpot); under a frame with no parent it lost UIParent's
	hider = hider or CreateFrame("Frame", nil, UIParent)
	hider:Hide()
	local okP, home = pcall(f.GetParent, f)
	f.bmHome = (okP and home ~= hider) and home or UIParent
	pcall(f.SetParent, f, hider)
	-- only once it is there: a move the client refused (a protected frame,
	-- in a fight) is not a stow, and is tried again next time
	local okN, now = pcall(f.GetParent, f)
	if not (okN and now == hider) then
		return false
	end
	f.bmStowed = true
	-- the client puts some of them back under UIParent (Edit Mode does): back
	-- under the hider they go while they are meant to be away, when it is safe
	if hooksecurefunc and not f.bmHooked then
		f.bmHooked = hooksecurefunc(f, "SetParent", function(self, parent)
			-- NOT WHILE EDIT MODE IS OPEN: Edit Mode takes the frame out to be
			-- moved. By our own word that it is open (M.EditModeEnter), not the
			-- manager's IsEditModeActive (Josh 2026-10-18: "Default player frame
			-- is now sitting on top of ours"): that stays true while Edit Mode
			-- is only put aside for another panel, and kept the frame out after
			if F.editMode then
				return
			end
			if self.bmStowed and parent ~= hider then
				later("restow" .. name, function()
					if self.bmStowed then
						pcall(self.SetParent, self, hider)
					end
				end)
			end
		end)
	end
	return true
end

-- a frame meant to be away, under its hider again if something took it out
-- (Edit Mode does); whether it was moved
function F.Restow(name)
	local f = _G[name]
	if type(f) ~= "table" or not f.bmStowed or not hider then
		return false
	end
	local ok, now = pcall(f.GetParent, f)
	if ok and now == hider then
		return false
	end
	pcall(f.SetParent, f, hider)
	return true
end

function F.Unstow(name)
	local f = _G[name]
	if type(f) ~= "table" or not f.bmStowed then
		return false
	end
	f.bmStowed = false
	pcall(f.SetParent, f, f.bmHome or UIParent)
	return true
end

-- A SHAMAN'S TOTEMS (a player on CurseForge, 2026-11-06: "as a shaman it
-- removes the icon u click to despawn the totem"). The game's TotemFrame
-- hangs under its player frame, which is put away with the rest
-- (M.STANDS_FOR), so the totems went with it, and the right-click that
-- destroys one. Only the game's own buttons may destroy a totem, so the
-- game's frame is kept and moved out: off the player frame's bottom row (its
-- manager skips a frame marked ignoreFramePositionManager:
-- Blizzard_ManagedFrameSystem, AddManagedFrame) and onto the screen, just
-- above your own frame. It is not a secure frame, so it may
-- move in a fight too.
M.TOTEM_SCALE = 0.8
-- above your block, clear of the time under each button
M.TOTEM_AT = { -12, 12 }
function M.KeepTotems(on)
	local t = rawget(_G, "TotemFrame")
	if type(t) ~= "table" or type(t.SetParent) ~= "function" then
		return false
	end
	if on then
		if not t.bmKept then
			local ok, home = pcall(t.GetParent, t)
			t.bmHome = ok and home or nil
			t.bmKept = true
		end
		t.ignoreFramePositionManager = true
		pcall(t.SetParent, t, UIParent)
		pcall(t.SetScale, t, M.TOTEM_SCALE)
		t:ClearAllPoints()
		t:SetPoint("BOTTOMLEFT", holder("player"), "TOPLEFT", M.TOTEM_AT[1], M.TOTEM_AT[2])
		return true
	end
	if not t.bmKept then
		return false
	end
	t.bmKept = false
	t.ignoreFramePositionManager = nil
	pcall(t.SetScale, t, 1)
	t:ClearAllPoints()
	pcall(t.SetParent, t, t.bmHome or UIParent)
	-- back on the player frame's bottom row, if it is up now; otherwise the
	-- row takes it the next time it shows (ManagedFrameMixin:OnShow)
	local container = rawget(_G, "PlayerBottomManagedFrameContainer")
	if type(container) == "table" and type(container.AddManagedFrame) == "function" then
		pcall(container.AddManagedFrame, container, t)
	end
	return true
end

-- every one of the game's frames away or back, as the switches say; how many
-- were put away and how many brought back
function M.Stow()
	local away, back = 0, 0
	for _, group in ipairs(M.STANDS_FOR) do
		local on = M.live and (group.switch == nil or opt(group.switch, true))
		for _, name in ipairs(group.names) do
			if on then
				away = away + (F.Stow(name) and 1 or 0)
			else
				back = back + (F.Unstow(name) and 1 or 0)
			end
		end
	end
	-- the totems stay out while the player frame is away (M.KeepTotems)
	local pf = rawget(_G, "PlayerFrame")
	M.KeepTotems(type(pf) == "table" and pf.bmStowed == true)
	return away, back
end

-- ---------------------------------------------------------------------------
-- Keeping them current
-- ---------------------------------------------------------------------------

-- for What loaded: cells dressed, and dispel marks the game kept from us
-- (Auras.lua, A.forbidden)
function M.Status()
	local cells, rows = 0, 0
	for _, child in ipairs(M.GroupCells()) do
		cells = cells + 1
		rows = rows + (child.bmAuras and 1 or 0)
	end
	local said = ("group cells %d, with aura rows %d · dispel marks the game kept back: %d"):format(cells, rows,
		F.Auras and F.Auras.forbidden or 0)
	if F.HiddenSaid then
		said = said .. " · " .. F.HiddenSaid()
	end
	-- after where Edit Mode has the blocks (M.EditModeSaid)
	local ok, edit = pcall(M.EditModeSaid)
	return (ok and type(edit) == "string") and (edit .. " · " .. said) or said
end

function M.PaintSingles()
	for unit, f in pairs(M.singles) do
		if f:IsShown() or unit == "targettarget" then
			F.Paint(f, F.Source(unit))
		end
	end
end

-- the cells of a column that is down are not painted: the party's in a raid,
-- the raid's in a party. Each is painted as it shows (the OnShow hook in
-- F.Dress).
function M.PaintAll()
	M.PaintSingles()
	for _, h in ipairs(M.headers) do
		if h:IsShown() then
			for _, child in ipairs({ h:GetChildren() }) do
				if type(child) == "table" and child.bmUnit then
					F.Paint(child, F.Source(child.bmUnit))
				end
			end
		end
	end
end

-- THE MASTER LOOTER (Josh 2026-09-23): the loot method says who, as a party
-- index or a raid index, and that is turned into the token their cell has
function M.UpdateLooter()
	local method, partyID, raidID
	local ok
	if C_PartyInfo and C_PartyInfo.GetLootMethod then
		ok, method, partyID, raidID = pcall(C_PartyInfo.GetLootMethod)
	elseif GetLootMethod then
		ok, method, partyID, raidID = pcall(GetLootMethod)
	end
	local master = (Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter) or 2
	F.masterLooter = nil
	if ok and (method == "master" or method == master) then
		if IsInRaid and IsInRaid() and type(raidID) == "number" then
			F.masterLooter = "raid" .. raidID
		elseif type(partyID) == "number" then
			F.masterLooter = partyID == 0 and "player" or ("party" .. partyID)
		end
	end
	return F.masterLooter
end

local SHARED = {
	"PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_TARGET", "UNIT_PET",
	"GROUP_ROSTER_UPDATE", "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "READY_CHECK",
	"READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "INSTANCE_ENCOUNTER_ENGAGE_UNIT",
	"PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
	"PARTY_LOOT_METHOD_CHANGED", "INCOMING_RESURRECT_CHANGED", "INCOMING_SUMMON_CHANGED",
	-- into an inn or a city and out again: the Zzz on your own cell
	"PLAYER_UPDATE_RESTING",
	-- a role given or changed: the icon before a party or raid member's name
	"PLAYER_ROLES_ASSIGNED",
}
-- YOURS ALONE (Josh 2026-09-23, audit): these were heard for every unit in
-- range - every cast in a raid, every mob's threat - and all but yours were
-- thrown away after the handler had run
local PLAYER_ONLY = {
	"UNIT_POWER_FREQUENT", "UNIT_DISPLAYPOWER", "UNIT_THREAT_SITUATION_UPDATE",
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_CHANNEL_STOP",
	-- your level: how hard everyone else's is, in its colour
	"UNIT_LEVEL",
}

local ENEMY_FRAMES = { "target", "focus", "boss1", "boss2", "boss3", "boss4", "boss5" }

-- every group cell there is, in every header (not `Cells`: that name is the
-- dock's question to a module, UI/Dock.lua B.Rebuild)
function M.GroupCells()
	local out = {}
	for _, h in ipairs(M.headers) do
		for _, child in ipairs({ h:GetChildren() }) do
			if type(child) == "table" and child.bmUnit ~= nil then
				out[#out + 1] = child
			end
		end
	end
	return out
end

-- YOUR HEAL, WHILE YOU CAST IT (F.HealOf, Unit.lua): what its tooltip says it
-- heals for, kept from the cast's start to its end. Every frame's health is
-- painted again when it changes: which frame the heal is going to is the
-- client's secret, so each one is given the number and the client shows it on
-- the right one.
local HEAL_ENDS = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_INTERRUPTED = true }
function M.MyHeal(event, spellID)
	local was = F.myHeal
	if event == "UNIT_SPELLCAST_START" then
		F.myHeal = F.HealOf(spellID)
	elseif HEAL_ENDS[event] then
		-- STILL CASTING, SO IT WAS ANOTHER ATTEMPT THAT FAILED (review
		-- 2026-12-12, as M.CastEvent has it): a key pressed mid-cast fails that
		-- spell, not this one, and the heal went back to the game's own number
		-- with the cast going on
		if event ~= "UNIT_SPELLCAST_STOP" and UnitCastingInfo and UnitCastingInfo("player") then
			return false
		end
		F.myHeal = nil
	end
	if F.myHeal == was then
		return false
	end
	for _, child in ipairs(M.GroupCells()) do
		if child.bmDressed and child:IsVisible() then
			F.PaintHealth(child, F.Source(child.bmUnit))
		end
	end
	for key, f in pairs(M.singles) do
		if type(f) == "table" and f.bmDressed and f:IsShown() then
			F.PaintHealth(f, F.Source(key))
		end
	end
	return true
end

-- the white outline on whichever cell is your target, and nothing else
function M.PaintOutlines()
	for _, child in ipairs(M.GroupCells()) do
		if child.outline and child:IsVisible() then
			F.AlphaFrom(child.outline, F.Source(child.bmUnit):IsTarget(), 1, 0)
		end
	end
end

-- ONE PAINT FOR A BURST (Josh 2026-09-23, audit): a ready check answered by
-- forty people was forty full repaints of every frame in the raid
local paintQueued, rosterQueued = false, false
function M.QueuePaint()
	if paintQueued then
		return
	end
	if not (C_Timer and C_Timer.After) then
		M.PaintAll()
		return
	end
	paintQueued = true
	C_Timer.After(0, function()
		paintQueued = false
		if M.live then
			M.PaintAll()
		end
	end)
end

-- and a roster that changes in a burst (a raid forming) is read once
function M.QueueRoster()
	if rosterQueued then
		return
	end
	local function run()
		rosterQueued = false
		if M.live then
			M.UpdateLooter()
			M.PackRaid()
			-- the game's party frame is as tall as who is in it, so its
			-- top left may have moved (M.EDIT_MODE.party)
			M.FollowEditMode()
			-- the same tokens may be other people now: every cell jumps, and
			-- reads its auras again (the rows only move on by themselves when
			-- the token does)
			for _, child in ipairs(M.GroupCells()) do
				F.Fresh(child)
				F.Fresh(child.bmPet)
				F.Fresh(child.bmTarget)
				if F.Auras then
					F.Auras.Refresh(child)
				end
			end
			-- ONE PAINT A CELL (Josh 2026-09-30, review): the sweep paints
			-- every cell it binds or finds bound, and every cell was painted
			-- again after it. In a fight the sweep waits for the end of it (it
			-- dresses secure buttons), and the paint is all there is.
			M.Sweep()
			if inCombat() then
				M.PaintAll()
			else
				M.PaintSingles()
			end
		end
	end
	if not (C_Timer and C_Timer.After) then
		run()
		return
	end
	rosterQueued = true
	C_Timer.After(0.1, run)
end

local function onEvent(_, event, unit, powerType, third)
	if not M.live then
		return
	end
	if event == "PLAYER_REGEN_ENABLED" then
		-- the queue has been drained by then (see `drain`, made first)
		M.QueuePaint()
	elseif event == "PLAYER_UPDATE_RESTING" or event == "PLAYER_ROLES_ASSIGNED" then
		-- resting or not: the Zzz on your own cell; a role: the icon before a name
		M.QueuePaint()
	elseif event == "PLAYER_TARGET_CHANGED" then
		-- the same token, somebody else: the client reads the auras again
		if F.Auras then
			F.Auras.Refresh(M.singles.target)
		end
		for _, key in ipairs({ "target", "targettarget" }) do
			if M.singles[key] then
				F.Fresh(M.singles[key])
				F.Paint(M.singles[key], F.Source(key))
			end
		end
		-- the outline on whoever you have targeted in the group - only the
		-- outlines: repainting every cell of a raid on each click of a
		-- healer's was the costliest thing a target change did
		M.PaintOutlines()
	elseif event == "PLAYER_FOCUS_CHANGED" then
		if F.Auras then
			F.Auras.Refresh(M.singles.focus)
		end
		F.Fresh(M.singles.focus)
		F.Paint(M.singles.focus, F.Source("focus"))
	elseif event == "UNIT_TARGET" then
		if unit == "target" then
			F.Fresh(M.singles.targettarget)
			F.Paint(M.singles.targettarget, F.Source("targettarget"))
			return
		end
		-- ONLY WHO HAS A TARGET BESIDE THEM (Josh 2026-09-30, review): this is
		-- heard for every unit the client tracks - every nameplate in a pull -
		-- and each one walked every cell of every header. A target is shown
		-- beside a party member and a main tank, and only while their column
		-- is up.
		if not (unit == "player" or (type(unit) == "string" and (unit:find("^party%d") or unit:find("^raid%d")))) then
			return
		end
		for _, h in ipairs(M.headers) do
			if (h.bmRole == "party" or h.bmRole == "tanks") and h:IsShown() then
				for _, child in ipairs({ h:GetChildren() }) do
					if type(child) == "table" and child.bmUnit == unit and child.bmTarget then
						F.Fresh(child.bmTarget)
						F.Paint(child.bmTarget, F.Source(F.TargetOf(unit)))
					end
				end
			end
		end
	elseif event == "UNIT_PET" then
		for _, child in ipairs(M.GroupCells()) do
			if child.bmPet and child.bmUnit == unit then
				F.Fresh(child.bmPet)
				F.Paint(child.bmPet, F.Source(F.PetOf(unit)))
			end
		end
	elseif event == "UNIT_THREAT_SITUATION_UPDATE" then
		-- an enemy's ring is YOUR threat on it, which moves when yours does
		-- (this is registered for you alone; an enemy frame hears its own
		-- unit's threat list itself)
		for _, key in ipairs(ENEMY_FRAMES) do
			local f = M.singles[key]
			-- the ring and the figure alone (F.PaintThreat, 2026-10-05, audit)
			if f and f:IsShown() and f.bmDressed then
				F.PaintThreat(f, F.Source(key))
			end
		end
	elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_DISPLAYPOWER" then
		-- combo points live on the target frame (there is none yet when the
		-- frames were switched on in a fight). A rogue's energy ticking is not
		-- a point, and laid the row out again with every tick; a druid going
		-- into cat form or out of it is said by the second event.
		if unit == "player" and M.singles.target and not F.NotCombo(powerType) then
			F.PaintCombo(M.singles.target, F.Source("target"))
		end
	elseif event == "UNIT_LEVEL" then
		-- YOUR LEVEL COLOURS THEIRS (2026-10-17, audit): every level on the
		-- frames is coloured by how far it is from yours, and each frame only
		-- hears its own unit's level
		if unit == "player" then
			M.QueuePaint()
		end
	elseif event == "READY_CHECK_FINISHED" then
		M.PaintAll()
		if C_Timer and C_Timer.After then
			C_Timer.After(6, M.PaintAll)
		end
	elseif event:find("^UNIT_SPELLCAST") then
		if unit == "player" then
			M.CastEvent(event)
			-- (a cast's third word is its spell)
			M.MyHeal(event, third)
		end
	elseif event == "PARTY_LOOT_METHOD_CHANGED" then
		M.UpdateLooter()
		M.QueuePaint()
	elseif event == "GROUP_ROSTER_UPDATE" then
		M.QueueRoster()
	elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
		-- the boss slots dealt again: whoever is in each now, from where they
		-- are, and their auras read again - the same token, somebody else
		for n = 1, 5 do
			local f = M.singles["boss" .. n]
			F.Fresh(f)
			if F.Auras then
				F.Auras.Refresh(f)
			end
		end
		M.QueuePaint()
	else
		-- ready checks answered one by one, a summon or a resurrection per
		-- member, markers: a burst of these is one paint, a frame later
		M.QueuePaint()
	end
end

-- a header's cells, taken as they come (2026-11-11, audit): a list of them
-- was built for every header four times a second and thrown away
local function tickCells(groupFar, ...)
	for i = 1, select("#", ...) do
		local child = select(i, ...)
		if type(child) == "table" and child.bmUnit and child:IsShown() then
			local src = F.Source(child.bmUnit)
			F.AlphaFrom(child, src:InRange(), 1, groupFar)
			if F.Auras then
				F.Auras.Sight(child, child.bmUnit)
			end
			if child.bmTarget and child.bmTarget:IsShown() then
				F.PaintHealth(child.bmTarget, F.Source(child.bmTarget.bmUnit))
			end
		end
	end
end

-- The target of target has no events of its own, and range in a group moves
-- without telling anyone: both are asked again four times a second.
local function tick()
	if not M.live then
		return
	end
	-- THE HEALTH, NOT THE WHOLE FRAME (2026-10-05, audit): a unit like the
	-- target's target hears no events of its own, so its bar is moved here -
	-- but who it is arrives as UNIT_TARGET, which paints it whole, and its
	-- name was written again four times a second for nothing. F.PaintHealth
	-- paints it whole when its state changes (a death, offline).
	local tot = M.singles.targettarget
	if tot and tot:IsShown() then
		F.PaintHealth(tot, F.Source("targettarget"))
	end
	-- and reach, which changes with every step and tells nobody - faded as
	-- far as the setting says, as a paint fades it: the strong figures that
	-- stood here undid a light or medium fade four times a second
	-- (the target's target too, 2026-10-17, audit: a paint fades it, and
	-- skipped here its fade moved only when its unit did)
	-- NOT WHILE EDIT MODE IS OPEN (Josh 2026-10-18: "The player frame is
	-- turning on and off about 3 times per second"): this fade set ours back
	-- in sight four times a second, and the paint put them out again
	if F.editMode then
		return
	end
	local far, groupFar = F.Far(false), F.Far(true)
	for key, f in pairs(M.singles) do
		if f:IsShown() then
			F.AlphaFrom(f, F.Source(key):InRange(), 1, far)
			if F.Auras then
				F.Auras.Sight(f, key)
			end
		end
	end
	for _, h in ipairs(M.headers) do
		if h:IsShown() then
			tickCells(groupFar, h:GetChildren())
		end
	end
end
M.Tick = tick

-- ---------------------------------------------------------------------------
-- On, off
-- ---------------------------------------------------------------------------

-- a frame's aura rows reading, or put away with it (A.Pause in Auras.lua);
-- this runs out of combat, from the queue above
local function pauseAuras(f, paused)
	if F.Auras and type(f) == "table" then
		F.Auras.Pause(f, paused)
	end
end

function M.Apply()
	if not M.live then
		return
	end
	pending.off = nil
	later("apply", function()
		if not M.live then
			return
		end
		buildSingles()
		for _, pair in ipairs(SINGLES) do
			local unit = pair[1]
			local on = true
			if unit:find("^boss") then
				on = opt("boss", true)
			end
			watch(unit, on)
			pauseAuras(M.singles[unit], not on)
		end
		buildGroups()
		for _, h in ipairs(M.headers) do
			local on = opt(h.bmRole, true)
			drive(h, on)
			for _, child in ipairs({ h:GetChildren() }) do
				pauseAuras(child, not on)
			end
		end
		M.BuildCast()
		if M.cast and not opt("cast", true) then
			M.cast.casting = nil
			M.cast:SetScript("OnUpdate", nil)
			M.cast:Hide()
		end
		M.Stow()
		M.Sweep()
		M.UpdateLooter()
		M.HookEditMode()
		M.ApplyScale()
		M.PaintAll()
	end)
end

function M:OnEnable()
	M.live = true
	if not M.events then
		M.events = CreateFrame("Frame")
		for _, event in ipairs(SHARED) do
			pcall(M.events.RegisterEvent, M.events, event)
		end
		for _, event in ipairs(PLAYER_ONLY) do
			local ok = M.events.RegisterUnitEvent and pcall(M.events.RegisterUnitEvent, M.events, event, "player")
			if not ok then
				pcall(M.events.RegisterEvent, M.events, event)
			end
		end
		M.events:SetScript("OnEvent", onEvent)
	end
	if not M.ticker and C_Timer and C_Timer.NewTicker then
		M.ticker = C_Timer.NewTicker(0.25, tick)
	end
	M.Apply()
	-- and every frame once more a moment later: a name written in the first
	-- second of a session, before its face has loaded, is written again here
	-- rather than whenever that unit next changes (see WriteName in Unit.lua)
	if C_Timer and C_Timer.After then
		C_Timer.After(2, function()
			if M.live then
				M.PaintAll()
			end
		end)
	end
end

function M:OnBind()
	if BT.Enabled("unitframes") then
		M:OnEnable()
	end
end

function M:OnDisable()
	M.live = false
	M.Preview(nil)
	pending.apply = nil
	later("off", function()
		if M.live then
			return
		end
		for _, pair in ipairs(SINGLES) do
			watch(pair[1], false)
			pauseAuras(M.singles[pair[1]], true)
		end
		for _, h in ipairs(M.headers) do
			drive(h, false)
			for _, child in ipairs({ h:GetChildren() }) do
				pauseAuras(child, true)
			end
		end
		if M.cast then
			M.cast.casting = nil
			M.cast:SetScript("OnUpdate", nil)
			M.cast:Hide()
		end
		-- and the game's own, back where they were
		M.Stow()
	end)
end

-- the theme changed: the surfaces repaint themselves, the bars are asked
function M.Restyle()
	if M.live then
		M.PaintAll()
	end
	for _, f in ipairs(M.previews or {}) do
		if f.bmSrc then
			F.Paint(f, f.bmSrc)
		end
	end
end

-- ---------------------------------------------------------------------------
-- A preview: Made-up people, on the Testing page
-- ---------------------------------------------------------------------------

-- Made-up people in a made-up raid, drawn by the same code with plain numbers
-- where the client's secrets would be. A preview is not a secure frame and
-- clicks nothing.
-- spells for the made-up auras, by id: their pictures are the client's own
local SP = {
	renew = 139, rejuv = 774, shield = 17, regrowth = 8936, might = 19740, fortitude = 1243,
	poison = 2818, pain = 589, corruption = 172, curse = 19703, doom = 19702, hamstring = 1715,
	infected = 3427, rend = 772, frenzy = 8269, shout = 6673, defensive = 71,
	rupture = 1943, expose = 8647, sunder = 7386, fire = 770, garrote = 703, nova = 122,
}

local SKULL = { name = "Edwin VanCleef", reaction = "hostile", hp = 64, marker = 8 }
-- SHIELDS, EVERY WAY ONE IS DRAWN (Josh 2026-10-04: "add some shields to the
-- Made-up people"): Brannoc's fits after his heal, Ashby's straight after
-- the health, Maelis's is too big for what she is missing and lies back over
-- a priest's white bar, and Ysolde's is on a full bar. The raid's warriors
-- carry them too, and the made-up target one too big to fit.
local PARTY = {
	{ name = "Brannoc", class = "WARRIOR", level = 34, hp = 64, max = 1480, heal = 24, mine = 12, shield = 8, aggro = 3, leader = true, ml = true, role = "TANK",
		aim = SKULL, auras = { debuffs = { { spell = SP.poison, type = "Poison", count = 3 } },
			mine = { { spell = SP.renew }, { spell = SP.shield } }, dispel = "Poison" } },
	-- the one with something you could remove, to show the mark
	-- and a summon waiting for her
	{ name = "Maelis", class = "PRIEST", level = 33, hp = 92, max = 760, mana = 58, summon = 1, heal = 20, shield = 30, role = "HEALER",
		aim = { name = "Brannoc", class = "WARRIOR", hp = 64 },
		auras = { debuffs = { { spell = SP.pain, type = "Magic" }, { spell = SP.hamstring } }, dispel = "Magic" } },
	-- the one on the wrong target, which is what the column is for
	{ name = "Ysolde", class = "MAGE", level = 35, hp = 100, max = 720, mana = 71, target = true, shield = 15, role = "DAMAGER",
		aim = { name = "Defias Blackguard", reaction = "hostile", hp = 100 },
		auras = { debuffs = { { spell = SP.infected, type = "Disease" } }, mine = { { spell = SP.shield } },
			dispel = "Disease" } },
	-- a hunter, with a boar that is only content: the happiness square
	{ name = "Ashby", class = "HUNTER", level = 32, hp = 47, max = 1210, mana = 80, shield = 20, role = "DAMAGER", aim = SKULL,
		pet = { name = "Bristleback", reaction = "friendly", hp = 83, happy = 2, power = "FOCUS", mana = 60 },
		auras = { debuffs = { { spell = SP.corruption, type = "Curse" } }, mine = { { spell = SP.rejuv } },
			dispel = "Curse" } },
}
local RAID_CLASSES = { "WARRIOR", "PRIEST", "PALADIN", "DRUID", "MAGE", "WARLOCK", "HUNTER", "ROGUE" }
local RAID_NAMES = {
	"Brannoc", "Hollis", "Maelis", "Pellam", "Thessaly", "Garrow", "Tamsin", "Sefa", "Isolt", "Fennick",
	"Odric", "Kestrel", "Orla", "Gerard", "Arwel", "Dunmore", "Rook", "Wenna", "Ansel", "Briony",
	"Ysolde", "Quill", "Emeric", "Aldith", "Merrin", "Sabine", "Tobiah", "Nell", "Corwen", "Liesl",
	"Morwen", "Draxis", "Hesper", "Vey", "Ashby", "Lark", "Wystan", "Beeb", "Corvin", "Slate",
}
local BOSSES = {
	{ name = "Lucifron", level = -1, classification = "worldboss", reaction = "hostile", hp = 38, marker = 8,
		-- one the game calls important, for the red rim (Unit.lua, F.IMPORTANT)
		cast = { name = "Impending Doom", p = 0.6, shielded = true, important = true },
		auras = {} },
	{ name = "Flamewaker Protector", level = 62, classification = "elite", reaction = "hostile", hp = 100, marker = 7,
		auras = {} },
	-- a rare, for the silver beside the gold
	{ name = "Mazzranache", level = 20, classification = "rare", reaction = "hostile", hp = 55, auras = {} },
	{ name = "Flamewaker Protector", level = 62, classification = "elite", reaction = "hostile", hp = 12, marker = 6,
		-- low, and enraged: the one mechanic worth showing beside it
		cast = { name = "Cleave", p = 0.3 }, auras = { mechanics = { { spell = SP.frenzy, type = "Enrage" } } } },
}

M.previews = {}

-- MADE ONCE, DRAWN AGAIN (Josh 2026-09-30, review). Every redraw - each
-- switch, segment or fade clicked while the preview is up - built a new set
-- of frames and hid the old, and the client never gives a frame back: some
-- forty-five frames of a raid's worth, each with its bars, icons and lanes,
-- a click. They are kept by kind and handed out again in turn.
M.pool = {}
local used = {}

local function preview(kind, d, point, handle)
	M.pool[kind] = M.pool[kind] or {}
	used[kind] = (used[kind] or 0) + 1
	local f = M.pool[kind][used[kind]]
	if not f then
		f = F.Build(UIParent, kind, nil, false)
		M.pool[kind][used[kind]] = f
	end
	f:ClearAllPoints()
	f:SetPoint(unpack(point))
	-- a made-up pet or target moves the party it hangs off; the made-up
	-- target frame moves nothing
	local key = handle or ((kind == "gpet" or kind == "gtarget") and "party") or (kind == "tank" and "tanks") or kind
	M.Handle(f, key)
	-- and one drawn before beside a tank moves whichever block it is in now
	if f.bmHandle and HOLDERS[key] then
		f.bmHandle = key
	end
	f:SetFrameStrata("MEDIUM")
	f:SetScale(M.Scale())
	F.Paint(f, F.Fake(d))
	-- a frame drawn before for somebody else puts away what they had
	if F.Auras and (d.auras or f.bmFakeAuras or f.bmFakeDispel) then
		F.Auras.Show(f, kind, d.auras or {})
	end
	-- and the bars of your heals or damage over time, part run down
	if F.Timers and not d.dead and not d.offline then
		F.Timers.Show(f, kind, d)
	elseif f.bmFakeTimers then
		for _, t in ipairs(f.bmFakeTimers) do
			t:Hide()
		end
	end
	f:Show()
	M.previews[#M.previews + 1] = f
	return f
end

-- WHERE A PREVIEW HANGS (Josh 2026-09-23, audit): the holders are what the
-- secure headers are anchored to, and placing one again in a fight is moving
-- a frame the client guards. Out of a fight a holder is placed as saved; in
-- one it is used where it already is.
local function spot(key)
	if inCombat() then
		return holder(key)
	end
	return M.PlaceHolder(key)
end

-- "party", "raid" or nil for none
-- the made-up people drawn again, as they are now (a choice changed)
function M.RefreshPreview()
	if M.previewing then
		M.Preview(M.previewing)
	end
end

function M.Preview(what)
	for _, f in ipairs(M.previews) do
		f:Hide()
	end
	M.previews = {}
	for kind in pairs(used) do
		used[kind] = 0
	end
	if M.cast then
		M.cast.casting = nil
	end
	M.previewing = what
	if not what then
		return 0
	end
	if what == "party" then
		-- the party's block: your real frame is in its own (HOLDERS.player)
		for i, d in ipairs(PARTY) do
			local cell = preview("party", d, { "TOPLEFT", spot("party"), "TOPLEFT", 0,
				-(i - 1) * (F.KINDS.party.h + M.PARTY_STEP) })
			if d.pet then
				preview("gpet", d.pet, { "TOPRIGHT", cell, "BOTTOMRIGHT", 0, -PET_GAP })
			end
			if d.aim then
				preview("gtarget", d.aim, { "TOPLEFT", cell, "TOPRIGHT", 4, 0 })
			end
		end
	else
		-- group 6 is left empty, to show the columns closing up: groups 7 and
		-- 8 are drawn in the sixth and seventh
		local at, cols = M.Columns({ true, true, true, true, true, false, true, true })
		if not inCombat() then
			spot("raid"):SetWidth(cols * M.RAID_STEP)
		end
		M.raidCells = {}
		for i, name in ipairs(RAID_NAMES) do
			local g, slot = math.floor((i - 1) / 5), (i - 1) % 5
			-- nobody in group 6
			if g + 1 ~= 6 then
				local class = RAID_CLASSES[(i % #RAID_CLASSES) + 1]
				local d = {
					name = name, class = class, max = 4000 + (i * 137) % 3500,
					hp = (i % 7 == 0) and 22 or (i % 3 == 0 and 71 or 100),
					dead = i == 39 or i == 36, offline = i == 34, range = not (i == 22 or i == 35), aggro = i == 1 and 3 or nil,
					heal = i == 1 and 18 or nil, mine = i == 1 and 9 or nil, shield = i == 1 and 8 or nil, charmed = i == 2, leader = i == 1,
					target = i == 21, marker = i == 1 and 1 or nil,
					-- a resurrection on its way to the dead, and a summon in each of
					-- its states - waiting, taken, turned down - along the last group
					-- (and one being cast on the other dead one)
					rez = i == 39, raising = i == 36, summon = ({ [37] = 1, [38] = 2, [40] = 3 })[i], ml = i == 3,
					role = (i == 1 or class == "WARRIOR") and "TANK"
						or (class == "PRIEST" or class == "DRUID") and "HEALER" or "DAMAGER",
				}
				-- EVERY TYPE, SIDE BY SIDE: every third member carries one, the five
				-- in turn - magic, curse, poison, disease, and a bleed, which nothing
				-- removes in this ruleset but is drawn so its pattern can be seen
				local auras = { debuffs = {}, mine = {} }
				if i % 3 == 0 then
					local kinds = {
						{ "Magic", SP.doom }, { "Curse", SP.curse }, { "Poison", SP.poison },
						{ "Disease", SP.infected }, { "Bleed", SP.rend },
					}
					local k = kinds[((i / 3) - 1) % #kinds + 1]
					auras.debuffs[#auras.debuffs + 1] = { spell = k[2], type = k[1] }
					auras.dispel = k[1]
				end
				if d.class == "WARRIOR" or i <= 2 then
					auras.mine = { { spell = SP.renew }, { spell = SP.shield } }
					-- and the shield their aura says they have, a different size each
					d.shield = d.shield or (8 + (i * 7) % 24)
				end
				d.auras = auras
				M.raidCells[i] = preview("raid", d, { "TOPLEFT", spot("raid"), "TOPLEFT", at[g + 1] * M.RAID_STEP,
					-slot * (RAID_H + 2) })
			end
		end
	end
	-- WHAT THE SWITCHES SAY (Josh 2026-09-23: "need an option to disable
	-- showing main tanks"). The switch was there and the preview drew the
	-- tanks anyway, so it looked like it did nothing. The bosses, the main
	-- tanks and the cast bar are drawn only while they are switched on.
	for i, d in ipairs(opt("boss", true) and BOSSES or {}) do
		preview("boss", d, { "TOPLEFT", spot("boss"), "TOPLEFT", 0, -(i - 1) * (F.KINDS.boss.h + M.BOSS_GAP) })
	end
	-- and a target to judge the single frames by, to the right of yours,
	-- clear of the party and the raid down the left
	-- the main tanks, in a raid, each with what they have in hand
	if what == "raid" and opt("tanks", true) then
		local list = {
			{ name = "Brannoc", class = "WARRIOR", hp = 71, shield = 20, aggro = 3, aim = { name = "Lucifron", reaction = "hostile", hp = 38, marker = 8 } },
			{ name = "Garrow", class = "WARRIOR", hp = 22, aggro = 3, aim = { name = "Flamewaker Protector", reaction = "hostile", hp = 12, marker = 6 } },
		}
		-- stacked up from the raid, the first on top
		for i, t in ipairs(list) do
			local cell = preview("tank", t, { "BOTTOMLEFT", spot("tanks"), "BOTTOMLEFT", 0,
				(#list - i) * (F.KINDS.tank.h + 4) })
			preview("gtarget", t.aim, { "TOPLEFT", cell, "TOPRIGHT", 4, 0 }, "tanks")
		end
	end
	-- and your cast bar, part way through a Hearthstone
	local c = opt("cast", true) and M.BuildCast()
	if c then
		c.casting = nil
		c:SetScript("OnUpdate", nil)
		local a = BT.Widgets.ACCENT
		c.bar:SetStatusBarColor(a[1], a[2], a[3], 0.9)
		c.bar:SetValue(0.4)
		c.icon:SetTexture(134414)
		c.name:SetText("Hearthstone")
		c.time:SetText("6.0")
		spot("cast")
		c:Show()
		M.previews[#M.previews + 1] = c
	end
	M.previewTarget = preview("target", { name = "Defias Blackguard", level = 20, classification = "elite",
		reaction = "hostile", hp = 72, max = 1540, mana = 45, power = "RAGE", combo = 3, threat = 82, threatStatus = 2, shield = 40,
		auras = { debuffs = { { spell = SP.rupture }, { spell = SP.sunder, count = 5 }, { spell = SP.fire, type = "Magic" },
			{ spell = SP.hamstring }, { spell = SP.expose } },
			-- and its buffs under them, a stance it keeps all day included
			buffs = { { spell = SP.shout }, { spell = SP.defensive } } } },
		{ "TOPLEFT", UIParent, "TOPLEFT", M.TARGET_X + F.KINDS.target.w + M.COLUMN_GAP + F.KINDS.tot.w + GAP, -24 })
	return #M.previews
end

-- The unit frames' record (the Testing page's Record button): what the client
-- holds for the names that went blank - the face, the size, the text, whether
-- it is shown and how big - into the saved file, the same way the other
-- records go. Never a secret into a string.
local function describeText(label, fs)
	if not (fs and fs.GetText) then
		return label .. ": none"
	end
	local function say(v)
		if issecretvalue and issecretvalue(v) then
			return "SECRET(" .. type(v) .. ")"
		end
		if type(v) == "string" then
			return ("%q"):format(v:sub(1, 40))
		end
		return tostring(v)
	end
	local text = fs:GetText()
	local face, size, flags = fs:GetFont()
	local w = fs.GetStringWidth and fs:GetStringWidth()
	return ("%s: text=%s font=%s size=%s flags=%s shown=%s visible=%s alpha=%s width=%s strW=%s height=%s"):format(
		label, say(text), say(face), say(size), say(flags), say(fs:IsShown()), say(fs:IsVisible()),
		say(fs:GetAlpha()), say(fs:GetWidth()), say(w), say(fs:GetHeight()))
end

function M.Dump()
	local lines = { "build: " .. tostring(BT.BUILD), "fonts: " .. tostring(BT.Fonts.Current().key)
		.. " ok name=" .. tostring(BT.Fonts.Face("name")) }
	for key, f in pairs(M.singles) do
		if f:IsShown() then
			lines[#lines + 1] = describeText(key .. ".name", f.name)
			lines[#lines + 1] = describeText(key .. ".value", f.value)
		end
	end
	for i, h in ipairs(M.headers) do
		for n, child in ipairs({ h:GetChildren() }) do
			if type(child) == "table" and child.bmUnit and child:IsShown() then
				lines[#lines + 1] = describeText(("header%d.%d(%s).name"):format(i, n, child.bmUnit), child.name)
			end
		end
	end
	BT.EnsureBound()
	BeebModDB.unitframesDump = { at = U.Now(), lines = lines }
	return #lines
end

BT.Record("unitframesDump", M.Dump, "unitframes")

-- ---------------------------------------------------------------------------
-- Your cast bar
-- ---------------------------------------------------------------------------
--
-- YOURS, IN THE TOOLKIT'S CLOTHES (Josh 2026-09-23). The client's own cast bar
-- was the one piece of the unit frames left as it came. This one sits under
-- the resource display, in the accent, with the spell's picture, its name and
-- the time left - your own casts are plain to read, so the time can be
-- counted here - and shift-drags like the other blocks. The client's is put
-- away while it is on. A cast cut short flashes red for a moment.
local CAST_W, CAST_H = 200, 18

function M.BuildCast()
	if M.cast then
		return M.cast
	end
	local c = CreateFrame("Frame", "BeebModCastBar", UIParent)
	c:SetSize(CAST_W, CAST_H)
	c:SetPoint("TOPLEFT", holder("cast"), "TOPLEFT", 0, 0)
	c:SetFrameStrata("MEDIUM")
	BT.Pill.Panel(c, BT.Widgets.FILL, { 0, 0, 0, 0 })
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetSize(CAST_H - 4, CAST_H - 4)
	c.icon:SetPoint("LEFT", 2, 0)
	c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	c.bar = CreateFrame("StatusBar", nil, c)
	c.bar:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 2, 0)
	c.bar:SetPoint("BOTTOMRIGHT", -2, 2)
	c.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	c.bar:SetMinMaxValues(0, 1)
	c.name = c.bar:CreateFontString(nil, "OVERLAY")
	BT.Fonts.Set(c.name, "name", 10, "")
	c.name:SetShadowColor(0, 0, 0, 1)
	c.name:SetShadowOffset(1, -1)
	c.name:SetPoint("LEFT", 4, 0)
	c.name:SetJustifyH("LEFT")
	c.time = c.bar:CreateFontString(nil, "OVERLAY")
	BT.Fonts.Set(c.time, "text", 10, "")
	c.time:SetShadowColor(0, 0, 0, 1)
	c.time:SetShadowOffset(1, -1)
	c.time:SetPoint("RIGHT", -4, 0)
	c.name:SetPoint("RIGHT", c.time, "LEFT", -4, 0)
	c:EnableMouse(true)
	M.Handle(c, "cast")
	c:Hide()
	M.cast = c
	return c
end

-- the cast in progress, read plainly - your own are not secret
local function current()
	local name, _, icon, startMS, endMS = nil, nil, nil, nil, nil
	local channel = false
	if UnitCastingInfo then
		name, _, icon, startMS, endMS = UnitCastingInfo("player")
	end
	if not name and UnitChannelInfo then
		name, _, icon, startMS, endMS = UnitChannelInfo("player")
		channel = name ~= nil
	end
	if not name or type(startMS) ~= "number" or (issecretvalue and issecretvalue(startMS)) then
		return nil
	end
	return { name = U.CastName(name), icon = icon, start = startMS / 1000, finish = endMS / 1000, channel = channel }
end

local function paintCast(c, now)
	local k = c.casting
	if not k then
		return
	end
	local span = math.max(0.001, k.finish - k.start)
	local done = math.max(0, math.min(1, (now - k.start) / span))
	c.bar:SetValue(k.channel and (1 - done) or done)
	c.time:SetText(("%.1f"):format(math.max(0, k.finish - now)))
end

function M.CastEvent(event)
	local c = M.cast
	if not (c and M.live and opt("cast", true)) or M.previewing then
		return
	end
	if event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
		-- STILL CASTING, SO IT WAS ANOTHER ATTEMPT THAT FAILED (Josh
		-- 2026-09-23, audit): a key pressed mid-cast fails that spell, not
		-- this one, and the bar went red and vanished with the cast going on
		if current() then
			return
		end
		if c.casting then
			c.casting = nil
			c:SetScript("OnUpdate", nil)
			c.bar:SetStatusBarColor(0.82, 0.27, 0.24, 1)
			c.bar:SetValue(1)
			c.name:SetText(event == "UNIT_SPELLCAST_INTERRUPTED" and "Interrupted" or "Failed")
			c.time:SetText("")
			c.flashUntil = (GetTime and GetTime() or 0) + 0.6
			if C_Timer and C_Timer.After then
				C_Timer.After(0.6, function()
					if not c.casting then
						c:Hide()
					end
				end)
			else
				c:Hide()
			end
		end
		return
	end
	local k = current()
	if not k then
		-- THE RED FLASH STAYS ITS MOMENT (Josh 2026-09-30, review): the
		-- client says a cast stopped after it says it was interrupted, and
		-- this hid the flash as soon as it was shown. The timer above puts
		-- it away.
		if c.flashUntil and (GetTime and GetTime() or 0) < c.flashUntil then
			return
		end
		c.casting = nil
		c:SetScript("OnUpdate", nil)
		c:Hide()
		return
	end
	c.flashUntil = nil
	c.casting = k
	local a = BT.Widgets.ACCENT
	c.bar:SetStatusBarColor(a[1], a[2], a[3], 0.9)
	c.icon:SetTexture(k.icon)
	c.name:SetText(k.name)
	c:SetScript("OnUpdate", function(self)
		paintCast(self, GetTime and GetTime() or 0)
	end)
	paintCast(c, GetTime and GetTime() or 0)
	c:Show()
end

-- ---------------------------------------------------------------------------
-- One size for all of them
-- ---------------------------------------------------------------------------
--
-- ONE SETTING (Josh 2026-09-23): every unit frame, the blocks they sit in and
-- the cast bar take the same scale, so a larger screen or a smaller one asks
-- for one number rather than a page of them. Secure frames are scaled out of
-- combat only; a change made in a fight waits for its end.
-- AS SMALL AS THE SIZE GOES (2026-10-17, audit): the Size goes down to 70%
-- (UI/Settings.lua), and at 70% and 75% the dock and the buffs shrank while
-- the frames stopped at 80%
M.SCALE_MIN, M.SCALE_MAX, M.SCALE_STEP = 0.7, 1.3, 0.05

-- the one size (UI/Settings.lua), kept to what the frames allow
function M.Scale()
	local s = BT.Scale and BT.Scale() or 1
	return math.max(M.SCALE_MIN, math.min(M.SCALE_MAX, s))
end

function M.ApplyScale()
	local s = M.Scale()
	return later("scale", function()
		local function set(f)
			if f and f.SetScale then
				f:SetScale(s)
			end
		end
		for _, f in pairs(M.singles) do set(f) end
		for _, h in ipairs(M.headers) do set(h) end
		for _, h in pairs(M.holders) do set(h) end
		set(M.cast)
		for _, f in ipairs(M.previews or {}) do set(f) end
		-- a block at its Edit Mode spot is placed in its own units, so placed
		-- again at the new Size
		M.FollowEditMode()
	end)
end

function M.SetScale(s)
	BT.Settings.SetScale(s)
	return M.Scale()
end

-- MOUSEOVER CAST IS THE CLIENT'S (Josh 2026-09-23: "if I hover over a frame
-- and cast a heal, it should heal my hover target"): enableMouseoverCast, in
-- its own Combat options. A spell goes to the unit under the cursor when it
-- can land there, and these frames carry a unit, so it works on them. Its
-- switch here went with the settings canvas (2026-10-04): it is the game's.

-- ---------------------------------------------------------------------------
-- Its parts
-- ---------------------------------------------------------------------------

-- THE UNIT FRAMES' PARTS, under their row (the settings canvas, Josh
-- 2026-10-04): the kinds of frame there are, a switch each
function M:Parts()
	local out = {}
	for _, p in ipairs({ { "party", "Party" }, { "raid", "Raid" }, { "tanks", "Main tanks" }, { "boss", "Bosses" },
		{ "cast", "Your cast bar" } }) do
		local key = p[1]
		out[#out + 1] = { label = p[2], field = key,
			get = function() return opt(key, true) and true or false end,
			set = function(on) setOpt(key, on) end }
		-- under Party: the numbers on your cell and your party's (F.PartyNumbers)
		if key == "party" then
			out[#out + 1] = { label = "Health and mana numbers", blurb = "On your frame and your party's",
				field = "partyNumbers", sub = true,
				get = function() return opt("partyNumbers", false) and true or false end,
				set = function(on)
					setOpt("partyNumbers", on and true or false)
					M.PaintAll()
				end }
		end
	end
	return out
end

-- The personal resource display, in the toolkit's clothes, with combo points
-- under it (Josh 2026-09-22).
--
-- The display is your own nameplate: the client puts a health bar and a
-- power bar under your character when nameplateShowSelf is on. It wears the
-- nameplate's own art, and on this client it says nothing about combo points
-- - a rogue or a cat reads them off the target frame, which is the wrong
-- end of the screen for a number you act on every second. (Build 70291 gave
-- it points of its own; those are put away, see CHROME below.)
--
-- TWO THINGS. The bars are dressed the way every other piece
-- of the client's furniture is (Core/Furniture.lua): their textures go flat,
-- their art comes off, a one-pixel rim of ours goes round each. And a row of
-- pips of our own hangs under them, one per point, lit in the accent as you
-- earn them - for whoever has points to show: rogues always, druids in cat
-- form, anyone else whose class turns out to carry them.
--
-- A NAMEPLATE IS BORROWED, NOT OWNED. The client keeps a pool of them and
-- hands one to whatever unit needs it; the one showing you now may show a
-- boar in a minute. So everything here is keyed to the moment the client
-- says the player's plate arrived, and put back the moment it says it went.
local _, BT = ...
local CreateFrame, C_Timer = BT.Cpu.For("Modules/ResourceDisplay/ResourceDisplay.lua")

local U = BT.Util

local M = BT.Module({
	key = "resourcedisplay",
	feature = "unitframes",
	title = "Resource display",
	order = 58.5,
})

local FILL = BT.Widgets.FILL
local RIM = BT.Widgets.RIM
local ACCENT = BT.Widgets.ACCENT

-- THE CLIENT'S OWN POINTS, PUT AWAY (Josh 2026-10-08: "now combo points and
-- bags look weird"). Build 70291 gave the display combo points of its own for
-- rogues and druids: five round sockets in a frame under the power bar, the
-- ClassFrameContainer. With our row under them that made two sets of points.
-- Theirs goes see-through the way the client's frame pieces do, left out of
-- the walk, and comes back with everything else when the module is off.
local CHROME = { ClassFrameContainer = true }
for key in pairs(BT.Furniture.CHROME) do
	CHROME[key] = true
end

local dresser = BT.Furniture.New({ flatBars = true, ringBars = true, chrome = CHROME })

-- THE PIPS ARE A BAR (Josh 2026-09-22). Five small squares under two full
-- width bars read as a different object; a row the width of the bars, cut
-- into as many segments as there are points, reads as a third bar. The
-- height, the gap between segments, and how far under the bars it hangs.
local PIP_H, PIP_GAP, PIP_DROP = 6, 2, 3

local COMBO = (Enum and Enum.PowerType and Enum.PowerType.ComboPoints) or 4
local ENERGY = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3

-- FIXED, NOT ASKED (the settings canvas, Josh 2026-10-04: "This addon is
-- supposed to be an opinionated solution, not fully customizable"). Flat
-- bars, and combo points. (2026-10-05, cleanup) Nothing reads the old
-- switches now, so the code for their other answers is gone.

-- ---------------------------------------------------------------------------
-- The plate
-- ---------------------------------------------------------------------------

local plate -- the nameplate frame showing the player right now, if any
-- hooks the display's own show and hide; written below Apply, used in it
local hookPlate

-- the frame a piece of the client's hangs off, walked up to the nameplate
local function plateOf(f)
	local guard = 0
	while type(f) == "table" and guard < 6 do
		local name = BT.Furniture.Call(f, "GetName")
		if type(name) == "string" and name:find("NamePlate", 1, true) then
			return f
		end
		if f.namePlateUnitToken or (type(f.UnitFrame) == "table") then
			return f
		end
		f = BT.Furniture.Call(f, "GetParent")
		guard = guard + 1
	end
	return nil
end

-- does this plate say it is the player's
local function isMine(p)
	if type(p) ~= "table" then
		return false
	end
	local token = p.namePlateUnitToken or p.unit
		or (type(p.UnitFrame) == "table" and (p.UnitFrame.unit or p.UnitFrame.displayedUnit))
	if type(token) ~= "string" then
		return false
	end
	if token == "player" then
		return true
	end
	if UnitIsUnit then
		local ok, same = pcall(UnitIsUnit, token, "player")
		return ok and same and true or false
	end
	return false
end

-- FOUND FOUR WAYS (Josh 2026-09-22). Asked for by unit, which is the modern
-- answer and the one this client did not give; then every plate the client
-- lists, asked whose it is; then the client's own power bar for the display
-- (ClassNameplateManaBarFrame, the driver's class bar), walked up to its
-- plate; then every frame there is, for one called NamePlate that says it
-- is the player's.
-- WHAT THE DUMP SAID (Josh 2026-09-22, /bt prddump): on this client the
-- display is not a nameplate at all. It is a frame of its own called
-- PersonalResourceDisplayFrame, 199 by 34, shown under the character, and
-- the nameplate driver's own bars sit hidden with no parent. So that is
-- asked for first, by name; the nameplate answers stay for a build that
-- goes back to them.
local OWN = { "PersonalResourceDisplayFrame", "PersonalResourceDisplay" }

function M.Plate()
	for _, name in ipairs(OWN) do
		local f = _G[name]
		if type(f) == "table" and f.GetRegions then
			return f, name
		end
	end
	if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
		local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, "player")
		if ok and type(p) == "table" then
			return p, "unit"
		end
	end
	if C_NamePlate and C_NamePlate.GetNamePlates then
		local ok, list = pcall(C_NamePlate.GetNamePlates)
		for _, p in ipairs(ok and type(list) == "table" and list or {}) do
			if isMine(p) then
				return p, "list"
			end
		end
	end
	for _, name in ipairs({ "ClassNameplateManaBarFrame", "ClassNameplateBarFrame" }) do
		local bar = _G[name]
		if type(bar) == "table" and BT.Furniture.Call(bar, "IsShown") then
			local p = plateOf(BT.Furniture.Call(bar, "GetParent"))
			if p then
				return p, name
			end
		end
	end
	local driver = _G.NamePlateDriverFrame
	if type(driver) == "table" then
		for _, key in ipairs({ "classNamePlatePowerBar", "classNamePlateMechanicFrame", "classNamePlateAlternatePowerBar" }) do
			local bar = driver[key]
			if type(bar) == "table" and BT.Furniture.Call(bar, "IsShown") then
				local p = plateOf(BT.Furniture.Call(bar, "GetParent"))
				if p then
					return p, key
				end
			end
		end
	end
	if type(_G.EnumerateFrames) == "function" then
		local f, guard = nil, 0
		repeat
			local ok, nxt = pcall(_G.EnumerateFrames, f)
			if not ok then
				break
			end
			f = nxt
			guard = guard + 1
			-- NAMED NamePlate, AND the player's: `unit == "player"` alone is
			-- true of every buff button on the screen, and the scan once
			-- handed one of those over (the dump showed a 29x39 aura)
			local name = f and BT.Furniture.Call(f, "GetName")
			if f and type(name) == "string" and name:find("NamePlate", 1, true)
				and isMine(f) and BT.Furniture.Call(f, "IsShown") then
				return f, "scan"
			end
		until not f or guard > 20000
	end
	return nil
end

-- the frame the bars hang off: the plate's UnitFrame when it has one
local function bars(p)
	return (type(p) == "table" and type(p.UnitFrame) == "table") and p.UnitFrame or p
end

-- ---------------------------------------------------------------------------
-- The points
-- ---------------------------------------------------------------------------

-- how many you have, how many you could have, whether they are worth showing
-- at all right now, and whether the count is one we may not read
--
-- A SECRET COUNT IS STILL A COUNT (Josh 2026-09-23). The row sat empty with
-- three points on the target frame. In combat this client can hand the count
-- back as a secret value, and Pill.Number turns a secret into its fallback -
-- so three points became none. The count cannot be compared or added up, but
-- it can be handed to a status bar, which is how the segments draw it (see
-- M.Pips). A readable count above zero wins; failing that a secret one, which
-- may hold the answer; failing both, none.
local function secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- A POWER TICK THAT IS NOT A POINT (Josh 2026-09-30, review): energy, mana,
-- rage and focus come on the same events as combo points, and the events name
-- which power moved. Only these known others are passed over, so a client
-- that names its points some other way still has them counted. (The unit
-- frames keep the same list, F.NOT_COMBO.)
local NOT_COMBO = { ENERGY = true, MANA = true, RAGE = true, FOCUS = true }
local function notCombo(powerType)
	return type(powerType) == "string" and not secret(powerType) and NOT_COMBO[powerType] == true
end

-- a number from the client, or nil. Only type() and issecretvalue() are asked
-- of what comes back: a secret cannot be compared, even with nil or false.
local function ask(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, v = pcall(fn, ...)
	if ok and type(v) == "number" then
		return v
	end
	return nil
end

M.COMBO_CLASS = { ROGUE = true, DRUID = true }

function M.Combo()
	local _, class = nil, nil
	if UnitClass then
		local ok, a, b = pcall(UnitClass, "player")
		if ok then
			_, class = a, b
		end
	end
	-- ROGUES AND DRUIDS ONLY (Josh 2026-11-05: "Should my mage show the combo
	-- points on personal resource?"). This client says five for a mage too,
	-- and an empty row hung under the mana bar. Only these two earn points.
	-- A class not known yet shows no row; the next pass knows it.
	if not M.COMBO_CLASS[class] then
		return 0, 0, false, false
	end
	local max = BT.Pill.Number(ask(UnitPowerMax, "player", COMBO), 0)
	if max <= 0 then
		max = 5 -- a client that will not say still has five for these two
	end
	if max <= 0 then
		return 0, 0, false, false
	end
	-- a druid's points are the cat's: out of cat form there is nothing to show
	if class == "DRUID" and UnitPowerType then
		local ok, kind = pcall(UnitPowerType, "player")
		if ok and kind ~= ENERGY then
			return 0, max, false, false
		end
	end
	-- the two ways a client counts them, asked in turn (without a table for
	-- the pair: this runs on every point gained)
	local hidden, anyHidden = nil, false
	for i = 1, 2 do
		local v
		if i == 1 then
			v = ask(UnitPower, "player", COMBO)
		else
			v = ask(GetComboPoints, "player", "target")
		end
		if type(v) == "number" then
			if secret(v) then
				if not anyHidden then
					hidden, anyHidden = v, true
				end
			elseif v > 0 then
				return math.min(v, max), max, true, false
			end
		end
	end
	if anyHidden then
		return hidden, max, true, true
	end
	return 0, max, true, false
end

local pips -- the holder, and the squares on it

local function pipHolder()
	if pips then
		return pips
	end
	pips = CreateFrame("Frame", nil, UIParent)
	pips.beebs = true
	pips.squares = {}
	pips:Hide()
	return pips
end

-- A SEGMENT IS A STATUS BAR (Josh 2026-09-23), running from i - 1 to i: the
-- count handed to it fills it when you have at least i points and leaves it
-- empty otherwise. A status bar takes a secret value where arithmetic will
-- not, so the row reads the same in combat as out of it.
local BLANK = "Interface\\Buttons\\WHITE8X8"

local function pip(i)
	local h = pipHolder()
	local sq = h.squares[i]
	if sq then
		return sq
	end
	sq = CreateFrame("StatusBar", nil, h)
	sq.beebs = true
	sq:SetHeight(PIP_H)
	sq:SetStatusBarTexture(BLANK)
	sq:SetMinMaxValues(i - 1, i)
	sq.bg = sq:CreateTexture(nil, "BACKGROUND")
	sq.bg.beebs = true
	sq.bg:SetAllPoints()
	-- on the segment, not the holder: a child frame draws over its parent's
	-- textures, so a rim on the holder would be under the bar it goes round
	sq.rim = BT.Pill.Ring(sq, "OVERLAY", 1)
	h.squares[i] = sq
	return sq
end

-- THE LOWEST BAR IS THE ONE TO HANG UNDER (Josh 2026-09-22). The plate's
-- UnitFrame holds the health bar, and the client's power bar for the display
-- hangs under that from a frame of its own - so a row anchored to the
-- UnitFrame's bottom landed on top of the power bar, behind it. Every bar
-- that could be the display's is asked where its bottom is, and the row goes
-- under the lowest, a step above it in frame level.
--
-- THE DISPLAY'S OWN BARS FIRST (Josh 2026-10-08). Since build 70291 the
-- display grows taller to hold the client's combo points, so its bottom edge
-- is under those points, and the row hung there with a gap above it. Its
-- health, power and second power bars are asked first; the display itself
-- only when none of them is up.
local OWN_BARS = { "HealthBarsContainer", "PowerBar", "AlternatePowerBar" }

-- the shown frame in `list` whose bottom is lowest, or the first shown one
-- when none will say where its bottom is
local function lowest(list)
	local best, bestBottom = nil, nil
	for _, f in ipairs(list) do
		if type(f) == "table" and BT.Furniture.Call(f, "IsShown") then
			local bottom = BT.Pill.Number(BT.Furniture.Call(f, "GetBottom"), nil)
			if bottom and (not bestBottom or bottom < bestBottom) then
				best, bestBottom = f, bottom
			elseif not best then
				best = f
			end
		end
	end
	return best
end

function M.PipAnchor()
	if plate then
		local own = {}
		for _, key in ipairs(OWN_BARS) do
			own[#own + 1] = plate[key]
		end
		local best = lowest(own)
		if best then
			return best
		end
	end
	local candidates = {}
	if plate then
		candidates[#candidates + 1] = bars(plate)
		candidates[#candidates + 1] = plate
	end
	for _, name in ipairs({ "ClassNameplateManaBarFrame", "ClassNameplateBarFrame" }) do
		candidates[#candidates + 1] = _G[name]
	end
	local driver = _G.NamePlateDriverFrame
	if type(driver) == "table" then
		for _, key in ipairs({ "classNamePlatePowerBar", "classNamePlateAlternatePowerBar", "classNamePlateMechanicFrame" }) do
			candidates[#candidates + 1] = driver[key]
		end
	end
	return lowest(candidates)
end

-- paint the row for what you have; `cur`, `max` from M.Combo. `cur` may be
-- secret: it is only ever handed to SetValue, never compared.
function M.Pips(cur, max, show)
	local h = pipHolder()
	local anchor = (show and max > 0) and M.PipAnchor() or nil
	if not anchor then
		h.laidMax = nil
		h:Hide()
		return 0
	end
	M.pipAnchor = anchor
	h:SetParent(plate or anchor)
	h:ClearAllPoints()
	-- the bars' own edges, so the row is exactly as wide as they are
	h:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -PIP_DROP)
	h:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -PIP_DROP)
	h:SetHeight(PIP_H)
	-- over the bar it hangs under, not behind it
	local strata = BT.Furniture.Call(anchor, "GetFrameStrata")
	if type(strata) == "string" and h.SetFrameStrata then
		pcall(h.SetFrameStrata, h, strata)
	end
	local level = BT.Pill.Number(BT.Furniture.Call(anchor, "GetFrameLevel"), 1)
	if h.SetFrameLevel then
		pcall(h.SetFrameLevel, h, level + 5)
	end
	-- the segments share the width; measured off the bars, with the width
	-- the dump showed as the fallback for a client that keeps it secret
	local width = BT.Pill.Number(BT.Furniture.Call(anchor, "GetWidth"), 199)
	local seg = math.max(4, (width - (max - 1) * PIP_GAP) / max)
	for i = 1, max do
		local sq = pip(i)
		sq:ClearAllPoints()
		sq:SetWidth(seg)
		sq:SetPoint("LEFT", h, "LEFT", (i - 1) * (seg + PIP_GAP), 0)
		sq:SetStatusBarColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
		sq.bg:SetColorTexture(FILL[1], FILL[2], FILL[3], FILL[4])
		-- as it came: `cur or 0` would test a secret, and the client may refuse that
		sq:SetValue(cur)
		BT.Pill.PlaceRing(sq.rim, sq, 0, 1, 0)
		BT.Pill.PaintRing(sq.rim, RIM)
		sq:Show()
	end
	for i = max + 1, #h.squares do
		h.squares[i]:Hide()
		BT.Pill.HideRing(h.squares[i].rim)
	end
	h.laidMax = max
	h:Show()
	return max
end

-- A POINT GAINED IS A COUNT, NOT A LAYOUT (Josh 2026-09-30, review). Every
-- point gained or spent laid the whole row out again: the anchor looked for,
-- the holder moved and levelled, each segment sized, placed and painted. With
-- the row up for as many points as you can have, the count is all that
-- changed; anything else (a new plate, a shift, the theme) comes through
-- M.Apply and is laid out there.
function M.PipCount(cur, max, show)
	local h = pips
	if not (h and h:IsShown() and show and max > 0 and h.laidMax == max) then
		return M.Pips(cur, max, show)
	end
	for i = 1, max do
		-- as it came: it may be secret
		h.squares[i]:SetValue(cur)
	end
	return max
end

-- ---------------------------------------------------------------------------
-- The target in reach
-- ---------------------------------------------------------------------------

-- THE TARGET IN REACH (Josh 2026-10-17: "I'd like to add an icon that is
-- dim, but lights up when the target is in range of the player. We can use
-- the target icon. For hunters, it should also dim if the target is too
-- close to use auto shot"). A crosshair of our own (Josh, the same day: "I
-- meant a crosshair icon - not hunters mark"; scripts/make-crosshair.py)
-- to the left of the bars and as tall as them. Reach changes with every
-- step and no event says so, so it is asked five times a second while the
-- display is on screen.
-- AN ICON FOR HOW NEAR (Josh 2026-10-18: "maybe we should use a green
-- crosshairs icon if in ranged range, and a new melee icon if in melee
-- range. For the deadzone, we could use a new cancel or no action icon. If
-- out of ranged range, we could still use the red crosshair icon"). How
-- near is your class's spells' answer (BT.Reach.Band, Core/Reach.lua):
--   melee    crossed swords, green
--   ranged   the crosshair, green (a friend in reach of your heals too)
--   close    a ring with a bar across, red: too close to shoot or throw,
--            too far to hit
--   out      the crosshair, red
-- Grey and faint, as before, with no target, one the game is not drawing
-- ("if target is nowhere to be seen"), or nothing that answers. Green and
-- red: you can attack it from here, or you can't, and the icon says why. The
-- art is white, tinted (scripts/make-reach-icons.lua). Green, yellow and
-- red on the crosshair alone was tried the same day ("This is a bit
-- confusing"); from 2026-10-17 it was lit while your main attack reached.
M.REACH_ICON = "Interface\\AddOns\\BeebMod\\Art\\crosshair"
M.REACH_ICONS = {
	melee = "Interface\\AddOns\\BeebMod\\Art\\reach-melee",
	close = "Interface\\AddOns\\BeebMod\\Art\\reach-close",
}
M.REACH_GREY = { 0.62, 0.66, 0.64 }
M.REACH_GREEN, M.REACH_RED = { 0.36, 0.86, 0.42 }, { 0.96, 0.30, 0.26 }
M.REACH_COLOURS = { melee = M.REACH_GREEN, ranged = M.REACH_GREEN, close = M.REACH_RED, out = M.REACH_RED }
M.REACH_GAP, M.REACH_DIM, M.REACH_EVERY = 4, 0.35, 0.2
-- as tall as the bars, within these, and this when they won't say
M.REACH_MIN, M.REACH_MAX, M.REACH_SIZE = 14, 28, 18

local reach -- the icon, and the frame that spans the bars it sits beside

local function reachIcon()
	if reach then
		return reach
	end
	reach = CreateFrame("Frame", nil, UIParent)
	reach.beebs = true
	reach.span = CreateFrame("Frame", nil, reach)
	reach.icon = reach:CreateTexture(nil, "ARTWORK")
	reach.icon.beebs = true
	reach.icon:SetAllPoints()
	reach.icon:SetTexture(M.REACH_ICON)
	reach.file = M.REACH_ICON
	reach.wait = 0
	reach:SetScript("OnUpdate", function(self, elapsed)
		self.wait = self.wait - (elapsed or 0)
		if self.wait <= 0 then
			self.wait = M.REACH_EVERY
			M.PaintReach()
		end
	end)
	reach:Hide()
	return reach
end

-- whether `unit` is there to measure: one you have, and the game is drawing
-- ("if target is nowhere to be seen")
local function seen(unit)
	local ok, there = pcall(UnitExists or function() return false end, unit)
	if not (ok and not secret(there) and there) then
		return false
	end
	if type(UnitIsVisible) == "function" then
		local okV, v = pcall(UnitIsVisible, unit)
		if okV and not secret(v) and not v then
			return false
		end
	end
	return true
end

-- WHAT IS MEASURED: your target, or with none the enemy the game has soft-
-- targeted (Josh 2026-10-18, on controllers: with one, the game picks the
-- enemy in front of you, "softenemy", and your attacks go to it without a
-- target of yours).
function M.ReachUnit()
	if seen("target") then
		return "target"
	elseif seen("softenemy") then
		return "softenemy"
	end
	return nil
end

-- the icon and its colour for how near your target is; returns the band
-- ("melee", "ranged", "close", "out"), a secret as it came, or false when
-- dim, and the spell that said so
function M.PaintReach()
	local f = reach
	if not f then
		return nil
	end
	local band, spell = nil, nil
	local unit = M.ReachUnit()
	if unit and BT.Reach then
		band, spell = BT.Reach.Band(unit)
	end
	f.unit = unit
	f.spell = spell
	local file = not secret(band) and M.REACH_ICONS[band] or M.REACH_ICON
	if f.file ~= file then
		f.file = file
		f.icon:SetTexture(file)
	end
	if secret(band) then
		-- the client's to read: onto the alpha as it came, in the accent
		f.icon:SetVertexColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
		if f.SetAlphaFromBoolean then
			pcall(f.SetAlphaFromBoolean, f, band, 1, M.REACH_DIM)
		else
			f:SetAlpha(1)
		end
		f.band = nil
		return band, spell
	end
	local c = band and M.REACH_COLOURS[band]
	f.icon:SetVertexColor((c or M.REACH_GREY)[1], (c or M.REACH_GREY)[2], (c or M.REACH_GREY)[3], 1)
	f:SetAlpha(c and 1 or M.REACH_DIM)
	f.band = c and band or false
	return f.band, spell
end

-- beside the display's bars, from the top of the health to the bottom of
-- the lowest bar under it; nothing when the display is not up
function M.Reach()
	local f = reachIcon()
	local top = plate and (plate.HealthBarsContainer or bars(plate))
	local bottom = M.PipAnchor()
	if not (top and bottom) then
		f:Hide()
		return nil
	end
	f:SetParent(plate)
	f.span:ClearAllPoints()
	f.span:SetPoint("TOPLEFT", top, "TOPLEFT", 0, 0)
	f.span:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", 0, 0)
	local h = BT.Pill.Number(BT.Furniture.Call(top, "GetTop"), nil)
	local low = BT.Pill.Number(BT.Furniture.Call(bottom, "GetBottom"), nil)
	local size = (h and low and h > low) and (h - low) or M.REACH_SIZE
	size = math.floor(math.max(M.REACH_MIN, math.min(M.REACH_MAX, size)) + 0.5)
	f:SetSize(size, size)
	f:ClearAllPoints()
	f:SetPoint("RIGHT", f.span, "LEFT", -M.REACH_GAP, 0)
	local strata = BT.Furniture.Call(bottom, "GetFrameStrata")
	if type(strata) == "string" and f.SetFrameStrata then
		pcall(f.SetFrameStrata, f, strata)
	end
	f:Show()
	M.PaintReach()
	return f
end

-- the tests want it without going through frames
function M.ReachFrame()
	return reach
end

-- THE SEAL'S BAR IS GONE (Josh 2026-12-01: "I think we should also remove
-- the pally seal timer under the mana bar... there are just too many moving
-- bars now"). A paladin had a lane under the bars that ran down with the
-- seal (2026-11-25). With the stacks' rows above the health bar it was one
-- moving bar too many.

-- how wide a row is where the bars will not say
M.STACK_W = 199

local function timers()
	return BT.UnitFrames and BT.UnitFrames.Timers, BT.UnitFrames and BT.UnitFrames.Auras
end

-- ---------------------------------------------------------------------------
-- Stacks of a buff of your own, under the bars
-- ---------------------------------------------------------------------------

-- UNSEALED WRATH'S STACKS (Josh 2026-12-01, a paladin: "on the personal
-- resource display, can we track the number of seal stacks granted by
-- Unsealed Wrath (talent)? I am thinking above the health bar, since I don't
-- think we put anything there yet?"). The talent stores a copy of your seal
-- on each melee hit, up to three, for 15 seconds. A hit with another seal
-- spends them all.
--
-- The stored copies are a buff on you, one for each seal, named "Echo of
-- Fury", "Echo of Command" and so on (the client's spell tables, build
-- 1.60.1.71139: the talent's own words point at 1311701). The row is that
-- buff: its picture, and a bar cut into three that fills a part a stack.
--
-- NOTHING HERE READS AN AURA, which the client would refuse in a fight. It
-- is one of the client's aura containers (Modules/UnitFrames/Auras.lua) told
-- to show only these buffs, and the CLIENT fills the bar
-- with the stacks (SetApplicationBar). With no stacks the client shows no button, so the row is
-- empty and takes no room.
--
-- UNDER THE MANA BAR, NOT ABOVE THE HEALTH (Josh 2026-12-01, once the
-- seal's bar was gone from there: "Now that the timer bars are gone under
-- the mana bar, I think I'd prefer moving this under the mana bar"). The
-- rows hang under the lowest bar, and under the combo points where a class
-- has them.
--
-- A BUFF, A ROW. Each class's buffs are lines in M.STACKS: the buffs'
-- numbers, the most stacks, and a colour. The first is nearest the bars and
-- each next one a row lower.
--
-- THE OTHER CLASSES (Josh 2026-12-01: "Can you also look into the other
-- classes and specs to see if there are self buffs that would be valuable to
-- track there?", then "Lets add them all").
--
-- TWO PLACES (Josh, later that day, with five stacks of Vengeance in his
-- buffs: "I think we need to think about a secondary buff stack, maybe above
-- the health bar ... We could just show: {icon} 5/5 ... We should do another
-- audit to figure out which elements make sense here instead of the combo
-- point bar"):
--
--   the bar under the mana   what you build up and then spend, as combo
--                            points are: Unsealed Wrath's copies, Maelstrom
--                            Weapon, Arcane Blast, Heating Up, Eclipse
--   a readout above the      what builds on its own while you fight, or has
--   health (`chip`)          charges that run out: Vengeance, Reckoning,
--                            Flurry, Gore Drinker and the rest
--
-- THE AUDIT. The client's TraitDefinition table (build 1.60.1.71139) lists
-- every talent in Forever's trees. Each talent's words were read for the
-- auras they name, and each aura asked whether it stacks or has charges.
-- Thousand Cuts and Serendipity had rows on the first day. They are in no
-- tree, so they are gone. What stacks on the enemy and not on you (Shadow
-- Weaving, Winter's Chill, a hunter's pet's Frenzy) has no place here.
--
-- AUDITED AGAIN, BY SCRIPT (Josh 2026-12-01, after Crusader Strike turned
-- out to be no spell of Forever's: "We need to audit all these nameplate
-- stacks, as well as the combo and buff stacks, and make sure the
-- buff/debuff names match what we expect"). scripts/audit-stacks.py reads
-- M.STACKS here and M.ENEMY_STACKS in the nameplates, and checks each line
-- against the client's tables: that a talent or a class spell of Forever's
-- has the line's name, and that each number is an aura that stacks or has
-- charges. Run it after changing either table.
--
-- CHARGES ARE HOPED TO COUNT AS STACKS. Reckless Swings, Gore Drinker and
-- Sniper Shot have charges. The bar is filled with the aura's
-- "applications". Not yet seen in game whether charges come as those.
--
-- A BUFF OR A DEBUFF. Arcane Blast's stacks were a debuff on the mage in
-- older games. Each row asks for both kinds, your own alone.
M.STACKS = {
	PALADIN = {
		{ name = "Unsealed Wrath", ids = { 1311701, 1311703, 1311704, 1311705, 1328198, 1328206 }, max = 3,
			colour = { 1.00, 0.84, 0.36 } },
		{ name = "Vengeance", ids = { 20050 }, max = 5, chip = true },
		{ name = "Reckoning", ids = { 1326084 }, max = 4, chip = true },
	},
	MAGE = {
		{ name = "Arcane Blast", ids = { 400573, 400586, 1300176, 1300177 }, max = 4, colour = { 0.76, 0.46, 1.00 } },
		{ name = "Heating Up", ids = { 400625 }, max = 3, colour = { 1.00, 0.56, 0.22 } },
		-- (the audit, 2026-12-01: the talent's own words give the buff's time
		-- by 400669, and 400670 is the one the tables say stacks to two. Both
		-- are asked for.)
		{ name = "Fingers of Frost", ids = { 400669, 400670 }, max = 2, chip = true },
	},
	SHAMAN = {
		{ name = "Maelstrom Weapon", ids = { 408505 }, max = 5, colour = { 0.30, 0.72, 1.00 } },
		{ name = "Flurry", ids = { 16257, 12966, 17687 }, max = 3, chip = true },
	},
	DRUID = {
		{ name = "Eclipse", ids = { 408255 }, max = 4, colour = { 0.30, 0.72, 1.00 } },
	},
	-- TWO, NOT FOUR (Josh 2026-12-01: "Warrior has a ton of stacks to watch
	-- it looks like", then "let's do #2"). A Fury warrior can have Flurry,
	-- Gore Drinker, Reckless Swings and Sweeping Strikes together, which was
	-- four readouts in a row. Sweeping Strikes and Reckless Swings are
	-- buttons you press, so you know when they start. These two happen on
	-- their own.
	WARRIOR = {
		{ name = "Flurry", ids = { 12966, 16257, 17687 }, max = 3, chip = true },
		{ name = "Gore Drinker", ids = { 1323969 }, max = 3, chip = true },
	},
	HUNTER = {
		{ name = "Sniper Shot", ids = { 1310687, 1310785, 1310786 }, max = 3, chip = true },
	},
}
-- NO LINE FOR THE TIME LEFT (Josh 2026-12-01: "I think we can remove the
-- timer bar under the new bars as well"). A thin line under the stacks ran
-- down with the buff. The row is the picture and the stacks alone.
--
-- AS TALL AS THE HEALTH BAR (Josh 2026-12-01: "Can you make the new bars the
-- same height as health and mana?"). A row is given the health bar's own
-- height, read when the rows are laid, and made again when that changes.
-- M.STACK_H is the height where the bar will not say.
M.STACK_H, M.STACK_RISE = 12, 3
M.STACK_MIN_H, M.STACK_MAX_H = 6, 30
-- bars further apart than this are not two bars of one stack
M.STACK_MAX_GAP = 10
M.stackSaid = { made = 0, buttons = 0, refused = nil }
-- PAINTED ONCE, WHEN THE BUTTON IS DRESSED (Josh's What loaded, 2026-12-01:
-- "module error resourcedisplay stacks: ... calling 'SetColorTexture' on bad
-- self (Attempt to access forbidden object from code tainted by an AddOn").
-- Each rim was kept in a list and painted again whenever the rows were laid,
-- for a change of theme. Once the game has a button in use its pieces are
-- not ours to touch, so the paint was refused, and the error stopped the
-- rows before they were put in their place. Nothing of a button is touched
-- after it is dressed.

local stack -- the holder; stack.lanes are the containers on it, a row each

-- ONLY WITH THE TALENT (Josh 2026-12-01: "We also need to make sure the
-- display of this is properly gated by the talents that enable the
-- behavior"). A row is made for a buff when you have what gives it, by the
-- row's name:
--
--   a talent you have points in   Unsealed Wrath, Reckoning, Thousand Cuts
--   a spell in your book          Arcane Blast, Sniper Shot, Reckless Swings
--
-- A paladin with no points in Reckoning has no Reckoning row, and the
-- Unsealed Wrath row sits where the first row goes. Points moved, or a spell
-- learned, makes the rows again, out of a fight.

-- every talent you have points in, by its name, and whether you have what
-- gives a row's buff: Modules/UnitFrames/Timers.lua (T.Talents, T.Known),
-- where the nameplates ask the same of their debuffs
function M.Talents()
	local T = timers()
	if not (T and T.Talents) then
		return {}, 0
	end
	-- (the tests change the talents with no event: read afresh)
	if not M.SPEC_CACHE then
		T.DropTalents()
	end
	return T.Talents()
end

function M.StackKnown(spec, talents)
	local T = timers()
	return T and T.Known and T.Known(spec, talents or M.Talents()) or false
end

-- THE LAST SPELLS YOU CAST, for What loaded (Josh 2026-12-01: "Not seeing
-- crusader strike?", and BeebMod found no spell of that name). A debuff that
-- does not show is asked for by the wrong name or the wrong number, and
-- this says what the game calls the spell you pressed.
M.CASTS = 6
M.casts = {}
function M.NoteCast(spellID)
	if type(spellID) ~= "number" or secret(spellID) then
		return
	end
	local name
	if C_Spell and C_Spell.GetSpellName then
		local ok, n = pcall(C_Spell.GetSpellName, spellID)
		name = ok and type(n) == "string" and not secret(n) and n or nil
	end
	local line = ("%s %d"):format(name or "?", spellID)
	for i, was in ipairs(M.casts) do
		if was == line then
			table.remove(M.casts, i)
			break
		end
	end
	table.insert(M.casts, 1, line)
	M.casts[M.CASTS + 1] = nil
end

-- the class's lines of M.STACKS you have the talent or the spell for, and
-- their names as a word to tell a change by; nil for a class with no lines
-- A SWITCH FOR EACH PLACE (Josh 2026-12-01: "Maybe we should add some
-- options to disable both of these new bars in the options"). Two rows under
-- Resource display on the Unit frames page, both on until switched off:
-- the bars under the mana, and the readouts above the health.
M.STACK_SETTING = { [false] = "resourceStackBars", [true] = "resourceStackReadouts" }
function M.StacksOn(chips)
	local s = BT.settings
	return not (type(s) == "table" and s[M.STACK_SETTING[chips == true]] == false)
end

function M:Parts()
	local function row(chips, label, blurb)
		local key = M.STACK_SETTING[chips]
		return { label = label, blurb = blurb, field = key,
			get = function() return M.StacksOn(chips) end,
			set = function(v)
				BT.EnsureBound()
				BT.settings[key] = v and true or false
				M.DropSpecs()
				if BT.Enabled("resourcedisplay") then
					M.Apply()
				end
			end }
	end
	return {
		row(false, "Stack bar", "Stacks you build and spend under the mana bar"),
		row(true, "Stack count", "Stacks of other buffs above the health bar in combat"),
		-- (Josh 2026-12-01: "Let's also gate the 5 second rule bar for mana
		-- regen"): the strip on the mana bar (M.Rest)
		{ label = "Spirit regen strip", blurb = "Runs down for 5 seconds after you spend mana", field = M.REST_SETTING,
			get = function() return M.RestOn() end,
			set = function(v)
				BT.EnsureBound()
				BT.settings[M.REST_SETTING] = v and true or false
				if BT.Enabled("resourcedisplay") then
					M.Apply()
				end
			end },
	}
end

M.REST_SETTING = "resourceRestStrip"
function M.RestOn()
	local s = BT.settings
	return not (type(s) == "table" and s[M.REST_SETTING] == false)
end

--
-- KEPT UNTIL A TALENT MOVES (the review, 2026-12-01). Every change of target
-- lays the display out again, and each lay-out asked this five times: the
-- whole talent tree walked each time, and the spellbook read again for a
-- talent that is no spell in it. The answer is kept by class and by which
-- place, and dropped when a talent moves, a spell is learned or a switch is
-- thrown (M.DropSpecs). M.SPEC_CACHE off reads afresh every time, for the
-- tests, which change the talents with no event.
M.SPEC_CACHE = true
local specCache = {}
function M.DropSpecs()
	specCache = {}
end

function M.StackSpecs(chips)
	local ok, _, class = pcall(UnitClass, "player")
	local all = ok and type(class) == "string" and M.STACKS[class] or nil
	if not all then
		return nil
	end
	if not M.StacksOn(chips) then
		return {}, ""
	end
	local key = class .. (chips == true and ":chips" or ":bars")
	local kept = M.SPEC_CACHE and specCache[key] or nil
	if kept and kept.all == all then
		return kept.specs, kept.sig
	end
	local talents, read, whole = M.Talents()
	M.stackSaid.talents = read
	local out, names = {}, {}
	for _, spec in ipairs(all) do
		-- the bars, or the readouts above the health (`chips`)
		if (spec.chip == true) == (chips == true) and M.StackKnown(spec, talents) then
			out[#out + 1] = spec
			names[#names + 1] = spec.name
		end
	end
	local sig = table.concat(names, ",")
	-- (no talents may only mean the game has not loaded them, and one it can't
	-- name yet may be the one that gives a bar: T.Talents)
	if (read or 0) > 0 and whole ~= false then
		specCache[key] = { all = all, specs = out, sig = sig }
	end
	return out, sig
end

-- the client's button made ours: the buff's picture, and the stacks as a
-- bar in `spec.max` parts
-- THE PICTURE IS LEFT OF THE ROW, under the range icon (Josh 2026-12-01: "Can
-- we move the icon left, under the range crosshairs?"), so the bar is as
-- wide as the health and mana bars. `iconGap` is how far left of the row the
-- picture's right edge is, and `iconSize` how big it is (M.StackIcon).
function M.StackButton(spec, width, h, iconGap, iconSize)
	h = h or M.STACK_H
	iconGap = iconGap or M.REACH_GAP
	iconSize = iconSize or h
	local barH = h
	local c = spec.colour
	return function(b)
		-- TEN AT A TIME (the same What loaded: one row made, and "buttons
		-- drawn 20"). The game makes a group's buttons in batches and hands
		-- each one here once, as it is made
		-- (Blizzard_AuraContainerFrameProviders.lua, CreateFrameBatch). Two
		-- groups a row, the buff's and the debuff's, is twenty. After this
		-- call it puts its restrictions on the button, which is why nothing
		-- on it may be touched later.
		b:SetSize(width, h)
		pcall(b.SetMouseClickEnabled, b, false)
		local level = BT.Pill.Number(b.GetFrameLevel and b:GetFrameLevel(), 1)
		local edge = b:CreateTexture(nil, "BACKGROUND")
		edge:SetPoint("RIGHT", b, "LEFT", -iconGap, 0)
		edge:SetSize(iconSize, iconSize)
		edge:SetColorTexture(0, 0, 0, 0.85)
		local icon = b:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
		icon:SetSize(iconSize - 2, iconSize - 2)
		b.bmEdge = edge
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		if b.SetIcon then
			pcall(b.SetIcon, b, icon)
		end
		local left = 0
		local barW = width
		local back = b:CreateTexture(nil, "BACKGROUND")
		back:SetPoint("TOPLEFT", b, "TOPLEFT", left, 0)
		back:SetSize(barW, barH)
		back:SetColorTexture(0, 0, 0, 0.5)
		local bar = CreateFrame("StatusBar", nil, b)
		bar:SetPoint("TOPLEFT", b, "TOPLEFT", left, 0)
		bar:SetSize(barW, barH)
		bar:SetFrameLevel(level + 1)
		bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		bar:SetStatusBarColor(c[1], c[2], c[3], 1)
		bar:SetMinMaxValues(0, spec.max)
		bar:SetValue(0)
		b.bmStacks = bar
		if b.SetApplicationBar then
			local ok, err = pcall(b.SetApplicationBar, b, bar, { maxApplications = spec.max, minApplications = 0 })
			if not ok and not M.stackSaid.refused then
				M.stackSaid.refused = "the stacks: " .. tostring(err)
			end
		elseif not M.stackSaid.refused then
			M.stackSaid.refused = "the button has no SetApplicationBar"
		end
		-- the cuts between the parts, over the bar
		local cuts = CreateFrame("Frame", nil, b)
		cuts:SetAllPoints(bar)
		cuts:SetFrameLevel(level + 2)
		b.bmCuts = {}
		for i = 1, spec.max - 1 do
			local cut = cuts:CreateTexture(nil, "OVERLAY")
			cut:SetColorTexture(0, 0, 0, 1)
			cut:SetSize(PIP_GAP, barH)
			cut:SetPoint("TOPLEFT", cuts, "TOPLEFT", math.floor(barW * i / spec.max + 0.5) - PIP_GAP / 2, 0)
			b.bmCuts[i] = cut
		end
		-- THE BARS' OWN RIM (Josh 2026-12-01, the rows next to the health
		-- and mana bars with their outline: "Are we able to add a similar
		-- class colored outline?"). The same one-pixel rim the display's
		-- bars wear (Core/Furniture.lua, ringBars), round the picture and
		-- the stacks together, on a frame over the cuts.
		local rim = CreateFrame("Frame", nil, b)
		rim:SetAllPoints(b)
		rim:SetFrameLevel(level + 3)
		b.bmRim = BT.Pill.Ring(rim, "OVERLAY", 7)
		BT.Pill.PlaceRing(b.bmRim, b, -1, 1, 0)
		BT.Pill.PaintRing(b.bmRim, BT.Widgets.RIM)
		M.stackSaid.buttons = M.stackSaid.buttons + 1
	end
end

-- the rows made, or made again for a new width; out of a fight. The list
-- of containers, the first row's first.
--
-- A SET IS KEPT AND USED AGAIN (the review, 2026-12-01). The rows were thrown
-- away and made again whenever a size changed, and the game never frees a
-- frame: at every login the rows made with the sizes at hand were replaced a
-- moment later by ones made to the bars' measure. Each set is kept by what
-- it was made for (the buffs, and the five sizes), put away when another is
-- wanted and brought back when its sizes return. And the sizes last measured
-- are saved (M.STACK_LAID), so the rows made at login are the right ones.
function M.StackBuild(width, height, gap, iconGap, iconSize)
	local specs, sig = M.StackSpecs()
	if not specs then
		return nil
	end
	if InCombatLockdown and InCombatLockdown() then
		M.stackOwed = true
		return stack and stack.lanes or nil
	end
	M.stackOwed = nil
	local _, A = timers()
	if not (A and A.Container) then
		return nil
	end
	width = math.floor((width or (stack and stack.w) or M.STACK_W) + 0.5)
	local h = math.floor((height or (stack and stack.h) or M.STACK_H) + 0.5)
	h = math.max(M.STACK_MIN_H, math.min(M.STACK_MAX_H, h))
	gap = gap or (stack and stack.gap) or M.STACK_RISE
	iconGap = iconGap or (stack and stack.iconGap) or M.REACH_GAP
	iconSize = iconSize or (stack and stack.iconSize) or h
	local key = table.concat({ sig, width, h, gap, iconGap, iconSize }, "|")
	if stack and stack.key == key then
		return stack.lanes
	end
	if not stack then
		stack = CreateFrame("Frame", nil, UIParent)
		stack.beebs = true
		stack.sets = {}
		stack:Hide()
	end
	stack.key, stack.sig, stack.w, stack.h, stack.gap, stack.iconGap, stack.iconSize = key, sig, width, h, gap, iconGap, iconSize
	for _, old in ipairs(stack.lanes or {}) do
		pcall(old.SetEnabled, old, false)
		old:Hide()
	end
	stack.lanes = nil
	local kept = stack.sets[key]
	if kept then
		for _, c in ipairs(kept) do
			pcall(c.SetEnabled, c, true)
			c:Show()
		end
		stack.lanes = kept
		stack:SetSize(width, #kept * (h + gap) - gap)
		M.stackSaid.again = (M.stackSaid.again or 0) + 1
		return kept
	end
	local lanes = {}
	for i, spec in ipairs(specs) do
		local ids = {}
		for _, id in ipairs(spec.ids) do
			ids[id] = true
		end
		local init = M.StackButton(spec, width, h, iconGap, iconSize)
		local ok, c = pcall(A.Container, stack, {
			key = "stacks", max = 1, size = width, cellH = h, inside = true, flowAt = "TOPLEFT",
			filter = "HELPFUL|PLAYER",
			candidate = { includeSpellIDs = ids },
			init = init,
		}, "player")
		if ok and c then
			-- the same buff where the game calls it a debuff
			pcall(c.AddAuraGroup, c, "stacksHarm", "HARMFUL|PLAYER", {
				maxFrameCount = 1,
				initializeFrame = init,
				candidateFilters = { includeSpellIDs = ids },
				layout = { elementSpacing = 1, lineSpacing = 2, elementWidth = width, elementHeight = h },
			})
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", stack, "TOPLEFT", 0, -(i - 1) * (h + gap))
			c:SetSize(width, h)
			pcall(c.SetEnabled, c, true)
			c:Show()
			c.bmSpec = spec
			lanes[#lanes + 1] = c
		else
			M.stackSaid.refused = ok and "the game made no container" or tostring(c)
		end
	end
	if #lanes == 0 then
		return nil
	end
	stack.lanes = lanes
	stack.sets[key] = lanes
	stack:SetSize(width, #specs * (h + gap) - gap)
	M.stackSaid.made = M.stackSaid.made + 1
	return lanes
end

-- the sizes the rows were last made to, kept in the saved file for the next
-- login: { w, h, gap, iconGap, iconSize }
M.STACK_LAID = "resourceStackLaid"
function M.StackLaid(w, h, gap, iconGap, iconSize)
	local settings = BT.settings
	if type(settings) ~= "table" then
		return nil
	end
	if w == nil then
		local laid = settings[M.STACK_LAID]
		return type(laid) == "table" and laid or nil
	end
	local laid = settings[M.STACK_LAID]
	if type(laid) == "table" and laid.w == w and laid.h == h and laid.gap == gap and laid.iconGap == iconGap
		and laid.iconSize == iconSize then
		return laid
	end
	settings[M.STACK_LAID] = { w = w, h = h, gap = gap, iconGap = iconGap, iconSize = iconSize }
	return settings[M.STACK_LAID]
end

-- THE DISPLAY'S BARS AS THEY ARE DRAWN (Josh 2026-12-01: "expand the bars
-- slightly so they are the same width as the health and mana bars. We should
-- also double check that the vertical spacing between all 3 bars is the
-- same"). The bars that wear the rim (Core/Furniture.lua), the ones on
-- screen, highest first: { { frame, top, bottom }, ... }. The rows take their
-- width and height from these and hang as far under the lowest as the mana
-- bar hangs under the health bar.
function M.ShownBars()
	local out = {}
	local num = BT.Pill.Number
	for bar in pairs(dresser.rings or {}) do
		if BT.Furniture.Call(bar, "IsVisible") then
			local top, bottom = num(BT.Furniture.Call(bar, "GetTop"), nil), num(BT.Furniture.Call(bar, "GetBottom"), nil)
			if top and bottom and top - bottom >= M.STACK_MIN_H / 2 then
				out[#out + 1] = { frame = bar, top = top, bottom = bottom }
			end
		end
	end
	table.sort(out, function(x, y)
		return x.top > y.top
	end)
	return out
end

-- how far apart the display's bars are, edge to edge; M.STACK_RISE where
-- there is one bar or they will not say
function M.BarGap(list)
	list = list or M.ShownBars()
	local gap = #list >= 2 and (list[1].bottom - list[2].top) or nil
	if not (gap and gap >= 0 and gap <= M.STACK_MAX_GAP) then
		return M.STACK_RISE
	end
	return math.floor(gap * 2 + 0.5) / 2
end

-- THE PICTURE IS A LITTLE TALLER THAN ITS ROW (Josh 2026-12-01, the picture
-- at the row's own height: "Can you make the icon larger?"; then at the range
-- icon's size, about twice the row: "Maybe just a bit smaller"). It is
-- M.STACK_ICON_OVER taller than the row and never bigger than the range icon.
-- It is in the middle of its row's height, so it stands a little over the
-- row at the top and the bottom. With two rows it is no taller than a row
-- and the gap under it, so one picture does not cover the next.
-- Returns how far left of the row its right edge is, and its size.
M.STACK_ICON_OVER = 4
function M.StackIcon(h, gap, rows)
	local wide = reach and BT.Furniture.Call(reach, "IsShown") and BT.Pill.Number(BT.Furniture.Call(reach, "GetWidth"), nil)
		or M.REACH_SIZE
	local size = math.min(wide, h + M.STACK_ICON_OVER)
	if (rows or 1) > 1 then
		size = math.min(size, h + (gap or 0) - 1)
	end
	size = math.floor(math.max(h, size) + 0.5)
	return M.REACH_GAP + math.max(0, math.floor((wide - size) / 2 + 0.5)), size
end

-- the holder under the bars, at the plate's scale; or away
-- ONLY WHILE THE DISPLAY IS ON SCREEN (the review, 2026-12-01). The display
-- is a frame of its own that is there while hidden, so "there is a display"
-- was true with nothing on screen, and a fight starting laid a red 0/5 where
-- the hidden display would be. AND AWAY AT ONCE WHEN SWITCHED OFF: with the
-- switch off there is nothing to show, and the holder is ours to hide in a
-- fight.
function M.Seen()
	return plate ~= nil and BT.Furniture.Call(plate, "IsVisible") and true or false
end

function M.Stack()
	local specs = M.Seen() and M.StackSpecs() or nil
	local top = specs and #specs > 0 and (plate.HealthBarsContainer or bars(plate)) or nil
	if not top then
		if stack then
			stack:Hide()
		end
		return false
	end
	local list = M.ShownBars()
	local first, last = list[1] and list[1].frame or top, list[#list] and list[#list].frame or M.PipAnchor() or top
	local width = BT.Pill.Number(BT.Furniture.Call(last, "GetWidth"), M.STACK_W)
	if not (width and width > 0) then
		width = M.STACK_W
	end
	-- the health bar's own height
	local height = BT.Pill.Number(BT.Furniture.Call(first, "GetHeight"), nil)
	height = (height and height > 0) and height or nil
	local gap = M.BarGap(list)
	local rowH = math.max(M.STACK_MIN_H, math.min(M.STACK_MAX_H, math.floor((height or M.STACK_H) + 0.5)))
	local iconGap, iconSize = M.StackIcon(rowH, gap, #(M.StackSpecs() or {}))
	M.StackBuild(width, height, gap, iconGap, iconSize)
	-- measured off bars on screen: the sizes to make the rows to at login
	if #list > 0 and stack and not M.stackOwed then
		M.StackLaid(stack.w, stack.h, stack.gap, stack.iconGap, stack.iconSize)
	end
	if not (stack and stack.lanes) then
		if stack then
			stack:Hide()
		end
		return false
	end
	local theirs = BT.Pill.Number(BT.Furniture.Call(last, "GetEffectiveScale"), nil)
	local ours = BT.Pill.Number(BT.Furniture.Call(UIParent, "GetEffectiveScale"), nil)
	if theirs and ours and ours > 0 and theirs > 0 then
		pcall(stack.SetScale, stack, theirs / ours)
	end
	-- under the combo points where they are up, else the lowest bar
	local under, drop = last, gap
	if pips and BT.Furniture.Call(pips, "IsShown") then
		under, drop = pips, PIP_DROP
	end
	stack:ClearAllPoints()
	stack:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -drop)
	stack:Show()
	M.stackSaid.laid = ("%d bars, %.1f apart"):format(#list, gap)
	return true
end

function M.StackFrame()
	return stack
end

function M.StackSaid()
	local specs, sig = M.StackSpecs()
	if not specs then
		return nil
	end
	local s = M.stackSaid
	return ("stacks rows for %s (talents read %d): %s, under %s, made %d times, buttons drawn %d%s%s"):format(
		sig ~= "" and sig or (M.StacksOn(false) and "nothing you have" or "nothing, switched off"), s.talents or 0,
		(stack and stack.lanes) and ((stack:IsShown() and "up" or "hidden") .. (" at %d wide and %d tall"):format(stack.w or 0, stack.h or 0)) or "not made",
		s.laid or "no bars yet",
		s.made, s.buttons, ((s.again or 0) > 0 and (", a kept set used again %d times"):format(s.again) or "")
			.. (M.stackOwed and ", owed after the fight" or ""),
		s.refused and (", refused: " .. s.refused:sub(1, 80)) or "")
end

-- ---------------------------------------------------------------------------
-- Stacks as a readout, above the health bar
-- ---------------------------------------------------------------------------

-- "{icon} 5/5" (Josh 2026-12-01: "We could just show: {icon} 5/5. We could
-- make it green if it is at max (maybe red at 0, yellow otherwise)"). A
-- small readout for each such buff, side by side above the health bar: the
-- buff's picture, and the stacks out of the most there can be, on a plate
-- that is red with none, yellow with some and green when full.
--
-- THE PLATE IS COLOURED, NOT THE NUMBER. The count is secret in a fight: it
-- may not be compared, so no code of ours can choose a colour by it, and the
-- game's button has no colour-by-stacks of its own. What the game will do
-- with a secret count is fill a bar and write the number. So:
--
--   none      a readout of ours, always there: the picture in grey and
--             "0/5" on red. The game's buttons cover it when the buff is up.
--   some      the game's button: the picture, and a yellow plate.
--   full      a green bar over the yellow, told to run from one short of
--             full to full, so the game fills it only at the last stack.
--
-- THE NUMBER ONE. The game writes the count only from two up (an aura with
-- one stack has no number on its button anywhere in the game), and a
-- formatter that would write the one stops the container when the count is
-- secret (Modules/UnitFrames/Auras.lua). So a "1" of ours is under the
-- game's number, and a yellow bar told to run from one to two covers it
-- from the second stack on.
--
-- A button takes one such bar, and this wants two, so each readout is two of
-- the client's containers on the same buff: the back one with the picture,
-- the yellow, the "1" and its cover; the front one with the green, the
-- game's number and the "/5".
M.CHIP_RED, M.CHIP_YELLOW, M.CHIP_GREEN = { 0.86, 0.26, 0.24 }, { 1.00, 0.80, 0.22 }, { 0.36, 0.86, 0.42 }
M.CHIP_INK = { 0.05, 0.05, 0.05 }
M.CHIP_GAP = 6
M.CHIP_NO_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
M.chipSaid = { made = 0, buttons = 0, refused = nil }

local chips -- the holder; chips.cells are the readouts on it

-- AT THE RIGHT, AND IN A FIGHT ONLY (Josh 2026-12-01: "Can we right align
-- it? Also out of combat, it should be hidden"). The readouts end at the
-- health bar's right edge, the first one rightmost. Out of a fight the
-- holder is put away: a red 0/5 over the health bar says nothing then.
-- M.inFight is kept from the fight's own events, since the game still says
-- "no fight" while it is telling you one has started.
M.inFight = nil
function M.InFight()
	if M.inFight == nil then
		local ok, fighting = pcall(UnitAffectingCombat, "player")
		return ok and fighting == true
	end
	return M.inFight
end

-- how wide the plate with the number is, for a row `h` tall
function M.ChipPlateWidth(h)
	return math.floor(h * 2.4 + 0.5)
end

local function chipFont(text, h)
	pcall(text.SetFont, text, BT.Fonts.Face("num") or _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
		BT.Fonts.Size(math.max(8, h - 2)), "")
	text:SetTextColor(M.CHIP_INK[1], M.CHIP_INK[2], M.CHIP_INK[3], 1)
	text:SetWordWrap(false)
end

-- the number ends at `mid` of the plate and the "/5" starts there
local function chipTexts(owner, plate, h)
	local mid = -math.floor(h * 0.22 + 0.5)
	local count = owner:CreateFontString(nil, "OVERLAY")
	chipFont(count, h)
	count:SetJustifyH("RIGHT")
	count:SetPoint("RIGHT", plate, "CENTER", mid, 0)
	local of = owner:CreateFontString(nil, "OVERLAY")
	chipFont(of, h)
	of:SetJustifyH("LEFT")
	of:SetPoint("LEFT", plate, "CENTER", mid, 0)
	return count, of
end

-- the back button: the picture, the yellow plate, the "1", and its cover
function M.ChipBack(spec, h)
	local plateW = M.ChipPlateWidth(h)
	return function(b)
		b:SetSize(h + 1 + plateW, h)
		pcall(b.SetMouseClickEnabled, b, false)
		local level = BT.Pill.Number(b.GetFrameLevel and b:GetFrameLevel(), 1)
		local edge = b:CreateTexture(nil, "BACKGROUND")
		edge:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
		edge:SetSize(h, h)
		edge:SetColorTexture(0, 0, 0, 1)
		local icon = b:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
		icon:SetSize(h - 2, h - 2)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		if b.SetIcon then
			pcall(b.SetIcon, b, icon)
		end
		local plate = b:CreateTexture(nil, "BACKGROUND")
		plate:SetPoint("TOPLEFT", b, "TOPLEFT", h + 1, 0)
		plate:SetSize(plateW, h)
		plate:SetColorTexture(M.CHIP_YELLOW[1], M.CHIP_YELLOW[2], M.CHIP_YELLOW[3], 1)
		b.bmPlate = plate
		local one = chipTexts(b, plate, h)
		one:SetText("1")
		b.bmOne = one
		local cover = CreateFrame("StatusBar", nil, b)
		cover:SetPoint("TOPLEFT", plate, "TOPLEFT", 0, 0)
		cover:SetSize(plateW, h)
		cover:SetFrameLevel(level + 1)
		cover:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		cover:SetStatusBarColor(M.CHIP_YELLOW[1], M.CHIP_YELLOW[2], M.CHIP_YELLOW[3], 1)
		cover:SetMinMaxValues(1, 2)
		cover:SetValue(1)
		b.bmCover = cover
		if b.SetApplicationBar then
			local ok, err = pcall(b.SetApplicationBar, b, cover, { maxApplications = 2, minApplications = 1 })
			if not ok and not M.chipSaid.refused then
				M.chipSaid.refused = "the cover: " .. tostring(err)
			end
		elseif not M.chipSaid.refused then
			M.chipSaid.refused = "the button has no SetApplicationBar"
		end
		M.chipSaid.buttons = M.chipSaid.buttons + 1
	end
end

-- the front button: the green at full, the game's number, and the "/5"
function M.ChipFront(spec, h)
	local plateW = M.ChipPlateWidth(h)
	return function(b)
		b:SetSize(h + 1 + plateW, h)
		pcall(b.SetMouseClickEnabled, b, false)
		local level = BT.Pill.Number(b.GetFrameLevel and b:GetFrameLevel(), 1)
		local full = CreateFrame("StatusBar", nil, b)
		full:SetPoint("TOPLEFT", b, "TOPLEFT", h + 1, 0)
		full:SetSize(plateW, h)
		full:SetFrameLevel(level + 1)
		full:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		full:SetStatusBarColor(M.CHIP_GREEN[1], M.CHIP_GREEN[2], M.CHIP_GREEN[3], 1)
		full:SetMinMaxValues(spec.max - 1, spec.max)
		full:SetValue(spec.max - 1)
		b.bmFull = full
		if b.SetApplicationBar then
			local ok, err = pcall(b.SetApplicationBar, b, full, { maxApplications = spec.max, minApplications = spec.max - 1 })
			if not ok and not M.chipSaid.refused then
				M.chipSaid.refused = "the green: " .. tostring(err)
			end
		end
		local words = CreateFrame("Frame", nil, b)
		words:SetAllPoints(full)
		words:SetFrameLevel(level + 2)
		local count, of = chipTexts(words, full, h)
		of:SetText("/" .. spec.max)
		b.bmCount, b.bmOf = count, of
		if b.SetApplicationCount then
			-- no formatter: see THE NUMBER ONE
			local ok, err = pcall(b.SetApplicationCount, b, count, {})
			if not ok and not M.chipSaid.refused then
				M.chipSaid.refused = "the number: " .. tostring(err)
			end
		end
	end
end

-- the readout of ours for no stacks: the picture in grey, "0/5" on red, and
-- the bars' own rim round the picture and round the plate
local function chipEmpty(cell, spec, h)
	local plateW = M.ChipPlateWidth(h)
	cell:SetSize(h + 1 + plateW, h)
	local edge = cell:CreateTexture(nil, "BACKGROUND")
	edge:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
	edge:SetSize(h, h)
	edge:SetColorTexture(0, 0, 0, 1)
	local icon = cell:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", cell, "TOPLEFT", 1, -1)
	icon:SetSize(h - 2, h - 2)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local texture
	for _, id in ipairs(spec.ids) do
		local ok, tex = pcall(function()
			return C_Spell.GetSpellTexture(id)
		end)
		if ok and tex and not secret(tex) then
			texture = tex
			break
		end
	end
	icon:SetTexture(texture or M.CHIP_NO_ICON)
	cell.bmTexture = texture or M.CHIP_NO_ICON
	pcall(icon.SetDesaturated, icon, true)
	local plate = cell:CreateTexture(nil, "BACKGROUND")
	plate:SetPoint("TOPLEFT", cell, "TOPLEFT", h + 1, 0)
	plate:SetSize(plateW, h)
	plate:SetColorTexture(M.CHIP_RED[1], M.CHIP_RED[2], M.CHIP_RED[3], 1)
	local count, of = chipTexts(cell, plate, h)
	count:SetText("0")
	of:SetText("/" .. spec.max)
	cell.bmIcon, cell.bmPlate, cell.bmCount, cell.bmOf = icon, plate, count, of
	cell.bmRim = BT.Pill.Ring(cell, "OVERLAY", 7)
	BT.Pill.PlaceRing(cell.bmRim, cell, -1, 1, 0)
	BT.Pill.PaintRing(cell.bmRim, BT.Widgets.RIM)
end

-- the readouts made, or made again for new talents or a new height; out of
-- a fight. The list of cells: { spec, back, front }.
function M.ChipBuild(height)
	local specs, sig = M.StackSpecs(true)
	if not specs then
		return nil
	end
	if InCombatLockdown and InCombatLockdown() then
		M.chipOwed = true
		return chips and chips.cells or nil
	end
	M.chipOwed = nil
	local _, A = timers()
	if not (A and A.Container) then
		return nil
	end
	local h = math.floor((height or (chips and chips.h) or M.STACK_H) + 0.5)
	h = math.max(M.STACK_MIN_H, math.min(M.STACK_MAX_H, h))
	if chips and chips.sig == sig and chips.h == h then
		return chips.cells
	end
	if not chips then
		chips = CreateFrame("Frame", nil, UIParent)
		chips.beebs = true
		chips.sets = {}
		chips:Hide()
	end
	for _, old in ipairs(chips.cells or {}) do
		for _, c in ipairs({ old.back, old.front }) do
			pcall(c.SetEnabled, c, false)
			c:Hide()
		end
		old:Hide()
	end
	chips.sig, chips.h, chips.cells = sig, h, nil
	local wide = h + 1 + M.ChipPlateWidth(h)
	-- a set made before for these buffs at this height, used again (as the
	-- rows: M.StackBuild)
	local setKey = sig .. "|" .. h
	local kept = chips.sets[setKey]
	if kept then
		for _, cell in ipairs(kept) do
			for _, c in ipairs({ cell.back, cell.front }) do
				pcall(c.SetEnabled, c, true)
				c:Show()
			end
			cell:Show()
		end
		chips.cells = kept
		chips:SetSize(#kept * (wide + M.CHIP_GAP) - M.CHIP_GAP, h)
		return kept
	end
	local cells = {}
	for i, spec in ipairs(specs) do
		local cell = CreateFrame("Frame", nil, chips)
		cell.beebs = true
		cell:SetPoint("BOTTOMRIGHT", chips, "BOTTOMRIGHT", -(i - 1) * (wide + M.CHIP_GAP), 0)
		chipEmpty(cell, spec, h)
		local ids = {}
		for _, id in ipairs(spec.ids) do
			ids[id] = true
		end
		local level = BT.Pill.Number(cell.GetFrameLevel and cell:GetFrameLevel(), 1)
		for n, init in ipairs({ M.ChipBack(spec, h), M.ChipFront(spec, h) }) do
			local ok, c = pcall(A.Container, cell, {
				key = "chip", max = 1, size = wide, cellH = h, inside = true, flowAt = "TOPLEFT",
				filter = "HELPFUL|PLAYER",
				candidate = { includeSpellIDs = ids },
				init = init,
			}, "player")
			if ok and c then
				c:ClearAllPoints()
				c:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
				c:SetSize(wide, h)
				pcall(c.SetFrameLevel, c, level + (n == 1 and 2 or 8))
				pcall(c.SetEnabled, c, true)
				c:Show()
				cell[n == 1 and "back" or "front"] = c
			else
				M.chipSaid.refused = ok and "the game made no container" or tostring(c)
			end
		end
		if cell.back and cell.front then
			cell.bmSpec = spec
			cell:Show()
			cells[#cells + 1] = cell
		else
			cell:Hide()
		end
	end
	if #cells == 0 then
		return nil
	end
	chips.cells = cells
	chips.sets[setKey] = cells
	chips:SetSize(#cells * (wide + M.CHIP_GAP) - M.CHIP_GAP, h)
	M.chipSaid.made = M.chipSaid.made + 1
	return cells
end

-- the holder above the health bar, at the plate's scale; or away
function M.Chips()
	local specs = M.Seen() and M.StackSpecs(true) or nil
	local top = specs and #specs > 0 and (plate.HealthBarsContainer or bars(plate)) or nil
	if not top then
		if chips then
			chips:Hide()
		end
		return false
	end
	local list = M.ShownBars()
	local first = list[1] and list[1].frame or top
	local height = BT.Pill.Number(BT.Furniture.Call(first, "GetHeight"), nil)
	M.ChipBuild((height and height > 0) and height or nil)
	if not (chips and chips.cells) then
		if chips then
			chips:Hide()
		end
		return false
	end
	local theirs = BT.Pill.Number(BT.Furniture.Call(first, "GetEffectiveScale"), nil)
	local ours = BT.Pill.Number(BT.Furniture.Call(UIParent, "GetEffectiveScale"), nil)
	if theirs and ours and ours > 0 and theirs > 0 then
		pcall(chips.SetScale, chips, theirs / ours)
	end
	for _, cell in ipairs(chips.cells) do
		BT.Pill.PaintRing(cell.bmRim, BT.Widgets.RIM)
	end
	chips:ClearAllPoints()
	chips:SetPoint("BOTTOMRIGHT", first, "TOPRIGHT", 0, M.BarGap(list))
	if not M.InFight() then
		chips:Hide()
		return false
	end
	chips:Show()
	return true
end

function M.ChipFrame()
	return chips
end

function M.ChipSaid()
	local specs, sig = M.StackSpecs(true)
	if not specs then
		return nil
	end
	local s = M.chipSaid
	return ("stack readouts for %s: %s, made %d times, buttons drawn %d%s%s"):format(
		sig ~= "" and sig or (M.StacksOn(true) and "nothing you have" or "nothing, switched off"),
		(chips and chips.cells) and ((chips:IsShown() and "up" or (M.InFight() and "hidden" or "hidden out of a fight"))
			.. (" at %d tall"):format(chips.h or 0)) or "not made",
		s.made, s.buttons, M.chipOwed and ", owed after the fight" or "",
		s.refused and (", refused: " .. s.refused:sub(1, 80)) or "")
end

-- ---------------------------------------------------------------------------
-- Casting, or resting
-- ---------------------------------------------------------------------------

-- WHEN SPIRIT REGEN COMES BACK (Josh 2026-11-26: "Are we able to add the
-- casting and spirit regen meter to personal resource display?"). Spending
-- mana stops the mana your spirit gives for five seconds, and a spell that
-- costs mana in that time starts the five again. A strip along the bottom of
-- the display's mana bar is full when you spend mana and runs down over the
-- five seconds. While it is up you are casting; when it is gone your spirit
-- is giving mana again.
--
-- A spell is asked what it costs (C_Spell.GetSpellPowerCost). One that costs
-- no mana, a wand's shot or a hunter's Auto Shot, starts nothing. Where the
-- game will not say what a spell costs, the strip starts: for somebody with
-- a mana bar most spells cost mana, and a strip that never came would say
-- your spirit was giving mana when it was not.
M.REST_SECONDS, M.REST_H = 5, 2
M.REST_COLOUR = { 0.86, 0.94, 1.00 }
local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

local rest -- the strip

-- whether `spellID` costs mana: true, false, or nil where the game won't say
function M.SpendsMana(spellID)
	if spellID == nil or secret(spellID) or not (C_Spell and type(C_Spell.GetSpellPowerCost) == "function") then
		return nil
	end
	local ok, costs = pcall(C_Spell.GetSpellPowerCost, spellID)
	if not ok or secret(costs) then
		return nil
	end
	-- the game hands back nothing for a spell with no cost, as crafting has
	if type(costs) ~= "table" then
		return false
	end
	local unsure = false
	for _, c in ipairs(costs) do
		if type(c) == "table" then
			local kind, cost = c.type, c.cost
			if secret(kind) or secret(cost) then
				unsure = true
			elseif kind == MANA and type(cost) == "number" and cost > 0 then
				return true
			end
		end
	end
	if unsure then
		return nil
	end
	return false
end

-- whether your bar is mana right now; nil where the game won't say
local function onMana()
	if type(UnitPowerType) ~= "function" then
		return nil
	end
	local ok, kind = pcall(UnitPowerType, "player")
	if not ok or secret(kind) or type(kind) ~= "number" then
		return nil
	end
	return kind == MANA
end

local function restTick(self)
	local left = (self.untilAt or 0) - (GetTime and GetTime() or 0)
	if left <= 0 then
		self.untilAt = nil
		self:Hide()
		return
	end
	self:SetValue(left)
end

-- the strip along the bottom of the mana bar, while the five seconds run
function M.Rest()
	local left = rest and rest.untilAt and (rest.untilAt - (GetTime and GetTime() or 0)) or 0
	if not (plate and left > 0 and M.RestOn()) then
		if rest then
			rest:Hide()
		end
		return false
	end
	local own = type(plate.PowerBar) == "table" and BT.Furniture.Call(plate.PowerBar, "IsShown") and plate.PowerBar or nil
	local anchor = own or M.PipAnchor()
	if not anchor then
		rest:Hide()
		return false
	end
	rest:SetParent(plate)
	rest:ClearAllPoints()
	rest:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", 0, 0)
	rest:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", 0, 0)
	rest:SetHeight(M.REST_H)
	local strata = BT.Furniture.Call(anchor, "GetFrameStrata")
	if type(strata) == "string" then
		pcall(rest.SetFrameStrata, rest, strata)
	end
	pcall(rest.SetFrameLevel, rest, BT.Pill.Number(BT.Furniture.Call(anchor, "GetFrameLevel"), 1) + 6)
	rest:SetValue(left)
	rest:Show()
	return true
end

-- a spell of yours went off: the five seconds start, or start again
function M.Spent(spellID, now)
	if not M.RestOn() or onMana() == false or M.SpendsMana(spellID) == false then
		return false
	end
	if not rest then
		rest = CreateFrame("StatusBar", nil, UIParent)
		rest.beebs = true
		rest:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		rest:SetMinMaxValues(0, M.REST_SECONDS)
		rest:SetStatusBarColor(M.REST_COLOUR[1], M.REST_COLOUR[2], M.REST_COLOUR[3], 1)
		rest:SetScript("OnUpdate", restTick)
		rest:Hide()
	end
	rest.untilAt = (now or (GetTime and GetTime()) or 0) + M.REST_SECONDS
	M.Rest()
	return true
end

function M.RestFrame()
	return rest
end

-- ---------------------------------------------------------------------------
-- A bit see-through
-- ---------------------------------------------------------------------------

-- THE WHOLE DISPLAY, A BIT SEE-THROUGH (Josh 2026-11-25: "Can we make the
-- entire personal resource thing a bit transparent?"). It sits over the
-- world under your character, where a solid bar hides the ground. The
-- display's own frame is given M.ALPHA, and the points and the target icon
-- are its children, so they go with it. The stacks' rows are on a holder of
-- ours that is not its child and is given the same. The display is the
-- game's: it gets its own alpha back when BeebMod lets go of it.
M.ALPHA = 0.7
function M.Fade(p, alpha)
	if type(p) == "table" and p.SetAlpha then
		pcall(p.SetAlpha, p, alpha)
	end
	if stack then
		pcall(stack.SetAlpha, stack, alpha)
	end
	if chips then
		pcall(chips.SetAlpha, chips, alpha)
	end
end

-- how see-through the display is right now, for What loaded
function M.FadeSaid()
	local a = plate and BT.Pill.Number(BT.Furniture.Call(plate, "GetAlpha"), nil)
	return a and ("alpha %.2f of %.2f asked"):format(a, M.ALPHA) or "alpha not readable"
end

-- ---------------------------------------------------------------------------
-- Putting it all on, and taking it off
-- ---------------------------------------------------------------------------

-- The player's plate, as the client has it right now: dressed while the
-- module is on, and the pips under it. Called on every event that could
-- have moved anything; a plate already dressed costs a walk of a small
-- tree.
function M.Apply()
	if not BT.Enabled("resourcedisplay") then
		return M.Release()
	end
	local p, how = M.Plate()
	if p ~= plate then
		-- the plate we had may be somebody else's now: everything back
		dresser:Undress()
		M.Fade(plate, 1)
		plate = p
	end
	M.foundBy = p and how or nil
	hookPlate(p)
	local n = 0
	if plate then
		local ok, count = pcall(dresser.DressTree, dresser, bars(plate), 0, nil)
		n = ok and (count or 0) or 0
		if not ok then
			BT.Err("resourcedisplay: " .. tostring(count))
		end
	end
	M.lastCount = n
	M.Pips(M.Combo())
	M.Reach()
	local okStack, errStack = pcall(M.Stack)
	if not okStack then
		BT.Err("resourcedisplay stacks: " .. tostring(errStack))
	end
	local okChips, errChips = pcall(M.Chips)
	if not okChips then
		BT.Err("resourcedisplay readouts: " .. tostring(errChips))
	end
	pcall(M.Rest)
	M.Fade(plate, M.ALPHA)
	return n
end

-- the client's plate back as it came, and the pips and the icon away
function M.Release()
	dresser:Undress()
	M.Fade(plate, 1)
	if pips then
		pips:Hide()
		pips:SetParent(UIParent)
	end
	if reach then
		reach:Hide()
		reach:SetParent(UIParent)
	end
	if stack then
		stack:Hide()
	end
	if chips then
		chips:Hide()
	end
	if rest then
		rest:Hide()
		rest:SetParent(UIParent)
	end
	plate = nil
	M.lastCount = 0
	return 0
end

-- the theme changed: paint again
function M.Restyle()
	if BT.Enabled("resourcedisplay") then
		return M.Apply()
	end
end

-- once per frame: the display's own show and hide, when it is a frame of
-- its own rather than a nameplate the events announce
hookPlate = function(p)
	if not (type(p) == "table" and p.HookScript) or p.beebsPrdHooked then
		return
	end
	p.beebsPrdHooked = true
	pcall(p.HookScript, p, "OnShow", function()
		if BT.Enabled("resourcedisplay") then
			M.Apply()
		end
	end)
	pcall(p.HookScript, p, "OnHide", function()
		if pips then
			pips:Hide()
		end
		if stack then
			stack:Hide()
		end
		if chips then
			chips:Hide()
		end
	end)
end

function M.Watch()
	if M.events then
		return M.events
	end
	M.events = CreateFrame("Frame")
	-- talents the game had not loaded when the rows were first asked for
	local T = timers()
	if T and T.OnTalents then
		T.OnTalents(function()
			M.DropSpecs()
			if BT.Enabled("resourcedisplay") then
				pcall(M.Stack)
				pcall(M.Chips)
			end
		end)
	end
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
		"PLAYER_TARGET_CHANGED", "UPDATE_SHAPESHIFT_FORM", "CVAR_UPDATE", "SPELLS_CHANGED", "PLAYER_REGEN_ENABLED",
		"PLAYER_REGEN_DISABLED",
		"TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE" }) do
		pcall(M.events.RegisterEvent, M.events, event)
	end
	-- your own power, not every unit's on the screen
	-- UNIT_POWER_FREQUENT IS THE ONE THAT CARRIES POINTS (Josh 2026-09-23):
	-- it is what the client's own combo frame listens to, and on this client
	-- earning a point does not always raise UNIT_POWER_UPDATE
	for _, event in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
		"UNIT_SPELLCAST_SUCCEEDED" }) do
		local ok = M.events.RegisterUnitEvent
			and pcall(M.events.RegisterUnitEvent, M.events, event, "player")
		if not ok then
			pcall(M.events.RegisterEvent, M.events, event)
		end
	end
	M.events:SetScript("OnEvent", function(_, event, unit, powerType, spellID)
		-- A FIGHT IS NOTED WITH THE MODULE OFF TOO (the review, 2026-12-01):
		-- one that ended while it was off left "in a fight" standing, and
		-- switched back on the readouts stayed up until the next fight ended
		if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
			M.inFight = event == "PLAYER_REGEN_DISABLED"
		end
		if not BT.Enabled("resourcedisplay") then
			return
		end
		-- a spell of yours went off: the strip alone (M.Spent)
		if event == "UNIT_SPELLCAST_SUCCEEDED" then
			if unit == "player" then
				pcall(M.NoteCast, spellID)
				local ok, err = pcall(M.Spent, spellID)
				if not ok then
					BT.Err("resourcedisplay rest: " .. tostring(err))
				end
			end
			return
		end
		-- EVERY SETTING IN THE GAME SAYS WHEN IT CHANGES (Josh 2026-09-23, /bt
		-- cpu: 225 a second, from the minimap's zoom): only the nameplate ones
		-- are this display's business
		if event == "CVAR_UPDATE" and not tostring(unit or ""):lower():find("nameplate", 1, true) then
			return
		end
		-- a fight starting or over: the readouts come and go with it
		if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
			if not M.inFight and chips then
				chips:Hide()
			end
			if M.inFight then
				pcall(M.Chips)
				return
			end
		end
		-- the stacks' rows alone
		if event == "SPELLS_CHANGED" or event == "PLAYER_REGEN_ENABLED" or event == "TRAIT_CONFIG_UPDATED"
			or event == "PLAYER_TALENT_UPDATE" then
			local changed = event ~= "PLAYER_REGEN_ENABLED"
			if changed then
				-- (a talent moved: read again, whichever frame hears it first)
				local T = timers()
				if event ~= "SPELLS_CHANGED" and T and T.DropTalents then
					T.DropTalents()
				end
				M.DropSpecs()
			end
			-- points moved, a spell learned, or the rows owed after a fight
			if changed or M.stackOwed then
				pcall(M.Stack)
			end
			if changed or M.chipOwed then
				pcall(M.Chips)
			end
			return
		end
		if event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
			-- a plate's token is "nameplate3", never "player": asked whether
			-- that plate is you (Josh 2026-09-23, audit - these did nothing)
			local isMe = unit == "player"
			if not isMe and type(UnitIsUnit) == "function" and type(unit) == "string" then
				local ok, same = pcall(UnitIsUnit, unit, "player")
				isMe = ok and same == true
			end
			if not isMe then
				return
			end
			if event == "NAME_PLATE_UNIT_REMOVED" then
				-- the frame is about to be somebody else's
				M.Release()
				return
			end
		elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT"
			or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
			if unit and unit ~= "player" then
				return
			end
			-- your energy, mana or rage moving is not a point: the events
			-- name the power, and a rogue's energy ticks many times a second
			if notCombo(powerType) then
				return
			end
			-- the points alone: the bars did not move. And never the whole
			-- look for the display from a power tick (it walked every frame
			-- in the game several times a second while none was up); the
			-- other events find it.
			if plate then
				if event == "UNIT_DISPLAYPOWER" then
					-- a druid into cat form or out of it: the row comes or goes
					M.Pips(M.Combo())
				else
					M.PipCount(M.Combo())
				end
			end
			return
		end
		M.Apply()
	end)
	return M.events
end

-- THE CONTAINERS READ ONLY WHILE THE MODULE IS ON (the review, 2026-12-01).
-- A hidden container still reads every change of your auras, so with the
-- module off they are told to stop, and to start again with it on. Out of a
-- fight only, which is when a module is switched.
function M.Reading(on)
	if InCombatLockdown and InCombatLockdown() then
		return false
	end
	for _, c in ipairs(stack and stack.lanes or {}) do
		pcall(c.SetEnabled, c, on)
	end
	for _, cell in ipairs(chips and chips.cells or {}) do
		pcall(cell.back.SetEnabled, cell.back, on)
		pcall(cell.front.SetEnabled, cell.front, on)
	end
	return true
end

function M:OnEnable()
	M.Watch()
	M.DropSpecs()
	-- the stacks' rows, made before a fight can start (the display may only
	-- come up in one), to the sizes last measured (M.StackLaid)
	local laid = M.StackLaid() or {}
	pcall(M.StackBuild, laid.w, laid.h, laid.gap, laid.iconGap, laid.iconSize)
	pcall(M.ChipBuild, laid.h)
	M.Reading(true)
	M.Apply()
end

-- a book bound (a login, a loading screen) is the same setup
M.OnBind = M.OnEnable

function M:OnDisable()
	M.Release()
	M.Reading(false)
end

-- ---------------------------------------------------------------------------
-- What it is doing
-- ---------------------------------------------------------------------------

-- WHAT IT IS DOING, for the Testing page's What loaded (it was the "On
-- screen" row of the Resource display page until the settings canvas)
function M.Status()
	if not (plate and plate.IsVisible and plate:IsVisible()) then
		return "not on screen: turn on Personal Resource Display"
	end
	local stackSaid, chipSaid = M.StackSaid(), M.ChipSaid()
	return ("%d bars themed · %s · %s · %s%s%s · last spells cast: %s"):format(M.lastCount or 0, M.Said(), M.ReachSaid(),
		M.FadeSaid(), stackSaid and (" · " .. stackSaid) or "", chipSaid and (" · " .. chipSaid) or "",
		#M.casts > 0 and table.concat(M.casts, ", ") or "none yet")
end

-- the target icon in words: what it was told, and by which spell
M.REACH_WORDS = { melee = "swords, in melee", ranged = "green crosshair, in ranged reach",
	close = "no-action sign, too close to shoot", out = "red crosshair, out of reach" }
function M.ReachSaid()
	local band, spell = M.PaintReach()
	local name = nil
	if spell and C_Spell and type(C_Spell.GetSpellName) == "function" then
		local ok, n = pcall(C_Spell.GetSpellName, spell)
		name = ok and type(n) == "string" and not secret(n) and n or nil
	end
	local said = secret(band) and "hidden from addons" or M.REACH_WORDS[band] or "dim"
	return ("target icon %s%s"):format(said, spell and (", by " .. (name or ("spell " .. spell))) or "")
end

-- the points in words; a secret count is never formatted, because a secret
-- in a string makes the whole string secret and the chat line unreadable
function M.Said()
	local cur, max, show, hidden = M.Combo()
	if not show then
		return "no points to show"
	elseif hidden then
		return ("out of %d, count hidden from addons but shown on the row"):format(max)
	end
	return ("%d of %d points"):format(cur, max)
end

-- the tests want the pieces without going through frames
function M.PipFrame()
	return pips
end
function M.CurrentPlate()
	return plate
end

-- ---------------------------------------------------------------------------
-- The record
-- ---------------------------------------------------------------------------

-- THE RAW ANSWERS (Josh 2026-09-22), because "0 of 5" can be a client that
-- counts points somewhere else, and "not shown" can be a row hung behind the
-- bar it is under. The first lines of the record.
local function rawAnswers(add)
	add(("on screen %s · %s"):format(tostring(plate and plate.IsVisible and plate:IsVisible() and true or false),
		M.Said()))
	local function raw(fn, ...)
		if type(fn) ~= "function" then
			return "n/a"
		end
		local ok, v = pcall(fn, ...)
		if not ok then
			return "err"
		end
		-- a secret put into a string makes the whole string secret, and a
		-- secret cannot be saved
		if issecretvalue and issecretvalue(v) then
			return "secret"
		end
		return tostring(v)
	end
	add(("  plate %s · found by %s · UnitFrame %s"):format(
		tostring(plate and (BT.Furniture.Call(plate, "GetName") or "unnamed") or "none"),
		tostring(M.foundBy), tostring(plate and plate.UnitFrame ~= nil)))
	add(("  UnitPower(%d)=%s max=%s · GetComboPoints=%s · power type=%s · class=%s"):format(
		COMBO, raw(UnitPower, "player", COMBO), raw(UnitPowerMax, "player", COMBO),
		raw(GetComboPoints, "player", "target"), raw(UnitPowerType, "player"),
		tostring(select(2, pcall(function() return select(2, UnitClass("player")) end)))))
	-- HOW NEAR, AS THE CLIENT SAID IT (Josh 2026-10-18: a paladin's melee
	-- was not seen): each spell's answer about your target, and the Attack
	-- button's
	local R = BT.Reach
	if R then
		local parts = {}
		local inRange = C_Spell and C_Spell.IsSpellInRange
		for _, id in ipairs(R.List("target") or {}) do
			parts[#parts + 1] = ("%d=%s"):format(id, raw(inRange, id, "target"))
		end
		local slot = R.AttackSlot()
		-- the bars' own question (C_ActionBar), and the old global's, each as
		-- it came
		local bar = C_ActionBar and C_ActionBar.IsActionInRange
		parts[#parts + 1] = slot and ("Attack button %d=%s, old global=%s"):format(slot, raw(bar, slot, "target"),
			raw(IsActionInRange, slot)) or "no Attack button"
		local band = R.Measure("target")
		parts[#parts + 1] = ("says %s"):format(secret(band) and "secret" or tostring(band))
		-- (refused in a fight, so not asked in one)
		local fighting = type(InCombatLockdown) == "function" and InCombatLockdown()
		parts[#parts + 1] = ("near=%s"):format(fighting and "not asked in a fight"
			or raw(CheckInteractDistance, "target", R.NEAR))
		add("  reach: " .. table.concat(parts, " · "))
	end
	local h = M.PipFrame()
	local anchor = M.pipAnchor
	add(("  pips %s · under %s · %d squares · anchor bottom %s"):format(
		h and (h:IsShown() and "shown" or "hidden") or "none",
		tostring(anchor and (BT.Furniture.Call(anchor, "GetName") or BT.Furniture.KeyOf(plate, anchor) or "unnamed") or "nothing"),
		h and #h.squares or 0,
		tostring(BT.Pill.Number(anchor and BT.Furniture.Call(anchor, "GetBottom"), "secret"))))
end

-- the resource display's frames, and every plate the client lists, into the
-- saved file (the Testing page's Record button)
function M.Dump()
	local p, how = M.Plate()
	local lines = BT.Furniture.Dump(p and { p } or {})
	table.insert(lines, 1, "player plate: " .. (p and ("found by " .. tostring(how)) or "NOT FOUND"))
	local answers = {}
	rawAnswers(function(line)
		answers[#answers + 1] = line
	end)
	for n = #answers, 1, -1 do
		table.insert(lines, 1, answers[n])
	end
	-- and every plate the client will list, whose it says it is, and the
	-- driver's own bars: enough to name the thing on the next attempt
	if C_NamePlate and C_NamePlate.GetNamePlates then
		local ok, list = pcall(C_NamePlate.GetNamePlates)
		for i, np in ipairs(ok and type(list) == "table" and list or {}) do
			lines[#lines + 1] = ("plate %d: %s token=%s unit=%s UnitFrame=%s | %s"):format(i,
				tostring(BT.Furniture.Call(np, "GetName")), tostring(np.namePlateUnitToken),
				tostring(np.unit or (np.UnitFrame and np.UnitFrame.unit)),
				tostring(np.UnitFrame ~= nil), BT.Furniture.Describe(np))
		end
	end
	for _, name in ipairs({ "PersonalResourceDisplayFrame", "ClassNameplateManaBarFrame", "ClassNameplateBarFrame",
		"NamePlateDriverFrame", "PersonalResourceDisplay", "PlayerNamePlate" }) do
		local f = _G[name]
		if type(f) == "table" then
			lines[#lines + 1] = name .. " | " .. BT.Furniture.Describe(f) .. " parent="
				.. tostring(BT.Furniture.Call(BT.Furniture.Call(f, "GetParent"), "GetName"))
			for _, l in ipairs(BT.Furniture.Dump({ f }, 300)) do
				lines[#lines + 1] = "  " .. l
			end
		end
	end
	if type(_G.EnumerateFrames) == "function" then
		local f, guard, n = nil, 0, 0
		repeat
			local okE, nxt = pcall(_G.EnumerateFrames, f)
			if not okE then
				break
			end
			f = nxt
			guard = guard + 1
			local name = f and BT.Furniture.Call(f, "GetName")
			if type(name) == "string" and (name:find("NamePlate", 1, true) or name:lower():find("resource", 1, true))
				and BT.Furniture.Call(f, "IsShown") and n < 40 then
				n = n + 1
				lines[#lines + 1] = "shown " .. name .. " | " .. BT.Furniture.Describe(f)
					.. " token=" .. tostring(f.namePlateUnitToken) .. " unit=" .. tostring(f.unit)
			end
		until not f or guard > 20000
	end
	BT.EnsureBound()
	BeebModDB.resourcedisplayDump = {
		at = U.Now(),
		build = (GetBuildInfo and select(1, GetBuildInfo())) or "?",
		lines = lines,
	}
	return #lines
end

BT.Record("resourcedisplayDump", M.Dump, "resourcedisplay")

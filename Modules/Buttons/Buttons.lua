-- Addon buttons: the minimap buttons other addons add, in a line of their own
-- (Josh 2026-09-22).
--
-- Addons hang a round button on the minimap's edge - most through LibDBIcon,
-- which names them LibDBIcon10_<addon>, a few by hand. With the map square and
-- in the panel there is no edge to hang them on, and the leftovers were lined
-- up along the bottom of the map. This gathers them into one line of the dock
-- instead: each one scaled to the toolkit's icon size, with the client's gold
-- ring and dark disc taken off so what is left is the addon's own icon.
--
-- NOTHING ELSE CHANGES. A click, a right-click, a drag and a tooltip all do
-- what the addon made them do. If an addon moves its button back, it is put
-- back in the line. With no addon buttons at all there is no line, and
-- switching this off gives every button back to where it was.
local _, BT = ...
local CreateFrame, C_Timer, hooksecurefunc = BT.Cpu.For("Modules/Buttons/Buttons.lua")

local U = BT.Util

local M = BT.Module({
	key = "buttons",
	feature = "dock",
	title = "Addon buttons",
	order = 6,
	-- on the right panel, so it has a tab on the rail
	dock = true,
})
BT.MapButtons = M

local ICON = 18
local GAP = 4
-- CLOSER ALONG THE ROW (Josh 2026-12-18: "Can you reduce the spacing between
-- the addon icons so we can fit more on the row?"). A minimap button's
-- picture is about two thirds of the button, so at four apart the pictures
-- stood some ten units apart. The buttons now lap two units over each
-- other, which leaves the pictures about four apart. Rows keep GAP.
local GAP_X = -2
M.GAP_X = GAP_X
local INSET = 6
local PAD_Y = 4

-- the client's own furniture on the minimap, which is the Minimap module's
-- (the addon compartment is the client's too, and is taken by name: M.IsCompartment)
local BLIZZARD = {
	"^Mini[Mm]ap", "^GameTimeFrame", "^TimeManager", "^QueueStatus", "^Garrison",
	"^ExpansionLanding", "^Queue", "^LFG", "^Battlefield", "^BeebMod",
	"^AddonCompartment",
}

-- THE ADDON COMPARTMENT, IN THE LINE (Josh 2026-10-18: "Show the addon
-- compartment"). The client's menu of addons, a small button with a count on
-- it, was put away from 2026-09-22 for the "0" it showed with nothing in it.
-- An addon that registers only there (## AddonCompartmentFunc) has no
-- minimap button, so with the compartment away it could not be opened at
-- all. The client shows it only while it holds an addon (its UpdateDisplay,
-- Blizzard_Minimap/Mainline/AddonCompartment.lua on the forever branch), so
-- it takes a place in this line only then, first, and works as the client
-- made it: a click opens its menu.
function M.IsCompartment(f)
	return f ~= nil and f == _G.AddonCompartmentFrame
end

-- the ring and the disc behind the icon, by file ID or by name
local RING = { [136430] = true, [136467] = true }
local RING_NAMES = { "TrackingBorder", "UI%-Minimap%-Background" }

local owned = setmetatable({}, { __mode = "k" }) -- button -> how to give it back
M.list = {}

local function nameOf(f)
	if type(f) ~= "table" or type(f.GetName) ~= "function" then
		return nil
	end
	local ok, n = pcall(f.GetName, f)
	return ok and type(n) == "string" and n or nil
end

-- Is this an addon's minimap button? A LibDBIcon one always is; otherwise a
-- named button that is not one of the client's own.
function M.IsAddonButton(f)
	local name = nameOf(f)
	if not name or f.beebs then
		return false
	end
	if name:find("^LibDBIcon10_") then
		return true
	end
	if M.IsMapPin(f) then
		return false
	end
	local ok, kind = pcall(function() return f:GetObjectType() end)
	if not (ok and kind == "Button") then
		return false
	end
	for _, pattern in ipairs(BLIZZARD) do
		if name:find(pattern) then
			return false
		end
	end
	-- AND IT HAS AN ICON (Josh 2026-09-22). A button of the client's own that
	-- this list has not heard of - one carrying nothing but a "0" - was taken
	-- for an addon's and given a line of its own. An addon's minimap button is
	-- a picture: a texture that is not the ring or the disc behind it.
	return M.HasIcon(f)
end

-- NOT A MAP PIN (a CurseForge comment, 2026-11-06: Questie's quest icons were
-- in the line, not on the map). Questie, GatherMate and HandyNotes put their
-- pins on the minimap through HereBeDragons, as named buttons with a picture.
-- The library keeps every pin it has placed in its minimapPins. Questie
-- carries its own copy under another name, and names its pins QuestieFrame<n>.
local PIN_LIBS = { "HereBeDragons-Pins-2.0", "HereBeDragonsQuestie-Pins-2.0" }
-- (and the pins of addons that place their own, by name: GatherMate2's,
-- TomTom's, and any frame named as a pin with a number)
local PIN_NAMES = { "^QuestieFrame", "^GatherMate", "^TomTom", "^HandyNotes", "Pin%d+$" }

function M.IsMapPin(f)
	local stub = _G.LibStub
	if type(stub) == "table" and stub.GetLibrary then
		for _, major in ipairs(PIN_LIBS) do
			local ok, lib = pcall(stub.GetLibrary, stub, major, true)
			if ok and type(lib) == "table" and type(lib.minimapPins) == "table" and lib.minimapPins[f] ~= nil then
				return true
			end
		end
	end
	local name = nameOf(f) or ""
	for _, pattern in ipairs(PIN_NAMES) do
		if name:find(pattern) then
			return true
		end
	end
	return false
end

-- a texture on it that is an actual picture, not the ring and not nothing
function M.HasIcon(f)
	local ok, regions = pcall(function() return { f:GetRegions() } end)
	for _, r in ipairs(ok and regions or {}) do
		local okKind, kind = pcall(r.GetObjectType, r)
		if okKind and kind == "Texture" then
			local okTex, tex = pcall(function() return r:GetTexture() end)
			if okTex and tex ~= nil and tex ~= "" and not M.IsRing(r) then
				return true
			end
		end
	end
	return false
end

-- whether this line has taken a button (the Minimap module leaves those alone)
function M.Claims(f)
	return BT.Enabled("buttons") and (owned[f] ~= nil or M.IsAddonButton(f) or M.IsCompartment(f))
end

-- Every addon button there is: LibDBIcon's own list where it has one, and
-- whatever hangs off the minimap's frames.
function M.Find()
	local out, seen = {}, {}
	local function take(f)
		if type(f) == "table" and not seen[f] and (M.IsAddonButton(f) or M.IsCompartment(f)) then
			seen[f] = true
			out[#out + 1] = f
		end
	end
	take(_G.AddonCompartmentFrame)
	local stub = _G.LibStub
	local lib = type(stub) == "table" and stub.GetLibrary and select(2, pcall(stub.GetLibrary, stub, "LibDBIcon-1.0", true))
	if type(lib) == "table" and type(lib.objects) == "table" then
		for _, b in pairs(lib.objects) do
			take(b)
		end
	end
	for _, parentName in ipairs({ "Minimap", "MinimapCluster", "MinimapBackdrop" }) do
		local p = _G[parentName]
		if p and p.GetChildren then
			local ok, kids = pcall(function() return { p:GetChildren() } end)
			for _, f in ipairs(ok and kids or {}) do
				take(f)
			end
		end
	end
	-- and the ones already in the line, which no longer hang off the minimap
	for f in pairs(owned) do
		take(f)
	end
	-- the same order every time: the compartment first, then by name
	table.sort(out, function(a, b)
		if M.IsCompartment(a) ~= M.IsCompartment(b) then
			return M.IsCompartment(a)
		end
		return (nameOf(a) or "") < (nameOf(b) or "")
	end)
	return out
end

-- the ring and the disc: faded, and given back when the button is
local function isRing(tex)
	local ok, t = pcall(function() return tex:GetTexture() end)
	if not ok or t == nil then
		return false
	end
	if type(t) == "number" then
		return RING[t] == true
	end
	for _, pattern in ipairs(RING_NAMES) do
		if tostring(t):find(pattern) then
			return true
		end
	end
	return false
end

M.IsRing = isRing

local function take(b)
	if owned[b] then
		return owned[b]
	end
	local o = { parent = b:GetParent(), scale = (b.GetScale and b:GetScale()) or 1, rings = {} }
	if b.GetPoint then
		local ok, p, rel, rp, x, y = pcall(b.GetPoint, b, 1)
		if ok and p then
			o.at = { p, rel, rp, x, y }
		end
	end
	local ok, regions = pcall(function() return { b:GetRegions() } end)
	for _, r in ipairs(ok and regions or {}) do
		local okKind, kind = pcall(r.GetObjectType, r)
		if okKind and kind == "Texture" and isRing(r) then
			o.rings[#o.rings + 1] = { tex = r, alpha = (r.GetAlpha and r:GetAlpha()) or 1 }
			pcall(r.SetAlpha, r, 0)
		end
	end
	-- an addon that moves its own button (a refresh) is put back in line, and
	-- one that shows or hides it ("hide minimap icon") closes the line up
	if hooksecurefunc and not b.beebsHooked then
		b.beebsHooked = true
		-- (and SetShown: the compartment is shown and hidden that way)
		for _, method in ipairs({ "SetPoint", "Show", "Hide", "SetShown" }) do
			pcall(hooksecurefunc, b, method, function()
				if owned[b] and not M.placing then
					M.Queue()
				end
			end)
		end
	end
	-- NOT DRAGGED ROUND THE MINIMAP WHILE IT IS IN THE LINE (Josh 2026-09-23,
	-- audit): the addon's drag moved it every frame, each move laid the whole
	-- line out again, and the addon saved an angle measured against a map
	-- the button was no longer on. Its drag is put back when it goes back.
	if b.GetScript and b.SetScript then
		local okD, drag = pcall(b.GetScript, b, "OnDragStart")
		if okD and drag then
			o.drag = drag
			pcall(b.SetScript, b, "OnDragStart", nil)
		end
	end
	owned[b] = o
	return o
end

-- IN THE LINE, A BUTTON IS ALWAYS IN SIGHT (Josh 2026-11-23, the line with
-- its icons gone: "Addon row only shows addon icons if I hover over the
-- map"). Two things fade a minimap button until the map is pointed at, and
-- neither belongs in a line that is not on the map:
--   the Minimap module's own hover (Minimap.lua, M.hovering), which takes a
--   button it met before this line had taken it, and went on fading it;
--   LibDBIcon's "show on mouseover", an addon's own setting, which fades its
--   button out when the mouse leaves the minimap (button.showOnMouseover,
--   button.fadeOut).
-- Both are stopped while the button is in the line. LibDBIcon's is put back
-- when the button goes back (giveBack). Counted for What loaded.
M.unfaded = 0
function M.KeepInSight(b)
	local o = owned[b]
	local map = BT.GetModule and BT.GetModule("minimap")
	if map and type(map.hovering) == "table" and map.hovering[b] then
		map.hovering[b] = nil
	end
	if b.showOnMouseover then
		if o and o.mouseover == nil then
			o.mouseover = b.showOnMouseover
		end
		b.showOnMouseover = nil
		if type(b.fadeOut) == "table" and b.fadeOut.Stop then
			pcall(b.fadeOut.Stop, b.fadeOut)
		end
	end
	local ok, alpha = pcall(function() return b.GetAlpha and b:GetAlpha() end)
	if ok and type(alpha) == "number" and alpha < 1 and b.SetAlpha then
		pcall(b.SetAlpha, b, 1)
		M.unfaded = M.unfaded + 1
		return true
	end
	return false
end

-- ONE LAYOUT A FRAME (Josh 2026-09-23, audit): each SetPoint an addon made
-- asked for a layout of its own, next frame, and each one read every button
-- and laid the dock out again
local queued = false
function M.Queue()
	if queued then
		return
	end
	if not (C_Timer and C_Timer.After) then
		M.Layout()
		return
	end
	queued = true
	C_Timer.After(0, function()
		queued = false
		M.Layout()
	end)
end

local function giveBack(b)
	local o = owned[b]
	if not o then
		return
	end
	owned[b] = nil
	pcall(b.SetParent, b, o.parent or _G.Minimap or UIParent)
	pcall(b.SetScale, b, o.scale or 1)
	if o.at then
		pcall(b.ClearAllPoints, b)
		pcall(b.SetPoint, b, o.at[1], o.at[2], o.at[3], o.at[4], o.at[5])
	end
	for _, ring in ipairs(o.rings) do
		pcall(ring.tex.SetAlpha, ring.tex, ring.alpha)
	end
	if o.drag then
		pcall(b.SetScript, b, "OnDragStart", o.drag)
	end
	-- its addon's "show on mouseover", as it was (M.KeepInSight)
	if o.mouseover ~= nil then
		b.showOnMouseover = o.mouseover
	end
end

-- ---------------------------------------------------------------------------
-- The line
-- ---------------------------------------------------------------------------

function M.Layout()
	local frame = M.frame
	if not frame then
		return 0
	end
	if not BT.Enabled("buttons") then
		for b in pairs(owned) do
			giveBack(b)
		end
		M.list = {}
		frame:Hide()
		BT.Dock.Relayout()
		return 0
	end
	local found = M.Find()
	-- A BUTTON ITS ADDON HAS HIDDEN TAKES NO PLACE (Josh 2026-09-23, audit):
	-- it kept its slot, so hiding one left a gap and hiding them all left an
	-- empty line in the dock. It is still taken (and given back), just not
	-- laid out; showing it again lays the line out (the Show hook above).
	local list = {}
	for _, b in ipairs(found) do
		take(b)
		if b.IsShown and b:IsShown() then
			list[#list + 1] = b
		end
	end
	M.list = list
	local width = BT.Pill.Number(frame:GetWidth(), 0)
	if width <= 0 then
		width = 230
	end
	local perRow = math.max(1, math.floor((width - INSET * 2 + GAP_X) / (ICON + GAP_X)))
	M.placing = true
	for i, b in ipairs(list) do
		local col = (i - 1) % perRow
		local row = math.floor((i - 1) / perRow)
		-- scaled to the icon size, whatever size the addon drew it at
		local w = BT.Pill.Number(b.GetWidth and b:GetWidth(), 31)
		local h = BT.Pill.Number(b.GetHeight and b:GetHeight(), 31)
		local scale = ICON / math.max(1, w, h)
		pcall(b.SetParent, b, frame)
		pcall(b.SetScale, b, scale)
		pcall(b.ClearAllPoints, b)
		-- a point is in the button's own scaled units, so the offset is too
		pcall(b.SetPoint, b, "TOPLEFT", frame, "TOPLEFT",
			(INSET + col * (ICON + GAP_X)) / scale, -(PAD_Y + row * (ICON + GAP)) / scale)
		if b.SetFrameLevel and frame.GetFrameLevel then
			pcall(b.SetFrameLevel, b, (frame:GetFrameLevel() or 1) + 2)
		end
		M.KeepInSight(b)
		-- not shown by force: a button its own addon has hidden ("hide
		-- minimap icon") stays hidden, in the line or out of it
	end
	M.placing = false
	-- buttons that are gone - an addon switched off - are given back
	local still = {}
	for _, b in ipairs(found) do
		still[b] = true
	end
	for b in pairs(owned) do
		if not still[b] then
			giveBack(b)
		end
	end
	local rows = math.max(1, math.ceil(#list / perRow))
	local tall = PAD_Y * 2 + rows * ICON + (rows - 1) * GAP
	frame.wantHeight = tall
	frame:SetHeight(tall)
	-- NO BUTTONS, NO LINE
	local want = #list > 0
	if want ~= frame:IsShown() then
		frame:SetShown(want)
	end
	BT.Dock.Relayout()
	return #list
end

function M.Build()
	if M.frame then
		return M.frame
	end
	M.frame = BT.Dock.Section("buttons", 6)
	M.frame.wantHeight = ICON + PAD_Y * 2
	M.frame:SetHeight(M.frame.wantHeight)
	-- the dock sets the width; the rows are worked out against it
	M.frame:SetScript("OnSizeChanged", function(self, w)
		if not M.placing and w and math.abs((M.lastWidth or 0) - w) > 1 then
			M.lastWidth = w
			M.Layout()
		end
	end)
	return M.frame
end

-- addons make their buttons as they load, and some a moment after login
--
-- ONE LAYOUT FOR A RUN OF ADDONS (2026-10-17, audit): each addon that loaded
-- asked for a layout of its own half a second on, so ten loading in a row
-- laid out the line and the dock ten times. One waits at a time, for each of
-- the two delays.
--
-- AND ANY MADE LATER, AS IT IS MADE (Josh 2026-12-30, Core Loot Manager's
-- button on the map's edge: "Shouldnt it be on the addons row?"). It waits for
-- the guild's roster, up to ten seconds, and makes its button a second after
-- that, when nothing looked any more. LibDBIcon says when it has made one
-- ("LibDBIcon_IconCreated"), so the line listens. The library may arrive with
-- any addon, so it is asked for until it is there. A button made by hand says
-- nothing: M.LATE seconds after a loading screen there is one more look.
M.LATE = 15
function M.Listen()
	if M.listening then
		return true
	end
	local stub = _G.LibStub
	if type(stub) ~= "table" or not stub.GetLibrary then
		return false
	end
	local ok, lib = pcall(stub.GetLibrary, stub, "LibDBIcon-1.0", true)
	if not (ok and type(lib) == "table" and type(lib.RegisterCallback) == "function") then
		return false
	end
	M.listening = pcall(lib.RegisterCallback, M, "LibDBIcon_IconCreated", function()
		if BT.Enabled("buttons") and M.frame then
			M.Queue()
		end
	end) or nil
	return M.listening == true
end

M.events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ADDON_LOADED" }) do
	pcall(M.events.RegisterEvent, M.events, event)
end
local waiting = {}
local function lookIn(delay)
	if waiting[delay] then
		return
	end
	waiting[delay] = true
	C_Timer.After(delay, function()
		waiting[delay] = false
		M.Layout()
	end)
end
M.events:SetScript("OnEvent", function(_, event)
	M.Listen()
	if not (BT.Enabled("buttons") and M.frame) then
		return
	end
	if not (C_Timer and C_Timer.After) then
		M.Layout()
		return
	end
	if event == "PLAYER_ENTERING_WORLD" then
		lookIn(2)
		lookIn(M.LATE)
	else
		lookIn(0.5)
	end
end)

function M:OnEnable()
	M.Build()
	M.Layout()
end

-- a book bound (a login, a loading screen) is the same setup
M.OnBind = M.OnEnable

function M:OnDisable()
	M.Build()
	M.Layout()
end

-- ---------------------------------------------------------------------------
-- What it is doing
-- ---------------------------------------------------------------------------

-- WHAT IT IS DOING, for the Testing page's What loaded (it was a note on the
-- Minimap page until the settings canvas, 2026-10-04)
function M.Status()
	local names = {}
	for _, b in ipairs(M.list or {}) do
		names[#names + 1] = M.IsCompartment(b) and "the addon compartment"
			or ((nameOf(b) or "?"):gsub("^LibDBIcon10_", ""))
	end
	-- (and how faint each is drawn: 1 is in full)
	local faint = {}
	for _, b in ipairs(M.list or {}) do
		local ok, alpha = pcall(function() return b.GetAlpha and b:GetAlpha() end)
		faint[#faint + 1] = (ok and type(alpha) == "number") and ("%.1f"):format(alpha) or "?"
	end
	return #names > 0 and ("in the line: " .. table.concat(names, ", ") .. " · drawn at " .. table.concat(faint, ", ")
		.. " · brought back into sight: " .. tostring(M.unfaded)) or "no addon has a minimap button"
end

-- The dock: the toolkit's only permanent presence on screen, and the thing you
-- actually use while playing (Josh 2026-09-19).
--
-- ONE PANEL, NOT THREE. It started as a bar; then the quest tracker turned up
-- with a panel of its own, in the same skin, floating a few hundred pixels
-- away. Two panels that look identical and move separately are two things to
-- arrange every time you touch your UI. So this is one: a header with
-- BeebMod's name and the cog, and under it whatever sections the modules have
-- to show.
--
--   BT.Dock.Section(key, order)  a panel of your own under the header
--   BT.Dock.HeaderItem(frame)    something small at the header's right end
--
-- The dock owns where it sits, how big it is and what it is wearing; a module
-- owns what goes inside its own section and how tall that is. Nothing in here
-- knows what a quest is.
--
-- THE ROW OF CELLS IS GONE (Josh 2026-10-05). The header used to sit over a
-- row of cells - your target's class, their name, a dot per tag, a pencil -
-- that modules filled through BT.Dock.Cell. The Ledger was the only module
-- that did, and its notes moved to the game's right-click menu
-- (Modules/Ledger/Menu.lua), so the row and everything that laid it out went.
local _, BT = ...
local CreateFrame, C_Timer, hooksecurefunc = BT.Cpu.For("UI/Dock.lua")

local U = BT.Util
local B = {}
BT.Dock = B

local ICONS = "Interface\\AddOns\\BeebMod\\Art\\icons"
-- the sheet is EIGHT slots wide; these pick one. Written out rather than
-- unpacked from a table: `unpack` is a global in the game's Lua and a member of
-- `table` in the one the headless tests run (Josh 2026-09-19).
function B.SearchCoord(tex) tex:SetTexCoord(0.125, 0.25, 0, 1) end
function B.CheckCoord(tex) tex:SetTexCoord(0.375, 0.5, 0, 1) end
function B.CogCoord(tex) tex:SetTexCoord(0.5, 0.625, 0, 1) end
function B.CrossCoord(tex) tex:SetTexCoord(0.75, 0.875, 0, 1) end
-- open points down, folded points up: one glyph, flipped
function B.ChevronCoord(tex, folded)
	if folded then
		tex:SetTexCoord(0.625, 0.75, 1, 0)
	else
		tex:SetTexCoord(0.625, 0.75, 0, 1)
	end
end
B.ICONS = ICONS

local PAD = 5
-- how far in the header's name and its right-hand items sit
local INSET = 5
-- tall enough for a name and a cog, and no taller: this is a title, not a
-- toolbar (Josh 2026-09-21)
local HEADER_H = 20
-- the least room under the header the dock asks the screen for (B.Room)
local MIN_ROOM = 22
local savePosition -- MakeHandle needs it, and it is written further down
B.PAD = PAD
local MIN_W = 34
-- ONE WIDTH, WHATEVER IS IN IT (Josh 2026-09-24: "quest log seems to make
-- the right panel wider"). The dock was as wide as its widest part, so the
-- quest list's 230 made it jump when the tracker came and went - and without
-- it the dock shrank until the XP line and the Ledger's prompt were cut off.
-- It is a width of its own now, and everything in it follows (one width
-- since the settings canvas cut the choice, 2026-10-04).
B.WIDTH = 230
local dock, sections, ordered

-- THE COG, beside the dock's name: the way into the settings (Josh
-- 2026-09-19, 2026-09-22). It is the core's, and nothing switches it off.
local COG_W = 22
local function makeCog(parent)
	local c = CreateFrame("Frame", nil, parent)
	c:SetSize(COG_W, HEADER_H)
	c.button = CreateFrame("Button", nil, c)
	c.button:SetAllPoints()
	c.icon = c.button:CreateTexture(nil, "ARTWORK")
	c.icon:SetPoint("CENTER")
	c.icon:SetSize(12, 12)
	c.icon:SetTexture(ICONS)
	B.CogCoord(c.icon)
	c.icon:SetVertexColor(0.55, 0.63, 0.59, 1)
	c.button:SetScript("OnClick", function()
		BT.Window.Show("settings")
	end)
	c.button:SetScript("OnEnter", function()
		-- lit by hand, not through W.Tint: that REGISTERS the glyph, and the
		-- next theme change would repaint it lit while nobody was pointing at it
		local a = BT.Widgets.ACCENT
		c.icon:SetVertexColor(a[1], a[2], a[3], 1)
		-- the dock's own tooltip (Josh 2026-09-27): its name, and its click
		if BT.Tip then
			BT.Tip.Show(c, { build = function(t)
				t:Header({ icon = false, name = "Settings" })
				t:Foot({ { "Click", "open settings" } })
			end })
		end
	end)
	c.button:SetScript("OnLeave", function()
		c.icon:SetVertexColor(0.55, 0.63, 0.59, 1)
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	return c
end

-- EVERYTHING IN THE DOCK TAKES THE MOUSE (Josh 2026-09-19). The meters and
-- the tracker are things you point at and click, so there is no bare panel
-- left to grab: the dock could only be dragged from a few pixels of edge.
-- Anything can be a handle for it instead: the header, every section
-- (B.Section) and the tracker's zone headings.
--
-- IT SHRINKS AS IT GOES DOWN (Josh 2026-09-23). The dock is held on the screen,
-- and since it fills the room under its top edge exactly, its bottom already
-- touches the screen's: the client refused to let it be dragged any lower at
-- all. While it is being dragged it is laid out again as it moves, so the
-- quests give up the room and scroll.
--
-- AND ONLY THE BOTTOM GIVES (the same evening). Letting it off the screen
-- altogether let it off every edge - it slid off the right and read as a
-- dock getting narrower. The client's clamp takes an inset per edge, so the
-- top and both sides stay held while it is dragged, and only the bottom may
-- pass the screen's edge, by the whole of the dock, for the layout to take
-- back. Let go, the insets are nothing again.
local DRAG_STEP = 0.05

-- SHIFT-DRAG TO MOVE (the settings canvas, Josh 2026-10-04: "Shift-drag to
-- move, as the unit frames do"). It was a lock switch; now a plain drag
-- moves a quest or scrolls the list, and only a drag with Shift held takes
-- the whole dock with it.
function B.Locked()
	return not (IsShiftKeyDown and IsShiftKeyDown())
end

function B.BeginDrag()
	if not (dock and dock.StartMoving) or B.Locked() then
		return
	end
	local h = BT.Pill.Number(dock:GetHeight(), 0)
	if dock.SetClampRectInsets then
		dock:SetClampRectInsets(0, 0, 0, math.max(0, h))
	end
	dock:SetClampedToScreen(true)
	dock:StartMoving()
	-- the name's tooltip, which says how to do this, does not ride along
	if GameTooltip then
		GameTooltip:Hide()
	end
	-- ONLY WHEN THE ROOM CHANGED (Josh 2026-09-23, audit): moving sideways
	-- changes nothing the layout depends on, and it was laid out twenty times
	-- a second all the same - every cell, every quest row, every rule
	local since, room = 0, B.Room()
	dock:SetScript("OnUpdate", function(_, elapsed)
		since = since + (elapsed or 0)
		if since >= DRAG_STEP then
			since = 0
			local now = B.Room()
			if now ~= room then
				room = now
				B.Relayout()
			end
		end
	end)
	dock.dragging = true
end

-- A CLICK AT THE END OF A DRAG IS THE DRAG LETTING GO (2026-10-05): a line
-- that opens something on a click asks this first, so Shift-dragging the dock
-- by the Ledger's line doesn't open the Ledger where it is dropped
B.MOVED_WAIT = 0.3
function B.JustMoved()
	if not dock then
		return false
	end
	if dock.dragging then
		return true
	end
	-- (no clock, no window: a release is a click)
	if not (GetTime and dock.movedAt) then
		return false
	end
	return GetTime() - dock.movedAt < B.MOVED_WAIT
end

-- the buff tray hangs beside the dock, on the side with room for it
local function placeTray()
	local tray = BT.UnitFrames and BT.UnitFrames.Buffs
	if tray and tray.Place then
		pcall(tray.Place)
	end
end

function B.EndDrag()
	if not (dock and dock.dragging) then
		return
	end
	dock:SetScript("OnUpdate", nil)
	dock:StopMovingOrSizing()
	dock.dragging = false
	dock.movedAt = GetTime and GetTime() or nil
	savePosition()
	-- a new top edge is a new amount of room under it
	B.Relayout()
	if dock.SetClampRectInsets then
		dock:SetClampRectInsets(0, 0, 0, 0)
	end
	dock:SetClampedToScreen(true)
	placeTray()
end

function B.MakeHandle(child)
	if not (child and child.RegisterForDrag) then
		return child
	end
	child:RegisterForDrag("LeftButton")
	child:SetScript("OnDragStart", function()
		B.BeginDrag()
	end)
	child:SetScript("OnDragStop", function()
		B.EndDrag()
	end)
	return child
end

function B.Tip(frame, build)
	if not GameTooltip then
		return
	end
	GameTooltip:SetOwner(frame, "ANCHOR_BOTTOM")
	GameTooltip:ClearLines()
	build()
	GameTooltip:Show()
end

-- EACH BAND IN ITS OWN ROW'S COLOUR (Josh 2026-09-26: "you added the same
-- background color to all of these. Can we make them look different so they
-- are easier to find at a glance?"). A meter says the colour of its bar -
-- Experience the accent, Reputation its standing, the Ledger its ink -
-- and its band is a faint wash of the same, so each row is known by colour
-- before it is read. No colour said, a faint lightening.
local BAND_ALPHA, PLAIN_ALPHA = 0.11, 0.045

function B.PaintBand(f)
	local band = f and f.beebsBand
	if not band then
		return
	end
	local c = f.beebsBandColor
	if c then
		band:SetColorTexture(c[1], c[2], c[3], BAND_ALPHA)
	else
		band:SetColorTexture(1, 1, 1, PLAIN_ALPHA)
	end
end

-- A SHIELD AT THE START OF EACH LINE (Josh 2026-09-29): the Expedition's
-- rank badge, and to line up with it a shield for Level, with your level on
-- it, and one for reputation, with a banner. Only the shield is drawn: the
-- art leaves room round it for the higher ranks' antlers and tusks. It
-- reaches from the text's top to the bar's foot; the text and the bar start
-- after it (B.LineAfter).
--
-- LEVEL FIRST, THE REST SLIM (Josh 2026-10-05: "level is the main thing
-- players care about, but it becomes a bit hard to find now", and of the
-- canvas "Dock meters: level first", option A: "I agree A is the best option
-- in case we add more in the future"). Five rows of one size read as one
-- block, and your level was one line among them. Level is a row of its own
-- now, 48 tall, with a large shield (B.HERO, Modules/XP/XP.lua). Every other
-- meter is a slim line under it, 22 tall: a small icon, the words on one
-- line, and a bar two pixels tall under them (B.SlimLine). Another meter
-- added later is one more slim line.
-- ROOM UNDER THE BAR (Josh 2026-10-05: "Can you add a little padding
-- between the progress bar and the divider?"): the line was 20 tall and the
-- bar ended a pixel above the divider at its foot; 22 leaves three.
B.LINE_ICON_W, B.LINE_ICON_H, B.LINE_ICON_GAP = 12, 16, 6
B.LINE_ICON_CROP = { 0.25, 0.75, 0.2, 0.875 }
-- a slim line: its height, the icon's top, the words' height, the bar's
-- height, and how far in the icon and the right-hand words sit
B.SLIM = { h = 22, top = 2, textH = 14, barH = 2, left = 8, right = 6 }
-- Level's shield, and where it sits
B.HERO = { w = 25, h = 34, top = 7, left = 6 }
B.SHIELD_FIELD = "Interface\\AddOns\\BeebMod\\Art\\Dock\\field"
B.SHIELD_RIM = "Interface\\AddOns\\BeebMod\\Art\\Dock\\rim"
B.SHIELD_BANNER = "Interface\\AddOns\\BeebMod\\Art\\Dock\\banner"
B.SHIELD_SWORDS = "Interface\\AddOns\\BeebMod\\Art\\Dock\\swords"

-- PREVIEWS FROM THE TESTING PAGE (Josh 2026-09-29: "I'd like to be able to
-- preview the different icons for all 4 of these rows"). Each is nil for
-- your own, or what to show instead: a level, a standing (1 Hated to 8
-- Exalted), a PvP rank (0 for none) and side, a Ledger rank. Only the
-- shields follow them; nothing is saved, and a reload puts them back.
B.preview = {}
local PREVIEWED = { "xp", "pet", "rep", "pvp", "ledgerline" }
function B.SetPreview(key, value)
	B.preview[key] = value
	for _, k in ipairs(PREVIEWED) do
		local m = BT.GetModule and BT.GetModule(k)
		if m and m.Update then
			pcall(m.Update)
		end
	end
	-- and the Commendations pages, if they are open (Josh 2026-09-29)
	if BT.CensusWindow and BT.CensusWindow.Refresh then
		pcall(BT.CensusWindow.Refresh)
	end
	-- and the battleground, where one is previewed or just stopped being
	-- (Modules/PvP/Teams.lua, T.Preview)
	if BT.Teams and BT.Teams.Check then
		pcall(BT.Teams.Check)
	end
end
function B.ClearPreviews()
	for k in pairs(B.preview) do
		B.preview[k] = nil
	end
	B.SetPreview("level", nil)
end

-- one layer of a line's shield, at the line's top left; `sub` orders layers.
-- `size` is { w, h, top }: B.HERO for Level's, a slim line's when left out.
function B.LineIcon(f, inset, sub, file, size)
	local t = f:CreateTexture(nil, "ARTWORK", nil, sub or 0)
	t:SetSize(size and size.w or B.LINE_ICON_W, size and size.h or B.LINE_ICON_H)
	t:SetPoint("TOPLEFT", f, "TOPLEFT", inset or B.SLIM.left, -(size and size.top or B.SLIM.top))
	local c = B.LINE_ICON_CROP
	t:SetTexCoord(c[1], c[2], c[3], c[4])
	if file then
		t:SetTexture(file)
	end
	return t
end

-- a shield of the dock's own, the field tinted by the caller: the field, the
-- rim over it, and a mark over that if one is given
function B.LineShield(f, inset, mark, size)
	local s = {}
	s.field = B.LineIcon(f, inset, 1, B.SHIELD_FIELD, size)
	s.rim = B.LineIcon(f, inset, 2, B.SHIELD_RIM, size)
	if mark then
		s.mark = B.LineIcon(f, inset, 3, mark, size)
	end
	s.icon = s.field
	return s
end

-- a number on a line's shield, such as your level (Josh 2026-09-29: "put the
-- number level inside the icon - it would save some room")
-- THE GAME'S FIGURES (Josh 2026-09-29: "The font here is a bit hard to read
-- ... We just need to make sure '60' fits in it"). Josefin's thin, round
-- figures blurred at 10. Arial Narrow is the face the game draws its own
-- numbers in - on buttons, on unit frames - tall and narrow, so two figures
-- fit the shield's field at 12 and read at a glance.
B.SHIELD_FONT = "Fonts\\ARIALN.TTF"
B.SHIELD_FONT_SIZE = 12
function B.LineNumber(f, s, size)
	-- no font object behind it: the face chosen on the General page is for
	-- words, and must not reach the figures on a shield
	local n = f:CreateFontString(nil, "OVERLAY")
	local ok, loaded = pcall(n.SetFont, n, B.SHIELD_FONT, size or B.SHIELD_FONT_SIZE, "")
	if not ok or loaded == false then
		n:SetFontObject("BeebModFontHighlightSmall")
	end
	n:SetPoint("CENTER", s.icon, "CENTER", 0, 1)
	n:SetJustifyH("CENTER")
	n:SetTextColor(1, 1, 1)
	if n.SetShadowColor then
		n:SetShadowColor(0, 0, 0, 1)
		n:SetShadowOffset(1, -1)
	end
	s.number = n
	return n
end

-- where a line's text and bar start, once a shield is at its left
function B.LineAfter(icon, text, track, textH)
	text:SetPoint("TOPLEFT", icon, "TOPRIGHT", B.LINE_ICON_GAP, 0)
	track:SetPoint("TOPLEFT", icon, "TOPRIGHT", B.LINE_ICON_GAP, -textH)
end

-- how wide a line's bar is, with an icon at its left: a slim line's, or
-- with `icon` (B.HERO) the one under Level's shield
function B.LineBarWidth(f, icon)
	local left = icon and icon.left or B.SLIM.left
	local w = icon and icon.w or B.LINE_ICON_W
	return BT.Pill.Number(f:GetWidth(), 0) - left - w - B.LINE_ICON_GAP - B.SLIM.right
end

-- A SLIM LINE (B.SLIM): the words, the right-hand words, the bar's track and
-- its fill, after `icon`, on `f`. The words are a step quieter than Level's,
-- so the eye goes to Level first. No band of colour behind it: the bar is
-- in the meter's colour, and that is enough on a line this size.
function B.SlimLine(f, icon)
	local S = B.SLIM
	f.kind = "slim"
	f.wantHeight = S.h
	-- the client draws nothing inside a frame with no height (see Performance)
	f:SetHeight(S.h)
	local text = BT.Widgets.Label(f, "", "small")
	text:SetJustifyH("LEFT")
	BT.Ink(text, "soft")
	local eta = BT.Widgets.Label(f, "", "small")
	eta:SetPoint("TOPRIGHT", f, "TOPRIGHT", -S.right, -S.top)
	eta:SetJustifyH("RIGHT")
	BT.Ink(eta, "soft")
	-- as tall as the left words, so both sit on one line (Josh 2026-09-29)
	eta:SetHeight(S.textH - 2)
	-- A LONG NAME STOPS SHORT OF THE RIGHT-HAND TEXT (Josh 2026-09-22): the
	-- left words end where the right ones begin, cut short with an ellipsis
	text:SetPoint("TOPRIGHT", eta, "TOPLEFT", -8, 0)
	text:SetHeight(S.textH - 2)
	text:SetWordWrap(false)
	local track = f:CreateTexture(nil, "BORDER")
	track:SetPoint("TOPRIGHT", f, "TOPRIGHT", -S.right, -(S.top + S.textH))
	track:SetHeight(S.barH)
	B.LineAfter(icon, text, track, S.textH)
	local fill = f:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
	fill:SetHeight(S.barH)
	return text, eta, track, fill
end

-- a meter's colour, whenever its bar is painted
function B.BandColor(f, c)
	if not f then
		return
	end
	local was = f.beebsBandColor
	if was and c and was[1] == c[1] and was[2] == c[2] and was[3] == c[3] then
		return
	end
	f.beebsBandColor = c and { c[1], c[2], c[3] } or nil
	B.PaintBand(f)
end

-- THE DOCK AT ITS SMALLEST (Josh 2026-09-27: "the bare minimum, if every
-- module is disabled, should be the dock with logo and options cog. You
-- should not be able to turn off that minimum state. Turning off the dock
-- would turn off everything EXCEPT the logo and options cog"). With the Dock
-- switched off nothing of the Dock's sits in it - no section, no readout -
-- and the header stays.
--
-- BUT THE LEDGER'S LINE STAYS (Josh 2026-10-18: "I disabled everything
-- except the ledger and expedition. I see the beebmod header in the upper
-- right ... but ledger and expedition are not showing up"). The
-- Ledger's line belongs to the Ledger, not to the Dock: with the
-- Dock off and the Ledger on, its line stays under the header, as its own
-- switch says (B.OwnLine).
function B.DockOn()
	return not BT.FeatureOn or BT.FeatureOn("dock")
end

-- a section that is another feature's line in the dock (the
-- Ledger's), kept when the Dock is off
function B.OwnLine(key)
	local m = BT.GetModule and BT.GetModule(key)
	local f = m and BT.FeatureOf and BT.FeatureOf(m)
	return f ~= nil and f ~= "dock"
end

-- A PANEL OF YOUR OWN, UNDER THE HEADER. Give it the height and width it would
-- like in `wantHeight` and `wantWidth`, show or hide it, and call Relayout.
function B.Section(key, order)
	B.Create()
	local s = sections[key]
	if not s then
		s = { key = key, order = order or 50, frame = CreateFrame("Frame", nil, dock) }
		s.frame.key = key
		-- SHIFT-DRAG FROM ANYWHERE IN IT (Josh 2026-10-05: "Seems I am unable
		-- to drag the dock now"). The target row's empty space let a drag
		-- through to the dock, and the row is gone; the meters under the
		-- header take the mouse for their tooltips and clicks, and a drag that
		-- began on one went nowhere. Every section is a handle now. A plain
		-- drag still does nothing (B.Locked).
		B.MakeHandle(s.frame)
		s.frame:Hide()
		sections[key] = s
		ordered[#ordered + 1] = s
		table.sort(ordered, function(a, b) return a.order < b.order end)
	end
	return s.frame
end

-- LESS IN A BATTLEGROUND (Josh 2026-11-26: "I think we can also hide the
-- ledger and expidition in pvp to save some room"). The Ledger's line
-- is put away while you are in a battleground and comes back when you leave,
-- if its module and its own switch still want it. The dock does it,
-- not the module: it shows its line from several places, and a line
-- shown again in a match is put away at the next layout.
B.QUIET = { ledgerline = true }

function B.Quiet()
	local T = BT.Teams
	return T ~= nil and T.Place ~= nil and T.Place() ~= nil
end

function B.Hold()
	local quiet = B.Quiet()
	for _, s in ipairs(ordered) do
		if B.QUIET[s.key] then
			if quiet and s.frame:IsShown() then
				s.frame:Hide()
				s.held = true
			elseif not quiet and s.held then
				s.held = nil
				local m = BT.GetModule and BT.GetModule(s.key)
				if m and BT.Enabled(s.key) and (not m.LineOn or m.LineOn()) then
					s.frame:Show()
				end
			end
		end
	end
end

-- Stack whatever sections are showing under the header, and make the dock the
-- size of the result.
-- THE DOCK IN YOUR ORDER (Josh 2026-09-22). A section belongs to the module of
-- the same key, and the modules are in whatever order you dragged the tabs
-- into - so the sections stack in that order too. A section with no module
-- behind it keeps the number it asked for, after the ones that have one.
local function moduleRank()
	local rank = {}
	for i, m in ipairs((BT.Modules and BT.Modules()) or {}) do
		rank[m.key] = i
	end
	return rank
end

local function sortSections(rank)
	table.sort(ordered, function(a, b)
		local ra = rank[a.key] or (1000 + a.order)
		local rb = rank[b.key] or (1000 + b.order)
		if ra ~= rb then
			return ra < rb
		end
		return a.order < b.order
	end)
end

-- ---------------------------------------------------------------------------
-- Readouts (Josh 2026-09-22, the panel redesign: "B, readout grid")
-- ---------------------------------------------------------------------------
--
-- THREE KINDS OF THING. The panel holds panels (the map, the quests, the
-- row), meters (a name, a bar, a time) and readouts - one small number each:
-- gold, bag space, durability, frame rate, latency, a rogue's pockets, a
-- class's reagents. Each readout used to take a full-width line of its own,
-- with its own way of saying label and value; four of them cost more height
-- than both bars together.
--
-- A readout is a CELL now: an icon, a value, and a state - plain, "warn"
-- (soon) or "alert" (now) - with its module's hover and click. The dock lays
-- every wanted cell out three across in one group, in module order, and puts
-- the group where the first of those modules is in your order.
local chips, chipIndex = {}, {}
local CHIP_H, COLS = 18, 3
-- THREE ACROSS, OR TWO (Josh 2026-09-24): two gives each readout room to
-- breathe on a narrow dock
function B.Cols()
	-- three (the settings canvas, Josh 2026-10-04, cut the choice of two)
	return COLS
end
-- a row is its cell and the one-pixel line under it; the column lines stop
-- this far short of the lines above and below the grid
local ROW_H, COLUMN_GAP = CHIP_H + 1, 2
local CHIP_TEXT = BT.TEXT.body
-- A NUMBER THAT NEEDS YOU IS MARKED, NOT THE ONLY ONE SHOWN (Josh 2027-01-01,
-- of a day with one row and the rest hidden while fine: "I like highlighting
-- when they are a concern, but I don't think we should hide them at all
-- unless the user hid them in the options"). Every readout that is switched
-- on is in the grid. Amber or red behind the number, and the ink on it.
B.CHIP_BACK = { warn = { 0.95, 0.78, 0.35 }, alert = { 0.77, 0.21, 0.17 } }
B.CHIP_INK = { warn = { 0.16, 0.10, 0.06 }, alert = { 1, 1, 1 } }

-- the words in one ink: a grey "/78" cannot be read on amber
local function plainWords(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return text
	end
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- `fs` says `text`: in `col`, or on its state's colour. `back` is the colour
-- behind it, no wider than the words, and `room` what the words may take.
local function say(fs, back, text, state, col, room)
	local fill = B.CHIP_BACK[state or ""]
	fs:SetText(fill and plainWords(text) or text)
	local ink = fill and B.CHIP_INK[state] or col
	fs:SetTextColor(ink[1], ink[2], ink[3])
	if fs.SetShadowColor then
		-- no shadow under words on a colour of their own
		fs:SetShadowColor(0, 0, 0, fill and 0 or 1)
	end
	if not fill then
		back:Hide()
		return
	end
	local w = BT.Pill.Number(fs.GetStringWidth and fs:GetStringWidth(), 0)
	if w <= 0 or (room and room > 0 and w > room) then
		w = math.max(room or 0, 8)
	end
	back:ClearAllPoints()
	back:SetPoint("LEFT", fs, "LEFT", -3, 0)
	back:SetSize(math.ceil(w) + 5, 14)
	back:SetColorTexture(fill[1], fill[2], fill[3], 1)
	back:Show()
end

-- what a cell shows, as one comparable string; nil when it cannot be said
-- (a secret in it), in which case the cell is simply painted
function B.SpecKey(s)
	if type(s) ~= "table" then
		return nil
	end
	local text = s.text
	if issecretvalue and issecretvalue(text) then
		return nil
	end
	local t, c = s.tint, s.coords
	local parts = {
		tostring(s.icon), tostring(text), tostring(s.state),
		t and ("%s,%s,%s,%s"):format(t[1], t[2], t[3], tostring(t[4])) or "-",
		c and ("%s,%s,%s,%s"):format(c[1], c[2], c[3], c[4]) or "-",
	}
	for _, seg in ipairs(s.segments or {}) do
		parts[#parts + 1] = tostring(seg.text) .. "/" .. tostring(seg.state) .. "/" .. tostring(seg.icon)
	end
	return table.concat(parts, "|")
end

-- SEVERAL READOUTS IN ONE CELL (Josh 2026-09-29: the frame rate and latency's
-- marks "match the other metrics", icons and words "centered like the other
-- metrics"). `spec.segments` = { { icon, coords, tint, text, state } ... }:
-- each an icon the size of any cell's and its words, the same distance
-- apart and on the same middle as a one-reading cell's, one after another.
local SEG_GAP = 6
local function paintSegments(c, segs)
	c.segs = c.segs or {}
	local drop = -(BT.Pill.PixelOf(c) or 1)
	local x = 1
	for i, seg in ipairs(segs) do
		local p = c.segs[i]
		if not p then
			p = { icon = c:CreateTexture(nil, "ARTWORK"), text = BT.Widgets.Label(c, "", "small"),
				back = c:CreateTexture(nil, "BACKGROUND") }
			p.icon:SetSize(12, 12)
			p.text:SetJustifyH("LEFT")
			p.text:SetWordWrap(false)
			c.segs[i] = p
		end
		p.icon:ClearAllPoints()
		p.icon:SetPoint("LEFT", c, "LEFT", x, 0)
		p.icon:SetTexture(seg.icon)
		local k = seg.coords
		if k then
			p.icon:SetTexCoord(k[1], k[2], k[3], k[4])
		end
		local t = seg.tint
		p.icon:SetVertexColor(t and t[1] or 1, t and t[2] or 1, t and t[3] or 1, t and t[4] or 1)
		p.icon:Show()
		p.text:ClearAllPoints()
		p.text:SetPoint("LEFT", p.icon, "RIGHT", 4, drop)
		say(p.text, p.back, seg.text or "", seg.state, seg.color or CHIP_TEXT)
		p.text:Show()
		local w = BT.Pill.Number(p.text.GetStringWidth and p.text:GetStringWidth(), 0)
		x = x + 12 + 4 + math.ceil(w) + SEG_GAP
	end
	for i = #segs + 1, #c.segs do
		c.segs[i].icon:Hide()
		c.segs[i].text:Hide()
		c.segs[i].back:Hide()
	end
end

local function paintChip(c)
	local s = c.spec or {}
	if s.segments then
		c.icon:Hide()
		c.back:Hide()
		c.text:SetText("")
		paintSegments(c, s.segments)
		return
	elseif c.segs then
		paintSegments(c, {})
	end
	-- A PIXEL LOW (Josh 2026-09-24): a line of figures has no descenders, and
	-- centred by its box it read a pixel high in every row of the grid
	local drop = -(BT.Pill.PixelOf(c) or 1)
	if s.icon then
		c.icon:SetTexture(s.icon)
		if s.coords then
			c.icon:SetTexCoord(s.coords[1], s.coords[2], s.coords[3], s.coords[4])
		else
			-- a game icon's own border cropped off, so it reads at twelve pixels
			c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
		local t = s.tint
		if t then
			c.icon:SetVertexColor(t[1], t[2], t[3], t[4] or 1)
		else
			c.icon:SetVertexColor(1, 1, 1, 1)
		end
		c.icon:Show()
		c.text:ClearAllPoints()
		c.text:SetPoint("LEFT", c.icon, "RIGHT", 4, drop)
	else
		c.icon:Hide()
		c.text:ClearAllPoints()
		c.text:SetPoint("LEFT", c, "LEFT", 1, drop)
	end
	c.text:SetPoint("RIGHT", c, "RIGHT", -2, drop)
	say(c.text, c.back, s.text or "", s.state, CHIP_TEXT, BT.Pill.Number(c:GetWidth(), 0) - (s.icon and 19 or 3))
end

-- A readout cell, one per (module, id): made once, filled in with :Set.
-- `order` places it among its own module's cells. A WIDE one (Josh
-- 2026-09-29: "The performance/latency metrics should be grouped together
-- instead of individual cells") spans `wide` columns (true: the whole row),
-- after the others: beside the last row's cells if it fits, else a row.
function B.Chip(owner, id, order, wide)
	B.Create()
	local key = owner .. ":" .. tostring(id)
	if chipIndex[key] then
		return chipIndex[key]
	end
	local grid = B.Section("readouts", 50)
	local c = CreateFrame("Button", nil, grid)
	c:SetHeight(CHIP_H)
	c.back = c:CreateTexture(nil, "BACKGROUND")
	c.back:Hide()
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetSize(12, 12)
	c.icon:SetPoint("LEFT", c, "LEFT", 1, 0)
	c.text = BT.Widgets.Label(c, "", "small")
	c.text:SetJustifyH("LEFT")
	c.text:SetWordWrap(false)
	c.owner, c.id, c.order = owner, id, order or 0
	-- true for the whole row, or how many columns it spans
	c.wide = wide or false
	c.wanted = false
	c:Hide()
	-- spec = { icon, coords, tint, text, state }
	-- ONLY WHEN SOMETHING CHANGED (Josh 2026-09-23, audit): the tickers set
	-- the same speed, the same gold, the same frame rate over and over, and
	-- each Set re-anchored and re-coloured the cell
	c.Set = function(self, spec)
		self.spec = spec
		local key = B.SpecKey(spec)
		if key and key == self.painted then
			return
		end
		self.painted = key
		paintChip(self)
	end
	-- whether it has anything to say: a cell nobody wants takes no place
	c.Want = function(self, on)
		on = on and true or false
		if on ~= self.wanted then
			self.wanted = on
			if dock then
				B.Relayout()
			end
		end
	end
	chips[#chips + 1] = c
	chipIndex[key] = c
	-- the whole panel drags by anything in it, the cells included
	B.MakeHandle(c)
	return c
end

-- where the cells go, three across; returns the rank the group sits at
local function layoutChips(width, rank)
	local COLS = B.Cols()
	local s = sections and sections.readouts
	if not s then
		return nil
	end
	local grid = s.frame
	local shown = {}
	for _, c in ipairs(chips) do
		if c.wanted and B.DockOn() and BT.Enabled(c.owner) and BT.ClassFits(BT.GetModule(c.owner)) then
			shown[#shown + 1] = c
		else
			c:Hide()
		end
	end
	-- a part of Metrics goes where Metrics is; among themselves, in module
	-- order, and a module's own cells in the order it gave them
	local function groupRank(owner)
		local m = BT.GetModule(owner)
		return rank[(m and m.part) or owner] or 999
	end
	table.sort(shown, function(a, b)
		local ga, gb = groupRank(a.owner), groupRank(b.owner)
		if ga ~= gb then
			return ga < gb
		end
		-- parts keep a fixed order: they have no tabs to drag
		local ma, mb = BT.GetModule(a.owner), BT.GetModule(b.owner)
		local ra = (ma and ma.part) and ma.order or rank[a.owner] or 999
		local rb = (mb and mb.part) and mb.order or rank[b.owner] or 999
		if ra ~= rb then
			return ra < rb
		end
		return a.order < b.order
	end)
	if #shown == 0 then
		grid:Hide()
		return nil
	end
	grid:Show()
	-- EVERY ROW THE SAME (Josh 2026-09-24). The cells began two units down and
	-- the lines ran along their edges, so the first row had two units more
	-- above its text than the others and the last two more below it, over the
	-- dock's own line - the frame rate and latency read high. A row is now
	-- its cell and the line under it (the last row's is the dock's), and every
	-- edge is on a whole screen pixel, so no line is smeared across two.
	local px = BT.Pill.PixelOf(grid) or 1
	local function edge(n)
		return B.Snap(n * ROW_H)
	end
	local cw = (width - INSET * 2) / COLS
	-- the cells three across, then each wide one: beside the last row's cells
	-- when it fits in what they leave, on a row of its own when not
	local narrow, wide = {}, {}
	for _, c in ipairs(shown) do
		local into = c.wide and wide or narrow
		into[#into + 1] = c
	end
	local placed = {}
	local function put(c, col, rowN, span)
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", grid, "TOPLEFT", INSET + col * cw, -edge(rowN))
		c:SetWidth(cw * span - 2)
		c:SetHeight(edge(rowN + 1) - px - edge(rowN))
		c:Show()
		-- the colour behind a number is cut to the room it has
		local w = cw * span - 2
		if c.laid ~= w then
			c.laid = w
			paintChip(c)
		end
		placed[#placed + 1] = { col = col, row = rowN }
	end
	for i, c in ipairs(narrow) do
		put(c, (i - 1) % COLS, math.floor((i - 1) / COLS), 1)
	end
	local rows = math.ceil(#narrow / COLS)
	local used = #narrow % COLS -- columns taken on the last row
	for _, c in ipairs(wide) do
		local span = math.min(COLS, c.wide == true and COLS or c.wide)
		if rows > 0 and used > 0 and COLS - used >= span then
			put(c, used, rows - 1, span)
			used = used + span
		else
			put(c, 0, rows, span)
			rows = rows + 1
			used = span
		end
		if used >= COLS then
			used = 0
		end
	end
	grid.wantHeight = edge(rows)
	grid:SetHeight(grid.wantHeight)
	-- A GRID YOU CAN SEE (Josh 2026-09-22). The dividers were there at half
	-- the rule's strength, which on this fill is nothing at all. They are the
	-- same rule every section ends on now: one before every cell that does
	-- not start its row - so a cell two columns wide has none through it -
	-- and one between rows.
	grid.lines = grid.lines or {}
	local gap = B.Snap(COLUMN_GAP)
	local n = 0
	for _, at in ipairs(placed) do
		if at.col > 0 then
			n = n + 1
			local line = grid.lines[n]
			if not line then
				line = grid:CreateTexture(nil, "ARTWORK")
				line:SetWidth(1)
				BT.Widgets.Rule(line, nil, "v")
				grid.lines[n] = line
			end
			line:ClearAllPoints()
			line:SetPoint("TOPLEFT", grid, "TOPLEFT", math.floor(INSET + at.col * cw - 4), -(edge(at.row) + gap))
			line:SetHeight(math.max(1, edge(at.row + 1) - edge(at.row) - px - gap * 2))
			line:Show()
		end
	end
	for i = n + 1, #grid.lines do
		grid.lines[i]:Hide()
	end
	grid.rowLines = grid.rowLines or {}
	for r = 1, math.max(rows - 1, #grid.rowLines) do
		local line = grid.rowLines[r]
		if not line then
			line = grid:CreateTexture(nil, "ARTWORK")
			line:SetHeight(1)
			BT.Widgets.Rule(line, nil, "h")
			grid.rowLines[r] = line
		end
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", grid, "TOPLEFT", 4, -(edge(r) - px))
		line:SetPoint("TOPRIGHT", grid, "TOPRIGHT", -4, -(edge(r) - px))
		line:SetShown(r < rows)
	end
	-- the group sits where the first of its modules is in your order
	local first = 999
	for _, c in ipairs(shown) do
		first = math.min(first, groupRank(c.owner))
	end
	return first
end

-- Something a module puts in the header, right to left from its right edge:
-- the clock.
function B.HeaderItem(frame)
	B.Create()
	dock.headerItems = dock.headerItems or {}
	for _, f in ipairs(dock.headerItems) do
		if f == frame then
			return frame
		end
	end
	frame:SetParent(dock.header)
	dock.headerItems[#dock.headerItems + 1] = frame
	return frame
end

-- HOW WIDE THE HEADER NEEDS TO BE (Josh 2026-09-24). The dock was as wide as
-- its widest part, and never less than a sliver; with the
-- Census alone there is neither, and the panel shrank to 34 pixels behind
-- "Beeb" while "Mod", the icon and the cog hung off it over the world. The
-- name, what sits beside it and whatever is at the right-hand end all fit.
local function headerNeed()
	local title = BT.Pill.Number(dock.header.title:GetStringWidth(), 52)
	local w = INSET + 1 + title + 4
	if dock.cog then
		w = w + COG_W
	end
	for _, f in ipairs(dock.headerItems or {}) do
		if f:IsShown() then
			w = w + 4 + BT.Pill.Number(f:GetWidth(), 0)
		end
	end
	return math.ceil(w + INSET)
end

function B.Relayout()
	if not dock then
		return
	end
	-- (Edit Mode's hooks, if they could not be made when the dock was built)
	B.WatchEditMode()
	-- the modules in your order, worked out once for the sections, the
	-- readouts and the stack
	local rank = moduleRank()
	sortSections(rank)
	-- the dock's own width; only a header that could not fit in it makes it
	-- wider
	local width, live = math.max(B.Width(), MIN_W), false
	local dockOn = B.DockOn()
	for _, s in ipairs(ordered) do
		-- the Dock off: every section of the Dock's away
		-- AND BACK WITH IT (2026-10-05): another feature's row - the
		-- Expedition's line, the Ledger's - is not switched on again with the
		-- Dock, so the one the Dock put away it shows again itself, while
		-- its module is still on
		-- (a journal's line is kept: B.OwnLine)
		local keep = dockOn or B.OwnLine(s.key)
		if not keep and s.key ~= "readouts" then
			if s.frame:IsShown() then
				s.dockHid = true
			end
			s.frame:Hide()
		elseif keep and s.dockHid then
			s.dockHid = nil
			-- and only if its own switch still wants it (2026-10-05, audit): a
			-- journal's line switched off while the Dock was off came back
			-- with the Dock (M.LineOn, the line's row on the Dock's page)
			local m = BT.GetModule(s.key)
			if not m or (BT.Enabled(s.key) and not (m.LineOn and not m.LineOn())) then
				s.frame:Show()
			end
		end
		if s.frame:IsShown() and s.key ~= "readouts" then
			live = true
		end
	end
	width = math.max(width, headerNeed())
	local chipRank = layoutChips(width, rank)
	if chipRank then
		live = true
	end
	local y = 0

	-- the header is the top of the stack, above everything, always
	dock.header:ClearAllPoints()
	dock.header:SetPoint("TOPLEFT", dock, "TOPLEFT", 0, 0)
	dock.header:SetWidth(width)
	dock.header:Show()
	y = y + HEADER_H

	-- EVERYTHING UNDER THE HEADER IN YOUR ORDER (Josh 2026-09-22). The minimap
	-- used to sit at the top whatever the tabs said, so dragging its tab moved
	-- nothing. Every section takes its module's place.
	B.Hold()
	local stack = {}
	for i, s in ipairs(ordered) do
		if s.frame:IsShown() then
			local r = rank[s.key] or (1000 + s.order)
			if s.key == "readouts" then
				r = chipRank or r
			end
			stack[#stack + 1] = { s = s, rank = r, i = i, kind = s.frame.kind }
		end
	end
	table.sort(stack, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return (a.i or 0) < (b.i or 0)
	end)

	-- HOW TALL EACH PIECE WANTS TO BE, and then what it gets: a section keeps
	-- what it asked for, unless the whole dock would run off the bottom of the
	-- screen (see B.Room).
	for _, item in ipairs(stack) do
		item.tall = item.s.frame.wantHeight or 0
	end
	B.Squeeze(stack, HEADER_H, B.Room())

	-- A LINE UNDER EACH, EXCEPT THE LAST (Josh 2026-09-22). Each section used
	-- to draw its own, so the quests had none and the frame rate kept one even
	-- at the bottom of the panel. The dock knows which is last; it draws them.
	for n, item in ipairs(stack) do
		local tall = item.tall
		local f = item.s.frame
		if not f.beebsRule then
			f.beebsRule = f:CreateTexture(nil, "ARTWORK")
			f.beebsRule:SetHeight(1)
			f.beebsRule:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 0)
			f.beebsRule:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 0)
			BT.Widgets.Rule(f.beebsRule, nil, "h")
		end
		local rule = f.beebsRule
		f:ClearAllPoints()
		-- on whole screen pixels, top and bottom, so the line at its bottom
		-- is one pixel and not a unit smeared across two
		local top, bottom = B.Snap(y), B.Snap(y + tall)
		f:SetPoint("TOPLEFT", dock, "TOPLEFT", 0, -top)
		f:SetWidth(width)
		-- as tall as the room it was given, so its line is at its bottom
		f:SetHeight(bottom - top)
		item.y = y
		y = y + tall
		-- a line under every section but the last; the two meters were once
		-- left without one between them, and read as one bar with two labels
		rule:SetShown(n < #stack)
		-- A BAND BEHIND A METER (Josh 2026-09-26: "anything we can do to
		-- make these rows look more distinct? Maybe a subtle background?"): a
		-- faint strip in the meter's colour, inset from the panel's edge and
		-- from the line under it. Level's row is the one meter with a band
		-- since the meters went level-first; a slim line has none (2026-10-05,
		-- B.SlimLine), and a notice washes it for a moment (UI/Notice.lua).
		if item.kind == "meter" and not f.beebsBand then
			f.beebsBand = f:CreateTexture(nil, "BACKGROUND")
			f.beebsBand:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -1)
			f.beebsBand:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 2)
			B.PaintBand(f)
		end
		if f.beebsBand then
			f.beebsBand:SetShown(item.kind == "meter")
		end
	end
	B.stack = stack
	-- a section that was given less than it asked for is told how much it
	-- got, so it can scroll what no longer fits. It must not lay the dock
	-- out again from in here.
	for _, item in ipairs(stack) do
		local f = item.s and item.s.frame
		if f and f.Fit then
			pcall(f.Fit, f, item.tall)
		end
	end
	-- (not every rule in the addon, measured again on every layout, as it
	-- was: a rule is measured when it is made, and again when the scale
	-- changes - see the watcher in UI/Widgets.lua and B.SetScale)
	-- A HOLE UNDER A SEE-THROUGH MAP (Josh 2026-09-22). A section can ask for
	-- the dock's background to leave a rectangle clear (`hole`, in its own
	-- coordinates) - the minimap does while it is faded, so the world shows
	-- through it rather than the panel's own dark fill.
	local hole
	for _, item in ipairs(stack) do
		local want = item.s and item.s.frame.hole
		if want then
			hole = {
				left = want.x,
				top = item.y + want.y,
				right = width - want.x - want.w,
				bottom = item.y + want.y + want.h,
			}
		end
	end
	BT.Pill.SetHole(dock, hole)
	-- THE HEADER (Josh 2026-09-22): the name, then the cog beside it;
	-- whatever a module puts in the header (the clock) sits at the right
	-- edge. The cog used to hold that edge, but a time reads best where the
	-- eye ends a line, and the way in belongs with the name that says whose
	-- panel this is.
	if dock.cog then
		dock.cog:ClearAllPoints()
		dock.cog:SetPoint("LEFT", dock.header.title, "RIGHT", 4, 0)
		dock.cog:Show()
	end
	local right
	for _, f in ipairs(dock.headerItems or {}) do
		if not dockOn then
			f:Hide()
		end
		if f:IsShown() then
			f:ClearAllPoints()
			if right then
				f:SetPoint("RIGHT", right, "LEFT", -4, 0)
			else
				f:SetPoint("RIGHT", dock.header, "RIGHT", -INSET, 0)
			end
			right = f
		end
	end
	dock:SetSize(B.Snap(width), B.Snap(math.max(HEADER_H, y)))
	-- a clock in the header is something to show too: the dock went with
	-- the last panel module, clock and all, and with it the cog that is the
	-- way into the settings (Josh 2026-09-23, audit)
	-- ALWAYS THERE (Josh 2026-09-27): the logo and the cog are the way back
	-- in, whatever is switched off, and nothing switches them off
	dock:Show()
end

-- the pointer on the dock
function B.Hovered()
	return dock ~= nil and dock.IsMouseOver ~= nil and dock:IsMouseOver() and true or false
end

-- THE DOCK STOPS AT THE BOTTOM OF THE SCREEN (Josh 2026-09-23). It grows
-- downwards from its top edge, and with a long quest list and a map it ran
-- off the bottom of the screen - where the client then shoved the whole dock
-- UP to keep it on, so the top you had placed it at was no longer its top.
--
-- The room is the distance from the dock's top edge to the bottom of the
-- screen. GetTop is in the dock's own units, the same units as every height
-- here, so no scale arithmetic is needed; the screen's height stands in
-- before the dock has been placed.
--
-- ALL THE WAY DOWN (Josh 2026-09-23): there was a four-unit gap left under
-- it, which on a dock dragged to the bottom corner was a strip of world
-- showing beneath the panel. The dock stops at the screen's edge itself.
local BOTTOM_GAP = 0

function B.Room()
	if not dock then
		return nil
	end
	local top = BT.Pill.Number(dock.GetTop and dock:GetTop(), nil)
	if not top or top <= 0 then
		top = BT.Pill.Number(UIParent and UIParent.GetHeight and UIParent:GetHeight(), nil)
	end
	if not top or top <= 0 then
		return nil
	end
	return math.max(HEADER_H + MIN_ROOM, top - BOTTOM_GAP)
end


-- Take what does not fit out of the sections that can scroll (`shrinks`),
-- first in the stack first, never below the `minHeight` each one names.
-- Everything else keeps its height: a map or a row of readouts cut short is
-- a map or a row of readouts with a piece missing. Pure arithmetic on the
-- stack's `tall`, so the tests can drive it.
function B.Squeeze(stack, above, room)
	if not room then
		return 0
	end
	local total = above or 0
	for _, item in ipairs(stack) do
		total = total + (item.tall or 0)
	end
	local excess = total - room
	if excess <= 0 then
		return 0
	end
	local given = 0
	for _, item in ipairs(stack) do
		local f = item.s and item.s.frame
		if excess <= 0 then
			break
		end
		if f and f.shrinks then
			local floor = math.min(item.tall, f.minHeight or 0)
			local give = math.min(excess, item.tall - floor)
			if give > 0 then
				item.tall = item.tall - give
				excess = excess - give
				given = given + give
			end
		end
	end
	return given
end

-- A module switched on or off: the dock laid out again for what runs now. It
-- also asked each module for cells on the row, until the row went (Josh
-- 2026-10-05); a section comes and goes with its module (B.Relayout).
function B.Rebuild()
	B.Relayout()
end

-- ANCHORED BY ITS TOP, ALWAYS (Josh 2026-09-19). Dragging a frame leaves it
-- anchored by whichever corner the client felt like, and half the time that is
-- a BOTTOM one - so folding the quest list away made the dock shorter and the
-- whole thing slid DOWN the screen, because the bottom is what was pinned.
-- The top-left corner is worked out in the screen's own coordinates and saved
-- as a TOPLEFT anchor, so growing and shrinking only ever moves the bottom.
-- ON THE PIXEL GRID (Josh 2026-09-22). A border one screen pixel wide is
-- snapped edge by edge, so on a panel that starts halfway between two screen
-- pixels its left side came out two wide while the others were one. The
-- panel's corner and size are rounded to whole screen pixels, which puts all
-- four edges on the grid. `v` is in the panel's own units.
function B.Snap(v)
	if not (v and dock and dock.GetEffectiveScale and type(GetPhysicalScreenSize) == "function") then
		return v
	end
	local ok, _, h = pcall(GetPhysicalScreenSize)
	local scale = BT.Pill.Number(dock:GetEffectiveScale(), 0)
	if not (ok and tonumber(h) and h > 0 and scale > 0) then
		return v
	end
	local pixel = 768 / h / scale
	return math.floor(v / pixel + 0.5) * pixel
end

function savePosition()
	if not (dock and BT.settings) then
		return
	end
	local num = BT.Pill.Number
	local scale = num(dock.GetEffectiveScale and dock:GetEffectiveScale(), 1)
	local parent = num(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale(), 1)
	local left = num(dock.GetLeft and dock:GetLeft(), nil)
	local topEdge = num(dock.GetTop and dock:GetTop(), nil)
	local parentTop = num(UIParent.GetTop and UIParent:GetTop(), nil)
	if not (left and topEdge and parentTop and scale > 0) then
		-- no geometry to work with: keep whatever the client says it is on
		local point, _, rel, x, y = dock:GetPoint()
		if point then
			BT.settings.dockPos = { point = point, rel = rel, x = x, y = y }
		end
		return
	end
	BT.settings.dockPos = {
		point = "TOPLEFT",
		rel = "TOPLEFT",
		x = B.Snap(left),
		y = B.Snap((topEdge * scale - parentTop * parent) / scale),
	}
	dock:ClearAllPoints()
	dock:SetPoint("TOPLEFT", UIParent, "TOPLEFT", BT.settings.dockPos.x, BT.settings.dockPos.y)
end

local function restorePosition()
	-- THE CLIENT ALREADY PUT IT BACK (Josh 2026-09-21). A dragged frame with a
	-- name is written into the client's own layout data, and that is read back
	-- at every login - Logs/AccountData.log shows BeebModDock in it, at
	-- exactly where it was left. Saved variables are what this client fails to
	-- load, and dockPos lives in them: it came from a stale baked copy and put
	-- the panel back where it had been two days earlier, over the top of the
	-- client's correct answer. When the client has placed it, that stands.
	if dock.IsUserPlaced and dock:IsUserPlaced() and dock:GetPoint() then
		savePosition()
		return
	end
	local pos = BT.settings and BT.settings.dockPos
	-- a position saved by an older build may be anchored by a BOTTOM corner,
	-- which is the bug this fixed; rather than restore it and have the dock
	-- slide about once more, it goes back to the default and the next drag
	-- writes a top anchor
	if pos and pos.point and not pos.point:find("TOP") then
		pos = nil
	end
	dock:ClearAllPoints()
	if pos and pos.point then
		dock:SetPoint(pos.point, UIParent, pos.rel or pos.point, B.Snap(pos.x or 0), B.Snap(pos.y or 0))
	else
		-- under the minimap, hard against the right edge: where a tracker has
		-- lived in every version of this game, and where there is nothing else
		-- to fight with. Drag it anywhere and that is remembered instead.
		dock:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -4, -285)
	end
end

function B.Create()
	if dock then
		return dock
	end
	dock = CreateFrame("Button", "BeebModDock", UIParent)
	dock:SetSize(120, HEADER_H)
	dock:SetFrameStrata("MEDIUM")
	dock:SetMovable(true)
	dock:EnableMouse(true)
	B.WatchFade()
	B.WatchEditMode()
	dock:RegisterForDrag("LeftButton")
	dock:RegisterForClicks("AnyUp")
	dock:SetClampedToScreen(true)
	sections, ordered = {}, {}

	-- THE PANEL SAYS WHOSE IT IS (Josh 2026-09-21). The dock had no header:
	-- it began with a row of target cells, so the first thing you read was a
	-- piece of the Ledger rather than the panel itself. A header gives the
	-- stack a top, gives the cog somewhere that is not a corner, and gives
	-- the whole thing a handle that is always there.
	dock.header = CreateFrame("Button", nil, dock)
	dock.header:SetHeight(HEADER_H)
	dock.header:RegisterForDrag("LeftButton")
	B.MakeHandle(dock.header)
	-- HOW TO MOVE IT, ON THE NAME (Josh 2026-10-18: "I forgot you need to hold
	-- shift to move it. Maybe a tooltip over the beebmod logo to explain that
	-- would help")
	dock.header:SetScript("OnEnter", function(self)
		if BT.Tip and not dock.dragging then
			BT.Tip.Show(self, { build = function(t)
				t:Header({ icon = false, name = "BeebMod" })
				t:Foot({ { "Shift-drag", "move dock" } })
			end })
		end
	end)
	dock.header:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	dock.header.title = dock.header:CreateFontString(nil, "OVERLAY", "BeebModFontNormal")
	dock.header.title:SetPoint("LEFT", INSET + 1, 0)
	-- the same name the window wears
	dock.header.title:SetText("|cff74c0fcBeeb|rMod")
	dock.headerRule = dock:CreateTexture(nil, "ARTWORK")
	dock.headerRule:SetHeight(1)
	dock.headerRule:SetPoint("TOPLEFT", dock.header, "BOTTOMLEFT", 4, 0)
	dock.headerRule:SetPoint("TOPRIGHT", dock.header, "BOTTOMRIGHT", -4, 0)
	BT.Widgets.Rule(dock.headerRule, nil, "h")

	BT.Widgets.Panel(dock)
	-- the tooltip's drop shadow, so the panel stands off the world the same
	-- way (Josh 2026-09-22)
	BT.Widgets.Shadow(dock)
	-- THE ACCENT IS GONE (Josh 2026-09-21). A three-pixel stripe ran down the
	-- dock's left edge, written when the toolkit's green was the only colour
	-- it had. Painting it the border colour was not enough: it is four pixels
	-- of border on one side of a panel whose other three are one, which reads
	-- as a panel drawn wrong rather than as an accent. The border is a
	-- setting now and it is the same the whole way round.

	-- ONE WAY IN, NOT THREE (Josh 2026-09-19). The dock used to carry a
	-- magnifier and a chart, one per module, which meant every new utility
	-- wanted its own icon and the bar grew a toolbar. The window has tabs for
	-- that. What belongs out here is the way to the settings.
	dock.cog = makeCog(dock.header)

	-- THE CHARTS' BUTTON IS GONE (Josh 2026-10-04: "Remove the census icon
	-- from the header, and make a dedicated row for ledger, the same as
	-- expedition"): the Ledger's line in the dock opens the Ledger now
	-- (Modules/Ledger/Line.lua), and its window has the charts.

	dock:SetScript("OnDragStart", function()
		B.BeginDrag()
	end)
	dock:SetScript("OnDragStop", function()
		B.EndDrag()
	end)
	-- and a new screen size or interface scale is a new amount of room too
	dock.screen = CreateFrame("Frame")
	for _, event in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
		pcall(dock.screen.RegisterEvent, dock.screen, event)
	end
	dock.screen:SetScript("OnEvent", function()
		B.Relayout()
	end)
	dock:SetScript("OnClick", function(_, click)
		if click == "RightButton" then
			BT.Window.Toggle("settings")
		end
	end)

	restorePosition()
	-- THE ONE SIZE, AT LOGIN TOO (2026-10-05, audit): this read the dock's
	-- old size setting, which the settings rework cut and drops at bind, so
	-- the Size on General reached the dock only when it was changed again and
	-- every reload put the dock and its tooltips back at 100%
	dock:SetScale(B.Scale())
	-- the border is whole screen pixels at the scale it is drawn at
	BT.Pill.RepaintAll()
	B.Relayout()
	return dock
end

function B.SetScale(n)
	BT.EnsureBound()
	if dock then
		-- THE CORNER STAYS PUT (Josh 2026-09-23, audit): a position is in the
		-- dock's own scaled units, so a new scale slid it across the screen
		-- by a twentieth of its distance from the edge at every click
		-- THE EDGE IT IS NEAREST STAYS PUT (2026-10-17, audit). Held by its
		-- top-left corner, a dock at its spot on the right moved off the
		-- right edge with each new Size (100% to 70% left a gap of 73), and
		-- was saved there. A dock right of the screen's middle keeps its top
		-- and its right edge, and is saved by its top-right corner, as it
		-- starts; one on the left keeps its top and its left edge.
		local num = BT.Pill.Number
		local e0 = num(dock:GetEffectiveScale(), 0)
		local l, t = num(dock:GetLeft(), nil), num(dock:GetTop(), nil)
		local r = dock.GetRight and num(dock:GetRight(), nil)
		local pe = num(UIParent:GetEffectiveScale(), 1)
		local pr = UIParent.GetRight and num(UIParent:GetRight(), nil)
		local pt = UIParent.GetTop and num(UIParent:GetTop(), nil)
		dock:SetScale(n)
		local e1 = num(dock:GetEffectiveScale(), 0)
		if l and r and t and pr and pt and e0 > 0 and e1 > 0 and pe > 0
			and (l + r) / 2 * e0 > pr * pe / 2 then
			local x, y = B.Snap((r * e0 - pr * pe) / e1), B.Snap((t * e0 - pt * pe) / e1)
			dock:ClearAllPoints()
			dock:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", x, y)
			if BT.settings then
				BT.settings.dockPos = { point = "TOPRIGHT", rel = "TOPRIGHT", x = x, y = y }
			end
		elseif l and t and e0 > 0 and e1 > 0 then
			dock:ClearAllPoints()
			dock:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * e0 / e1, t * e0 / e1)
			savePosition()
		end
		-- its rules and its border are screen pixels at the old scale
		BT.Pill.RepaintAll()
		BT.Widgets.Hairlines()
		B.Relayout()
	end
end

-- how wide the dock is: one width (the settings canvas, Josh 2026-10-04,
-- cut the choice)
function B.Width()
	return B.WIDTH
end

-- the one size (UI/Settings.lua)
function B.Scale()
	return BT.Scale and BT.Scale() or 1
end

-- where it starts: under the minimap, against the right edge
function B.ResetPosition()
	if BT.settings then
		BT.settings.dockPos = nil
	end
	if dock then
		if dock.SetUserPlaced then
			pcall(dock.SetUserPlaced, dock, false)
		end
		restorePosition()
		B.Relayout()
		placeTray()
	end
end

function B.Frame() return dock end

function B.Header() return dock and dock.header end
function B.Cog() return dock and dock.cog end
function B.Sections() return ordered or {} end
-- a module's section, made or not (nil where it never was)
function B.SectionFrame(key)
	local s = sections and sections[key]
	return s and s.frame or nil
end
-- the readout grid's cells, every module's
function B.Chips() return chips end

-- ---------------------------------------------------------------------------
-- Tooltips, clear of the dock
-- ---------------------------------------------------------------------------
--
-- THE CORNER IS OURS (Josh 2026-09-24: "it is pretty difficult to see
-- tooltips over top of the right bar"). A tooltip with nowhere of its own to
-- go - a unit in the world, most of the time - goes to the client's default
-- spot, the bottom-right corner, which is where the dock stands: its words
-- over the quest list's. Placed there by the client, it is moved left until
-- its right edge is clear of the dock, at the height the client chose.
B.TIP_GAP = 8

-- AND ONLY WHEN IT WOULD BE ON THE DOCK (Josh 2026-09-24: "tooltip positions
-- are still adjusted if I collapse the quests"). A tooltip grows up from the
-- corner, so whether it meets the dock depends on how tall the dock reaches
-- and how tall the tooltip is - which is known when it shows, not when it is
-- placed. Where the client put it is kept, and the move is decided again on
-- show and whenever it changes size, from that same starting point.
local N = function(v, f) return BT.Pill.Number(v, f) end

-- the dock's box on the screen, in pixels, or nil
local function dockBox()
	if not (dock and dock:IsShown()) then
		return nil
	end
	local bs = N(dock:GetEffectiveScale(), 1)
	local left, top, bottom = N(dock:GetLeft(), nil), N(dock:GetTop(), nil), N(dock:GetBottom(), nil)
	if not (left and top and bottom) then
		return nil
	end
	return left * bs, top * bs, bottom * bs
end

function B.ClearOfDock(tip)
	local base = tip and tip.beebsDefault
	if not (base and tip.SetPoint) then
		return false
	end
	local ts = N(tip:GetEffectiveScale(), 1)
	local shift = 0
	local left, top, bottom = dockBox()
	if left and ts > 0 then
		local tall = N(tip:GetHeight(), 0) * ts
		-- beside the dock, and reaching into its height
		if base.right > left and base.bottom < top and base.bottom + tall > bottom then
			shift = (base.right - left) / ts + B.TIP_GAP
		end
	end
	if tip.beebsShift == shift then
		return shift > 0
	end
	tip.beebsShift = shift
	tip:ClearAllPoints()
	tip:SetPoint(base.point, base.rel, base.relPoint, base.x - shift, base.y)
	return shift > 0
end

-- where the client put a tooltip that had nowhere of its own to go
function B.NoteDefault(tip)
	if not (tip and tip.GetPoint and tip.GetRight) then
		return false
	end
	local point, rel, relPoint, x, y = tip:GetPoint(1)
	local ts = N(tip:GetEffectiveScale(), 1)
	local right, bottom = N(tip:GetRight(), nil), N(tip:GetBottom(), nil)
	if not (point and right and bottom) then
		tip.beebsDefault = nil
		return false
	end
	tip.beebsDefault = { point = point, rel = rel, relPoint = relPoint, x = N(x, 0), y = N(y, 0),
		right = right * ts, bottom = bottom * ts }
	tip.beebsShift = 0
	return B.ClearOfDock(tip)
end

local function guarded(fn)
	return function(tip)
		local ok, err = pcall(fn, tip)
		if not ok then
			BT.Err("dock.tooltip: " .. tostring(err))
		end
	end
end

if type(hooksecurefunc) == "function" and type(_G.GameTooltip_SetDefaultAnchor) == "function" then
	hooksecurefunc("GameTooltip_SetDefaultAnchor", guarded(B.NoteDefault))
end
local tipFrame = _G.GameTooltip
if type(tipFrame) == "table" and tipFrame.HookScript then
	-- anchored anywhere else, it is no longer ours to move
	if type(hooksecurefunc) == "function" and type(tipFrame.SetOwner) == "function" then
		hooksecurefunc(tipFrame, "SetOwner", function(self)
			self.beebsDefault = nil
		end)
	end
	tipFrame:HookScript("OnShow", guarded(B.ClearOfDock))
	tipFrame:HookScript("OnSizeChanged", guarded(B.ClearOfDock))
end

-- ---------------------------------------------------------------------------
-- Quieter in a fight
-- ---------------------------------------------------------------------------
--
-- FADED IN COMBAT (Josh 2026-09-24): the dock at seventy or forty percent while
-- you fight, and whole again under the pointer and when the fight is over.
-- Off, it is left alone.
B.FADES = { off = 1, soft = 0.7, strong = 0.4 }

function B.FadeLevel()
	local key = BT.settings and BT.settings.dockFade or "off"
	return B.FADES[key] or 1
end

function B.Fade()
	if not dock then
		return 1
	end
	local fighting = InCombatLockdown and InCombatLockdown()
	local a = 1
	if B.editMode then
		a = B.EDIT_MODE_ALPHA
	elseif fighting and not B.Hovered() then
		a = B.FadeLevel()
	end
	dock:SetAlpha(a)
	return a
end

-- UNDER WHAT EDIT MODE MOVES (Josh 2026-10-18: the boss frames' "box to move
-- them is sitting under the dock so I cant move it"). While Edit Mode is open
-- the dock drops beneath everything and shows faintly: the boxes Edit Mode
-- draws over the game's frames can be grabbed where the dock is, and the dock
-- can still be seen to place things beside. Heard from the client's
-- EventRegistry ("EditMode.Enter", "EditMode.Exit") and from the manager's
-- own EnterEditMode and ExitEditMode, as the unit frames hear it.
B.EDIT_MODE_ALPHA = 0.35

function B.EditMode(on)
	B.editMode = on and true or false
	if dock then
		dock:SetFrameStrata(B.editMode and "BACKGROUND" or "MEDIUM")
		B.Fade()
	end
	return B.editMode
end

-- each hook once, and the ones not there yet tried again next time (the
-- dock is built at login, and asked again as it is laid out)
function B.WatchEditMode()
	local reg = rawget(_G, "EventRegistry")
	if not B.editModeHeard and type(reg) == "table" and type(reg.RegisterCallback) == "function" then
		B.editModeHeard = true
		pcall(reg.RegisterCallback, reg, "EditMode.Enter", function() B.EditMode(true) end, B)
		pcall(reg.RegisterCallback, reg, "EditMode.Exit", function() B.EditMode(false) end, B)
	end
	local mgr = rawget(_G, "EditModeManagerFrame")
	if not B.editModeHooked and type(mgr) == "table" and hooksecurefunc and type(mgr.EnterEditMode) == "function"
		and type(mgr.ExitEditMode) == "function" then
		B.editModeHooked = true
		hooksecurefunc(mgr, "EnterEditMode", function() B.EditMode(true) end)
		hooksecurefunc(mgr, "ExitEditMode", function() B.EditMode(false) end)
	end
end

function B.WatchFade()
	if B.fader or not CreateFrame then
		return B.fader
	end
	local f = CreateFrame("Frame")
	B.fader = f
	f:RegisterEvent("PLAYER_REGEN_DISABLED")
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	f:SetScript("OnEvent", function(self, event)
		-- in a fight, the pointer is looked for a few times a second
		if event == "PLAYER_REGEN_DISABLED" and B.FadeLevel() < 1 then
			local since = 0
			self:SetScript("OnUpdate", function(_, elapsed)
				since = since + (elapsed or 0)
				if since >= 0.15 then
					since = 0
					B.Fade()
				end
			end)
		else
			self:SetScript("OnUpdate", nil)
		end
		B.Fade()
	end)
	return f
end

function B.SetFade(key)
	BT.EnsureBound()
	BT.settings.dockFade = B.FADES[key] and key or "off"
	B.Fade()
end

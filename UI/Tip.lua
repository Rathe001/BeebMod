-- ---------------------------------------------------------------------------
-- The dock's tooltips
-- ---------------------------------------------------------------------------
--
-- ONE FRAME OF OUR OWN (Josh 2026-09-27: "rework most (or all) of the
-- tooltips on the dock. They currently read more as a data dump rather than
-- showing useful information. We need to do better with the design as well -
-- it is very flat right now", and of the mockup, "Let's build this"). Every
-- dock tooltip was the game's own, two columns of numbers. This is a panel of
-- the toolkit's: the raised colour, lighter at the top, a hairline rim, a
-- shadow, and a top edge in the colour of whoever owns it. What goes in it is
-- written in pieces, top to bottom:
--
--   Header    an icon, a name, a line under it, a pill for a state
--   Headline  the answer, large: a number, a rank, some money
--   Bar       progress, with ticks where something happens
--   Scale     the words under a bar, at its ends
--   Note      a sentence or two
--   Section   a hairline and a small heading, then its rows
--   Row       a label and a value, and a small bar under it if it has one
--   Stats     two or three small tiles side by side
--   Foot      every click, as a key and what it does
--
-- The text in it follows docs/writing-style.md.
--
-- BT.Tip.Show(owner, { edge = colour, build = function(t) ... end }) shows
-- one; it goes away with the game's tooltip (every OnLeave already hides
-- that), when its owner hides, or when the pointer has left the owner.
local _, BT = ...
local CreateFrame, C_Timer, hooksecurefunc = BT.Cpu.For("UI/Tip.lua")

local T = {}
BT.Tip = T

local WIDTH, PAD = 280, 12
T.NUMBER = "Interface\\AddOns\\BeebMod\\Art\\Fonts\\FiraCode-Medium.ttf"
T.TITLE = "Interface\\AddOns\\BeebMod\\Art\\Fonts\\JosefinSans-Bold.ttf"

-- the colours a value can be in, besides the text's own
T.STATE = {
	good = { 0.37, 0.76, 0.55 },
	warn = { 0.89, 0.66, 0.29 },
	bad = { 0.89, 0.38, 0.35 },
	dim = BT.TEXT.dim,
	rested = { 0.55, 0.47, 0.96 },
}
local INK = BT.TEXT.ink
local INK2 = { 0.73, 0.78, 0.76 }
local DIM = BT.TEXT.dim
local FAINT = BT.TEXT.ghost

local N = function(v, fallback)
	return BT.Pill.Number(v, fallback)
end

local frame
-- the pieces, made once and handed out again each time
local pools = {}
local used = {}

local function colourOf(c)
	if type(c) == "string" then
		return T.STATE[c] or INK
	end
	return c or INK
end

local function take(kind, make)
	pools[kind] = pools[kind] or {}
	used[kind] = (used[kind] or 0) + 1
	local list = pools[kind]
	local p = list[used[kind]]
	if not p then
		p = make()
		list[used[kind]] = p
	end
	p:ClearAllPoints()
	p:Show()
	return p
end

-- A PIECE COMES BACK PLAIN (Josh 2026-09-28, the Expedition's header: "Do we
-- have a layout issue in the header here?"). Pieces are kept from one tooltip
-- to the next, and one that was a session cell's label kept that cell's
-- width: as the rank pill it was wider than its chip, and "RANK 1 / 10" sat
-- at the chip's left. Width, alignment and wrapping go back to a single
-- line's, sized to its words, every time a piece is taken.
local function text(size, face, layer)
	local fs = take("text:" .. (face or "ui") .. ":" .. size, function()
		local fs = frame.body:CreateFontString(nil, layer or "OVERLAY", "BeebModFontHighlight")
		if face then
			pcall(fs.SetFont, fs, face, size, "")
		elseif BT.Fonts and BT.Fonts.Set then
			-- the face the player chose; a name in its heavier weight
			BT.Fonts.Set(fs, size >= 13 and "name" or "text", size)
		end
		return fs
	end)
	fs:SetWidth(0)
	fs:SetWordWrap(false)
	fs:SetJustifyH("LEFT")
	return fs
end

-- and a texture comes back untinted (Josh 2026-09-30, review): the header's
-- icon and the bars' fills share a pool, and a tint left by an icon would
-- multiply into the colour of the next tooltip's bar
local function rect(layer, sub)
	local t = take("rect:" .. (layer or "ARTWORK") .. ":" .. (sub or 0), function()
		return frame.body:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	end)
	t:SetVertexColor(1, 1, 1, 1)
	return t
end

local function place(region, x, y)
	region:SetPoint("TOPLEFT", frame.body, "TOPLEFT", x, -y)
end

local function width(fs, fallback)
	return N(fs.GetStringWidth and fs:GetStringWidth(), fallback or 0)
end

-- a line of text's height, or a guess where the client will not say
local function height(fs, size, lines)
	local h = N(fs.GetStringHeight and fs:GetStringHeight(), 0)
	if h <= 0 then
		h = (size + 3) * (lines or 1)
	end
	return h
end

local function build()
	if frame then
		return frame
	end
	frame = CreateFrame("Frame", "BeebModTip", UIParent)
	frame:SetFrameStrata("TOOLTIP")
	frame:SetClampedToScreen(true)
	frame:SetSize(WIDTH, 40)
	frame:Hide()
	local W = BT.Widgets
	W.Panel(frame, W.RAISED, W.RIM)
	W.Shadow(frame)
	-- lighter at the top, fading down: it sits above the world, not on it
	frame.sheen = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
	frame.sheen:SetPoint("TOPLEFT", 1, -1)
	frame.sheen:SetPoint("TOPRIGHT", -1, -1)
	frame.sheen:SetHeight(60)
	frame.sheen:SetColorTexture(1, 1, 1, 1)
	local top = CreateColor and CreateColor(1, 1, 1, 0.05)
	local bottom = CreateColor and CreateColor(1, 1, 1, 0)
	if not (CreateColor and pcall(frame.sheen.SetGradient, frame.sheen, "VERTICAL", bottom, top)) then
		frame.sheen:SetColorTexture(1, 1, 1, 0.02)
	end
	-- the owner's colour along the top
	frame.edge = frame:CreateTexture(nil, "ARTWORK", nil, 3)
	frame.edge:SetPoint("TOPLEFT", 0, 0)
	frame.edge:SetPoint("TOPRIGHT", 0, 0)
	frame.edge:SetHeight(2)
	frame.body = CreateFrame("Frame", nil, frame)
	frame.body:SetAllPoints()
	-- gone once the pointer has left what it is about, whatever else happens
	frame:SetScript("OnUpdate", function(self, elapsed)
		self.check = (self.check or 0) + (elapsed or 0)
		if self.check < 0.2 then
			return
		end
		self.check = 0
		local owner = self.owner
		if not (owner and owner.IsVisible and owner:IsVisible()) then
			self:Hide()
		elseif owner.IsMouseOver and not owner:IsMouseOver() then
			self:Hide()
		end
	end)
	if GameTooltip and hooksecurefunc then
		pcall(hooksecurefunc, GameTooltip, "Hide", function()
			T.Hide()
		end)
	end
	return frame
end
T.Frame = function() return frame end

-- ---------------------------------------------------------------------------
-- The pieces
-- ---------------------------------------------------------------------------

local Builder = {}
T.Builder = Builder
Builder.__index = Builder

-- { icon, coords, name, sub, pill, pillState }
function Builder:Header(h)
	local edge = self.edge
	local x = PAD
	local y = 10
	-- a cell's own icon, unless another is given
	local own = self.owner and self.owner.icon
	if h.icon == nil and own and own.GetTexture then
		local ok, file = pcall(own.GetTexture, own)
		if ok and file then
			h.icon = file
			local okC, ulx, uly, llx, lly, urx = pcall(own.GetTexCoord, own)
			if okC and type(ulx) == "number" and type(urx) == "number" then
				h.coords = h.coords or { ulx, urx, uly, lly }
			end
			local okT, r, g, b = pcall(own.GetVertexColor, own)
			if okT and type(r) == "number" then
				h.tint = h.tint or { r, g, b }
			end
		end
	end
	if h.icon then
		local well = rect("ARTWORK", 1)
		well:SetSize(22, 22)
		place(well, x, y)
		well:SetColorTexture(edge[1], edge[2], edge[3], 0.16)
		local icon = rect("ARTWORK", 2)
		icon:SetSize(14, 14)
		icon:SetPoint("CENTER", well, "CENTER", 0, 0)
		icon:SetTexture(h.icon)
		if h.coords then
			icon:SetTexCoord(h.coords[1], h.coords[2], h.coords[3], h.coords[4])
		else
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
		icon:SetVertexColor(1, 1, 1, 1)
		if h.tint then
			icon:SetVertexColor(h.tint[1], h.tint[2], h.tint[3], 1)
		end
		x = x + 30
	end
	local right = WIDTH - PAD
	if h.pill then
		local pc = colourOf(h.pillState or edge)
		local label = text(10)
		label:SetText(string.upper(h.pill))
		label:SetTextColor(pc[1], pc[2], pc[3])
		local lw = width(label, #h.pill * 6)
		local chip = rect("ARTWORK", 1)
		chip:SetSize(lw + 12, 16)
		chip:SetPoint("TOPRIGHT", frame.body, "TOPRIGHT", -PAD, -(y + 3))
		chip:SetColorTexture(pc[1], pc[2], pc[3], 0.15)
		label:SetPoint("CENTER", chip, "CENTER", 0, 0)
		right = right - lw - 22
	end
	local name = text(13)
	name:SetText(h.name or "")
	name:SetTextColor(INK[1], INK[2], INK[3])
	place(name, x, h.sub and y + 1 or y + 5)
	name:SetWidth(math.max(40, right - x))
	if h.sub then
		local sub = text(11)
		sub:SetText(h.sub)
		sub:SetTextColor(DIM[1], DIM[2], DIM[3])
		place(sub, x, y + 15)
		sub:SetWidth(math.max(40, right - x))
	end
	self.y = y + 28
end

-- the answer, large: `value` in figures and `unit` after it, or a word
-- (`title`) in the title face
function Builder:Headline(value, unit, state, title)
	local y = self.y + 6
	local big = title and text(19, T.TITLE) or text(20, T.NUMBER)
	big:SetText(tostring(value or ""))
	local c = colourOf(state)
	big:SetTextColor(c[1], c[2], c[3])
	place(big, PAD, y)
	if unit then
		local u = text(12)
		u:SetText(unit)
		u:SetTextColor(INK2[1], INK2[2], INK2[3])
		u:SetPoint("BOTTOMLEFT", big, "BOTTOMRIGHT", 8, 2)
	end
	self.y = y + (title and 21 or 22)
end

function Builder:Title(word, unit)
	return self:Headline(word, unit, nil, true)
end

-- a bar of `value` (0 to 1): `color`, `ticks` ({ at, color }), and a second,
-- striped stretch after the fill (`extra` = { size, color }) for rested XP
function Builder:Bar(value, color, ticks, extra)
	local y = self.y + 7
	local w = WIDTH - PAD * 2
	local track = rect("ARTWORK", 1)
	place(track, PAD, y)
	track:SetSize(w, 6)
	track:SetColorTexture(1, 1, 1, 0.07)
	local v = math.max(0, math.min(1, value or 0))
	local c = colourOf(color or BT.Widgets.ACCENT)
	if v > 0 then
		local fill = rect("ARTWORK", 2)
		place(fill, PAD, y)
		fill:SetSize(math.max(1, math.floor(w * v + 0.5)), 6)
		fill:SetColorTexture(c[1], c[2], c[3], 1)
	end
	if extra and (extra[1] or 0) > 0 and v < 1 then
		local ec = colourOf(extra[2] or "rested")
		local ew = math.min(1 - v, extra[1])
		local more = rect("ARTWORK", 2)
		place(more, PAD + math.floor(w * v + 0.5), y)
		more:SetSize(math.max(1, math.floor(w * ew + 0.5)), 6)
		more:SetColorTexture(ec[1], ec[2], ec[3], 0.45)
	end
	for _, tick in ipairs(ticks or {}) do
		local tc = colourOf(tick[2] or FAINT)
		local t = rect("OVERLAY", 1)
		place(t, PAD + math.floor(w * tick[1] + 0.5) - 1, y - 3)
		t:SetSize(2, 12)
		t:SetColorTexture(tc[1], tc[2], tc[3], 1)
	end
	self.y = y + 6
end

-- A GRAPH (Josh 2026-09-29: "I wanted the graph to be placed in the tooltip,
-- not as a separate dock row"): lines across the tooltip, each scaled to its
-- own range - frames a second and milliseconds share no scale - with at
-- least `span` of room, so a steady figure is a steady line and not its
-- noise at full height. The newest reading at the right; a line drawn with
-- the client's lines where it has them, a dot a reading where not.
-- series = { { values = { ... }, slots = n, span = s, color = { r, g, b } } }
local GRAPH_PAD = 3
function Builder:Graph(series, tall)
	tall = tall or 40
	local top = self.y + 8
	local w = WIDTH - PAD * 2
	local back = rect("BACKGROUND", 2)
	place(back, PAD, top)
	back:SetSize(w, tall)
	back:SetColorTexture(1, 1, 1, 0.04)
	local lines = frame.body.CreateLine ~= nil
	-- SMOOTH AND EVEN (Josh 2026-09-29: "The lines have a weird thickness"):
	-- two screen pixels at any scale, and not snapped to the pixel grid, which
	-- stepped each slanting piece and joined them thick-thin-thick
	local px = BT.Pill.PixelOf and BT.Pill.PixelOf(frame) or 1
	local thick = 2 * px
	local function mark()
		local m = take(lines and "line" or "dot", function()
			local made
			if lines then
				made = frame.body:CreateLine(nil, "ARTWORK")
			else
				made = frame.body:CreateTexture(nil, "ARTWORK")
			end
			if made.SetSnapToPixelGrid then
				pcall(made.SetSnapToPixelGrid, made, false)
			end
			if made.SetTexelSnappingBias then
				pcall(made.SetTexelSnappingBias, made, 0)
			end
			return made
		end)
		if lines then
			m:SetThickness(thick)
		else
			m:SetSize(thick, thick)
		end
		return m
	end
	-- A BAND EACH (Josh 2026-11-17, a graph that looked like one flat line:
	-- "Is the fps graph broken here?"). Each line is scaled to its own range,
	-- and a steady figure is drawn at the middle of its room. All three had
	-- the whole height for their room, so three steady figures were three
	-- lines at the same height, one on top of the other. Each now has its own
	-- share of the height, in the order given, top to bottom, and cannot
	-- cross into another's.
	local count = math.max(1, #(series or {}))
	local band = tall / count
	for k, s in ipairs(series or {}) do
		local vals = s.values or {}
		local lo, hi = math.huge, -math.huge
		for _, v in ipairs(vals) do
			lo, hi = math.min(lo, v), math.max(hi, v)
		end
		if #vals > 0 then
			local span = s.span or 1
			if hi - lo < span then
				local mid = (hi + lo) / 2
				lo, hi = mid - span / 2, mid + span / 2
			end
			local step = w / (math.max(2, s.slots or #vals) - 1)
			-- a reading's place, down from the tooltip's top
			local function at(i)
				local x = PAD + w - (#vals - i) * step
				local y = top + k * band - GRAPH_PAD - (vals[i] - lo) / (hi - lo) * (band - GRAPH_PAD * 2)
				return x, y
			end
			local c = colourOf(s.color)
			for i = (lines and 2 or 1), #vals do
				local m = mark()
				m:SetColorTexture(c[1], c[2], c[3], 0.95)
				local x1, y1 = at(i)
				if lines then
					local x0, y0 = at(i - 1)
					m:SetStartPoint("TOPLEFT", frame.body, x0, -y0)
					m:SetEndPoint("TOPLEFT", frame.body, x1, -y1)
				else
					m:SetPoint("CENTER", frame.body, "TOPLEFT", x1, -y1)
				end
			end
		end
	end
	self.y = top + tall
end

-- a short bar for each of several things side by side (a bag each):
-- { { share, color }, ... }
function Builder:Segments(list)
	local y = self.y + 7
	local n = #list
	if n == 0 then
		return
	end
	local gap = 3
	local w = (WIDTH - PAD * 2 - gap * (n - 1)) / n
	for i, s in ipairs(list) do
		local x = PAD + math.floor((i - 1) * (w + gap) + 0.5)
		local track = rect("ARTWORK", 1)
		place(track, x, y)
		track:SetSize(math.max(1, math.floor(w)), 8)
		track:SetColorTexture(1, 1, 1, 0.07)
		local share = math.max(0, math.min(1, s[1] or 0))
		if share > 0 then
			local c = colourOf(s[2] or BT.Widgets.ACCENT)
			local fill = rect("ARTWORK", 2)
			place(fill, x, y)
			fill:SetSize(math.max(1, math.floor(w * share + 0.5)), 8)
			fill:SetColorTexture(c[1], c[2], c[3], 0.9)
		end
	end
	self.y = y + 8
end

-- the words under a bar: at the left, at the right
function Builder:Scale(left, right, rightState)
	local y = self.y + 5
	if left then
		local l = text(11)
		l:SetText(left)
		l:SetTextColor(DIM[1], DIM[2], DIM[3])
		place(l, PAD, y)
	end
	if right then
		local r = text(11)
		r:SetText(right)
		local c = rightState and colourOf(rightState) or DIM
		r:SetTextColor(c[1], c[2], c[3])
		r:SetPoint("TOPRIGHT", frame.body, "TOPRIGHT", -PAD, -y)
		r:SetJustifyH("RIGHT")
	end
	self.y = y + 13
end

-- a sentence or two, wrapped; inside a stepped-in section (Builder:Indent)
-- it steps in with the rows, at their size
function Builder:Note(words, color)
	local y = self.y + 6
	local indent = self.indent or 0
	local size = self.indent and 10 or 12
	local fs = text(size)
	fs:SetWordWrap(true)
	fs:SetWidth(WIDTH - PAD * 2 - indent)
	fs:SetText(words or "")
	local c = colourOf(color or DIM)
	fs:SetTextColor(c[1], c[2], c[3])
	place(fs, PAD + indent, y)
	local lines = math.max(1, math.ceil(#(words or "") * (size / 2) / (WIDTH - PAD * 2 - indent)))
	self.y = y + height(fs, size, lines)
end

-- A ROW OF PICTURES, wrapped: { { icon = texture, mark = "4" }, ... }. A
-- `mark` is a word or number on a dark plate in the picture's bottom right
-- corner. (Josh 2026-12-03, the level tooltip's spells: "could we maybe show
-- the spell icon rather than name?") -> how many were drawn
-- (ICON_TOP: the room above the row. It was 6, a row's own, and under a
-- small heading that read as a gap: Josh 2026-12-03, "Can you reduce the
-- space above the icons?")
T.ICON, T.ICON_GAP, T.ICON_TOP = 20, 4, 1
function Builder:Icons(list)
	local indent = self.indent or 0
	local x0, y = PAD + indent, self.y + T.ICON_TOP
	local size, gap = T.ICON, T.ICON_GAP
	local x = x0
	for _, entry in ipairs(list) do
		if x + size > WIDTH - PAD then
			x, y = x0, y + size + gap
		end
		local well = rect("ARTWORK", 1)
		well:SetSize(size, size)
		place(well, x, y)
		well:SetColorTexture(0, 0, 0, 0.6)
		local icon = rect("ARTWORK", 2)
		icon:SetSize(size - 2, size - 2)
		icon:SetPoint("CENTER", well, "CENTER", 0, 0)
		icon:SetTexture(entry.icon or 134400)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon:SetVertexColor(1, 1, 1, 1)
		if entry.mark then
			local fs = text(9)
			fs:SetText(entry.mark)
			fs:SetTextColor(INK[1], INK[2], INK[3])
			fs:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", -1, 1)
			local plate = rect("ARTWORK", 3)
			plate:SetColorTexture(0, 0, 0, 0.75)
			plate:SetSize(math.max(8, width(fs, 6) + 3), 10)
			plate:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", 0, 0)
		end
		x = x + size + gap
	end
	if #list > 0 then
		self.y = y + size
	end
	self.afterRows = true
	return #list
end

-- a hairline across, and a small heading under it (or none)
function Builder:Section(title)
	local y = self.y + 10
	local line = rect("ARTWORK", 1)
	place(line, 0, y)
	line:SetSize(WIDTH, 1)
	local h = BT.Widgets.HAIR
	line:SetColorTexture(h[1], h[2], h[3], h[4] or 0.6)
	y = y + 1
	if title then
		local head = text(9.5)
		head:SetText(string.upper(title))
		head:SetTextColor(FAINT[1], FAINT[2], FAINT[3])
		place(head, PAD, y + 8)
		y = y + 20
	else
		y = y + 4
	end
	self.y = y
	self.afterRows, self.afterEntry = nil, nil
	-- what a section holds steps in under its heading (T.INDENT)
	self.indent = T.INDENT
end

-- A STEP IN, for the groups inside a section (Josh 2026-10-04: "slightly
-- indent the zones/dungeons sections, and place an (also indented) divider
-- between them"): subheadings, rows and dividers after it start this far
-- in; the values stay on the right edge. Until the next section, or nil.
-- EVERY DOCK TOOLTIP'S LISTS ALIKE (Josh 2026-10-05: "Lets use the same
-- indent and font sizes as this [Experience's Recommended content] for the
-- other meters", then "I think ALL of the dock tooltips need the same
-- updates"): every section's rows, notes, tiles and bars start T.INDENT in,
-- set by Builder:Section, and a row is the list size, T.ROW.
T.INDENT = 8
T.ROW = 10
function Builder:Indent(px)
	self.indent = px
end

-- a hairline between groups inside a section, from the indent to the edge
function Builder:Divider()
	local x = PAD + (self.indent or 0)
	local y = self.y + 6
	local line = rect("ARTWORK", 1)
	place(line, x, y)
	line:SetSize(WIDTH - x - PAD, 1)
	local h = BT.Widgets.HAIR
	line:SetColorTexture(h[1], h[2], h[3], h[4] or 0.6)
	-- as much room under the line as over it, with a subheading's own two
	self.y = y + 1 + 4
	self.afterRows = nil
end

-- a smaller heading inside a section, with no line over it: the section
-- says what its rows are for, this which kind each group is (Josh
-- 2026-10-04: "a 'Recommended content' heading for the zones/dungeons sub
-- headings"). A gap above one that follows rows.
function Builder:Subhead(title)
	local y = self.y + (self.afterRows and 8 or 2)
	local head = text(10)
	head:SetText(title)
	head:SetTextColor(DIM[1], DIM[2], DIM[3])
	place(head, PAD + (self.indent or 0), y)
	self.y = y + 13
	self.afterRows = nil
end

-- a label and a value; `state` colours the value; `bar` = { value, color }
-- draws a thin bar under the pair
local function row(self, label, value, state, bar, labelColor, size)
	size = size or T.ROW
	local y = self.y + 3
	local v = text(size, T.NUMBER)
	v:SetText(tostring(value or ""))
	local c = colourOf(state)
	v:SetTextColor(c[1], c[2], c[3])
	v:SetPoint("TOPRIGHT", frame.body, "TOPRIGHT", -PAD, -y)
	v:SetJustifyH("RIGHT")
	local k = text(size)
	k:SetText(label or "")
	local lc = labelColor and colourOf(labelColor) or INK2
	k:SetTextColor(lc[1], lc[2], lc[3])
	local indent = self.indent or 0
	place(k, PAD + indent, y)
	k:SetWidth(math.max(40, WIDTH - PAD * 2 - indent - width(v, 60) - 10))
	y = y + size + 3
	if bar then
		-- from where the label starts, so a stepped-in row's bar steps in too
		local w = WIDTH - PAD * 2 - indent
		local track = rect("ARTWORK", 1)
		place(track, PAD + indent, y + 1)
		track:SetSize(w, 3)
		track:SetColorTexture(1, 1, 1, 0.07)
		local share = math.max(0, math.min(1, bar[1] or 0))
		if share > 0 then
			local bc = colourOf(bar[2] or BT.Widgets.ACCENT)
			local fill = rect("ARTWORK", 2)
			place(fill, PAD + indent, y + 1)
			fill:SetSize(math.max(1, math.floor(w * share + 0.5)), 3)
			fill:SetColorTexture(bc[1], bc[2], bc[3], 1)
		end
		y = y + 6
	end
	self.y = y
	self.afterRows = true
end

function Builder:Row(label, value, state, bar, labelColor)
	row(self, label, value, state, bar, labelColor)
end

-- A TOTAL (Josh 2026-11-08: "Can you make the total look more like a total?
-- Right now it looks like another line item"): a hairline over it, as a sum
-- is ruled off on paper, then the label and the figure a size up in the
-- brighter ink
T.TOTAL = T.ROW + 2
function Builder:Total(label, value, state)
	self:Divider()
	row(self, label, value, state, nil, INK, T.TOTAL)
end

-- A QUIETER ROW, for a list under a subheading (Josh 2026-10-04: "Can we
-- reduce the font size of the zones/dungeons maybe? The text is larger than
-- their header"): the subheading's size, and closer together. Every row is
-- this size now (T.ROW); this is Row with the label's colour before the bar.
function Builder:ListRow(label, value, state, labelColor, bar)
	row(self, label, value, state, bar, labelColor)
end

-- AN ENTRY OF A SHORT LIST (Josh 2026-12-08, of Gold farming's first hover,
-- nine rows of one size: "Can you arrange the tooltip better so it doesnt
-- look like a wall of text?"). A picture, then a name and its number in the
-- bright ink a size up, and one or two quiet lines under them. Entries stand
-- apart from each other.
--   e = { icon, name, nameColor, value, sub, subValue, more }
-- `iconSize` and `size` make a smaller one. `subSize` makes its quiet lines
-- smaller and closer to the name. `valueSize` sizes the number apart from
-- the name.
T.ENTRY = 12
function Builder:Entry(e)
	local lead = self.afterEntry and (e.iconSize and 4 or 9) or 4
	local y = self.y + lead
	local indent = self.indent or 0
	local x = PAD + indent
	local big, size = e.iconSize or 24, e.size or T.ENTRY
	if e.icon then
		local icon = rect("ARTWORK", 2)
		icon:SetSize(big, big)
		place(icon, x, y)
		icon:SetTexture(e.icon)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		x = x + big + 7
	end
	local v = text(e.valueSize or size, T.NUMBER)
	v:SetText(tostring(e.value or ""))
	v:SetTextColor(INK[1], INK[2], INK[3])
	v:SetPoint("TOPRIGHT", frame.body, "TOPRIGHT", -PAD, -y)
	v:SetJustifyH("RIGHT")
	local name = text(size)
	name:SetText(e.name or "")
	local nc = e.nameColor or INK
	name:SetTextColor(nc[1], nc[2], nc[3])
	place(name, x, y)
	name:SetWidth(math.max(40, WIDTH - PAD - x - width(v, 60) - 8))
	y = y + size + (e.subSize and 2 or 3)
	local small = e.subSize or T.ROW
	local function quiet(left, right, color)
		local r
		if right then
			r = text(small, T.NUMBER)
			r:SetText(tostring(right))
			r:SetTextColor(color[1], color[2], color[3])
			r:SetPoint("TOPRIGHT", frame.body, "TOPRIGHT", -PAD, -y)
			r:SetJustifyH("RIGHT")
		end
		local l = text(small)
		l:SetText(left or "")
		l:SetTextColor(color[1], color[2], color[3])
		place(l, x, y)
		l:SetWidth(math.max(40, WIDTH - PAD - x - (r and width(r, 60) + 8 or 0)))
		y = y + small + (e.subSize and 2 or 3)
	end
	if e.sub or e.subValue then
		quiet(e.sub, e.subValue, DIM)
	end
	if e.more then
		quiet(e.more, nil, FAINT)
	end
	-- never shorter than its picture
	self.y = math.max(y, self.y + lead + (e.icon and big or 0))
	self.afterRows, self.afterEntry = true, true
end

-- two or three tiles side by side: { { value, label, state, on }, ... }; a
-- tile `on` is lit in the owner's colour
function Builder:Stats(tiles, valueSize)
	local y = self.y + 6
	local n = #tiles
	local gap = 6
	-- stepped in with the rows of a stepped-in section
	local indent = self.indent or 0
	local w = math.floor((WIDTH - PAD * 2 - indent - gap * (n - 1)) / n)
	local size = valueSize or 15
	local edge = self.edge
	for i, tile in ipairs(tiles) do
		local x = PAD + indent + (i - 1) * (w + gap)
		local bg = rect("ARTWORK", 1)
		place(bg, x, y)
		bg:SetSize(w, size + 22)
		if tile[4] then
			bg:SetColorTexture(edge[1], edge[2], edge[3], 0.12)
		else
			bg:SetColorTexture(1, 1, 1, 0.035)
		end
		local v = text(size, T.NUMBER)
		v:SetText(tostring(tile[1] or ""))
		local c = colourOf(tile[3])
		v:SetTextColor(c[1], c[2], c[3])
		place(v, x + 7, y + 6)
		local k = text(10)
		k:SetText(tile[2] or "")
		k:SetTextColor(DIM[1], DIM[2], DIM[3])
		place(k, x + 7, y + size + 9)
		k:SetWidth(w - 10)
	end
	self.y = y + size + 22
end

-- every click: { { "Click", "open your bags" }, ... }
function Builder:Foot(clicks)
	if not (clicks and #clicks > 0) then
		return
	end
	local y = self.y + 10
	local band = rect("BACKGROUND", 3)
	place(band, 1, y)
	band:SetSize(WIDTH - 2, #clicks * 17 + 10)
	band:SetColorTexture(0, 0, 0, 0.22)
	local line = rect("ARTWORK", 1)
	place(line, 0, y)
	line:SetSize(WIDTH, 1)
	local h = BT.Widgets.HAIR
	line:SetColorTexture(h[1], h[2], h[3], h[4] or 0.6)
	y = y + 6
	for _, c in ipairs(clicks) do
		local key = text(9.5)
		key:SetText(string.upper(c[1]))
		key:SetTextColor(INK2[1], INK2[2], INK2[3])
		local kw = width(key, #c[1] * 6) + 10
		local cap = rect("ARTWORK", 1)
		place(cap, PAD, y)
		cap:SetSize(kw, 14)
		local r = BT.Widgets.RIM
		cap:SetColorTexture(r[1], r[2], r[3], 0.9)
		key:SetPoint("CENTER", cap, "CENTER", 0, 0)
		local what = text(11)
		what:SetText(c[2])
		what:SetTextColor(DIM[1], DIM[2], DIM[3])
		what:SetPoint("LEFT", cap, "RIGHT", 6, 0)
		y = y + 17
	end
	self.y = y + 3
	self.footed = true
end

-- ---------------------------------------------------------------------------
-- Showing one
-- ---------------------------------------------------------------------------

-- BESIDE THE DOCK, AT THE HEIGHT OF WHAT IS POINTED AT: on its side toward
-- the middle of the screen, so it never covers the dock itself
-- a frame's measurement, or nil where it has none to give
local function ask(f, method, fallback)
	if not (f and type(f[method]) == "function") then
		return fallback
	end
	local ok, v = pcall(f[method], f)
	return ok and N(v, fallback) or fallback
end

local function anchor(owner)
	frame:ClearAllPoints()
	local bar = BT.Dock and BT.Dock.Frame and BT.Dock.Frame()
	local screenW = ask(UIParent, "GetWidth", 0)
	local bl, br = ask(bar, "GetLeft"), ask(bar, "GetRight")
	local ol, or_ = ask(owner, "GetLeft"), ask(owner, "GetRight")
	local bs, os = ask(bar, "GetEffectiveScale", 1), ask(owner, "GetEffectiveScale", 1)
	local fs = ask(frame, "GetEffectiveScale", 1)
	if bl and br and ol and or_ and fs > 0 then
		local onRight = ((bl + br) / 2) * bs / ask(UIParent, "GetEffectiveScale", 1) > screenW / 2
		if onRight then
			local gap = (ol * os - bl * bs) / fs + 8
			frame:SetPoint("TOPRIGHT", owner, "TOPLEFT", -gap, 0)
		else
			local gap = (br * bs - or_ * os) / fs + 8
			frame:SetPoint("TOPLEFT", owner, "TOPRIGHT", gap, 0)
		end
		return
	end
	frame:SetPoint("TOP", owner, "BOTTOM", 0, -6)
end

-- `spec` = { edge = colour, build = function(t) ... end }
function T.Show(owner, spec)
	if not (owner and spec and spec.build) then
		return nil
	end
	build()
	if GameTooltip and GameTooltip.Hide then
		GameTooltip:Hide()
	end
	for kind, list in pairs(pools) do
		for _, p in ipairs(list) do
			p:Hide()
		end
		used[kind] = 0
	end
	local edge = colourOf(spec.edge or BT.Widgets.ACCENT)
	frame.edge:SetColorTexture(edge[1], edge[2], edge[3], 1)
	local t = setmetatable({ y = 0, edge = edge, owner = owner }, Builder)
	local ok, err = pcall(spec.build, t)
	-- kept for the tests, which open every tooltip and ask whether one broke
	T.lastError = not ok and tostring(err) or nil
	if not ok then
		BT.Util.Print("Tooltip error: " .. tostring(err))
	end
	frame:SetHeight(t.y + (t.footed and 0 or 12))
	frame.owner = owner
	-- the dock's size, whatever the screen's
	local bar = BT.Dock and BT.Dock.Frame and BT.Dock.Frame()
	local scale = ask(bar, "GetEffectiveScale", 1) / ask(UIParent, "GetEffectiveScale", 1)
	frame:SetScale(scale > 0 and scale or 1)
	-- NEXT TO WHAT IT IS ABOUT (Josh 2026-09-30, the census redesign): a
	-- card is put beside the dock, which a bar in the census window may be
	-- nowhere near; `near` puts it beside its owner, kept on the screen
	if spec.near then
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
		pcall(frame.SetClampedToScreen, frame, true)
	else
		anchor(owner)
	end
	frame.check = 0
	frame:Show()
	T.last = t
	return t
end

function T.Hide()
	if frame and frame:IsShown() then
		frame:Hide()
		frame.owner = nil
	end
end

function T.IsShown()
	return frame ~= nil and frame:IsShown()
end

-- the last one's graph, for the tests: its marks, and how many are drawn
function T.Marks()
	local kind = pools.line and "line" or "dot"
	return pools[kind] or {}, used[kind] or 0
end

-- what the last one said, for the tests: every piece of text in it, in order
function T.Texts()
	local out = {}
	for kind, list in pairs(pools) do
		if kind:find("^text:") then
			for i = 1, used[kind] or 0 do
				local fs = list[i]
				out[#out + 1] = fs:GetText()
			end
		end
	end
	return out
end

-- does the last one say `words` anywhere
-- the line that says `words`, or nil
function T.LineOf(words)
	for kind, list in pairs(pools) do
		if kind:find("^text:") then
			for i = 1, used[kind] or 0 do
				local fs = list[i]
				local s = fs:GetText()
				if type(s) == "string" and s:find(words, 1, true) then
					return fs
				end
			end
		end
	end
	return nil
end

-- the colour a line is written in, r, g, b; nil if no line says `words`
function T.ColourOf(words)
	local fs = T.LineOf(words)
	if fs and fs.GetTextColor then
		return fs:GetTextColor()
	end
	return nil
end

function T.Says(words)
	for _, s in ipairs(T.Texts()) do
		if type(s) == "string" and s:find(words, 1, true) then
			return true
		end
	end
	return false
end

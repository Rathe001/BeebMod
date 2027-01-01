-- Tooltips: the item card, drawn. The parts kept on each tooltip (M.ItemBits),
-- the tiles a unit's tooltip shares (M.UnitTiles, M.LayBand), the card itself
-- (M.WriteItem, M.WriteItemB), an item tooltip written again as one
-- (M.RebuildItem, M.ComposeItem) and the comparison's changes (M.FoldDelta).
--
-- The fifth of the module's seven files (see M.shared in Tooltips.lua).
local _, BT = ...
local CreateFrame, _, hooksecurefunc = BT.Cpu.For("Modules/Tooltips/ItemCard.lua")

local M = BT.GetModule("tooltips")

-- the locals of the files before this one (M.shared, Tooltips.lua)
local S = M.shared
local MAX_W, HEAD_MAX_W, repad, SKIN_RIM, skins = S.MAX_W, S.HEAD_MAX_W, S.repad, S.SKIN_RIM, S.skins
local unitBits, WHITE, itemQuality, isFootnote, shadowTitle = S.unitBits, S.WHITE, S.itemQuality, S.isFootnote, S.shadowTitle
local quietFooter, shownItem, itemLevel, plainLine, lineFor = S.quietFooter, S.shownItem, S.itemLevel, S.plainLine, S.lineFor
local ITEM_INK, ITEM_SUB, ITEM_HEAD, ITEM_GREEN, ITEM_MAKER = S.ITEM_INK, S.ITEM_SUB, S.ITEM_HEAD, S.ITEM_GREEN, S.ITEM_MAKER
local ITEM_QUIET, hex, warning, colourOf, isRed = S.ITEM_QUIET, S.hex, S.warning, S.colourOf, S.isRed

-- ours on each tooltip: the icon and its edge, the figures, the cells and
-- the bar, made the first time a card is written on it
local bitsOf = setmetatable({}, { __mode = "k" })

-- THE PARTS GO WITH THEIR CARD (Josh 2026-10-23: the tooltips were "showing
-- the previous hovered item instead of the current. The icon was also moved
-- to the left of the tooltip frame"; his screenshot had an epic item's icon
-- beside a Gnarlpine Defender's tooltip, outside its edge). The parts are
-- hidden when the tooltip is cleared or hides, and one time that night they
-- were not: they stayed over the next thing shown, and the icon, hung off a
-- name line that was no longer moved in to make room for it, sat outside
-- the card. So they look for themselves, each frame they are shown: while
-- the tooltip's first line is not the name their card wrote, they go.
-- true while `tip` still shows the card its parts `b` were laid for
function M.CardShown(tip, b)
	if not (b and b.name and tip and tip.NumLines and BT.Pill.Number(tip:NumLines(), 0) > 0) then
		return false
	end
	local fs = BT.UnitTip.LineOf(tip, 1)
	if not (fs and fs.GetText) or (fs.IsShown and not fs:IsShown()) then
		return false
	end
	local text = fs:GetText()
	if issecretvalue and issecretvalue(text) then
		return false
	end
	return text == b.name
end
-- how many times the parts outlived their card and were taken off by the
-- watch, not by the clear or the hide (What loaded, M.Status)
M.leftovers = 0
function M.WatchParts(holder)
	local tip = holder.tip
	if tip and not M.CardShown(tip, bitsOf[tip]) then
		M.leftovers = M.leftovers + 1
		M.HideItemBits(tip)
	elseif tip and M.IsSpared and M.IsSpared(tip) then
		-- the game's own lines are under the card's parts, the name the same
		-- (M.Spared): the card is written now, not waited for (Josh
		-- 2026-11-26: "Seeing some overlapping here")
		M.SettleSpared()
	end
end

function M.ItemBits(tip)
	local b = bitsOf[tip]
	if b then
		return b
	end
	b = {}
	b.holder = CreateFrame("Frame", nil, tip)
	-- ours: the comparison tooltip's tab is looked for among its children
	-- (restyleTab), and this is not it
	b.holder.beebs = true
	b.holder.tip = tip
	-- only while it is shown, so only while a card is up
	b.holder:SetScript("OnUpdate", M.WatchParts)
	b.holder:SetFrameStrata("TOOLTIP")
	b.holder:SetAllPoints(tip)
	b.edge = b.holder:CreateTexture(nil, "BORDER")
	b.icon = b.holder:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.edge:SetPoint("TOPLEFT", b.icon, "TOPLEFT", -1, 1)
	b.edge:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 1, -1)
	b.barBg = b.holder:CreateTexture(nil, "ARTWORK")
	b.bar = b.holder:CreateTexture(nil, "OVERLAY")
	b.bar:SetPoint("TOPLEFT", b.barBg, "TOPLEFT")
	b.bar:SetPoint("BOTTOMLEFT", b.barBg, "BOTTOMLEFT")
	-- the durability's numbers, beside the bar (M.WriteItem, the foot)
	b.worn = b.holder:CreateFontString(nil, "OVERLAY")
	b.worn:SetPoint("LEFT", b.barBg, "RIGHT", M.ITEM.BAR_GAP, 0)
	-- the two figures at the right of the name and the line under it, each a
	-- number and its label; and the facts' cells, made as they are wanted
	b.figs = {}
	for i = 1, 2 do
		b.figs[i] = { num = b.holder:CreateFontString(nil, "OVERLAY"), label = b.holder:CreateFontString(nil, "OVERLAY") }
	end
	b.cellText, b.cellLines = {}, {}
	bitsOf[tip] = b
	return b
end

-- everything of ours off `tip`
function M.HideItemBits(tip)
	local b = bitsOf[tip]
	if not b then
		return
	end
	b.wrote = nil
	b.icon:Hide()
	b.edge:Hide()
	b.barBg:Hide()
	b.bar:Hide()
	b.worn:Hide()
	for _, f in ipairs(b.figs) do
		f.num:Hide()
		f.label:Hide()
	end
	for _, t in ipairs(b.cellText) do
		t:Hide()
	end
	for _, t in ipairs(b.cellLines) do
		t:Hide()
	end
	if b.deltaRule then
		b.deltaRule:Hide()
	end
	if M.HideTilesBits then
		M.HideTilesBits(b)
	end
	b.holder:Hide()
end
BT.UnitTip.OnGone(M.HideItemBits)

-- a figure's label as it is drawn: in capitals, or as written where it
-- keeps its case
local function figLabel(f)
	return f.keepCase and f[2] or f[2]:upper()
end

-- THE PIECES EVERY CARD IS WRITTEN WITH (Josh 2026-10-17: "I'd like a
-- cohesive tooltip look across the board", then "Yes, spell and buff
-- tooltips should get the same look"). An item, a spell and a buff are
-- written alike: the name with a line under it beside the icon, two
-- figures at their right, the facts in cells, then rows, laid on `tip`
-- from its first line.
-- NO HEADINGS AND NO TILES ANY MORE (Josh 2026-10-18, picking option 1 for
-- the items: the spell card's look): the items were the last to use them.
-- (shown by us: the game sizes the tooltip to what is on it)
function M.ShowTip(tip)
	BT.UnitTip.PutSizes(tip)
	M.composing = true
	pcall(tip.Show, tip)
	M.composing = false
end
local function card(tip)
	local T, I = BT.UnitTip, M.ITEM
	local b = M.ItemBits(tip)
	M.ClearLines(tip)
	T.HideTags(tip)
	M.HideItemBits(tip)
	-- the name this card writes, once its header does (M.CardShown)
	b.name = nil
	b.holder:Show()
	-- (set together by M.ShowTip)
	T.HoldSizes(tip)
	local c = { b = b, off = 0 }
	function c.last()
		return BT.Pill.Number(tip:NumLines(), 1)
	end
	function c.spacer()
		tip:AddLine(" ")
		T.SizeLine(tip, c.last(), I.SPACER, nil, "text")
	end
	-- Facts in cells, in rows no wider than `inner`, on a line kept for
	-- them as tall as the rows; each item { shown words, plain words }
	function c.cells(items, inner)
		local rows, row, used = {}, {}, 0
		for _, it in ipairs(items) do
			local w = math.ceil(T.Measure(it[2], I.SUB, "text")) + 2 * I.CELL_PAD + 1
			-- `newRow` on an item starts a row whatever room is left
			if #row > 0 and (used + w > inner or it.newRow) then
				rows[#rows + 1] = row
				row, used = {}, 0
			end
			row[#row + 1] = { text = it[1], w = w }
			used = used + w
		end
		if #row > 0 then
			rows[#rows + 1] = row
		end
		local h = math.ceil(BT.Fonts.Size(I.SUB)) + 2 * I.CELL_PAD_Y + 1
		tip:AddLine(T.TAG_BLANK)
		T.SizeLine(tip, c.last(), lineFor(#rows * h + 1), nil, "text")
		c.cellRows = { line = c.last(), rows = rows, h = h }
	end
	function c.row(text, rgb, right, rrgb, wrap)
		rgb = rgb or ITEM_INK
		if right then
			rrgb = rrgb or rgb
			tip:AddDoubleLine(text, right, rgb[1], rgb[2], rgb[3], rrgb[1], rrgb[2], rrgb[3])
			T.SizeLine(tip, c.last(), I.ROW, "TextRight", "text")
		else
			tip:AddLine(text, rgb[1], rgb[2], rgb[3], wrap and true or nil)
		end
		T.SizeLine(tip, c.last(), I.ROW, nil, "text")
	end
	-- The name, and the line under it, beside `icon` (in an edge of `edge`).
	-- ALWAYS A SECOND LINE BESIDE THE ICON (Josh 2026-10-17: ""use" tag has
	-- overlap with the icon. Crafting reagents as well"): with only the name
	-- beside it, the next line ran under the icon, so the line is kept even
	-- with nothing to say.
	-- `figs`, where given, are a figure for the right of the name and one for
	-- the right of the line under it, each { number, label, ink, keepCase };
	-- either may be missing. The lines keep a blank at their right, as tall
	-- as the line, for the figures to be laid against (c.finish).
	-- `tags`, where there are any, are a row of tags on a third line, under
	-- the line under the name, and the icon is as tall as the three (M.ItemTags)
	function c.header(name, rgb, icon, sub, edge, figs, tags)
		b.name = name
		c.tags = (tags and #tags > 0) and tags or nil
		local size = (c.tags or c.tall) and I.ICON_TALL or I.ICON
		c.off = icon and (size + I.ICON_GAP) or 0
		local said = type(sub) == "string" and sub ~= ""
		if figs then
			tip:AddDoubleLine(name, T.TAG_BLANK, rgb[1], rgb[2], rgb[3], 1, 1, 1, false, c.off)
			T.SizeLine(tip, 1, I.NAME, nil, "name")
			T.SizeLine(tip, 1, I.NAME, "TextRight", "text")
			tip:AddDoubleLine(said and sub or " ", T.TAG_BLANK, ITEM_SUB[1], ITEM_SUB[2], ITEM_SUB[3], 1, 1, 1, false, c.off)
			T.SizeLine(tip, 2, I.SUB, nil, "text")
			T.SizeLine(tip, 2, I.SUB, "TextRight", "text")
			c.figs = figs
		else
			tip:AddLine(name, rgb[1], rgb[2], rgb[3], false, c.off)
			T.SizeLine(tip, 1, I.NAME, nil, "name")
			if said or icon or c.tags then
				tip:AddLine(said and sub or " ", ITEM_SUB[1], ITEM_SUB[2], ITEM_SUB[3], false, c.off)
				T.SizeLine(tip, 2, I.SUB, nil, "text")
			end
		end
		if c.tags then
			tip:AddLine(T.TAG_BLANK, 1, 1, 1, false, c.off)
			c.tagLine = c.last()
			T.SizeLine(tip, c.tagLine, T.TAG_LINE + 2, nil, "text")
			T.TagsOnLine(tip, c.tagLine, c.tags)
		end
		if icon then
			local fs = T.LineOf(tip, 1)
			local e = edge or rgb
			b.icon:SetTexture(icon)
			b.icon:ClearAllPoints()
			b.icon:SetPoint("TOPLEFT", fs, "TOPLEFT", -c.off, 1)
			b.icon:SetSize(size, size)
			b.edge:SetColorTexture(e[1], e[2], e[3], 0.9)
			b.icon:SetShown(fs ~= nil)
			b.edge:SetShown(fs ~= nil)
		end
	end
	-- How wide the name and the line under it need the card, each with its
	-- figure at its right (after c.header, which sets the icon's room)
	function c.needs(name, sub, figs)
		local Measure = T.Measure
		-- the tags' row, if there is one, wants its room too
		local tagsW = 0
		for i, tag in ipairs(c.tags or {}) do
			tagsW = tagsW + T.TagWidth(tag[1], tag.keepCase) + (i > 1 and T.TAG_GAP or 0)
		end
		if not figs then
			c.headNeeds = math.max(Measure(name, I.NAME, "name"), tagsW) + c.off + 24
			return c.headNeeds
		end
		local function fig(i, size)
			local f = figs[i]
			return f and (Measure(f[1], size, "text") + I.FIG_GAP + Measure(figLabel(f), I.FIG_LABEL, "name")) or 0
		end
		c.headNeeds = math.max(Measure(name, I.NAME, "name") + fig(1, I.HEADLINE),
			Measure(sub or "", I.SUB, "text") + fig(2, I.FIG_SMALL), tagsW) + c.off + 24 + 12
		return c.headNeeds
	end
	-- As wide as `needs`, never narrower than `floor`; shown, so it has a
	-- width; then the figures and cells laid by that width. Returns it.
	function c.finish(floor, needs)
		if tip.SetMinimumWidth then
			-- the rest wraps at MAX_W; the header, which cannot, up to HEAD_MAX_W
			local head = math.min(HEAD_MAX_W, c.headNeeds or 0)
			pcall(tip.SetMinimumWidth, tip, math.floor(math.max(floor, math.min(MAX_W, needs), head)))
		end
		M.ShowTip(tip)
		local inner = BT.Pill.Number(tip.GetWidth and tip:GetWidth(), floor) - I.INSET
		inner = math.max(floor - I.INSET, inner)
		-- the tall icon from the name's top to the tags' foot, where the client
		-- says where they are, within a few points of the room kept for it
		if c.tagLine and b.icon:IsShown() then
			local top, foot = T.LineOf(tip, 1), T.LineOf(tip, c.tagLine)
			local t = top and top.GetTop and BT.Pill.Number(top:GetTop(), nil)
			local f = foot and foot.GetBottom and BT.Pill.Number(foot:GetBottom(), nil)
			if t and f and t > f then
				local s = math.max(I.ICON, math.min(I.ICON_TALL + 2, math.floor(t - f + 1.5)))
				b.icon:SetSize(s, s)
			end
		end
		-- THE FIGURES, PLAIN AND RIGHT-ALIGNED (Josh 2026-10-17, picking D of
		-- the spell canvas's redesign: "Can we remove the borders from the
		-- dps/hps and per resource, and then right align those 2 lines?"): a
		-- number in its colour, its label small after it, against the right
		-- of the name's line and the rank's; the label sat on the number's foot
		local number = BT.Tip and BT.Tip.NUMBER
		for i = 1, 2 do
			local f = c.figs and c.figs[i]
			local at, g = T.LineOf(tip, i, "TextRight"), b.figs[i]
			if f and at and g then
				local size = BT.Fonts.Size(i == 1 and I.HEADLINE or I.FIG_SMALL)
				if not (number and BT.Fonts.Put(g.num, number, size, "")) then
					BT.Fonts.Set(g.num, "text", i == 1 and I.HEADLINE or I.FIG_SMALL)
				end
				BT.Fonts.Set(g.label, "name", I.FIG_LABEL)
				g.num:SetText(f[1])
				g.num:SetTextColor(f[3][1], f[3][2], f[3][3])
				g.label:SetText(figLabel(f))
				g.label:SetTextColor(ITEM_HEAD[1], ITEM_HEAD[2], ITEM_HEAD[3])
				g.label:ClearAllPoints()
				g.label:SetPoint("RIGHT", at, "RIGHT", 0, -math.floor((size - BT.Fonts.Size(I.FIG_LABEL)) / 2))
				g.num:ClearAllPoints()
				g.num:SetPoint("BOTTOMRIGHT", g.label, "BOTTOMLEFT", -I.FIG_GAP, -1)
				g.num:Show()
				g.label:Show()
			end
		end
		-- THE FACTS IN CELLS, lines between them in the rim's colour ("I like
		-- D with the borders"): each row's cells share out what is left of
		-- the width, so a row runs edge to edge
		local cr = c.cellRows
		local at = cr and T.LineOf(tip, cr.line)
		if at then
			-- ONE SCREEN PIXEL, NOT ONE UNIT (Josh 2026-10-18: "the bottom
			-- border of the first row of the grid looks like it is 2px. Can we
			-- make sure the border is a uniform 1px on all cells?"): at a scale
			-- where a unit is a little more than a pixel, a line one unit thick
			-- covered two rows of pixels wherever it landed across them. Every
			-- line is one pixel at the scale the tooltip is drawn at, as the
			-- panels' rims are (UI/Pill.lua, P.Px).
			local one = BT.Pill.Px(b.holder, 1) or 1
			local nLine, nText = 0, 0
			local function rule(x, y, w, h)
				nLine = nLine + 1
				local t = b.cellLines[nLine]
				if not t then
					t = b.holder:CreateTexture(nil, "ARTWORK")
					BT.Pill.Snap(t)
					b.cellLines[nLine] = t
				end
				t:ClearAllPoints()
				t:SetPoint("TOPLEFT", at, "TOPLEFT", x, -y)
				t:SetSize(w, h)
				t:SetColorTexture(SKIN_RIM[1], SKIN_RIM[2], SKIN_RIM[3], 0.9)
				t:Show()
			end
			for r, row in ipairs(cr.rows) do
				local y = (r - 1) * cr.h
				rule(0, y, inner, one)
				local natural = 0
				for _, cell in ipairs(row) do
					natural = natural + cell.w
				end
				local extra = math.max(0, inner - natural) / #row
				local x = 0
				for k, cell in ipairs(row) do
					local left = math.floor(x + 0.5)
					if k > 1 then
						rule(left, y, one, cr.h + one)
					end
					nText = nText + 1
					local t = b.cellText[nText]
					if not t then
						t = b.holder:CreateFontString(nil, "OVERLAY")
						b.cellText[nText] = t
					end
					BT.Fonts.Set(t, "text", I.SUB)
					t:SetText(cell.text)
					t:SetTextColor(ITEM_SUB[1], ITEM_SUB[2], ITEM_SUB[3])
					t:ClearAllPoints()
					t:SetPoint("LEFT", at, "TOPLEFT", left + 1 + I.CELL_PAD, -(y + (cr.h + 1) / 2))
					t:Show()
					x = x + cell.w + extra
				end
			end
			local tall = #cr.rows * cr.h
			rule(0, tall, inner, one)
			rule(0, 0, one, tall + one)
			rule(inner - one, 0, one, tall + one)
		end
		return inner
	end
	return c
end
M.Card = card

-- ---------------------------------------------------------------------------
-- THE ITEM CARD, DRAWN AGAIN FROM NOTHING (Josh 2026-11-16: "I would like to
-- completely redesign our tooltips from scratch... We've added quite a bit to
-- the tooltips, and the UX has become a bit bad and hard to follow... We can
-- disregard any previous rules and work related to the tooltips"; of the
-- canvas's three directions, "I like option B").
--
-- Every tooltip reads in five zones, top to bottom:
--   1. what it is     a band in its quality's colour: icon, name, kind and
--                     slot, and its item level large at the right
--   2. the answer     tiles: another addon's numbers for it (BeebMod:
--                     Upgrades' tank, healer and DPS), one row of tiles for
--                     each piece it could replace
--   3. the facts      its stats, two to a row. An Equip line that only
--                     adds stats is a stat here and not a sentence (his "ok")
--   4. the words      what it does beyond stats, and its flavour
--   5. the foot       a darker strip: how worn, how it binds, what it sells
--                     for. Other addons' lines sit over it in the quiet ink,
--                     without their own colours (his "ok")
--
-- The old card (M.WriteItem) stays under it: if this one fails part way the
-- old one is written, so a fault here costs the look and not the tooltip.
M.TILES_LOOK = true
-- NEARER THE MOCKUP (Josh 2026-11-16, of the first build beside the canvas:
-- "Looks a bit off from the mockups"): the icon as tall as the band, the
-- level and the tiles' numbers in the bold face and larger, more air
-- between the zones, and the band and the foot strip no taller than they
-- should be (both had covered the whole tooltip: M.LayBand, M.LayStrip).
-- AND AGAIN (Josh 2026-11-16, of the second build: "Better, but some font
-- sizes, border radius, and spacing still seems off", and "we arent showing
-- item tags, like soulbound, binds when equipped"): the name and the line
-- under it larger, the tiles with the toolkit's rounded corners (M.TileBack),
-- a line more between the zones, and how it binds back as a tag under what
-- it is, where the eye looks for it, and out of the foot.
M.B = { TILE_H = 40, TILE_H2 = 56, TILE_GAP = 5, TILE_PAD = 8, STAT_H = 17, GRID_H = 14, COL_GAP = 14, LEVEL = 19, BIG = 15,
	ROW = 11.5, HEAD_GAP = 14, BAND = 0.24, STRIP = 0.38, NAME = 15, SUB = 11, TILE_FILL = { 1, 1, 1, 0.055 },
	CAP = 300, CAP_WORN = 270, NAME_LEAST = 11, HEAD_GAP_BARE = 30, BOX_PAD = 5,
	-- THE FOOT, NEARER THE MOCKUP (Josh 2026-11-16: "can you adjust the
	-- spacing/padding in the footer so it looks more like the mock?"): its
	-- words a size larger, the bar a pixel thicker, and the strip with room
	-- over and under them where it had hugged them
	FOOT = 10, FOOT_UNDER = 0, STRIP_PAD = 5, BAR_H = 4, NAME_WORN = 15, FOOT_TRIM = -5, BAND_H = 60, UNDER_H = 12,
	-- a recipe's made item: its name, its picture beside it, and a tile's
	-- fill where the tile sits in the box (darker, as the box has the tiles'
	-- own fill)
	MADE_NAME = 12.5, MADE_ICON = 14, TILE_FILL_IN = { 0, 0, 0, 0.32 } }

-- A tile's back: a frame of its own with the toolkit's one shape on it (its
-- rounded corners), or a flat square where that cannot be made
function M.TileBack(b, i)
	b.tileBacks = b.tileBacks or {}
	local f = b.tileBacks[i]
	if not f then
		f = CreateFrame("Frame", nil, b.holder)
		f.beebs = true
		local ok, surface = pcall(BT.Pill.Surface, f, "BACKGROUND", 0)
		f.surface = ok and surface or nil
		if not f.surface then
			f.flat = f:CreateTexture(nil, "BACKGROUND")
			f.flat:SetAllPoints(f)
		end
		b.tileBacks[i] = f
	end
	f:ClearAllPoints()
	f:Show()
	return f
end
function M.PaintTileBack(f, fill)
	if f.surface and pcall(BT.Pill.PaintSurfaceOnce, f.surface, f, fill, { 0, 0, 0, 0 }) then
		return
	end
	if not f.flat then
		f.flat = f:CreateTexture(nil, "BACKGROUND")
		f.flat:SetAllPoints(f)
	end
	f.flat:SetColorTexture(fill[1], fill[2], fill[3], fill[4])
	f.flat:Show()
end

-- A ROW OF TILES ON A UNIT'S TOOLTIP, FOR ANOTHER MODULE (Josh 2026-11-17,
-- working down what was left of the redesign: the canvas's player has the
-- Ledger's rating, groups and duels as three tiles, and they were still
-- rows). A module asks for the row as it writes its part of the tooltip;
-- the tiles are laid once every module has had its turn and the tooltip
-- has its width (the hook at order 99, with M.UnitLookEnd).
--   tiles = { { value = "4 / 5", label = "Rating", rgb = nil }, ... }
-- Returns the line kept for them, or nil where the look is off or the
-- tooltip has no pieces of ours (then the module writes its rows).
M.UNIT_TILES_INSET = 10
function M.UnitTiles(tip, tiles)
	local u = tip and unitBits[tip]
	if not (M.TILES_LOOK and u and type(tiles) == "table" and #tiles > 0 and tip.AddLine and BT.Enabled("tooltips")) then
		return nil
	end
	local T = BT.UnitTip
	tip:AddLine(T.TAG_BLANK)
	local line = BT.Pill.Number(tip:NumLines(), 1)
	T.SizeLine(tip, line, lineFor(M.B.TILE_H), nil, "text")
	u.tiles = { line = line, list = tiles }
	return line
end
function M.LayUnitTiles(tip)
	local u = tip and unitBits[tip]
	local set = u and u.tiles
	if not set then
		return 0
	end
	local T, B, I = BT.UnitTip, M.B, M.ITEM
	local at = T.LineOf(tip, set.line)
	if not at then
		return 0
	end
	local left = BT.Pill.Number(at.GetLeft and at:GetLeft(), nil)
	local right = BT.Pill.Number(tip.GetRight and tip:GetRight(), nil)
	local inner = (left and right and right - left > 60) and (right - left - M.UNIT_TILES_INSET) or 180
	u.tb = u.tb or { holder = tip }
	local n = #set.list
	local w = (inner - B.TILE_GAP * (n - 1)) / n
	for i, t in ipairs(set.list) do
		local bg = M.TileBack(u.tb, i)
		bg:SetPoint("TOPLEFT", at, "TOPLEFT", math.floor((i - 1) * (w + B.TILE_GAP) + 0.5), 0)
		bg:SetSize(math.floor(w), B.TILE_H - 2)
		M.PaintTileBack(bg, B.TILE_FILL)
		bg.num = bg.num or bg:CreateFontString(nil, "OVERLAY")
		bg.cap = bg.cap or bg:CreateFontString(nil, "OVERLAY")
		local ink = t.rgb or ITEM_INK
		BT.Fonts.Set(bg.num, "name", B.BIG)
		bg.num:SetText(tostring(t.value or ""))
		bg.num:SetTextColor(ink[1], ink[2], ink[3])
		bg.num:ClearAllPoints()
		bg.num:SetPoint("TOP", bg, "TOP", 0, -7)
		BT.Fonts.Set(bg.cap, "name", I.FIG_LABEL)
		bg.cap:SetText(tostring(t.label or ""):upper())
		bg.cap:SetTextColor(ITEM_HEAD[1], ITEM_HEAD[2], ITEM_HEAD[3])
		bg.cap:ClearAllPoints()
		bg.cap:SetPoint("TOP", bg.num, "BOTTOM", 0, -3)
	end
	for i = n + 1, #(u.tb.tileBacks or {}) do
		u.tb.tileBacks[i]:Hide()
	end
	return n
end

-- THE BAND AND THE STRIP, EACH A HEIGHT AND NOT THREE ANCHORS. They were
-- pinned to the tooltip's top left, its right middle and a line's bottom,
-- which is one anchor too many: the client made each as tall as the whole
-- tooltip, and the card came out one flat tint. Now each hangs from two
-- corners and is given the height measured between them.
-- THE SAME SPACE UNDER THE TAGS ON EVERY CARD (Josh 2026-11-16, of two cards
-- side by side: "The item tags don't have consistent spacing under them").
-- The band ended a fixed distance under the icon. The icon is at most 42
-- tall, and a name at full size with the line under it and the tags is
-- taller than that, so on such a card the tags ran to the band's edge, while
-- a card whose long name was set smaller had room to spare. The band now
-- ends the same distance under whichever is lower, the icon or `foot2` (the
-- tags' line).
function M.LayBand(tip, b, q, foot, foot2)
	if not tip.CreateTexture then
		return
	end
	b.band = b.band or tip:CreateTexture(nil, "BORDER")
	local top = BT.Pill.Number(tip.GetTop and tip:GetTop(), nil)
	local low = foot and BT.Pill.Number(foot.GetBottom and foot:GetBottom(), nil)
	local low2 = foot2 and BT.Pill.Number(foot2.GetBottom and foot2:GetBottom(), nil)
	if low and low2 then
		low = math.min(low, low2)
	else
		low = low or low2
	end
	-- ONE HEIGHT, MEASURED FROM NOTHING (Josh 2026-11-16, a third time of
	-- three cards side by side: "Headers still don't have a consistent
	-- height"). The band's height was worked out on each card from where its
	-- icon and its tags had come to rest, and the icon's own size from where
	-- its lines had (c.finish), each rounded to a pixel: a card could come
	-- out a pixel or two off its neighbour. The band is M.B.BAND_H tall on
	-- every card now, with tags or without, and the icon one size.
	local h = M.B.BAND_H or ((top and low and top > low) and (top - low + 7) or (M.ITEM.ICON_TALL + 14))
	b.band:ClearAllPoints()
	b.band:SetPoint("TOPLEFT", tip, "TOPLEFT", 1, -1)
	b.band:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -1, -1)
	b.band:SetHeight(h)
	b.band:SetColorTexture(q[1], q[2], q[3], M.B.BAND)
	b.band:Show()
end
-- from just above `from` down to the tooltip's foot, or to just above `till`
function M.LayStrip(tip, b, from, till)
	if not (tip.CreateTexture and from) then
		return
	end
	b.strip = b.strip or tip:CreateTexture(nil, "BORDER")
	b.stripFrom = from
	local foot = BT.Pill.Number(tip.GetBottom and tip:GetBottom(), nil)
	local top = BT.Pill.Number(from.GetTop and from:GetTop(), nil)
	local stop = till and BT.Pill.Number(till.GetTop and till:GetTop(), nil)
	if not (foot and top and top > foot) then
		b.strip:Hide()
		return
	end
	local low = stop and (stop + 5 - foot) or 1
	b.strip:ClearAllPoints()
	b.strip:SetPoint("BOTTOMLEFT", tip, "BOTTOMLEFT", 1, low)
	b.strip:SetPoint("BOTTOMRIGHT", tip, "BOTTOMRIGHT", -1, low)
	b.strip:SetHeight(math.max(1, top + M.B.STRIP_PAD - foot - low))
	b.strip:SetColorTexture(0, 0, 0, M.B.STRIP)
	b.strip:Show()
end

-- a texture or some words of the card's own, handed out again each time
local function bTex(b)
	b.nTex = (b.nTex or 0) + 1
	b.bTex = b.bTex or {}
	local t = b.bTex[b.nTex]
	if not t then
		t = b.holder:CreateTexture(nil, "ARTWORK")
		if BT.Pill and BT.Pill.Snap then
			BT.Pill.Snap(t)
		end
		b.bTex[b.nTex] = t
	end
	t:ClearAllPoints()
	t:Show()
	return t
end
local function bSay(b, text, rgb, size, number, role)
	b.nFs = (b.nFs or 0) + 1
	b.bFs = b.bFs or {}
	local fs = b.bFs[b.nFs]
	if not fs then
		fs = b.holder:CreateFontString(nil, "OVERLAY")
		b.bFs[b.nFs] = fs
	end
	local face = number and BT.Tip and BT.Tip.NUMBER
	if not (face and BT.Fonts.Put(fs, face, BT.Fonts.Size(size), "")) then
		BT.Fonts.Set(fs, role or "text", size)
	end
	fs:SetText(text)
	fs:SetTextColor(rgb[1], rgb[2], rgb[3])
	fs:ClearAllPoints()
	fs:Show()
	return fs
end
-- all of them off (M.HideItemBits)
function M.HideTilesBits(b)
	for _, t in ipairs(b.bTex or {}) do
		t:Hide()
	end
	for _, fs in ipairs(b.bFs or {}) do
		fs:Hide()
	end
	b.nTex, b.nFs = 0, 0
	for _, f in ipairs(b.tileBacks or {}) do
		f:Hide()
	end
	b.nBack = 0
	if b.band then
		b.band:Hide()
	end
	if b.strip then
		b.strip:Hide()
	end
end

local UP_INK, DOWN_INK = { 0.44, 0.86, 0.55 }, { 1, 0.54, 0.40 }

-- Writes `item` on `tip` in the new look. Returns true.
M.VENDOR_POUCH = "|TInterface\\GossipFrame\\VendorGossipIcon:11:11:0:0|t "
function M.WriteItemB(tip, item, icon, level)
	local T, I, B = BT.UnitTip, M.ITEM, M.B
	local c = card(tip)
	local b = c.b
	M.HideTilesBits(b)
	local spacer, row = c.spacer, c.row
	local q = item.quality or ITEM_INK
	level = level or item.level
	-- A RECIPE'S LARGE NUMBER IS THE SKILL IT NEEDS (the recipe mockup,
	-- 2026-11-17), with the profession's name under it
	local recipe = item.recipe
	local levelLabel = "ITEM LEVEL"
	local recipeTag, hasProfession = nil, false
	if recipe then
		-- ("SKILL", not the profession's name: Josh's screenshots of
		-- 2026-11-17 had "LEATHERWORKING" under the number, wide enough to
		-- cut the name beside it to "Pattern: Pilferer'...". The line under
		-- the name says the profession.)
		level, levelLabel = recipe.skill, "SKILL"
		recipeTag, hasProfession = M.RecipeState(recipe)
	end

	-- 1. WHAT IT IS
	-- NO RED WORDS ON THE BAND (Josh 2026-11-17, Knight's Lance with "Polearm
	-- - Two-Hand" in red on an uncommon item's green band: "Red text on green
	-- background is difficult to read"). A kind you cannot use was written
	-- in the game's red, which reads on a plain tooltip and not on a band of
	-- a quality's colour. The CAN'T USE tag beside it says the same on a
	-- dark fill of its own, so the words keep the line's quiet colour.
	local sub = {}
	for _, part in ipairs({ item.kind, item.slot }) do
		if part then
			sub[#sub + 1] = part
		end
	end
	if #sub == 0 then
		for _, words in ipairs(item.class or {}) do
			sub[#sub + 1] = words
		end
	end
	sub = table.concat(sub, " · ")
	if recipe and recipe.profession then
		sub = recipe.profession .. " recipe"
	end
	-- (a spell's card says its own: M.WriteSpellB)
	if type(item.subText) == "string" then
		sub = item.subText
	end
	-- (an empty list of figures keeps a blank at the right of both lines,
	-- for the level to be laid against)
	-- NO WIDER THAN ITS CAP, WHATEVER IT IS CALLED (Josh's screenshots,
	-- 2026-11-16: "Seeing an overlap here", then "Still seeing overlap").
	-- Hovering a two-hander puts three cards side by side. At 320 each they
	-- were 938 wide in the 880 left of his bags; the game holds the first at
	-- the screen's edge and it lies under the next. The game's own three were
	-- about 250 each. So a card for a worn piece is capped at B.CAP_WORN and
	-- the hovered one at B.CAP, and the name is made to fit the room left
	-- beside the icon and the level: set smaller, down to B.NAME_LEAST, and
	-- cut short with three dots if it still will not go.
	local cap = item.comparing and B.CAP_WORN or B.CAP
	local off = icon and (I.ICON_TALL + I.ICON_GAP) or 0
	-- ONE SIZE FOR A NAME, AND CUT ONLY WHEN IT TRULY DOES NOT FIT (Josh
	-- 2026-11-16, of three cards side by side: "Truncating and resizing seems
	-- to be off on the headers"). A long name was set smaller, down to 11,
	-- and then cut, by a guess at the room that was some 30 pixels short. So
	-- "Battleforge Shield..." was small and cut with space to spare, while
	-- "Searing Blade" beside it was large. Now every hovered card's name is
	-- B.NAME and every worn card's B.NAME_WORN, nothing is set smaller, and
	-- the room is what is really left: the card, less its padding, the icon,
	-- and the level's own width.
	-- (THE SAME SIZE ON BOTH, Josh 2026-11-16: "Title resizing is pushing the
	-- content down, so the headers are different heights". A worn card's name
	-- was 13.5 and a hovered one's 15, so the hovered header was taller. Both
	-- are 15 now, and the worn cards a little wider for it.)
	local size = item.comparing and B.NAME_WORN or B.NAME
	local levelWide = 0
	if level then
		levelWide = math.max(T.Measure(tostring(level), B.LEVEL, "name"), T.Measure(levelLabel, I.FIG_LABEL, "name")) + 10
	end
	local room = cap - I.INSET - off - levelWide
	local shown = item.name
	-- A NAME IS NEVER CUT (Josh 2026-11-17, "Archmage Antonidas: The U...":
	-- "We can't truncate since there is no way to see the full title. We can
	-- adjust the font size, but if we do that it should not change the space
	-- the title takes up. The header should always be the same height").
	-- A name too long for its room is set smaller, half a point at a time,
	-- down to B.NAME_LEAST. If it is still too long the card is made wider
	-- than its cap, as wide as the name needs. What the smaller name gives
	-- up in height is put back (`drop`, below), so the icon, the line under
	-- the name, the tags and everything after them stay where they are on
	-- any other card.
	local full = size
	while size > B.NAME_LEAST and T.Measure(shown, size, "name") > room do
		size = math.max(B.NAME_LEAST, size - 0.5)
	end
	local lost = math.max(0, BT.Fonts.Size(full) - BT.Fonts.Size(size))
	local drop = lost / 2
	-- how it binds, whether it is unique, and "Can't use", as tags on a third
	-- line beside the icon (M.ItemTags)
	c.tall = true
	local tags = M.ItemTags(item, tip)
	if recipeTag then
		table.insert(tags, 1, recipeTag)
	end
	-- (in the band's own tag colours, which read on any quality's band:
	-- T.TAG.bandwarn and the rest, Core/Tooltip.lua)
	for _, tag in ipairs(tags) do
		if T.TAG["band" .. tostring(tag[2])] then
			tag[2] = "band" .. tag[2]
		end
	end
	c.header(shown, q, icon, sub, item.edgeRgb, {}, tags)
	T.SizeLine(tip, 1, size, nil, "name")
	T.SizeLine(tip, 2, B.SUB, nil, "text")
	if lost > 0 then
		-- THE SMALLER NAME IN THE SAME ROOM: the blank at its right is as
		-- small, so the line is no taller than the name. The name sits half
		-- of what it lost lower, in the middle of its old room. The line
		-- under it sits the other half lower, where it always is. The icon
		-- hangs off the name, so it is lifted back by as much.
		T.SizeLine(tip, 1, size, "TextRight", "text")
		T.Indent(tip, 1, 0, nil, -drop)
		T.Indent(tip, 2, 0, nil, -drop)
		local l1 = T.LineOf(tip, 1)
		if icon and l1 and b.icon.ClearAllPoints then
			b.icon:ClearAllPoints()
			b.icon:SetPoint("TOPLEFT", l1, "TOPLEFT", -c.off, 1 + drop)
		end
	end
	local floor = math.min(I.MIN_W, cap)
	-- (no wider than the cap for anything but the name itself, at the size
	-- it was given: that much is needed whatever the cap)
	local needs = math.max(math.min(cap, c.needs(shown, sub, {}) + levelWide),
		T.Measure(shown, size, "name") + off + levelWide + I.INSET + 2)
	c.headNeeds = needs

	-- the rest of the icon's height, the band's foot and some air
	-- (Josh's Strong Fishing Pole, 2026-11-16: "Spacing seems off here". With
	-- no tags there are two lines beside a 40 pixel icon, not three, so the
	-- band ran down to the tiles' top edge. The gap is larger then.)
	-- (and what a smaller name lost, so the card is as tall as any other;
	-- the line after this one is lifted by as much, further down)
	tip:AddLine(" ")
	T.SizeLine(tip, c.last(), lineFor((c.tagLine and B.HEAD_GAP or B.HEAD_GAP_BARE) + lost), nil, "text")
	-- (the last line of the head: a card with nothing written after it has
	-- no body, see ROOM BEFORE THE FOOT below)
	local headEnd = c.last()

	local laid = {}
	local function keep(h, what)
		tip:AddLine(T.TAG_BLANK)
		T.SizeLine(tip, c.last(), lineFor(h), nil, "text")
		what.line, what.h = c.last(), h
		laid[#laid + 1] = what
	end
	local function heading(words)
		row(tostring(words):upper(), ITEM_HEAD)
		T.SizeLine(tip, c.last(), I.FIG_LABEL + 0.5, nil, "name")
	end

	-- 2. THE ANSWER
	-- the facts of an item, as the game lists them (see 3 AND 4 below); a
	-- recipe's made item is listed by it too
	local function facts(item)
	if item.damage then
		local school = item.school and (" " .. item.school) or ""
		row(("%s%s Damage"):format(item.damage, school), ITEM_INK, item.speed and ("Speed " .. item.speed) or nil, ITEM_INK)
	elseif item.speed then
		row("Speed " .. item.speed, ITEM_INK)
	end
	if item.dps then
		row(("(%s damage per second)"):format(tostring(item.dps)), ITEM_INK)
	end
	if item.armor then
		row(("%s Armor"):format(tostring(item.armor)), ITEM_INK)
	end
	if item.block then
		row(("%s Block"):format(tostring(item.block)), ITEM_INK)
	end
	for _, x in ipairs(item.extraDamage) do
		row(x.text, x.rgb or ITEM_INK)
	end
	for _, st in ipairs(item.stats) do
		row(st.text, ITEM_INK)
	end
	for _, e in ipairs(item.effects) do
		row(e.line or e.text, e.rgb or ITEM_GREEN, nil, nil, true)
	end
	end
	local more = item.more or {}
	-- `inBox`: the tiles sit in a recipe's box, and take the darker fill
	local function tilesOf(more, inBox)
	for _, group in ipairs(type(more.tiles) == "table" and more.tiles or {}) do
		if type(group) == "table" and #group > 0 then
			if type(group.head) == "string" then
				heading(group.head)
			end
			-- ROOM FOR THE WORDS UNDER THE TILES (2026-12-11, when Shift's
			-- lines became as long as "effective health -12.3%"): the card
			-- is as wide as the widest tile and its lines need, for every
			-- tile in the row, up to its cap
			local wide = 0
			for _, t in ipairs(group) do
				if type(t) == "table" then
					wide = math.max(wide, T.Measure(tostring(t.label or ""):upper(), I.FIG_LABEL, "name"),
						T.Measure(tostring(t.value or ""), B.BIG, "name"))
					for _, part in ipairs(type(t.parts) == "table" and t.parts or {}) do
						wide = math.max(wide, T.Measure(tostring(part[1]) .. " " .. tostring(part[2]), I.FOOT, "text") - B.TILE_PAD)
					end
				end
			end
			needs = math.max(needs, (wide + B.TILE_PAD) * #group + B.TILE_GAP * (#group - 1) + I.INSET)
			-- (2026-11-16, later: a tile is now the role's one number, and
			-- with Shift held its parts are listed under it, a line each)
			local under = 0
			for _, t in ipairs(group) do
				if type(t) == "table" then
					under = math.max(under, type(t.parts) == "table" and #t.parts or (t.second and 1 or 0))
				end
			end
			-- THE SECOND FIGURE UNDER ITS TILE, OUTSIDE IT (Josh 2026-11-16,
			-- of a row where only the tank's tile had "threat +34.4%" in it:
			-- "Can we leave tank, healer, and dps in the boxes by themselves?
			-- The sub-stats (threat, etc) could be a line under it, outside of
			-- the boxes. This way we won't have a lot of empty space in the
			-- boxes"). One second figure made all three tiles tall. Every tile
			-- is B.TILE_H now, and the second figures are a line of small
			-- print under the row, each centred under its own tile.
			keep(B.TILE_H, { kind = "tiles", tiles = group, inBox = inBox })
			for k = 1, under do
				keep(B.UNDER_H, { kind = "under", tiles = group, nth = k })
			end
			spacer()
		end
	end
	end

	-- A RECIPE: WHAT IT MAKES, IN A BOX OF ITS OWN, THEN ITS MATERIALS (Josh
	-- 2026-11-17, of the mockup: "Looks great. Proceed."). The made item's
	-- name in its quality's colour with its picture and level, what it is,
	-- the three role numbers for it against what you wear (other modules'
	-- tiles, asked for the made item in M.RebuildItem), then its facts as
	-- any item's. The materials say how many you carry of how many it needs
	-- where the profession is yours, and the amounts alone where it is not.
	local boxes = {}
	if recipe then
		local made = recipe.made
		local from = nil
		heading("Makes")
		from = c.last()
		local mq = made.quality or ITEM_INK
		local picture = M.ItemIcon(recipe.id)
		local name = (picture and ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t "):format(tostring(picture), B.MADE_ICON, B.MADE_ICON) or "")
			.. tostring(made.name)
		row(name, mq, recipe.madeLevel and ("ilvl " .. tostring(recipe.madeLevel)) or nil, ITEM_SUB)
		T.SizeLine(tip, c.last(), B.MADE_NAME, nil, "name")
		T.SizeLine(tip, c.last(), I.FOOT, "TextRight", "text")
		local what = {}
		for _, part in ipairs({ { made.slot, made.slotRgb }, { made.kind, made.kindRgb } }) do
			if part[1] then
				what[#what + 1] = isRed(part[2]) and hex(part[2], part[1]) or part[1]
			end
		end
		if #what == 0 then
			for _, words in ipairs(M.ItemClass(recipe.id) or {}) do
				what[#what + 1] = words
			end
		end
		if made.bind then
			what[#what + 1] = made.bind
		end
		if #what > 0 then
			row(table.concat(what, " · "), ITEM_SUB)
			T.SizeLine(tip, c.last(), B.SUB, nil, "text")
		end
		spacer()
		tilesOf(made.more or {}, true)
		-- (the level it asks, always: the game's red where you fall short)
		if made.require then
			row(M.Bare(made.require.text), warning(made.require.rgb) or ITEM_SUB, nil, nil, true)
		end
		facts(made)
		for _, r in ipairs(made.rest) do
			-- (a requirement you meet is not said, as on any card)
			if not (M.Bare(r.text):find("^Requires ") ~= nil and not isRed(r.rgb)) then
				row(M.Bare(r.text), isRed(r.rgb) and r.rgb or ITEM_SUB, r.right and M.Bare(r.right) or nil, ITEM_SUB, r.wrap)
			end
		end
		boxes[#boxes + 1] = { from = from, to = c.last() }
		spacer()
		spacer()
		spacer()
		if #recipe.materials > 0 then
			heading("Materials")
			for _, m in ipairs(recipe.materials) do
				local carried = hasProfession and M.Carried(m[1]) or nil
				if carried then
					row(m[1], ITEM_INK, ("%d / %d"):format(carried, m[2]), carried >= m[2] and UP_INK or DOWN_INK)
				else
					row(m[1], ITEM_INK, tostring(m[2]), ITEM_SUB)
				end
			end
			spacer()
		end
	end
	tilesOf(more)
	for _, grid in ipairs(type(more.grids) == "table" and more.grids or {}) do
		if type(grid) == "table" and type(grid.rows) == "table" and #grid.rows > 0 then
			if type(grid.head) == "string" then
				heading(grid.head)
			end
			keep(#grid.rows * B.GRID_H + 2, { kind = "grid", rows = grid.rows })
			spacer()
		end
	end
	-- what it asks of you, in the warning's colour where you fall short
	-- THE LEVEL, ALWAYS (Josh 2026-11-21, on a player's "would it be possible
	-- not hide the level requirements of gear": "Maybe we should always show
	-- it?"). It was said only where you fell short, since his Death Speaker
	-- Scepter read "Requires Level 28" to a level 28. A player buying for an
	-- alt or selling at auction needs it too. Quiet where you meet it.
	if item.require then
		row(M.Bare(item.require.text), warning(item.require.rgb) or ITEM_SUB, nil, nil, true)
		spacer()
	end

	-- 3 AND 4. THE FACTS AND THE WORDS, AS THE GAME LISTS THEM (Josh
	-- 2026-11-16, beside a screenshot of the game's own tooltips: "I'm not a
	-- fan of the stats being in 2 columns. Can we make that part look more
	-- like the default tooltip?"). One to a line, in the game's order and the
	-- game's words: damage with speed at its right, damage per second, armor,
	-- block, the stats in white, then each effect as its sentence in the
	-- game's green. This takes back two things the mockup had: stats as a
	-- number and a word two to a row, and Equip lines that only add stats
	-- turned into stat rows. (The code for both was taken out 2026-11-18.)
	facts(item)
	-- rows of its own, as they come (a spell's requirements and what it
	-- does: M.WriteSpellB)
	for _, r in ipairs(item.rows or {}) do
		if r.gap then
			spacer()
		end
		row(r.text, r.rgb or ITEM_INK, r.right, r.rrgb, r.wrap)
		if r.small then
			T.SizeLine(tip, c.last(), I.QUIET, nil, "text")
		end
	end
	-- THE SET IT BELONGS TO, IN A BOX OF ITS OWN (M.ReadItem): the set's
	-- name with how many you wear at its right, its pieces (the ones you
	-- wear bright, the rest quiet), then each bonus, green once it counts
	if item.set then
		local set = item.set
		spacer()
		spacer()
		row(set.name, { 1, 0.82, 0 }, ("%d / %d"):format(set.have or 0, set.need or 0), ITEM_SUB)
		local from = c.last()
		T.SizeLine(tip, c.last(), I.FOOT, "TextRight", "text")
		for _, piece in ipairs(set.pieces) do
			row("  " .. piece.text, piece.worn and ITEM_INK or ITEM_SUB)
			T.SizeLine(tip, c.last(), I.FOOT, nil, "text")
		end
		for _, bonus in ipairs(set.bonuses) do
			row(bonus.text, bonus.active and ITEM_GREEN or ITEM_SUB, nil, nil, true)
			T.SizeLine(tip, c.last(), I.FOOT, nil, "text")
		end
		boxes[#boxes + 1] = { from = from, to = c.last() }
		spacer()
	end
	if item.flavour then
		-- EVEN ROOM OVER AND UNDER IT (Josh 2026-11-17, a book whose card is
		-- its head, its quote and the other addons' box: "less padding on the
		-- rp quote. It is also slightly off from being vertically centered").
		-- The line before it parts it from the facts above. Where it is the
		-- first thing under the head, the head's own gap is that room, and
		-- the line made the room over the quote larger than the room under.
		if c.last() > headEnd then
			spacer()
		end
		local f = item.flavourRgb or { 1, 0.82, 0 }
		tip:AddLine(item.flavour, f[1], f[2], f[3], true)
		T.SizeLine(tip, c.last(), I.FLAVOUR, nil, "quote")
	end

	-- 5. OTHER ADDONS' LINES, THEN THE FOOT (Josh 2026-11-16: "Any way we can
	-- have our durability and vendor value on the footer bar, and the other
	-- addon info in a new container above that?"). The strip had started at
	-- the first of the other addons' rows, so the foot read as theirs as much
	-- as ours. Their rows now sit in a box of their own, in the tiles' fill,
	-- and the strip is the durability and the price alone.
	-- ROOM BEFORE THE FOOT ONLY WHERE THERE IS ONE (Josh 2026-11-17, of
	-- Hammer of Justice's card, which has no foot: "now we have too much
	-- blank space at the bottom"). Two blank lines were always added here,
	-- to part the facts from the other addons' rows and the foot. A spell's
	-- card has neither, and the two lines were left under its last words.
	-- NOR WHERE NOTHING IS ABOVE IT (Josh 2026-11-17, Copper Ore, whose card
	-- is its head and then other lines: "Can we collapse the gap ... if there
	-- is nothing to put there?"). An item with no facts, tiles or words had
	-- the head's gap and then these two lines, with nothing between them.
	if c.last() > headEnd
		and (#item.rest > 0 or item.durability or item.price or item.footText or item.maker or #item.notes > 0) then
		spacer()
		spacer()
	end
	local stripFrom = nil
	local boxFrom, boxTo = nil, nil
	if #item.rest > 0 then
		for _, r in ipairs(item.rest) do
			-- (another addon's "Vendor" price is the foot's own price again)
			-- (nor is a requirement you meet, such as "Requires Fishing (10)":
			-- one you fall short of is red and is kept)
			local met = M.Bare(r.text):find("^Requires ") ~= nil and not isRed(r.rgb)
			if not met and not (item.price and M.Bare(r.text) == "Vendor") then
				row(M.Bare(r.text), ITEM_SUB, r.right and M.Bare(r.right) or nil, ITEM_SUB, r.wrap)
				T.SizeLine(tip, c.last(), I.FOOT, nil, "text")
				if r.right then
					T.SizeLine(tip, c.last(), I.FOOT, "TextRight", "text")
				end
				boxFrom = boxFrom or c.last()
				boxTo = c.last()
			end
		end
		-- ROOM UNDER THE BOX ONLY WHERE THE FOOT FOLLOWS (Josh 2026-11-17, the
		-- same book, which has no price: "Footer can be collapsed since there
		-- is no content"). These lines part the box from the foot's strip.
		-- With no foot they were an empty strip's worth of room at the bottom.
		if boxFrom and (item.durability or item.price or item.footText or item.maker or #item.notes > 0) then
			spacer()
			spacer()
			spacer()
		end
	end
	local d = item.durability
	local hasBar = d ~= nil and d.most ~= nil and d.most > 0
	local right = {}
	if item.price then
		right[#right + 1] = M.Coins(item.price)
	end
	local footLine = nil
	if d or #right > 0 or item.footText then
		local worn = item.footText or " "
		if d then
			worn = hasBar and T.TAG_BLANK or d.text
		end
		-- THE VENDOR'S POUCH BEFORE THE PRICE (Josh 2026-11-17, Tin Ore with an
		-- auction price in the box above and the vendor's in the foot: "Can
		-- we add the vendor icon (pouch) before the vendor price on item
		-- tooltips?"). The picture the game puts over a vendor's head, so the
		-- foot's coins read as what a vendor pays.
		local pouch = item.price and M.VENDOR_POUCH or ""
		tip:AddDoubleLine(worn, #right > 0 and (pouch .. table.concat(right, " · ")) or " ", ITEM_SUB[1], ITEM_SUB[2], ITEM_SUB[3],
			ITEM_SUB[1], ITEM_SUB[2], ITEM_SUB[3])
		footLine = c.last()
		T.SizeLine(tip, footLine, B.FOOT, nil, "text")
		T.SizeLine(tip, footLine, B.FOOT, "TextRight", "text")
		stripFrom = stripFrom or footLine
		if item.footText then
			needs = math.max(needs, T.Measure(M.Bare(item.footText), B.FOOT, "text") + I.INSET + 4)
		end
		needs = math.max(needs, (hasBar and (I.BAR_W + I.BAR_GAP + T.Measure(d.text, B.FOOT, "text")) or 0)
			+ T.Measure(table.concat(right, " · "), B.FOOT, "text") + 24 + I.INSET + (item.price and 14 or 0))
	end
	if item.maker then
		tip:AddLine(("Made by %s"):format(item.maker), ITEM_MAKER[1], ITEM_MAKER[2], ITEM_MAKER[3])
		T.SizeLine(tip, c.last(), I.MAKER, nil, "text")
		stripFrom = stripFrom or c.last()
	end
	for _, note in ipairs(item.notes) do
		tip:AddLine(note)
	end
	-- NO LINE UNDER THE FOOT (Josh 2026-11-16: "Footer is too tall. Text should
	-- be vertically centered, and there should be a good bit less top and
	-- bottom padding"). A blank line was added under it for room, and the
	-- smallest line the tooltip makes is far taller than the 3 asked for. The
	-- tooltip's own padding is the room under the words, and the strip starts
	-- about as far above them (B.STRIP_PAD).
	if stripFrom and B.FOOT_UNDER > 0 then
		tip:AddLine(" ")
		T.SizeLine(tip, c.last(), B.FOOT_UNDER, nil, "text")
	end

	-- (a smaller name: the head's gap was made taller by what the name lost,
	-- to keep the card's height, and the body starts where it always does)
	if lost > 0 and c.last() > headEnd then
		T.Indent(tip, headEnd + 1, 0, nil, lost)
	end
	-- LESS UNDER THE FOOT (Josh 2026-11-16: "Need less padding on the bottom
	-- of the footer"). The room under the foot's words is the tooltip's own
	-- lower padding, which the card does not draw. So where there is a foot,
	-- the tooltip is asked for B.FOOT_TRIM less of it.
	-- (BEFORE IT IS SIZED, 2027-01-01: asked for after, the tooltip had to be
	-- sized a second time for the strip to be measured against its edge)
	if skins[tip] and M.Repad then
		skins[tip].extraBottom = stripFrom and B.FOOT_TRIM or nil
		M.Repad(tip, skins[tip], true)
	end
	local inner = c.finish(floor, math.max(math.min(cap, needs), c.headNeeds or 0))
	local one = BT.Pill.Px(b.holder, 1) or 1

	-- the band behind the name and the line under it, in the quality's colour
	local l1, l2 = T.LineOf(tip, 1), T.LineOf(tip, 2)
	if icon and b.icon:IsShown() then
		b.icon:SetSize(I.ICON_TALL, I.ICON_TALL)
	end
	if l1 and l2 then
		M.LayBand(tip, b, item.bandRgb or q, (icon and b.icon:IsShown()) and b.icon or l2, c.tagLine and T.LineOf(tip, c.tagLine) or l2)
	end
	-- its level, large, with its two words under it
	local r1, r2 = T.LineOf(tip, 1, "TextRight"), T.LineOf(tip, 2, "TextRight")
	if level and r1 and r2 then
		local num = bSay(b, tostring(level), ITEM_INK, B.LEVEL, false, "name")
		num:SetPoint("TOPRIGHT", r1, "TOPRIGHT", 0, 2 + drop)
		local cap = bSay(b, levelLabel, ITEM_HEAD, I.FIG_LABEL, false, "name")
		cap:SetPoint("TOPRIGHT", num, "BOTTOMRIGHT", 0, -3)
	end

	for _, L in ipairs(laid) do
		local at = T.LineOf(tip, L.line)
		if at and L.kind == "tiles" then
			local n = #L.tiles
			local w = (inner - B.TILE_GAP * (n - 1)) / n
			for i, t in ipairs(L.tiles) do
				local x = math.floor((i - 1) * (w + B.TILE_GAP) + 0.5)
				b.nBack = (b.nBack or 0) + 1
				local bg = M.TileBack(b, b.nBack)
				bg:SetPoint("TOPLEFT", at, "TOPLEFT", x, 0)
				bg:SetSize(math.floor(w), L.h - 2)
				M.PaintTileBack(bg, L.inBox and B.TILE_FILL_IN or B.TILE_FILL)
				-- (over the box it sits in: these frames are made once and used
				-- again, so the level is set each time)
				if bg.SetFrameLevel and b.holder.GetFrameLevel then
					pcall(bg.SetFrameLevel, bg, (b.holder:GetFrameLevel() or 0) + (L.inBox and 2 or 1))
				end
				local num = bSay(b, tostring(t.value or ""), t.rgb or ITEM_INK, B.BIG, false, "name")
				num:SetPoint("TOP", bg, "TOP", 0, -7)
				local cap = bSay(b, tostring(t.label or ""):upper(), ITEM_HEAD, I.FIG_LABEL, false, "name")
				cap:SetPoint("TOP", num, "BOTTOM", 0, -3)
			end
		elseif at and L.kind == "under" then
			local n = #L.tiles
			local w = (inner - B.TILE_GAP * (n - 1)) / n
			for i, t in ipairs(L.tiles) do
				local part = type(t.parts) == "table" and t.parts[L.nth] or (L.nth == 1 and t.second) or nil
				if type(part) == "table" then
					local x = math.floor((i - 1) * (w + B.TILE_GAP) + w / 2 + 0.5)
					local second = bSay(b, tostring(part[1]) .. " " .. hex(part[3] or ITEM_INK, tostring(part[2])),
						ITEM_SUB, I.FOOT)
					second:SetPoint("TOP", at, "TOPLEFT", x, 0)
				end
			end
		elseif at and L.kind == "grid" then
			local first = inner * 0.4
			local w = (inner - first) / 3
			for r, cells in ipairs(L.rows) do
				local y = (r - 1) * B.GRID_H
				local label = bSay(b, tostring(cells[1] or ""), ITEM_SUB, I.FOOT + 0.5)
				label:SetPoint("TOPLEFT", at, "TOPLEFT", 0, -y)
				for k = 1, 3 do
					local v = cells[k + 1]
					if type(v) == "table" and v[1] then
						local fs = bSay(b, tostring(v[1]), v[2] or ITEM_HEAD, I.FOOT + 0.5)
						fs:SetPoint("TOP", at, "TOPLEFT", math.floor(first + (k - 0.5) * w + 0.5), -y)
					end
				end
			end
		end
	end

	-- the foot's darker strip, to the bottom of the tooltip
	M.LayStrip(tip, b, stripFrom and T.LineOf(tip, stripFrom) or nil, nil)
	-- the other addons' box, from their first row to their last
	-- (and a recipe's box, around what it makes)
	if boxFrom then
		boxes[#boxes + 1] = { from = boxFrom, to = boxTo }
	end
	for _, one in ipairs(boxes) do
		local first, last = one.from and T.LineOf(tip, one.from), one.to and T.LineOf(tip, one.to)
		local boxTop = first and BT.Pill.Number(first.GetTop and first:GetTop(), nil)
		local boxFoot = last and BT.Pill.Number(last.GetBottom and last:GetBottom(), nil)
		if boxTop and boxFoot and boxTop > boxFoot then
			b.nBack = (b.nBack or 0) + 1
			local box = M.TileBack(b, b.nBack)
			box:SetPoint("TOPLEFT", first, "TOPLEFT", -B.BOX_PAD, B.BOX_PAD - 1)
			box:SetSize(math.floor(inner + 2 * B.BOX_PAD), math.floor(boxTop - boxFoot + 2 * B.BOX_PAD - 1))
			M.PaintTileBack(box, B.TILE_FILL)
			if box.SetFrameLevel and b.holder.GetFrameLevel then
				pcall(box.SetFrameLevel, box, (b.holder:GetFrameLevel() or 0) + 1)
			end
		end
	end
	if hasBar then
		local fs = T.LineOf(tip, footLine)
		local share = math.max(0, math.min(1, (d.now or 0) / d.most))
		local col = share > 0.5 and { 0.31, 0.78, 0.42 } or share > 0.25 and { 0.89, 0.75, 0.30 } or { 0.89, 0.38, 0.35 }
		if fs then
			b.barBg:ClearAllPoints()
			b.barBg:SetPoint("LEFT", fs, "LEFT", 0, 0)
			b.barBg:SetSize(I.BAR_W, B.BAR_H)
			b.barBg:SetColorTexture(0.12, 0.17, 0.15, 1)
			b.bar:SetWidth(math.max(1, math.floor(I.BAR_W * share + 0.5)))
			b.bar:SetColorTexture(col[1], col[2], col[3], 1)
			b.barBg:Show()
			b.bar:SetShown(share > 0)
			BT.Fonts.Set(b.worn, "text", B.FOOT)
			b.worn:SetText(d.text)
			b.worn:SetTextColor(ITEM_SUB[1], ITEM_SUB[2], ITEM_SUB[3])
			b.worn:Show()
		end
	end
	return true
end

-- Writes `item` on `tip` (from M.ReadItem); `icon` its picture, `level` its
-- item level. Returns true.
function M.WriteItem(tip, item, icon, level)
	local T, I = BT.UnitTip, M.ITEM
	local c = card(tip)
	local b = c.b
	local spacer, row = c.spacer, c.row

	-- the name, and what it is, beside its icon: its kind and slot ("Axe ·
	-- Two-Hand"), or for something with no slot what kind of thing it is
	-- ("Trade Goods"). Its level is a figure at the right now, not words in
	-- this line.
	local q = item.quality or ITEM_INK
	level = level or item.level
	-- the words the client made red stay red
	local sub = {}
	for _, part in ipairs({ { item.kind, item.kindRgb }, { item.slot, item.slotRgb } }) do
		local words, rgb = part[1], part[2]
		if words then
			sub[#sub + 1] = isRed(rgb) and hex(rgb, words) or words
		end
	end
	if #sub == 0 then
		for _, words in ipairs(item.class or {}) do
			sub[#sub + 1] = words
		end
	end
	sub = table.concat(sub, " · ")
	local figs = M.ItemFigures(item, level)
	c.header(item.name, q, icon, sub, nil, figs, M.ItemTags(item, tip))

	-- as wide as the name and the line under it need, each with its figure,
	-- as a spell's card is; and the foot, whose left side the client cannot
	-- measure: the bar and its numbers are ours. A bolt of cloth with no
	-- figures is let be narrower.
	local floor = figs and I.MIN_W or I.PLAIN_W
	local needs = c.needs(item.name, sub, figs)
	local d = item.durability
	local hasBar = d ~= nil and d.most ~= nil and d.most > 0
	if hasBar then
		needs = math.max(needs, I.BAR_W + I.BAR_GAP + T.Measure(d.text, I.FOOT, "text")
			+ (item.price and T.Measure(M.Coins(item.price), I.FOOT, "text") or 0) + 24 + I.INSET)
	end
	-- WIDE ENOUGH FOR ANOTHER ADDON'S CELLS IN ONE ROW (Josh 2026-11-16, of
	-- Corpsemaker's card: "the DPS box is on the second grid row"): a narrow
	-- card broke the three Upgrades cells across two rows
	-- (the widest of their rows: a cell with `newRow` starts one)
	local moreWidth, rowWidth = 0, 0
	for _, cell in ipairs(item.more or {}) do
		if cell.newRow then
			rowWidth = 0
		end
		rowWidth = rowWidth + math.ceil(T.Measure(cell[2], I.SUB, "text")) + 2 * I.CELL_PAD + 1
		moreWidth = math.max(moreWidth, rowWidth)
	end
	if moreWidth > 0 then
		needs = math.max(needs, moreWidth + I.INSET + 2)
	end
	needs = math.min(MAX_W, needs)

	-- what it does in a fight and what it asks of you, in cells
	local facts, said, timed = M.ItemFacts(item)
	-- A ROW TO THEMSELVES (Josh 2026-11-16, of the Upgrades cells: "Sometimes
	-- there are other items on the row also... it should only ever be those 3
	-- stats"): the item's own facts start the next row.
	local cells = M.FactCells(facts)
	local more = item.more or {}
	if #more > 0 and cells[1] then
		cells[1].newRow = true
	end
	for i, cell in ipairs(more) do
		table.insert(cells, i, cell)
	end
	if #cells > 0 then
		spacer()
		c.cells(cells, math.max(floor, needs) - I.INSET)
	end
	-- another addon's rows, under the cells (BT.OnItemCells)
	if more.rows and #more.rows > 0 then
		spacer()
		for _, r in ipairs(more.rows) do
			row(r[1], r.quiet and ITEM_QUIET or ITEM_INK, type(r[2]) == "string" and r[2] or nil)
		end
	end

	-- then its stats and what it does beyond them, as plain lines with no
	-- headings over them: the effects as the client wrote them ("Equip: +62
	-- Attack Power."), in the game's green, in the order they came. A Use
	-- line the cells say all of is left out, and a cooldown in a cell is
	-- not said again.
	local body = {}
	for _, x in ipairs(item.extraDamage) do
		body[#body + 1] = { x.text, x.rgb }
	end
	for _, s in ipairs(item.stats) do
		body[#body + 1] = { s.text, s.rgb }
	end
	for _, e in ipairs(item.effects) do
		if e ~= said then
			local text = e.line or e.text
			if e == timed then
				text = M.WithoutCooldown(text)
			end
			body[#body + 1] = { text, e.rgb or ITEM_GREEN, true }
		end
	end
	if #body > 0 then
		spacer()
		for _, r in ipairs(body) do
			row(r[1], r[2], nil, nil, r[3])
		end
	end
	-- whatever else the client said, as it said it
	if #item.rest > 0 then
		spacer()
		for _, r in ipairs(item.rest) do
			row(r.text, r.rgb, r.right, r.rrgb, r.wrap)
		end
	end
	if item.flavour then
		spacer()
		local f = item.flavourRgb or { 1, 0.82, 0 }
		tip:AddLine(item.flavour, f[1], f[2], f[3], true)
		T.SizeLine(tip, c.last(), I.FLAVOUR, nil, "quote")
	end

	-- THE FOOT, AS OPTION A HAD IT (Josh 2026-10-17: "I actually prefer the
	-- durability and vendor price of option A"): a short bar of how worn it
	-- is with the numbers beside it, and what it sells for, on one line; who
	-- made it under them.
	-- THE NUMBERS ARE OURS, BESIDE THE BAR (Josh 2026-10-17: "Durability has
	-- text overlap issues"). The line used to keep room for the bar with a
	-- blank picture as wide as it, and the client drew that picture narrower
	-- than it was asked to, so the bar lay over the first figure. Now the
	-- line keeps no words of its own on the left, and the numbers hang off
	-- the bar's end.
	local footLine = nil
	if d or item.price then
		spacer()
		local worn = " "
		if d then
			worn = hasBar and T.TAG_BLANK or d.text
		end
		tip:AddDoubleLine(worn, item.price and M.Coins(item.price) or " ", ITEM_SUB[1], ITEM_SUB[2], ITEM_SUB[3],
			ITEM_INK[1], ITEM_INK[2], ITEM_INK[3])
		footLine = c.last()
		T.SizeLine(tip, footLine, I.FOOT, nil, "text")
		T.SizeLine(tip, footLine, I.FOOT, "TextRight", "text")
	end
	if item.maker then
		tip:AddLine(("Made by %s"):format(item.maker), ITEM_MAKER[1], ITEM_MAKER[2], ITEM_MAKER[3])
		T.SizeLine(tip, c.last(), I.MAKER, nil, "text")
	end
	for _, note in ipairs(item.notes) do
		tip:AddLine(note)
	end

	c.finish(floor, needs)

	if hasBar then
		local fs = T.LineOf(tip, footLine)
		local share = math.max(0, math.min(1, (d.now or 0) / d.most))
		local col = share > 0.5 and { 0.31, 0.78, 0.42 } or share > 0.25 and { 0.89, 0.75, 0.30 } or { 0.89, 0.38, 0.35 }
		if fs then
			b.barBg:ClearAllPoints()
			b.barBg:SetPoint("LEFT", fs, "LEFT", 0, 0)
			b.barBg:SetSize(I.BAR_W, I.BAR_H)
			b.barBg:SetColorTexture(0.12, 0.17, 0.15, 1)
			b.bar:SetWidth(math.max(1, math.floor(I.BAR_W * share + 0.5)))
			b.bar:SetColorTexture(col[1], col[2], col[3], 1)
			b.barBg:Show()
			b.bar:SetShown(share > 0)
			BT.Fonts.Set(b.worn, "text", I.FOOT)
			b.worn:SetText(d.text)
			b.worn:SetTextColor(ITEM_SUB[1], ITEM_SUB[2], ITEM_SUB[3])
			b.worn:Show()
		end
	end
	return true
end

-- the item's level, for its figure beside the line under its name: on
-- things you wear only
local function levelOf(tip)
	local link = shownItem(tip)
	local text = link and M.ItemLevelText(link)
	return text and text:match("(%d+)%s*$") or nil
end

-- Puts `rows` (M.OthersLines) on `item`: a footnote among them stays a
-- footnote, the rest go in the other addons' box
local function takeIn(item, rows, quests)
	for _, row in ipairs(M.WithoutQuests(rows, quests) or {}) do
		local note = isFootnote(row.text)
		if note == "price" then
			-- (the footer's coins say it)
		elseif note then
			item.notes[#item.notes + 1] = row.text
		else
			M.AddOther(item.rest, row)
		end
	end
end

-- Rebuilds `tip` from `data` where it can: true when it did, false where the
-- shape is one it leaves to the restyle, "failed" when it broke part way
function M.RebuildItem(tip, data)
	if not (tip and tip.ClearLines and tip.AddLine) then
		return false
	end
	-- a repair's cost is written after us, and an item inside a recipe is a
	-- tooltip of its own: both left as the client draws them
	if (_G.InRepairMode and _G.InRepairMode()) or (type(tip.ItemTooltip) == "table" and tip.ItemTooltip.IsShown
		and tip.ItemTooltip:IsShown()) then
		return false
	end
	-- (a recipe first, in the new look: M.ReadItem leaves one, with its
	-- block inside it, to the restyle)
	local item = (M.TILES_LOOK and M.ReadRecipe(data, tip.isShopping and true or false))
		or M.ReadItem(data, tip.isShopping and true or false)
	if not item then
		return false
	end
	-- another addon's lines, with the client's other lines after the effects
	-- (M.OthersLines); a footnote among them stays a footnote
	-- NOT THE PRICE TWICE (Josh's screenshots, 2026-10-18): the client adds its
	-- own "Sell Price:" line after its data, and the card already says the
	-- price in its footer, so that one is not carried
	local id = type(data) == "table" and data.id or nil
	local okQ, quests = pcall(M.ItemQuestRows, plainLine(id))
	quests = okQ and quests or {}
	takeIn(item, M.OthersLines(tip, data), quests)
	item.class = M.ItemClass(id)
	-- WHICH QUEST IT IS FOR (Josh 2026-11-28: "Are we able to add to the
	-- quest item tooltip which quest the item is for?"), over whatever else
	-- the client said: Modules/BagWindow/QuestItems.lua, Q.RowsFor
	for i, row in ipairs(quests) do
		table.insert(item.rest, i, row)
	end
	-- cells another addon has for this item (BT.OnItemCells), asked before
	-- the clear, while the tooltip still knows what it shows
	item.more = BT.UnitTip.MoreItemCells and BT.UnitTip.MoreItemCells(tip, data, tip.isShopping and true or false)
	-- a recipe: the cells are for the item it makes, by that item's link,
	-- and its level is asked for by the same
	if item.recipe then
		item.more = nil
		local get = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
		local okLink, _, link = false, nil, nil
		if type(get) == "function" then
			okLink, _, link = pcall(get, item.recipe.id)
		end
		link = okLink and plainLine(link) or nil
		if type(link) == "string" then
			item.recipe.made.more = BT.UnitTip.MoreItemCells
				and BT.UnitTip.MoreItemCells(tip, { hyperlink = link, id = item.recipe.id }, tip.isShopping and true or false)
			local text = M.ItemLevelText(link)
			item.recipe.madeLevel = text and text:match("(%d+)%s*$") or nil
		end
	end
	-- the item itself, and whether this is a comparison tooltip, which shows
	-- the worn piece
	item.link = shownItem(tip)
	-- a stackable item's stack, on the foot's left (M.StackText)
	if not item.durability and not item.footText then
		local okStack, stack = pcall(M.StackText, tip, id)
		item.footText = okStack and stack or nil
	end
	local comparing = tip.isShopping or tip == rawget(_G, "ShoppingTooltip1") or tip == rawget(_G, "ShoppingTooltip2")
		or tip == rawget(_G, "ItemRefShoppingTooltip1") or tip == rawget(_G, "ItemRefShoppingTooltip2")
	item.comparing = comparing and true or false
	-- THE "EQUIPPED" LABEL OVER A COMPARISON TOOLTIP: the client hides it
	-- whenever the tooltip is cleared (ShoppingTooltipTemplate), and the
	-- rebuild clears it, so it is put back as it was
	local header = type(tip.CompareHeader) == "table" and tip.CompareHeader or nil
	local headed = header and header.IsShown and header:IsShown()
	-- THE NEW LOOK FIRST, THE OLD ONE IF IT FAILS (M.WriteItemB): a fault in
	-- the new card is said on the Testing page and the old card is written
	local level = levelOf(tip)
	local ok, err = false, nil
	local new = false
	if M.TILES_LOOK and M.WriteItemB then
		ok, err = pcall(M.WriteItemB, tip, item, M.ItemIcon(id), level)
		new = ok
		if ok and bitsOf[tip] then
			bitsOf[tip].wrote = { item = item, icon = M.ItemIcon(id), level = level, quests = quests,
				lines = BT.Pill.Number(tip:NumLines(), 0), times = 0 }
		end
		if not ok then
			BT.Err("tooltips.WriteItemB: " .. tostring(err))
		end
	end
	if not ok then
		ok, err = pcall(M.WriteItem, tip, item, M.ItemIcon(id), level)
	end
	if headed and header.Show then
		pcall(header.Show, header)
	end
	if not ok then
		-- cleared already: the client's lines are gone, so there is nothing
		-- left to restyle in their place
		BT.Err("tooltips.item: " .. tostring(err))
		return "failed"
	end
	-- (and whether it is the new card, which has sized the tooltip already)
	return true, new
end

-- LINES WRITTEN UNDER A FINISHED CARD (Josh 2027-01-01, FojjiCore's BiS
-- Manager: "The tooltips look to have some formatting issues", then "The
-- enchant line looks a bit odd too... location, font size, etc."). An addon
-- can set an item on the tooltip, which writes the card, and then add lines
-- of its own and show it again. FojjiCore does so for where an item comes
-- from and for the enchant it suggests. They were left under the card's foot
-- in the game's font. Now, as the tooltip is shown again, the card is
-- written again with those lines in the other addons' box.
--
-- Not on a comparison tooltip, where they are the game's "If you replace"
-- list (M.FoldDelta). Not where the lines hold a price's coins or another
-- frame, which a clear would take away. Whether it wrote the card again.
M.LATE_MOST = 5 -- times one card is written again for late lines
function M.TakeLate(tip)
	local b = bitsOf[tip]
	local w = b and b.wrote
	if not w or M.composing or w.times >= M.LATE_MOST or BT.Pill.Number(tip:NumLines(), 0) <= w.lines then
		return false
	end
	if not (M.TILES_LOOK and BT.Enabled("tooltips") and M.CardShown(tip, b)) then
		return false
	end
	if BT.Pill.Number(tip.shownMoneyFrames, 0) > 0 or (type(tip.insertedFrames) == "table" and #tip.insertedFrames > 0) then
		return false
	end
	local rows = M.OthersLines(tip, { lines = { { lineIndex = w.lines } } })
	if not rows then
		return false
	end
	-- one too long for the card breaks over two lines
	local room = M.B.CAP - M.ITEM.INSET
	for _, row in ipairs(rows) do
		row.wrap = not row.right and BT.UnitTip.Measure(M.Bare(row.text), M.ITEM.FOOT, "text") > room or nil
	end
	takeIn(w.item, rows, w.quests)
	local ok, err = pcall(M.WriteItemB, tip, w.item, w.icon, w.level)
	if not ok then
		BT.Err("tooltips.late: " .. tostring(err))
		return false
	end
	w.lines, w.times = BT.Pill.Number(tip:NumLines(), 0), w.times + 1
	b.wrote = w
	M.FinishItem(tip, w.rgb, true, true)
	return true
end
for _, name in ipairs({ "GameTooltip", "ItemRefTooltip" }) do
	local tip = rawget(_G, name)
	if tip and type(tip.Show) == "function" and hooksecurefunc then
		pcall(hooksecurefunc, tip, "Show", function(self)
			local ok, err = pcall(M.TakeLate, self)
			if not ok then
				BT.Err("tooltips.late: " .. tostring(err))
			end
		end)
	end
end

-- the item's tooltip in our skin, with its quality's colour down the left
local function spine(tip, rgb)
	local s = M.Dress(tip, true)
	if s then
		s.accent:SetColorTexture(rgb[1], rgb[2], rgb[3], 0.9)
		s.accent:Show()
		M.LeftBar(s)
	end
end

function M.ComposeItem(tip, data)
	-- an item is not a rare, and it is not a person: whatever edge the last
	-- unit left, goes
	if skins[tip] then
		skins[tip].wantEdge = nil
	end
	if skins[tip] then
		skins[tip].wantTop = nil
		skins[tip].extraBottom = nil
		skins[tip].ours = nil
	end
	-- AN ITEM IS NOT A UNIT. GameTooltip is one frame the whole client shares,
	-- so the floor a unit asked for would sit under the next item tooltip too
	-- and stretch a one-line reagent to two hundred pixels.
	if tip.SetMinimumWidth then
		pcall(tip.SetMinimumWidth, tip, 0)
	end
	-- the quality read before anything is cleared: a comparison tooltip
	-- forgets what it is showing when it is (ClearHandlerInfo)
	local r, g, b = itemQuality(tip)
	if not r and type(data) == "table" and type(data.lines) == "table" and type(data.lines[1]) == "table" then
		-- or the colour the client gave its name
		local c = colourOf(data.lines[1].leftColor)
		if c then
			r, g, b = c[1], c[2], c[3]
		end
	end
	local rgb = { r or WHITE[1], g or WHITE[2], b or WHITE[3] }
	-- ONCE, NOT BEFORE AND AFTER (2027-01-01, lag): a tooltip that has its skin
	-- is dressed after the rebuild, below. This is for one that has none yet.
	if not skins[tip] then
		spine(tip, rgb)
	end
	-- THE ITEM'S NAME IS LEFT ALONE (Josh 2026-09-20). It used to be blown up
	-- to header size, on the grounds that the first line of a tooltip is its
	-- heading. On a unit that is true and we rebuild the whole thing around
	-- it. On an item it is not ours to do: the client laid the tooltip out at
	-- the size it wrote, and making one line bigger afterwards makes it wider
	-- than the box it was measured for - so a name that fitted breaks across
	-- two lines, and a quest title under it looks like a second heading.
	--
	-- An item name already says what it is by its quality colour. It does not
	-- need to be bigger as well.
	-- WRITTEN AGAIN AS A SPELL'S CARD IS (M.RebuildItem), or, for a shape
	-- that does not know, its lines in the unit tooltip's style where they
	-- are; then the footnotes quiet
	M.Seen("item", data)
	local rebuilt, sized = M.RebuildItem(tip, data)
	if rebuilt == false then
		spine(tip, rgb)
		-- the client's lines restyled where they are: no card, so none of a
		-- card's parts (M.CardShown)
		M.HideItemBits(tip)
		M.ItemLines(tip, data)
	end
	local late = bitsOf[tip] and bitsOf[tip].wrote
	if late then
		late.rgb = rgb
	end
	M.FinishItem(tip, rgb, rebuilt, sized)
end

-- What is done to an item's tooltip once its lines are written. `rebuilt`,
-- `sized`: what M.RebuildItem said.
function M.FinishItem(tip, rgb, rebuilt, sized)
	if rebuilt ~= false then
		-- DRESSED AGAIN AFTER THE REBUILD (Josh 2026-10-17: "Looks like we
		-- lost the left border that indicates item rarity"). The rebuild
		-- clears the tooltip, and a clear gives a comparison tooltip the
		-- client's own background back (GameTooltip_ClearStyle).
		spine(tip, rgb)
	end
	-- (a card that broke part way was never shown by M.ShowTip)
	BT.UnitTip.PutSizes(tip)
	local quieted = quietFooter(tip)
	shadowTitle(tip)
	-- before the Show below, which measures the tooltip with it in; a rebuilt
	-- one has its level as a figure (M.ItemFigures)
	if not rebuilt then
		itemLevel(tip)
	end
	-- NOT HERE (Josh 2026-09-21). Re-anchoring a line the client laid out
	-- detaches it from the layout it was measured in, which is the other half
	-- of how an item tooltip came out with its words outside its own panel.
	-- The two-pixel difference between a header's ink and the body's is worth
	-- less than a tooltip that fits.
	-- (NOT FOR A NEW CARD WITH NO FOOTNOTE, 2027-01-01, lag: it was sized as it
	-- was written, and nothing on it has changed size since)
	if tip.Show and not (sized and quieted == 0) then
		M.ShowTip(tip)
	end
	repad(tip, skins[tip], true)
end

-- A COMPARISON CARD WRITTEN ONCE A REDRAW, NOT FOUR TIMES (Josh 2026-11-16:
-- "Tooltip performance issues. 70 fps with no tooltip open... 61 after I
-- open it"; his readings: in 5 seconds GameTooltip written 25 times, each
-- "Equipped" tooltip 100 times, 2.1 ms a write, no one stretch of a write
-- the slow one).
--
-- While the mouse rests on a bag item the game sets its tooltip again five
-- times a second, and each time it fills the comparison tooltips more than
-- once: when the item is set (TooltipDataRules.FinalizeItemTooltip) and
-- again two lines on (ContainerFrameItemButtonMixin:OnUpdate). Four times,
-- as he measured it. Each fill cleared the tooltip and the card was written
-- on it again, and only the last of them is ever seen.
--
-- So the fills are counted. All the fills of one redraw happen within one
-- frame, where GetTime() does not move. Once a redraw of this item on this
-- tooltip has been seen to take N fills, the next redraw's first N - 1 are
-- left as the game filled them and the card is written on the Nth: the one
-- the game then puts its "If you replace" lines under and places the
-- tooltips by, as before.
--
-- If a redraw stops short of N, the tooltip would be left as the game's.
-- GameTooltip's own OnUpdate, which is what began the redraw, is hooked,
-- and after it the card is written on any tooltip still owed one
-- (M.SettleSpared). That redraw's count is the next one's N.
--
-- Only GameTooltip's two comparison tooltips. A hover's first redraw, or a
-- different item, is written every time, as it was.
local spare = setmetatable({}, { __mode = "k" })
M.SPARE_FORGET = 0.6 -- sec with no fill: the hover ended, nothing is assumed
function M.Spared(tip, data)
	if not M.TILES_LOOK or (tip ~= rawget(_G, "ShoppingTooltip1") and tip ~= rawget(_G, "ShoppingTooltip2")) then
		return false
	end
	local key = type(data) == "table" and (data.guid or data.hyperlink or data.id) or nil
	local t = type(GetTime) == "function" and GetTime() or nil
	if key == nil or t == nil or (issecretvalue and issecretvalue(key)) then
		spare[tip] = nil
		return false
	end
	-- THE SAME WORN PIECE BESIDE ANOTHER ITEM IS ANOTHER HOVER (Josh
	-- 2026-11-26: "Seeing some overlapping here", the "Equipped" tooltip with
	-- the card's figures over the game's own lines, and lying over the item's
	-- tooltip). Two shoulder pieces are both compared with the shoulders you
	-- wear. Moving from one in a bag to one in a loot window inside
	-- M.SPARE_FORGET kept the bag's count of fills, the loot window made
	-- fewer, and the last of them was left as the game's. So the count is
	-- kept for the worn piece and the item pointed at together.
	local okOver, over = pcall(shownItem, GameTooltip)
	if okOver and type(over) == "string" and not (issecretvalue and issecretvalue(over)) then
		key = tostring(key) .. "|" .. over
	end
	local c = spare[tip]
	if not c or c.key ~= key or t - c.at > M.SPARE_FORGET then
		spare[tip] = { key = key, at = t, n = 1, written = true }
		return false
	end
	if c.at ~= t then
		-- A REDRAW THAT STOPPED SHORT IS NOT TRUSTED AGAIN (the same day). Its
		-- last fill was left as the game's, and the game placed the tooltips
		-- by that one's width. So for the rest of this hover every fill is
		-- written, as before the fills were counted.
		if c.written == false then
			c.never = true
		end
		-- a new redraw: the last one's count is what this one is taken to be
		c.expect, c.at, c.n, c.written, c.owed = c.n, t, 0, false, nil
	end
	c.n = c.n + 1
	if c.never then
		c.written, c.owed = true, nil
		return false
	end
	if c.expect and c.n < c.expect then
		c.owed = data
		return true
	end
	c.written, c.owed = true, nil
	return false
end
-- true where the last fill of `tip` was left as the game's (M.Spared)
function M.IsSpared(tip)
	local c = spare[tip]
	return c ~= nil and c.owed ~= nil
end
function M.SettleSpared()
	for tip, c in pairs(spare) do
		if c.owed and not c.written then
			local data = c.owed
			c.owed, c.written, c.never = nil, true, true
			if tip.IsShown and tip:IsShown() and BT.Enabled("tooltips") then
				local ok, err = pcall(M.ComposeItem, tip, data)
				if not ok then
					BT.Err("tooltips.spared: " .. tostring(err))
				end
				M.settled = M.settled + 1
				-- the game placed the tooltips by the width it filled this one
				-- at, so it is asked to place them again by the card's
				local mgr = rawget(_G, "TooltipComparisonManager")
				if type(mgr) == "table" and type(mgr.AnchorShoppingTooltips) == "function" then
					local one, two = rawget(_G, "ShoppingTooltip1"), rawget(_G, "ShoppingTooltip2")
					pcall(mgr.AnchorShoppingTooltips, mgr, one and one:IsShown() or false, two and two:IsShown() or false)
				end
			end
		end
	end
end
-- PLACED AGAIN WHEN ONE GROWS AFTER THE GAME PLACED IT (Josh 2026-12-11, a
-- recipe in a loot window by the dock: "Seeing overlap here", the "Equipped"
-- tooltip lying over the right of the recipe's). The game picks a side for
-- the comparison tooltips by their widths as it places them. One of them
-- was narrow enough for the gap at the right then, grew when the card and
-- the "If you replace" list were written, and was pushed back over the item's
-- tooltip by the screen's edge. The widths the game placed them at are kept
-- (M.NotePlaced). When a shown one is no longer that wide, the game is asked
-- to place them again, once a frame at most (M.PlaceAgain).
local placedAt = setmetatable({}, { __mode = "k" })
local placing = false
M.replaced = 0
local function comparisonManager()
	local mgr = rawget(_G, "TooltipComparisonManager")
	return type(mgr) == "table" and type(mgr.AnchorShoppingTooltips) == "function" and mgr or nil
end
function M.NotePlaced()
	for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2" }) do
		local tip = rawget(_G, name)
		if tip and tip.GetWidth then
			placedAt[tip] = BT.Pill.Number(tip:GetWidth(), 0)
		end
	end
end
function M.PlaceAgain()
	placing = false
	local mgr = comparisonManager()
	local one, two = rawget(_G, "ShoppingTooltip1"), rawget(_G, "ShoppingTooltip2")
	local first, second = one and one:IsShown() or false, two and two:IsShown() or false
	if not mgr or not (first or second) or not BT.Enabled("tooltips") then
		return false
	end
	M.replaced = M.replaced + 1
	local ok = pcall(mgr.AnchorShoppingTooltips, mgr, first, second)
	-- (noted here too: where the game's own function is not hooked, or failed,
	-- the same widths must not ask again)
	M.NotePlaced()
	return ok
end
function M.Grown(tip)
	if placing or not (tip and tip.IsShown and tip:IsShown()) or placedAt[tip] == nil then
		return false
	end
	local wide = BT.Pill.Number(tip:GetWidth(), 0)
	if math.abs(wide - placedAt[tip]) < 1 then
		return false
	end
	placing = true
	if C_Timer and C_Timer.After then
		C_Timer.After(0, M.PlaceAgain)
	else
		M.PlaceAgain()
	end
	return true
end
do
	local mgr = comparisonManager()
	if mgr and hooksecurefunc then
		hooksecurefunc(mgr, "AnchorShoppingTooltips", function()
			pcall(M.NotePlaced)
		end)
		for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2" }) do
			local tip = rawget(_G, name)
			if tip and tip.HookScript then
				pcall(tip.HookScript, tip, "OnSizeChanged", function(self)
					pcall(M.Grown, self)
				end)
			end
		end
	end
end

-- THE LIST IS LOOKED FOR AFTER THE GAME WRITES IT, NOT ONLY AS IT FILLS (Josh
-- 2026-11-17: ""If you replace this item" is still shown"). The list was
-- dealt with from a hook that runs as the game fills a comparison tooltip,
-- and only on a fill the card was written on. In the look the card is not
-- written on every fill (M.Spared), and his screenshots had the list
-- untouched under the card. So a comparison tooltip is looked through for
-- M.DELTA_SECONDS after the game clears or shows it, which is when the list
-- can be written, and until the list has been found and folded once
-- (M.FoldDelta, which finds nothing once it has). `due`: the time each is
-- looked through until. Called with `all`, every shown one is looked through
-- whatever its time.
-- SHOWN AGAIN (Josh 2026-11-18: "I think we should unhide the "changes if
-- you equip this item" section. It is part of the default UI and users are
-- used to looking for it"). For a day the list was emptied where Upgrades
-- covered your class. It is folded into the card everywhere now, under the
-- role numbers.
M.DELTA_SECONDS = 0.5
local COMPARISONS = { "ShoppingTooltip1", "ShoppingTooltip2" }
local due = {}
function M.FoldDeltaShown(all)
	if all == nil then
		all = true
	end
	if not all and next(due) == nil then
		return 0
	end
	local n = 0
	local t = GetTime and GetTime() or 0
	for _, name in ipairs(COMPARISONS) do
		local tip = rawget(_G, name)
		if tip and (all or due[tip]) then
			if tip.IsShown and tip:IsShown() then
				local ok, head = pcall(M.FoldDelta, tip)
				if not ok then
					BT.Err("tooltips.delta: " .. tostring(head))
				elseif head then
					n = n + 1
					due[tip] = nil
				end
			end
			if due[tip] and t > due[tip] then
				due[tip] = nil
			end
		end
	end
	return n
end
function M.DeltaDue(tip)
	due[tip] = (GetTime and GetTime() or 0) + M.DELTA_SECONDS
end
for _, name in ipairs(COMPARISONS) do
	local tip = rawget(_G, name)
	if tip and tip.HookScript then
		for _, script in ipairs({ "OnTooltipCleared", "OnShow" }) do
			pcall(tip.HookScript, tip, script, function(self)
				M.DeltaDue(self)
			end)
		end
	end
end
-- ONE TOOLTIP AT THE MINIMAP, NOT TWO (Josh 2026-12-08, a screenshot of
-- Questie's "[31] Centaur Bounty ... (Hold Shift)" with the game's yellow
-- "Centaur Bounty - 4/15 Centaur Ear" drawn across it: "Seeing some
-- conflicting tooltips for quests when questie is enabled"). The game takes
-- GameTooltip every frame the pointer is over the minimap, for what is under
-- it (Minimap_OnUpdate: SetOwner(UIParent), SetMinimapMouseover). So Questie
-- shows an NPC's patrol path on a tooltip of its own,
-- QuestieWaypointMinimapTooltip, and both follow the pointer. While
-- Questie's is up, the game's is hidden: Questie's says the same quests,
-- with more. Whether it hid one.
function M.BlipUnderQuestie(tip)
	local other = rawget(_G, "QuestieWaypointMinimapTooltip")
	if not (other and tip and other ~= tip and other.IsShown and other:IsShown() and BT.Enabled("tooltips")) then
		return false
	end
	if not (tip.IsShown and tip:IsShown() and tip.GetOwner and tip:GetOwner() == UIParent) then
		return false
	end
	local map = rawget(_G, "Minimap")
	if not (map and map.IsMouseOver and map:IsMouseOver()) then
		return false
	end
	tip:Hide()
	return true
end

if GameTooltip and GameTooltip.HookScript then
	pcall(GameTooltip.HookScript, GameTooltip, "OnUpdate", function(tip)
		pcall(M.BlipUnderQuestie, tip)
		if next(spare) then
			M.SettleSpared()
		end
		if next(due) then
			M.FoldDeltaShown(false)
		end
	end)
end

BT.OnItemTooltip("tooltips", 0, function(tip, data)
	if M.Spared(tip, data) then
		M.spared = M.spared + 1
		return
	end
	M.ComposeItem(tip, data)
end)

-- WHAT SWAPPING WOULD CHANGE, AS PART OF THE CARD (Josh 2026-10-17, choosing
-- "Fold the Equipped tooltip's "If you replace this item..." lines into the
-- card"). The client writes those lines after the card is written, so they
-- came out in its own style under ours. Once it has, the line that heads them
-- is set as a small heading, "If replaced", over a rule, and the changes
-- under it at the rows' size, in the colours the client gave them. It is the
-- one heading a card still has (2026-10-18): what is under it is the
-- client's, written after the card, not part of the item.
M.DELTA_HEAD = "If replaced"
local function isDeltaHead(text)
	if type(text) ~= "string" then
		return false
	end
	for _, key in ipairs({ "ITEM_DELTA_DESCRIPTION", "ITEM_DELTA_MULTIPLE_COMPARISON_DESCRIPTION" }) do
		if type(_G[key]) == "string" and text == _G[key] then
			return true
		end
	end
	return text:find("^If you replace this item") ~= nil
end

-- Folds the stat changes on a comparison tooltip the card was written on;
-- returns the line that heads them, or nil
function M.FoldDelta(tip)
	local b = bitsOf[tip]
	if not tip.NumLines then
		return nil
	end
	local T, I = BT.UnitTip, M.ITEM
	local n = BT.Pill.Number(tip:NumLines(), 0)
	local head = nil
	for i = 2, n do
		local fs = T.LineOf(tip, i)
		-- (words the game keeps secret are not the heading)
		local ok, text = pcall(function() return fs and fs:GetText() end)
		if ok and type(text) == "string" and not (issecretvalue and issecretvalue(text)) and isDeltaHead(text) then
			head = i
			break
		end
	end
	if not head then
		return nil
	end
	local function blank(text)
		return type(text) ~= "string" or text:find("^%s*$") ~= nil
	end
	local above = T.LineOf(tip, head - 1)
	-- (the fold is drawn with the card's own parts: no card, nothing folded)
	if not b then
		return nil
	end
	if above and blank(above:GetText()) then
		T.SizeLine(tip, head - 1, I.SPACER, nil, "text")
	end
	local fs = T.LineOf(tip, head)
	fs:SetText(M.DELTA_HEAD:upper())
	fs:SetTextColor(ITEM_HEAD[1], ITEM_HEAD[2], ITEM_HEAD[3])
	T.SizeLine(tip, head, I.HEAD, nil, "name")
	for i = head + 1, n do
		local line = T.LineOf(tip, i)
		T.SizeLine(tip, i, (line and blank(line:GetText())) and I.SPACER or I.ROW, nil, "text")
	end
	M.composing = true
	pcall(tip.Show, tip)
	M.composing = false
	-- its rule, as wide as the card's others
	if not b.deltaRule then
		b.deltaRule = b.holder:CreateTexture(nil, "ARTWORK")
	end
	local inner = math.max(I.PLAIN_W, BT.Pill.Number(tip.GetWidth and tip:GetWidth(), I.PLAIN_W)) - I.INSET
	b.deltaRule:ClearAllPoints()
	b.deltaRule:SetPoint("BOTTOMLEFT", fs, "TOPLEFT", 0, 3)
	b.deltaRule:SetSize(inner, 1)
	b.deltaRule:SetColorTexture(SKIN_RIM[1], SKIN_RIM[2], SKIN_RIM[3], 0.9)
	b.deltaRule:Show()
	-- the new card's foot strip ends above these lines, which the client
	-- wrote under the foot (M.WriteItemB)
	if b.strip and b.strip.IsShown and b.strip:IsShown() and b.stripFrom then
		M.LayStrip(tip, b, b.stripFrom, fs)
	end
	return head
end

if TooltipComparisonManager and TooltipComparisonManager.SetItemTooltip and hooksecurefunc then
	hooksecurefunc(TooltipComparisonManager, "SetItemTooltip", function(self, primary)
		if not BT.Enabled("tooltips") then
			return
		end
		local tips = type(self.tooltip) == "table" and self.tooltip.shoppingTooltips
		local tip = type(tips) == "table" and tips[primary and 1 or 2]
		-- (not on a fill left as the game's: there is no card to fold into)
		if tip and not M.IsSpared(tip) then
			local ok, err = pcall(M.FoldDelta, tip)
			if not ok then
				BT.Err("tooltips.delta: " .. tostring(err))
			end
		end
	end)
end

-- what a card's time goes on, for the Testing page's CPU row (Core/Cpu.lua)
for name, label in pairs({ ReadItem = "reading the item's lines", OthersLines = "reading other addons' lines",
	ItemQuestRows = "its quests", Dress = "the tooltip's background", PaintTileBack = "the tiles' and boxes' backgrounds",
	ShowTip = "the game sizing the tooltip", HideItemBits = "taking the last card off", WriteItemB = "writing the card, all of it",
	ComposeItem = "all BeebMod does to one" }) do
	M[name] = BT.Cpu.Part(M[name], label)
end

-- for the files after this one (M.shared, Tooltips.lua)
S.card = card

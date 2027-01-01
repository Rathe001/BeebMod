-- Tooltips: unit, item, spell and buff tooltips in BeebMod's own layout
-- (Josh 2026-09-19; the unit tooltip as tags and rows, and items, spells and
-- buffs as cards, 2026-10-17).
--
-- The default unit tooltip spends a line each on the level, the race, the
-- class, the faction and an instruction about right-clicking, then hangs a
-- health bar under the lot. Pointing at somebody should cost a glance, not a
-- paragraph, and on a 1080-tall screen that box is a surprising amount of the
-- corner you were trying to look at.
--
--   Beeb Magus                8        name, in class colour, level on the right
--   [Gnome] [PvP]                      tags: race or type, and states
--   <Nightwatch>                       guild or job, in the guild green
--
-- WHAT IT KEEPS. Everything you would actually act on: who, how tough, what
-- they are, who they run with. What it drops: the word "(Player)", the faction
-- you can already see on the nameplate unless it is the OTHER one, the
-- right-click instruction, and the client's health bar (a thin line of
-- BeebMod's own takes its place). None of them is a switch any more (the
-- settings canvas, Josh 2026-10-04).
--
-- It rebuilds rather than hides: ClearLines and start again is the only way to
-- make the tooltip actually SHRINK. Blanking lines leaves their height behind,
-- which is a smaller tooltip with holes in it rather than a compact one.
local _, BT = ...
local CreateFrame, C_Timer, hooksecurefunc = BT.Cpu.For("Modules/Tooltips/Tooltips.lua")

local U = BT.Util

local M = BT.Module({
	key = "tooltips",
	group = "windows",
	title = "Tooltips",
	order = 30,
})

-- SEVEN FILES, ONE MODULE (2026-12-11). This was one file of 8,220 lines with
-- 157 of the 200 locals Lua allows a file. It is cut where the kinds of
-- tooltip change, and the TOC loads the pieces in the order the code ran in:
--
--   Tooltips.lua   the skin, the padding, the fonts, who a unit is, on and off
--   Quests.lua     an enemy's quest objectives, drops and kills
--   Unit.lua       the unit tooltip
--   Items.lua      an item's tooltip, read
--   ItemCard.lua   the item card, drawn
--   Spells.lua     spells and buffs
--   Others.lua     quest objects, and the compare and chat-link tooltips
--
-- A LOCAL THAT A LATER FILE USES goes on M.shared at the foot of the file
-- that makes it, and each file takes what it uses off it at its head. They
-- are put there once, as the file ends, so only what never changes after
-- that may cross: a function, a number, or a table that is filled in place.
M.shared = {}

-- the compare tooltips' "Equipped" headers, dressed as furniture (see
-- dressHeader); none where the furniture kit is not loaded (the headless tests)
M.Headers = BT.Furniture and BT.Furniture.New({ panelAlpha = 0.96 }) or nil

local DIM = BT.TEXT.quiet

-- THE TOOLKIT'S OWN SKIN, ON THE TOOLTIP (Josh 2026-09-19). The compact
-- tooltip was the right shape in the wrong clothes: two tight lines inside
-- Blizzard's gold-and-stone frame, which is a heavier border than the thing
-- it now contains. This is the window's own panel - a flat near-black fill, a
-- one-pixel rim - and the spine down the left in whoever you are pointing
-- at's colour, which is the only bright thing on it and says class or
-- reaction before you have read a word.
--
-- The border is a NineSlice on this client: a child frame, so it draws OVER
-- anything we put on the tooltip itself. It has to be hidden rather than
-- covered, and put back the moment the module is switched off.
-- declared here because unskin() puts the fonts back and is written above the
-- place that knows what they were
local restoreFonts

-- three pixels rather than two: at tooltip scale a two-pixel rail reads as a
-- rim that got away rather than as a deliberate edge (Josh 2026-09-19)
local SPINE = 3
-- LESS ABOVE AND BELOW THAN AT THE SIDES (Josh 2026-09-19). Four all round
-- measures the same but does not read the same: the client already leaves
-- space above the first line and under the last, so four more on top of that
-- is twice the gap the sides have. Two matches what your eye sees.
--
-- AND THE SIDES GO NEGATIVE (Josh 2026-09-21). These are added to the client's
-- own inset, not used instead of it - about ten pixels before we say anything
-- - so a positive four put every line fourteen pixels from the edge, which on
-- a tooltip this compact is a margin wider than the text is tall. The same
-- trick the first line already uses to sit under its band works sideways: ask
-- for less than the client would leave. The name comes left and the level
-- goes right by the same amount, and every line under them follows, so the
-- body still lines up with the header.
local PAD_X, PAD_Y = -5, 2
-- BUT THE LEFT CLEARS THE SPINE (Josh 2026-09-22). The same negative number
-- on both sides put the words two pixels off the spine once the band went:
-- the right edge is a rim, the left edge is a rim AND a three-pixel spine, so
-- the left asks for that much more, and the same breath again.
local PAD_LEFT = PAD_X + SPINE + 2
-- AND THE BOTTOM GOES WITH THEM (Josh 2026-09-21). Same arithmetic as the
-- sides: this is added to the inset the client already leaves under the last
-- line, so a positive two still left a gap under the body twice the one the
-- header has above the name. It matches the sides, so the body sits in the
-- same margin on three edges and the header's own is left alone.
-- TWO MORE (Josh 2026-09-22). With the band gone the header's own air is
-- what the eye compares the bottom to, and at five the last line sat tight
-- against the rim.
local PAD_BOTTOM = -3
-- PULLING THE FIRST LINE UP (Josh 2026-09-20). Flush with the top edge, short,
-- and the name centred in it are three things the client's own twelve-pixel
-- inset will not allow at once - so the inset itself is what has to give. A
-- negative top padding asks the client to start its first line higher than it
-- otherwise would; if it refuses, nothing is worse than it was.
-- THREE BACK (Josh 2026-10-17: "Add a bit more padding above the title"):
-- with the tags tight under the name, the name sat hard against the rim.
local PAD_TOP = -3
-- THE HEADER'S RULE WENT (Josh 2026-10-17, the tooltip canvas "C, everything
-- as tags"). The name sat on a wash of its class colour once, then over a
-- hairline; the tags under it are what set it off from the body now.

-- ONE WIDTH (Josh 2026-09-20). A tooltip sized to its own longest line is a
-- different shape for every person you point at - "Bixi Blimth / Gnome
-- Warrior" comes out half the width of somebody with a guild and two tags, and
-- the pair of them side by side look like two different addons.
--
-- A floor, not a fixed size: anything that genuinely needs more room still
-- gets it, and the quote above the tooltip follows the same number, so the
-- card and the tooltip under it stay the same width as each other.
local MIN_W = 200
-- and the most it will ask for to keep a long name on one line. Past this a
-- name really is too long and has to wrap somewhere (Josh 2026-09-20).
local MAX_W = 340
-- A CARD'S NAME NEVER WRAPS (Josh 2026-11-09: "Overlapping text"): Edged
-- Bastard Sword of the Monkey and its DPS beside it needed a little more than
-- MAX_W, so the name ran under the figure. A card's header asks for what it
-- needs, up to this.
local HEAD_MAX_W = 420
M.HEAD_MAX_W = HEAD_MAX_W

-- WHAT THE HEALTH BAR WAS (Josh 2026-09-22). Compose sets its height to one
-- pixel and hides it, and switching the module off only showed it again - a
-- one-pixel sliver until the next /reload. Its own height and colour are
-- written down the first time it is touched.
local barWas
local function rememberBar(bar)
	if barWas or not bar then
		return
	end
	local ok, h = pcall(function() return bar:GetHeight() end)
	local okc, r, g, b = pcall(function() return bar:GetStatusBarColor() end)
	h = BT.Pill.Number(ok and h or nil, nil)
	barWas = {
		height = (h and h > 1) and h or 8,
		color = (okc and type(r) == "number") and { r, g, b } or nil,
	}
end

-- declared here and written below: skin() sits above it and calls it
local repad

-- the same surface as every panel: a tooltip that is opaque while the window
-- behind it is not looks like it belongs to a different addon
-- NEARLY SOLID (Josh 2026-10-17: "Tooltips need to be less transparent so
-- they are easier to read"): the panels' colour, at the tooltips' own alpha
-- (UI/Widgets.lua, W.TIP), so the world does not show through the words
local SKIN_FILL = BT.Widgets.TIP
local SKIN_RIM = BT.Widgets.RIM

-- WHAT IT IS, BEFORE YOU HAVE READ ANYTHING (Josh 2026-09-19). A rare or an
-- elite is the one thing about a mob you want to know while the cursor is
-- still moving, and it was a "+" or an "r" tacked onto the level - two
-- characters at the far end of the first line, which is the last place you
-- look. The whole edge of the tooltip carries it instead.
--
-- THE UNIT FRAMES' BORDER (Josh 2026-09-23: "can we use those same borders
-- for the same thing on tooltips?"). It was a thicker edge - a silver two for
-- a rare, a gold four for an elite. Now the tooltip keeps the hairline every
-- other panel wears, and an elite or a rare wears the ornate border outside
-- it, exactly as its unit frame does (UI/Ornament.lua): gold, silver, and a
-- crest on the elites. `rank` is the classification it shows.
local EDGE_PLAIN = { 1, SKIN_RIM }

local CLASSIFICATION_EDGE = {
	rare = { 1, SKIN_RIM, rank = "rare" },
	elite = { 1, SKIN_RIM, rank = "elite" },
	rareelite = { 1, SKIN_RIM, rank = "rareelite" },
	worldboss = { 1, SKIN_RIM, rank = "worldboss" },
}

-- Applied through the skin rather than set directly, because the tooltip is
-- re-dressed every time it shows itself: the edge it should wear is remembered
-- on the skin, or the next OnShow would put the hairline back.
local function applyEdge(tip, s)
	local edge = s.wantEdge or EDGE_PLAIN
	local w, colour = edge[1], edge[2]
	-- THE FILL IS PAINTED HERE, NOT WHERE IT WAS MADE (Josh 2026-09-21). The
	-- skin used to come from Widgets.Panel, which coloured it on the way out;
	-- its own surface does not, and nothing else did either, so the tooltip
	-- came up with the world showing through it.
	--
	-- The fill covers the tooltip and the ring is drawn over it: underneath,
	-- a gold elite edge came through the whole tooltip as a wash. The edge
	-- width is the rarity's, so it is passed rather than read from the theme.
	s.fill:ClearAllPoints()
	s.fill:SetAllPoints()
	-- OUTWARD (Josh 2026-09-22). A rare's two and an elite's four used to
	-- grow into the tooltip and eat its padding; the inner edge now stays
	-- where the hairline's is and the rest is drawn outside the frame
	BT.Pill.PaintSurfaceOnce(s.surface, tip, SKIN_FILL, colour, w, true)
	-- THE SPINE IS THE LEFT EDGE (Josh 2026-09-22). On a plain edge the
	-- rim's left bar gives way to it: a hairline beside a three-pixel bar of
	-- colour read as a border with a stripe stuck on. A rare's silver and an
	-- elite's gold go all the way round, and the spine sits just inside.
	local base = (BT.Theme and BT.Theme.Thickness()) or 1
	s.plainEdge = w <= base
	s.accent:ClearAllPoints()
	if s.plainEdge then
		s.accent:SetPoint("TOPLEFT", 0, 0)
		s.accent:SetPoint("BOTTOMLEFT", 0, 0)
	else
		local inner = math.min(w, base)
		s.accent:SetPoint("TOPLEFT", inner, -inner)
		s.accent:SetPoint("BOTTOMLEFT", inner, inner)
	end
	M.LeftBar(s)
	-- the ornate border, made the first time a rank asks for one
	if edge.rank and not s.ornament and BT.Ornament then
		s.ornament = BT.Ornament.Build(tip, 2)
	end
	if s.ornament then
		BT.Ornament.Paint(s.ornament, edge.rank)
	end
end

-- the rim's left bar: hidden while the spine is standing in for it, shown
-- again the moment the spine goes or the edge is a rarity's
function M.LeftBar(s)
	local bar = s and s.rim and s.rim[3]
	if not (bar and bar.Hide and bar.Show) then
		return
	end
	local spine = s.accent and s.accent.IsShown and s.accent:IsShown()
	if spine and s.plainEdge then
		bar:Hide()
	else
		bar:Show()
	end
end
local skins = {}

-- EVERY TEXTURE, OR NONE OF THE PASS (Josh 2026-09-21). The skin builder is
-- wrapped in a pcall by its only caller, so one frame that will not make a
-- texture took the whole pass down silently - surface, edge, padding and all.
-- A texture that draws nothing keeps the rest running.
local function tex(tip, ...)
	local t = tip.CreateTexture and tip:CreateTexture(...)
	return t or BT.Pill.NOWHERE
end

local function skin(tip, force, ours)
	if not (tip and tip.CreateTexture) then
		return nil
	end
	local s = skins[tip]
	if not s then
		s = {}
		-- ITS OWN SURFACE, NOT A THEMED PANEL (Josh 2026-09-21). A tooltip's
		-- edge width is the rarity's, not the setting's - a silver two for a
		-- rare, a gold four for an elite - so it carries the shared fill and
		-- ring but sets their width itself in applyEdge.
		local skin = BT.Pill.Surface(tip, "BACKGROUND", 0)
		s.fill, s.rim = skin.fill, skin.rim
		s.surface = skin
		-- THE SPINE (Josh 2026-09-19). The accent used to be a lid across the
		-- top. Down the left edge, full height, it reads as something holding
		-- the block together, and it answers the question you are actually
		-- asking as you hover: on a person, what are they and are they
		-- hostile; on an item, is this worth picking up. One texture, two
		-- tooltips, and the rules it replaces are two lines of height back.
		--
		-- It sits inside the rim at x=1. The client's own text starts about
		-- ten pixels in, so nothing has to move to make room for it.
		s.accent = tex(tip, nil, "ARTWORK")
		s.accent:SetPoint("TOPLEFT", 1, -1)
		s.accent:SetPoint("BOTTOMLEFT", 1, 1)
		s.accent:SetWidth(SPINE)
		local a = BT.Widgets.ACCENT
		s.accent:SetColorTexture(a[1], a[2], a[3], 1)

		skins[tip] = s
	end
	-- THE CLIENT HAS TWO WAYS OF DRAWING A TOOLTIP (Josh 2026-09-19). The one
	-- you hover uses a NineSlice, which hides. The compare tooltips use the
	-- older backdrop - a fill and a border drawn by the frame itself - and
	-- hiding a NineSlice it does not have left the client's own dark blue
	-- sitting under our translucent surface, which is why one tooltip looked
	-- bluer and more heavily bordered than the one beside it.
	--
	-- The backdrop's own colours are remembered the first time and put back
	-- when the module is switched off; both are simply made invisible, which
	-- leaves ours as the only thing drawn.
	-- a frame, or nothing: some tooltips answer this with something that is
	-- not a frame at all, and indexing it throws inside the pcall that wraps
	-- this whole builder
	--
	-- AND SEE-THROUGH, NOT ONLY HIDDEN (Josh 2026-09-24: "Equipped and
	-- Equipped With tooltips still seem to have the blizzard default
	-- border"). The client lays a compare tooltip's border out again after it
	-- is shown, which shows it; a border with no alpha stays gone whoever
	-- shows it.
	if type(tip.NineSlice) == "table" and tip.NineSlice.Hide then
		pcall(tip.NineSlice.Hide, tip.NineSlice)
		pcall(tip.NineSlice.SetAlpha, tip.NineSlice, 0)
	end
	if tip.SetBackdropColor and tip.GetBackdropColor and not s.backdrop then
		local ok, r, g, b, a = pcall(tip.GetBackdropColor, tip)
		if ok and r then
			s.backdrop = { r, g, b, a }
		end
		local okb, br, bg2, bb, ba = pcall(tip.GetBackdropBorderColor, tip)
		if okb and br then
			s.backdropBorder = { br, bg2, bb, ba }
		end
	end
	if tip.SetBackdropColor then
		pcall(tip.SetBackdropColor, tip, 0, 0, 0, 0)
	end
	if tip.SetBackdropBorderColor then
		pcall(tip.SetBackdropBorderColor, tip, 0, 0, 0, 0)
	end
	-- CLEAR IT, DO NOT JUST MAKE IT INVISIBLE (Josh 2026-09-21). Zeroing the
	-- backdrop's two colours left the "Equipped" compare tooltip wearing a
	-- second, heavier edge that the tooltip beside it did not have: the edge
	-- file is drawn from its own art, and an alpha of nothing on the tint does
	-- not reach it. Taking the backdrop away entirely does, and the whole
	-- table is remembered so switching the module off gives it back.
	if tip.GetBackdrop and tip.SetBackdrop and s.hadBackdrop == nil then
		local ok, was = pcall(tip.GetBackdrop, tip)
		s.hadBackdrop = (ok and was) or false
	end
	if tip.SetBackdrop and s.hadBackdrop then
		pcall(tip.SetBackdrop, tip, nil)
	end

	if ours then
		s.ours = true
	end
	repad(tip, s, force)
	applyEdge(tip, s)
	BT.Pill.ShowSurface(s.surface, true)
	-- A SHADOW UNDER IT (Josh 2026-09-22), so it stands off whatever it is
	-- over - the panel most of all, which is the same dark as the tooltip
	BT.Widgets.Shadow(tip)
	BT.Widgets.ShowShadow(tip, true)
	return s
end

-- A BIGGER FONT STARTS FURTHER IN (Josh 2026-09-21). The name is set at
-- fourteen point and the lines under it at twelve, and a glyph's left side
-- bearing grows with its size - so with both anchored to the same inset, the
-- header's ink sits a couple of pixels right of the body's. Padding cannot fix
-- it: padding moves the anchor, and the anchor is already the same. The body
-- comes across to meet the header.
local BODY_INDENT = 2

local function indentBody(tip)
	local lines = BT.Pill.Number(tip.NumLines and tip:NumLines(), 0)
	for i = 2, lines do
		BT.UnitTip.Indent(tip, i, BODY_INDENT)
		BT.UnitTip.Indent(tip, i, -BODY_INDENT, "TextRight")
	end
end

-- What edge this unit earns. Players never get one: a rare tag on somebody's
-- character would mean nothing.
--
-- Three answers, not two (Josh 2026-09-19). "Elite", "ordinary", and I COULD
-- NOT TELL - this client hands back secret values for things it does not want
-- an addon reading, and a secret string used as a table key simply misses, so
-- an unreadable classification looked exactly like an ordinary mob and the
-- gold edge came and went. When the answer is unreadable the tooltip keeps the
-- edge it already had rather than being told it is nothing special.
local UNKNOWN_EDGE = {}
M.UNKNOWN_EDGE = UNKNOWN_EDGE
-- the last edge read, and whose (M.Compose)
M.lastEdge = { guid = nil, edge = nil }

M.lastClassification = "none yet"

local function edgeFor(unit, isPlayer)
	if isPlayer or not UnitClassification then
		M.lastClassification = isPlayer and "player" or "no API"
		return nil
	end
	local ok, class = pcall(UnitClassification, unit)
	if not ok then
		M.lastClassification = "the call failed"
		return UNKNOWN_EDGE
	end
	if type(class) ~= "string" or (issecretvalue and issecretvalue(class)) then
		M.lastClassification = ("unreadable (%s)"):format(type(class))
		return UNKNOWN_EDGE
	end
	M.lastClassification = class
	return CLASSIFICATION_EDGE[class]
end
M.EdgeFor = edgeFor

local function unskin(tip)
	local s = skins[tip]
	if s then
		BT.Pill.ShowSurface(s.surface, false)
		BT.Widgets.ShowShadow(tip, false)
		s.accent:Hide()
		if s.crest then
			s.crest:Hide()
		end
		if s.ornament then
			BT.Ornament.Paint(s.ornament, nil)
		end
		-- the client's own backdrop, exactly as it was before we hid it
		if s.backdrop and tip.SetBackdropColor then
			pcall(tip.SetBackdropColor, tip, s.backdrop[1], s.backdrop[2],
				s.backdrop[3], s.backdrop[4])
		end
		if s.hadBackdrop and tip.SetBackdrop then
			pcall(tip.SetBackdrop, tip, s.hadBackdrop)
		end
		if s.backdropBorder and tip.SetBackdropBorderColor then
			pcall(tip.SetBackdropBorderColor, tip, s.backdropBorder[1],
				s.backdropBorder[2], s.backdropBorder[3], s.backdropBorder[4])
		end
	end
	restoreFonts(tip)
	-- ONLY WHAT WAS SKINNED (Josh 2026-09-23, audit): OnDisable walks every
	-- tooltip we hooked, and one never skinned had its border shown and its
	-- padding zeroed by a switch that had done nothing to it
	if not s then
		return
	end
	-- the same guard skin() has: some tooltips answer this with something
	-- that is not a frame
	if tip and type(tip.NineSlice) == "table" and tip.NineSlice.Show then
		pcall(tip.NineSlice.SetAlpha, tip.NineSlice, 1)
		pcall(tip.NineSlice.Show, tip.NineSlice)
	end
	if tip and tip.SetPadding then
		pcall(tip.SetPadding, tip, 0, 0, 0, 0)
		s.padded = nil
	end
	-- and the width a unit tooltip was held to, handed back
	if tip and tip.SetMinimumWidth then
		pcall(tip.SetMinimumWidth, tip, 0)
	end
end
local REACTION = {
	[1] = { 0.90, 0.35, 0.35 }, [2] = { 0.90, 0.35, 0.35 }, [3] = { 0.95, 0.70, 0.25 },
	[4] = { 0.95, 0.85, 0.30 }, [5] = { 0.35, 0.82, 0.45 }, [6] = { 0.35, 0.82, 0.45 },
	[7] = { 0.35, 0.82, 0.45 }, [8] = { 0.35, 0.82, 0.45 },
}

-- FOUR THINGS, NOT FOUR LINES (Josh 2026-09-19). Everything on the tooltip
-- was the same size in a different colour, which is a list rather than a
-- hierarchy: your eye has to read all of it to find the part it wanted. These
-- are the four roles it actually has, and each one is told apart by size and
-- weight before colour is spent on anything:
--
--   HEADER      the name, biggest, in class colour, with the level opposite
--   tags        what they are and what state they are in, small capitals on
--               boxes; grey, unless the state is one you act on
--   rows        one thing each - an objective, your kills, your note - led by
--               a picture in its owner's colour (Core/Tooltip.lua, T.Row)
--   footer      anything the client said that is too long for a tag
--
-- (Josh 2026-10-17, the tooltip canvas "C, everything as tags": the grey line
-- under the name and the hairline above it went; the tags took their place.)
--
-- The lines are Blizzard's own FontStrings and are shared with every other
-- tooltip, so anything set here is put back the moment this one goes away.
local HEADER, LEVEL, SUB, FOOT = 14, 13, 10, 10

local lineOf = function(tip, i, side) return BT.UnitTip.LineOf(tip, i, side) end
local sizeLine = function(tip, i, size, side) return BT.UnitTip.SizeLine(tip, i, size, side) end
restoreFonts = function(tip) return BT.UnitTip.RestoreFonts(tip) end

-- FIXED, NOT ASKED (the settings canvas, Josh 2026-10-04: "This addon is
-- supposed to be an opinionated solution, not fully customizable"). What
-- each of the page's switches said by default is what the tooltips do: the
-- guild and another faction shown, the sell price small, an item's level,
-- in the corner; no health bar, no targeting line, not hidden in a fight.
-- (2026-10-05, cleanup) Nothing reads the old switches now, so the code for
-- their other answers is gone: the health bar, the targeting line, the
-- tooltip at the pointer and the tooltip put away in a fight.

-- the tests look at the edge a tooltip is wearing
function M.Skins()
	return skins
end

-- what the module asked for, so a test can check the client kept it rather
-- than checking a number written down twice
function M.Padding()
	return PAD_X, PAD_BOTTOM, PAD_Y, PAD_TOP, PAD_LEFT
end

-- ONLY WHEN IT CHANGES (Josh 2026-09-19). SetPadding re-lays-out the tooltip,
-- and this runs on every OnShow and every rebuild - which on a mouseover that
-- re-sets itself each frame is a re-layout each frame, and that is what "the
-- tooltip jumps around" is.
--
-- But it cannot be set once and forgotten either: the client sets the padding
-- ITSELF when it inserts the health bar - that is how it reserves room for one
-- - so ours is replaced by a tall bottom edge and the band of empty space
-- under the last line comes back. Reading it first means we re-apply exactly
-- when the client has changed it underneath us.
--
-- AND IT HAS TO RUN LAST. Show() on a tooltip makes the client lay it out
-- again, bar and all, so a pass that ran before the Show was undone by it -
-- which is why the band survived three goes at this.
repad = function(tip, s, force)
	if not (tip and tip.SetPadding) then
		return
	end
	-- THE TIGHT PADDING IS THE ONES WE BUILD, NOT EVERY TOOLTIP (Josh
	-- 2026-09-21). Negative padding asks for a frame SMALLER than the client
	-- would draw. On a unit tooltip that is safe, because we write every line
	-- in it and it is measured afterwards. On one we only dress - an item, a
	-- quest pin - the client measured the text against its own inset before we
	-- said anything, so taking five pixels off each side leaves the frame ten
	-- pixels narrower than the words in it: the text runs past the edge and
	-- the last line falls out of the bottom.
	--
	-- This is the same trap as resizing an item's name to header size, which
	-- made it wider than the client had measured for.
	local ours = s and s.ours
	local right, left = ours and PAD_X or 0, ours and PAD_LEFT or 0
	-- THE CHAT LINK'S CLOSE BUTTON. Its tooltip has an X in the top right
	-- corner, and the client keeps sixteen pixels for it when the name would
	-- run under it (ItemRefTooltipMixin:ItemRefSetHyperlink). One written
	-- again keeps them always, or the next pass here would take them back.
	if tip == _G.ItemRefTooltip then
		right = math.max(right, M.CLOSE_ROOM)
	end
	-- how tight the bottom is depends on whether we wrote the lines
	local bottom = (ours and PAD_BOTTOM or PAD_Y) + ((s and s.extraBottom) or 0)
	local top = (s and s.wantTop) or PAD_Y
	local want = true
	if tip.GetPadding then
		local ok, r, b, l, t = pcall(tip.GetPadding, tip)
		if ok then
			local N = BT.Pill.Number
			want = N(r, -1) ~= right or N(b, -1) ~= bottom
				or N(l, -1) ~= left or N(t, -1) ~= top
		end
	elseif s and s.padded and not force then
		-- no way to ask: `force` is the rebuild, once per SetUnit, rather than
		-- once per frame
		want = false
	end
	if want then
		pcall(tip.SetPadding, tip, right, bottom, left, top)
		if s then
			s.padded = true
		end
	end
end
M.Repad = repad
M.CLOSE_ROOM = 16

-- How hard this thing is: its level, in the colour of how hard it is for you.
-- ELITE, RARE AND BOSS ARE A TAG BESIDE IT (Josh 2026-10-17, the tooltip
-- canvas), not a "+", an "r" or a "B" after it.
M.RANK_TAG = {
	elite = { "Elite", "elite" }, rareelite = { "Rare elite", "elite" },
	rare = { "Rare", "rare" }, worldboss = { "Boss", "elite" },
}
-- a dead unit's name and level, greyed
M.DEAD_INK = BT.TEXT.muted

-- the classification, or "normal" when the client will not say
local function classOf(unit)
	-- guarded like every other question we ask about a unit: this client
	-- refuses some of them, and an unguarded refusal here took the whole
	-- rebuild down inside a pcall, leaving the client's own tooltip (Josh
	-- 2026-09-19)
	local okc, class = pcall(function()
		return UnitClassification and UnitClassification(unit) or "normal"
	end)
	-- a secret answer is a string that cannot be compared: read as ordinary
	if not okc or type(class) ~= "string" or (issecretvalue and issecretvalue(class)) then
		return "normal"
	end
	return class
end

local function levelText(unit, isPlayer, dead)
	local level = UnitLevel and UnitLevel(unit) or 0
	local text
	if level and level > 0 then
		text = tostring(level)
	else
		text = "??" -- a boss, or something too far above you to read
	end
	local r, g, b = 0.85, 0.85, 0.85
	-- THE COLOUR MEANS "HOW HARD" (Josh 2026-09-22), which is a question
	-- about a mob. On a player a grey eleven read as "unimportant", so a
	-- player's level is plain text.
	-- by the shared rule (Core/Util.lua, U.LevelColour): the client's own
	-- answer is the modern game's on this build
	if dead then
		r, g, b = M.DEAD_INK[1], M.DEAD_INK[2], M.DEAD_INK[3]
	elseif not isPlayer then
		local c = U.LevelColour(level)
		if c then
			r, g, b = c[1], c[2], c[3]
		end
	end
	return text, r, g, b
end

local function reactionColor(unit)
	local n = UnitReaction and UnitReaction(unit, "player")
	local c = n and REACTION[n]
	return c or { 0.85, 0.85, 0.85 }
end

-- THE GUILD IN GREEN (Josh 2026-09-29: "Instead of the middle dot and guild
-- name, can we remove the dot and make <guild name> green?"): the guild
-- chat's green, in angle brackets, on a line of its own under the tags
-- (Josh 2026-10-17: "Guild name should be below that in the old green
-- style"). Chat links write the name in it too (Modules/Chat/Links.lua).
M.GUILD = "|cff40ff40%s|r"

-- a string the client will let us read, or nil
local function plainText(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, v = pcall(fn, ...)
	if ok and type(v) == "string" and v ~= "" and not (issecretvalue and issecretvalue(v)) then
		return v
	end
	return nil
end

-- a yes or no the client will let us read; a secret or a refusal is no
local function plainYes(fn, ...)
	if type(fn) ~= "function" then
		return false
	end
	local ok, v = pcall(fn, ...)
	if not ok or (issecretvalue and issecretvalue(v)) then
		return false
	end
	return v and true or false
end
M.PlainYes = plainYes

-- one tag on the list, once
local function addTag(tags, words, kind)
	if type(words) ~= "string" or words == "" then
		return
	end
	for _, t in ipairs(tags) do
		if t[1] == words then
			return
		end
	end
	tags[#tags + 1] = { words, kind or "plain" }
end

-- WHAT THEY ARE, AS TAGS (Josh 2026-10-17, the tooltip canvas "C, everything
-- as tags"). A player: race and class. Anything else: its type and its
-- family. Each tag is { words, kind } for Core/Tooltip.lua's T.TAG.
-- TWO OR THREE, NOT FIVE (Josh, the same day: "I think we are tagging too
-- much stuff now. I think we should only have 2-3 tags per tooltip on
-- average"). What a unit is, and the states you act on, are tags. Who it is
-- with is a line under them in the guild's green - a player's <guild>, an
-- NPC's <job> (`about.guild`, `about.title`) - and the rest (a reputation
-- faction, a faction not yours, Tameable) is small print (M.Compose).
--
-- `spoken` is everything these speak for, whether a tag says it or it was
-- left out on purpose (your own faction): the client's own lines that say
-- the same are not said again (clientLines). `about` keeps the race and
-- class for the client's own longer race line (M.Compose).
function M.Identity(unit, isPlayer)
	local tags, spoken, about = {}, {}, {}
	local function say(words)
		if type(words) == "string" then
			spoken[words] = true
		end
	end
	if isPlayer then
		local race, class = plainText(UnitRace, unit), plainText(UnitClass, unit)
		about.race, about.class = race, class
		say(race)
		say(class)
		if race and class then
			say(race .. " " .. class)
		end
		addTag(tags, race)
		addTag(tags, class)
		local guild = plainText(GetGuildInfo, unit)
		if guild then
			say(guild)
			say("<" .. guild .. ">")
			about.guild = guild
		end
		-- the faction only when it is the one you are not: yours is not news
		local theirs, mine = plainText(UnitFactionGroup, unit), plainText(UnitFactionGroup, "player")
		for _, f in ipairs({ theirs or false, mine or false }) do
			if f then
				say(f)
				say(_G["FACTION_" .. f:upper()] or f)
			end
		end
		if theirs and mine and theirs ~= mine and theirs ~= "Neutral" then
			about.faction = _G["FACTION_" .. theirs:upper()] or theirs
		end
	else
		-- read off the tooltip's own second line: UnitPVPName returns the name
		-- with the title folded in, never the title on its own (Core/Util.lua,
		-- U.NpcTitle)
		local title = nil
		if _G.GameTooltipTextLeft2 then
			title = U.NpcTitle(_G.GameTooltipTextLeft2:GetText())
		end
		if title and title ~= "" then
			say(title)
			say("<" .. title .. ">")
			about.title = title
		end
		-- the type and the family both: whichever the client wrote on a line
		-- of its own is said by these
		local kind, family = plainText(UnitCreatureType, unit), plainText(UnitCreatureFamily, unit)
		say(kind)
		say(family)
		addTag(tags, kind)
		addTag(tags, family)
	end
	return tags, spoken, about
end

-- WHAT STATE IT IS IN, FROM THE CLIENT'S OWN WORDS. Skinning (or herbs, ore
-- and salvage) and PvP reach an addon only as lines the client wrote; dead
-- is asked (UnitIsDead), so its "Corpse" line is already said.
local SKIN_WORDS = { "UNIT_SKINNABLE_LEATHER", "UNIT_SKINNABLE_HERB", "UNIT_SKINNABLE_ROCK", "UNIT_SKINNABLE_BOLTS" }
function M.StateOf(line)
	for _, key in ipairs(SKIN_WORDS) do
		if _G[key] and _G[key] == line then
			return "skin", line
		end
	end
	if line == "Skinnable" then
		return "skin", line
	end
	if line == "PvP" or (_G.PVP and line == _G.PVP) then
		return "pvp", line
	end
	if line == "Corpse" or (_G.CORPSE and line == _G.CORPSE) then
		return "dead", line
	end
	return nil
end

-- the longest a line of the client's may be and still share a line with
-- others (a faction, "Tameable"); longer, or with a number in it, it has a
-- line of its own
M.TAG_MOST = 24
-- A class's icon as markup inside the name's text, the client's own
-- (GetClassAtlas, Blizzard_SharedXML/SharedConstants.lua), or nil where this
-- client has no such picture. The space after it is the gap before the name.
M.CLASS_ICON = 14
function M.ClassIcon(classFile)
	if type(classFile) ~= "string" or classFile == "" then
		return nil
	end
	local atlas = ("classicon-%s"):format(classFile:lower())
	if C_Texture and C_Texture.GetAtlasInfo then
		local ok, info = pcall(C_Texture.GetAtlasInfo, atlas)
		if not (ok and info) then
			return nil
		end
	end
	return ("|A:%s:%d:%d|a "):format(atlas, M.CLASS_ICON, M.CLASS_ICON)
end

-- THE REWRITE. Runs before every other contributor, because everything after
-- it adds lines to what this leaves behind.
-- THE CLIENT'S OWN FOOTNOTE, AND WHY IT STAYS (Josh 2026-09-19). Hover a unit
-- FRAME and Blizzard appends "<Right click for Frame Settings>" AFTER the
-- tooltip has been set - after every hook we have - so ClearLines never sees
-- it and nothing we do during a rebuild can refuse it.
--
-- It was unwritten a frame later instead, and that was worse than the line:
--
--   the text was blanked and the line sized to a pixel, but the FONT is the
--   client's own FontString and it survives. The next time the client wrote
--   that line it wrote it into a one-point font - the tiny text along the
--   bottom edge - and because our pass changed the tooltip's height a frame
--   after it was drawn, the whole tooltip grew and shrank once per frame.
--
-- So it stays. A line of small print at the bottom of a tooltip is a fair
-- price for one that does not flicker, and the alternative is a race against
-- the client that we lose every frame.

-- WHY YOU ARE HITTING IT (Josh 2026-09-19). The client writes the quests a
-- creature counts towards onto its tooltip - the quest's name, then each
-- objective with its count - and rebuilding the tooltip threw all of it away.
-- That is the one thing on a mob's tooltip you actually read.
--
-- There is no API for it on this build: the lines exist only as text the
-- client already wrote, so they have to be lifted before ClearLines, the same
-- way an NPC's <Innkeeper> title is. Guessing which lines they are from their
-- shape is fragile, so they are matched against your own quest log instead: a
-- line whose text is the title of a quest you are on begins the block, and
-- everything under it until the next known title or the end is its objectives.
-- What ENDS a quest block. The client's own footnotes sit under the quest
-- lines, so without these the "Press F6" line gets copied back in as if it
-- were an objective (Josh 2026-09-19).
local NOT_A_QUEST = { "Press F6", "Right click", "Frame Settings" }

local QUEST_TITLE = BT.TEXT.goldSoft
local QUEST_DONE = { 0.36, 0.70, 0.48 }

-- EVERYTHING ELSE THE CLIENT SAID (Josh 2026-09-19). Rebuilding a tooltip
-- means every line the client wrote is gone unless we put it back, and the
-- client writes more than the name and the level: tapped, tameable, skinnable,
-- PvP, "Looking for group", a summon that will not work, whatever the next
-- patch adds. Listing them all would be a list that goes stale.
--
-- So the rule is the other way round: anything the client wrote that we have
-- not SAID OURSELVES comes across, as a tag or as small print (M.Compose).
-- M.Identity reports what it speaks for - including what it deliberately left
-- out, like your own faction - and the name, the level line and the quest
-- block are accounted for here.
local function clientLines(tip, spoken, name)
	if not tip.NumLines then
		return nil
	end
	local levelWord = _G.LEVEL
	local out = nil
	for i = 2, BT.Pill.Number(tip:NumLines(), 0) do
		local fs = lineOf(tip, i)
		local text = fs and fs.GetText and fs:GetText()
		-- a line the client keeps secret is not compared with anything
		if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
			local trimmed = text:match("^%s*(.-)%s*$")
			local skip = trimmed == "" or trimmed == name or spoken[trimmed]
			-- "Level 8 Elite", in whatever this client calls a level
			if not skip and levelWord and trimmed:find(levelWord, 1, true) == 1 then
				skip = true
			end
			if not skip then
				for _, needle in ipairs(NOT_A_QUEST) do
					if trimmed:find(needle, 1, true) then
						skip = true
						break
					end
				end
			end
			if not skip then
				out = out or {}
				out[#out + 1] = trimmed
			end
		end
	end
	return out
end

-- EVERYTHING A UNIT LEFT BEHIND (Josh 2026-09-21). A quest object in the
-- world, a herb node, a mailbox: the client shows these on GameTooltip and
-- they are neither a unit nor an item, so NEITHER of our rebuilds runs on
-- them. Whatever the tooltip was wearing a moment ago is what they get.
--
-- That is why the same quest item looked right on its own, lost its skin after
-- hovering yourself, and wore an NPC's nameplate after hovering one: three
-- different sets of leftovers.
--
-- So anything that is not a unit is stripped back to the plain surface first,
-- and ComposeItem adds the item things on top if it turns out to be an item.
-- NOT FOR OUR OWN CLEAR (2026-10-17, audit). A rebuild clears the tooltip
-- too, and its clear set off this and M.UnitTooltipHidden again, each with
-- its own repaint of the edge, while the rebuild dresses the tooltip itself
-- straight after. M.clearing says the clear is ours (M.ClearLines).
function M.ClearLines(tip)
	M.clearing = true
	local ok, err = pcall(tip.ClearLines, tip)
	M.clearing = false
	if not ok then
		error(err, 0)
	end
end

function M.DressPlain(tip)
	local s = skins[tip]
	if s then
		s.wantEdge = nil
		s.wantTop = nil
		s.extraBottom = nil
		s.ours = nil
		if s.accent then
			s.accent:Hide()
		end
		if s.crest then
			s.crest:Hide()
		end
	end
	if tip.SetMinimumWidth then
		pcall(tip.SetMinimumWidth, tip, 0)
	end
	-- force: the padding a unit asked for has to come off even though nothing
	-- else about the tooltip changed; the plain edge is painted in it
	M.Dress(tip, true)
	return s
end

function M:OnEnable()
	M.Dress(GameTooltip)
	-- some of these are created by the client the first time they are needed,
	-- so this is worth another go whenever the module comes back on (a slice
	-- a frame: this runs on every loading screen, see M.HookOthers)
	M.HookOthers(false, true)
	BT.UnitTip.Restack()
end

-- AND AT LOGIN (Josh 2026-09-20). OnEnable fires on the off-to-on transition,
-- which never happens to a module that was already on. Everything here is
-- idempotent, so the login pass costs nothing and means the first tooltip of
-- the session is already dressed rather than being dressed as it appears.
function M:OnBind()
	M:OnEnable()
end

-- Put it back the way the client had it: a module you switch off has to leave
-- nothing behind, and a tooltip stuck at 0.95 scale with no health bar would
-- be exactly the kind of leftover that makes people uninstall addons.
function M:OnDisable()
	if M.Headers then
		M.Headers:Undress()
	end
	unskin(GameTooltip)
	for _, tip in pairs(M.dressed or {}) do
		unskin(tip)
		if tip.SetScale then
			tip:SetScale(1)
		end
	end
	BT.UnitTip.RestoreFonts()
	if GameTooltip and GameTooltip.SetScale then
		GameTooltip:SetScale(1)
	end
	if GameTooltipStatusBar then
		if barWas then
			pcall(GameTooltipStatusBar.SetHeight, GameTooltipStatusBar, barWas.height)
			if barWas.color and GameTooltipStatusBar.SetStatusBarColor then
				pcall(GameTooltipStatusBar.SetStatusBarColor, GameTooltipStatusBar,
					barWas.color[1], barWas.color[2], barWas.color[3])
			end
		end
		GameTooltipStatusBar:Show()
	end
	M.UnstyleTabs()
	BT.UnitTip.Restack()
end

-- for the files after this one (M.shared, Tooltips.lua)
local S = M.shared
S.DIM, S.SPINE, S.PAD_X, S.PAD_LEFT, S.PAD_TOP = DIM, SPINE, PAD_X, PAD_LEFT, PAD_TOP
S.MIN_W, S.MAX_W, S.HEAD_MAX_W, S.rememberBar, S.repad = MIN_W, MAX_W, HEAD_MAX_W, rememberBar, repad
S.SKIN_FILL, S.SKIN_RIM, S.applyEdge, S.skins, S.tex = SKIN_FILL, SKIN_RIM, applyEdge, skins, tex
S.skin, S.BODY_INDENT, S.indentBody, S.UNKNOWN_EDGE, S.edgeFor = skin, BODY_INDENT, indentBody, UNKNOWN_EDGE, edgeFor
S.HEADER, S.LEVEL, S.SUB, S.FOOT, S.lineOf = HEADER, LEVEL, SUB, FOOT, lineOf
S.sizeLine, S.classOf, S.levelText, S.reactionColor, S.plainText = sizeLine, classOf, levelText, reactionColor, plainText
S.plainYes, S.addTag, S.NOT_A_QUEST, S.QUEST_TITLE, S.QUEST_DONE = plainYes, addTag, NOT_A_QUEST, QUEST_TITLE, QUEST_DONE
S.clientLines = clientLines

-- Tooltips: an item's tooltip, read. The quality spine and the quiet footer
-- (M.Dress), the client's lines told apart (M.ReadItem, M.ReadRecipe), and
-- what the card shows of them: figures, facts, tags, the icon and the price.
-- Modules/Tooltips/ItemCard.lua draws the card from these.
--
-- The fourth of the module's seven files (see M.shared in Tooltips.lua).
local _, BT = ...

local U = BT.Util
local M = BT.GetModule("tooltips")

-- the locals of the files before this one (M.shared, Tooltips.lua)
local S = M.shared
local DIM, skin, FOOT, lineOf = S.DIM, S.skin, S.FOOT, S.lineOf

-- ---------------------------------------------------------------------------
-- ITEM TOOLTIPS
--
-- An item tooltip is written again as a card (M.RebuildItem, ItemCard.lua), the
-- comparison ones too. One in a shape the card does not know, such as a
-- recipe, is restyled where it is (M.ItemLines). Either way, two things are
-- done to it as well.
--
-- THE SPINE, IN THE ITEM'S QUALITY. Grey, white, green, blue, purple - the
-- same edge the unit tooltip wears, answering the same kind of question one
-- glance earlier than reading the name in its colour does.
--
-- THE QUIET FOOTER. "Sell Price: 37" and "Press F6 to submit an issue for
-- this Item" arrive in the same size and a louder colour than what the item
-- actually does. They are footnotes, so they are sized and coloured as
-- footnotes, in place - the lines cannot be moved, but they can stop
-- shouting.
-- ---------------------------------------------------------------------------
local WHITE = { 1, 1, 1 }

-- THE CLIENT'S OWN HELPER THROWS ON ITS OWN TOOLTIPS (Josh 2026-09-21).
-- Sweeping for every frame that says it is a GameTooltip found some the
-- client never puts items in - SettingsTooltip among them - and asking
-- TooltipUtil what item is displayed on one of those dies inside Blizzard's
-- code, not ours. Both ways of asking go through a pcall now: "what item is
-- this" is a question a tooltip is allowed to have no answer to.
local function itemQuality(tip)
	local quality
	-- THE LINK, NOT THE NAME (2026-10-17, audit): GetDisplayedItem answers
	-- name, link and id, as GetItem does, and the quality was asked of the
	-- name; shownItem (below) reads the link from either
	local link = M.ShownItem(tip)
	if not link then
		return nil
	end
	if C_Item and C_Item.GetItemQualityByID then
		local ok, q = pcall(C_Item.GetItemQualityByID, link)
		quality = ok and q or nil
	end
	if quality == nil then
		quality = select(3, BT.Util.ItemInfo(link))
	end
	if quality == nil then
		return nil
	end
	local get = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
	if not get then
		return nil
	end
	local ok, r, g, b = pcall(get, quality)
	if ok and type(r) == "number" then
		return r, g, b
	end
	return nil
end

-- A line that is a footnote rather than a fact about the item.
local function isFootnote(text)
	if not text or text == "" then
		return nil
	end
	if SELL_PRICE and text:find(SELL_PRICE, 1, true) then
		return "price"
	end
	if text:find("Sell Price", 1, true) then
		return "price"
	end
	-- the beta client's own line, on every item in the game
	if text:find("submit an issue", 1, true) or text:find("F6", 1, true) then
		return "beta"
	end
	return nil
end

-- an item's name sits on its quality spine, so it gets the same edge the unit
-- name gets on its class band
local function shadowTitle(tip)
	BT.UnitTip.Shadow(tip, 1)
	BT.UnitTip.Shadow(tip, 1, "TextRight")
end

local function quietFooter(tip)
	-- through the guard like every other measurement: this now runs on
	-- tooltips we did not build, and one of them answering NumLines with
	-- something that is not a number would take the whole pass down
	local lines = BT.Pill.Number(tip.NumLines and tip:NumLines(), 0)
	local quieted = 0
	for i = 2, lines do
		local fs = BT.UnitTip.LineOf(tip, i)
		local text = fs and fs.GetText and fs:GetText()
		local kind = isFootnote(text)
		if kind and fs.SetTextColor then
			quieted = quieted + 1
			BT.UnitTip.SizeLine(tip, i, FOOT)
			if kind == "beta" then
				BT.Ink(fs, "ghost") -- nearly gone; it is not about the item
			else
				BT.Ink(fs, "muted")
			end
		end
	end
	-- (how many lines changed size: M.ComposeItem)
	return quieted
end

-- ONE PLACE THAT DRESSES A TOOLTIP (Josh 2026-09-19). The skin and the size
-- belong to every tooltip this module is responsible for, not only to the unit
-- one it rebuilds - the item tooltip staying at the client's size while the
-- panel said 70% is what "the options do nothing" looked like. The skin is
-- guarded: a client that will not take a texture on its tooltip still gets the
-- size, rather than losing both to one error.
-- `force` says this is a rebuild rather than a tooltip merely showing itself:
-- the padding is re-asserted even on a client that will not tell us what it is.
-- `ours` says we are about to write every line in this tooltip, which is what
-- makes the tight padding safe. It has to be known BEFORE repad runs, not set
-- afterwards: repad is inside here, and a flag set after it only takes effect
-- on the next tooltip (Josh 2026-09-21).
function M.Dress(tip, force, ours)
	if not tip then
		return nil
	end
	local ok, s = pcall(skin, tip, force, ours)
	-- likewise: SetScale re-anchors and re-measures, so it is worth doing only
	-- when the number is actually different
	if tip.SetScale then
		-- the one size (UI/Settings.lua), a little under the panels'
		local want = 0.95 * (BT.Scale and BT.Scale() or 1)
		local now = BT.Pill.Number(tip.GetScale and tip:GetScale(), -1)
		if math.abs(now - want) > 0.001 then
			tip:SetScale(want)
		end
	end
	return ok and s or nil
end

-- ITEM LEVEL, BESIDE THE NAME (Josh 2026-09-22). This client knows every
-- item's level and never says it. It goes on the right of the name line, the
-- way a spell's rank does, so the tooltip gains a number and not a line - and
-- only on things you wear: a reagent's level means nothing to anybody.
local NOT_WORN = { [""] = true, INVTYPE_NON_EQUIP = true, INVTYPE_NON_EQUIP_IGNORE = true,
	INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true, INVTYPE_BODY = true,
	INVTYPE_TABARD = true }

function M.ItemLevelText(itemLink)
	local itemlevel = BT.GetModule("itemlevel")
	local info = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
	if not (itemLink and itemlevel and itemlevel.LevelOf and type(info) == "function") then
		return nil
	end
	local ok, _, _, _, _, _, _, _, _, equipLoc = pcall(info, itemLink)
	if not ok or equipLoc == nil or NOT_WORN[equipLoc] then
		return nil
	end
	local lvl = itemlevel.LevelOf(itemLink)
	return lvl and ("|cff8a9894ILVL|r %d"):format(lvl) or nil
end

-- THE ITEM A TOOLTIP SHOWS, ON EVERY KIND (2026-10-17, audit): the
-- comparison tooltips have no GetItem (ShoppingTooltipTemplate is the
-- client's TooltipDataHandlerMixin), so the client's TooltipUtil is asked
-- first. Its link, or nil; ask before a rebuild clears the tooltip.
function M.ShownItem(tip)
	if TooltipUtil and TooltipUtil.GetDisplayedItem then
		local ok, _, link = pcall(TooltipUtil.GetDisplayedItem, tip)
		if ok and link then
			return link
		end
	end
	if tip.GetItem then
		local ok, _, link = pcall(tip.GetItem, tip)
		if ok and link then
			return link
		end
	end
	return nil
end
local shownItem = M.ShownItem

local function itemLevel(tip)
	local itemLink = shownItem(tip)
	local text = itemLink and M.ItemLevelText(itemLink)
	local right = text and BT.UnitTip.LineOf(tip, 1, "TextRight")
	-- the client's own right-hand text on the name line, if it has any, wins
	if not right or (right.IsShown and right:IsShown() and (right:GetText() or "") ~= "") then
		return nil
	end
	right:SetText(text)
	right:SetTextColor(1, 1, 1)
	-- SMALL PRINT BESIDE THE NAME (Josh 2026-10-17: "Make the ilvl much
	-- smaller"): it was the name's own size
	BT.UnitTip.SizeLine(tip, 1, M.ILVL_SIZE, "TextRight", "text")
	right:Show()
	return right
end
M.ItemLevel = itemLevel
M.ILVL_SIZE = 10

-- ---------------------------------------------------------------------------
-- AN ITEM IN THE UNIT TOOLTIP'S STYLE (Josh 2026-10-17: "Could we use the same
-- style for item tooltips? Currently the text kind of all looks the same",
-- then "Rebuild directly")
-- ---------------------------------------------------------------------------
--
-- Not rebuilt: the client writes an item tooltip in more shapes than a list
-- could follow (a recipe with an item inside it, sets, sockets), so each of
-- its lines is restyled where it is. The client says what kind of line each
-- one is, and which tooltip line it went on (tooltipData.lines[i].type and
-- .lineIndex, Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua):
--
--   binding, "Unique"            an outlined tag: a state of your copy, not
--                                what the item is ("should probably look
--                                different than the tags under it"), with
--                                room under it
--   the slot and its type        two grey tags ("Main Hand", "Mace")
--   damage, stats, effects       the rows' size, in the colours the game gave
--                                them (green effects, red requirements)
--   damage per second,           small grey print
--   durability
--   flavour text                 the note's italic
--
-- The name stays as the client drew it (see below), and the sell price and
-- the F6 line are quietened after (quietFooter).

-- what the client wrote, where it may be read
local function plainLine(v)
	if v == nil or (issecretvalue and issecretvalue(v)) then
		return nil
	end
	return v
end

-- some words without the colours written into them ("|cff00ff00...|r")
function M.Bare(text)
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- A LINE WITH NOTHING TO READ ON IT (Josh 2027-01-01, Premier Luminous
-- Shoulders: an empty stretch at the top of the other addons' box). The game
-- parts a set from what is around it with lines that are a space, not
-- empty. Three of them were carried into the box as rows.
function M.Blank(text)
	return type(text) ~= "string" or not M.Bare(text):gsub("\194\160", " "):find("%S")
end

-- the client's own sentence as a pattern: its numbers ("%d", "%.3g", "%s")
-- captured, a plural ("|4sec:secs;") any word
-- AND NOT ITS COLOURS (2026-10-17, audit): ITEM_CREATED_BY is written in
-- green, "|cff00ff00<Made by %s>|r", and a line that came without them did
-- not match; lines are matched bare too (M.ReadItem). The items' patterns
-- are made here as well, so "(%.1f damage per second)" is read.
local function shape(global, fallback)
	local form = M.Bare(type(_G[global]) == "string" and _G[global] or fallback)
	local holes = form:gsub("%%%%", "\2"):gsub("%%[%-%d%.]*[sdfg]", "\1"):gsub("|4[^;]*;", "\3")
	local escaped = holes:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	local pattern = escaped:gsub("\1", "(.-)"):gsub("\2", "%%%%"):gsub("\3", "%%a+")
	return "^" .. pattern .. "$"
end
M.Shape = shape
M.DPS_LINE = shape("DPS_TEMPLATE", "(%s damage per second)")
M.DURABILITY_LINE = shape("DURABILITY_TEMPLATE", "Durability %d / %d")

-- a line made a row of tags: its words go, the tags are laid where they were;
-- `size` makes the line taller, and `point` hangs them from its top
M.BOUND_LINE = 13
local function tagLine(tip, i, tags, size, point)
	local T = BT.UnitTip
	local fs = lineOf(tip, i)
	if not (fs and fs.SetText) or #tags == 0 then
		return false
	end
	pcall(fs.SetText, fs, T.TAG_BLANK)
	local right = lineOf(tip, i, "TextRight")
	if right and right.SetText then
		pcall(right.SetText, right, "")
	end
	T.SizeLine(tip, i, size or T.TAG_LINE, nil, "text")
	T.TagsOnLine(tip, i, tags, point)
	return true
end

-- Restyles the lines `data` names; returns how many
function M.ItemLines(tip, data)
	if type(data) ~= "table" or type(data.lines) ~= "table" then
		return 0
	end
	local T = BT.UnitTip
	local LT = (Enum and Enum.TooltipDataLineType) or {}
	T.HideTags(tip)
	local n = 0
	for _, line in ipairs(data.lines) do
		local i = plainLine(type(line) == "table" and line.lineIndex or nil)
		local kind = plainLine(type(line) == "table" and line.type or nil)
		local left = plainLine(type(line) == "table" and line.leftText or nil)
		local right = plainLine(type(line) == "table" and line.rightText or nil)
		left = type(left) == "string" and left ~= "" and left or nil
		right = type(right) == "string" and right ~= "" and right or nil
		if type(i) == "number" and i > 1 then
			local fs = lineOf(tip, i)
			-- NO TAGS ON A TOOLTIP THAT IS NOT A CARD (Josh 2026-11-16, of a
			-- tailoring pattern: "Other tooltips look a bit strange, especially
			-- the tags"). A recipe, with the item it makes inside it, is not
			-- written again as a card: its lines stay where the game put them
			-- and are restyled here. This put "BoP" and, for the item inside,
			-- "HEAD" and "CLOTH" over those lines as tags. On the new card tags
			-- sit in the band beside the icon; with no band they hung in the
			-- middle of the text. In the new look these lines stay the game's
			-- own words, in the card's sizes.
			local tagged = not M.TILES_LOOK
			if tagged and ((kind ~= nil and kind == LT.ItemBinding) or (left and left == _G.ITEM_UNIQUE)) then
				-- its line taller than a row of tags, and the tag at the top of
				-- it: the room falls under it (Josh 2026-10-17: "Soulbound
				-- needs some margin under it"), and no line is moved; "BoP" as
				-- on a card (M.BindShort; 2026-10-17, audit)
				local short = M.BindShort(left)
				tagLine(tip, i, { { short or left, "bound", keepCase = short ~= nil } }, M.BOUND_LINE, "TOPLEFT")
			elseif tagged and kind ~= nil and kind == LT.EquipSlot then
				local tags = {}
				for _, words in ipairs({ left or false, right or false }) do
					if words then
						tags[#tags + 1] = { words }
					end
				end
				tagLine(tip, i, tags)
			elseif kind ~= nil and kind == LT.FlavorText then
				T.SizeLine(tip, i, T.ROW + 1, nil, "quote")
			elseif left and (left:find(M.DPS_LINE) or left:find(M.DURABILITY_LINE)) then
				T.SizeLine(tip, i, FOOT, nil, "text")
				if fs and fs.SetTextColor then
					fs:SetTextColor(DIM[1], DIM[2], DIM[3])
				end
			else
				T.SizeLine(tip, i, T.ROW, nil, "text")
				if right then
					T.SizeLine(tip, i, T.ROW, "TextRight", "text")
				end
			end
			n = n + 1
		end
	end
	return n
end

-- ---------------------------------------------------------------------------
-- AN ITEM, WRITTEN AS A SPELL IS (Josh 2026-10-18: the item tooltips "don't
-- match the spell tooltips. Might need to rework these so they match spell
-- tooltips", then "Option 1 for the item tooltips. Instead of "Item Level"
-- we can just use "ilvl"")
-- ---------------------------------------------------------------------------
--
--   [icon] the name, in its quality's colour              53.8 DPS
--          Axe · Two-Hand                                    63 ilvl
--   [153–256 damage] [3.80 speed] [BoE] [requires level 58]
--   +13 Stamina
--   Equip: +62 Attack Power.            the effects as the client wrote
--                                       them, in the game's green
--   anything else the client said, in its own colours
--   the flavour text, in the lore's italic
--   [a short bar] 61/120                    the sell price, in coins
--   Made by Lorelei
--
-- The two figures and the cells are the spell card's own (c.header,
-- c.cells): armour has its armor where a weapon has its DPS, and a potion
-- what its Use line comes to (M.ItemFigures); a potion's cells are its
-- amount and cooldown (M.ItemFacts). Written from the client's own account
-- of each line (M.ReadItem), so no line is placed by guessing where it sat.
-- A tooltip in a shape this does not know - a recipe with an item inside
-- it, a gem socket, the cost of a repair - is restyled where it is instead
-- (M.ItemLines). The icon, the figures, the cells and the bar are ours,
-- laid over lines kept for them, on each tooltip its own (M.ItemBits).

-- the sizes, in the game's points (Core/Fonts.lua moves them for the face)
M.ITEM = {
	NAME = 13.5, SUB = 10, HEAD = 8, ROW = 10.5, FLAVOUR = 12, FOOT = 9, MAKER = 9.5,
	ICON = 26, ICON_GAP = 7, ICON_TALL = 40,
	HEADLINE = 12, FIG_SMALL = 10, FIG_LABEL = 7.5, FIG_GAP = 4, CELL_PAD = 6, CELL_PAD_Y = 2, QUIET = 9.5,
	BAR_H = 3, BAR_W = 44, BAR_GAP = 5, MIN_W = 240, PLAIN_W = 180, INSET = 20, SPACER = 4,
}

-- the size to give a line for it to come out `px` tall (T.SizeLine moves
-- every size by the face's own amount)
local function lineFor(px)
	return px - (BT.Fonts.Size(px) - px)
end
local ITEM_INK = BT.TEXT.ink
local ITEM_SUB = BT.TEXT.quiet
local ITEM_HEAD = BT.TEXT.dim
local ITEM_GREEN = { 0.12, 1, 0 }
local ITEM_MAKER = { 0.37, 0.68, 0.37 }
-- a spell's description, kept where it says more than its figures: quieter
local ITEM_QUIET = BT.TEXT.muted

-- some words in a colour of their own, inside a line of another
local function hex(rgb, words)
	return ("|cff%02x%02x%02x%s|r"):format(math.floor(rgb[1] * 255 + 0.5), math.floor(rgb[2] * 255 + 0.5),
		math.floor(rgb[3] * 255 + 0.5), words)
end

-- the colour the client gave a line where it warns (a cost you cannot pay,
-- a level you have not reached, in red), or nil
local function warning(c)
	return (c ~= nil and c[2] < 0.5) and c or nil
end

-- THE FACTS AS THEIR CELLS SAY THEM, a spell's and an item's alike. Each
-- fact { text, rgb, lower }: its words, in small letters where `lower`
-- (the client's "Requires Level 58" as "requires level 58"); all of it in
-- `rgb` where the client warned with a colour, else its number brighter
-- than its words, wherever in them it is. Returns c.cells' items.
function M.FactCells(facts)
	local items = {}
	for _, f in ipairs(facts) do
		local words = f.lower and f.text:lower() or f.text
		local shown = words
		if f.rgb then
			shown = hex(f.rgb, words)
		else
			local before, n, after = words:match("^(%D-)(%+?%d[%d%.,–]*)(.*)$")
			if n then
				shown = before .. hex(ITEM_INK, n) .. after
			end
		end
		items[#items + 1] = { shown, words }
	end
	return items
end

-- the client's own sentences as patterns, their numbers captured (shape)
M.ITEM_LINES = {
	dps = shape("DPS_TEMPLATE", "(%s damage per second)"),
	damage = shape("DAMAGE_TEMPLATE", "%s - %s Damage"),
	armor = shape("ARMOR_TEMPLATE", "%s Armor"),
	block = shape("SHIELD_BLOCK_TEMPLATE", "%d Block"),
	level = shape("ITEM_MIN_LEVEL", "Requires Level %d"),
	durability = shape("DURABILITY_TEMPLATE", "Durability %d / %d"),
	maker = shape("ITEM_CREATED_BY", "<Made by %s>"),
	setBonus = shape("ITEM_SET_BONUS", "Set: %s"),
	setBonusGrey = shape("ITEM_SET_BONUS_GRAY", "(%d) Set: %s"),
}

-- BOE, NOT "BINDS WHEN EQUIPPED" (Josh 2026-10-17: "can we shorted "binds
-- when equipped" and "binds on pickup" to just BoE and BoP?"), in the case
-- players write them in. "Soulbound" stays a word: the item is already bound.
function M.BindShort(text)
	if type(text) ~= "string" then
		return nil
	end
	local short = {
		[_G.ITEM_BIND_ON_EQUIP or "Binds when equipped"] = "BoE",
		[_G.ITEM_BIND_ON_PICKUP or "Binds when picked up"] = "BoP",
		[_G.ITEM_BIND_ON_USE or "Binds when used"] = "BoU",
		[_G.ITEM_BIND_TO_ACCOUNT or "Binds to account"] = "BoA",
		["Binds on pickup"] = "BoP", ["Binds on equip"] = "BoE",
	}
	return short[text]
end

-- what sets an effect off, from the words the client starts its line with
local TRIGGERS = {
	{ "ITEM_SPELL_TRIGGER_ONEQUIP", "Equip:", "Equip" },
	{ "ITEM_SPELL_TRIGGER_ONUSE", "Use:", "Use" },
	{ "ITEM_SPELL_TRIGGER_ONPROC", "Chance on hit:", "Chance on hit" },
}
local function trigger(text)
	for _, t in ipairs(TRIGGERS) do
		local word = type(_G[t[1]]) == "string" and _G[t[1]] or t[2]
		if text:sub(1, #word) == word then
			return t[3], (text:sub(#word + 1):gsub("^%s+", ""))
		end
	end
	return nil, text
end

-- a line's colour as three numbers, where the client lets us read it
local function colourOf(c)
	-- the colour itself can be secret, and then not even its fields may be
	-- read (taint log, 2026-11-07: 46 lines)
	if type(c) ~= "table" or (issecretvalue and issecretvalue(c)) then
		return nil
	end
	local r, g, b = plainLine(c.r), plainLine(c.g), plainLine(c.b)
	if type(r) == "number" and type(g) == "number" and type(b) == "number" then
		return { r, g, b }
	end
	return nil
end
local function isGreen(c)
	return c ~= nil and c[2] > 0.8 and c[1] < 0.35 and c[3] < 0.35
end
-- the client's red on what you cannot use: a slot or weapon kind you have no
-- skill in, a level, class or profession you do not have
local function isRed(c)
	return c ~= nil and c[1] > 0.8 and c[2] < 0.35 and c[3] < 0.35
end

-- lines this rebuild does not know how to place: the tooltip is restyled
-- where it is instead
local ODD = { "NestedBlock", "GemSocket", "GemSocketEnchantment", "LearnableSpell", "AzeriteEssenceSlot",
	"AzeriteEssencePower", "AzeriteItemPowerDescription", "RuneforgeLegendaryPowerDescription", "ItemUpgradeLevel",
	"ToyName", "ToyText", "ToyEffect", "ToyDuration", "ToyDescription", "ToySource" }

-- The client's lines, sorted into what the tooltip shows; nil for a shape
-- this does not know. `shopping`: a comparison tooltip, which has no price.
function M.ReadItem(data, shopping)
	if type(data) ~= "table" or type(data.lines) ~= "table" then
		return nil
	end
	local LT = (Enum and Enum.TooltipDataLineType) or {}
	local odd = {}
	for _, name in ipairs(ODD) do
		if LT[name] ~= nil then
			odd[LT[name]] = true
		end
	end
	local P = M.ITEM_LINES
	local item = { stats = {}, effects = {}, rest = {}, notes = {}, extraDamage = {} }
	for _, line in ipairs(data.lines) do
		local shown = type(line) == "table" and plainLine(line.lineIndex)
		if shown then
			local kind = plainLine(line.type)
			if kind ~= nil and odd[kind] then
				return nil
			end
			local left = plainLine(line.leftText)
			local right = plainLine(line.rightText)
			left = type(left) == "string" and left ~= "" and left or nil
			right = type(right) == "string" and right ~= "" and right or nil
			local lc, rc = colourOf(line.leftColor), colourOf(line.rightColor)
			-- the words matched against the client's sentences, without colours
			local bare = left and M.Bare(left)
			if not item.name then
				if not left then
					return nil
				end
				item.name, item.quality = left, lc
			elseif kind ~= nil and kind == LT.ItemBinding then
				item.bind = left
			elseif left and (left == _G.ITEM_UNIQUE or left == "Unique" or left == _G.ITEM_UNIQUE_EQUIPPABLE
				or left:find("^Unique %(%d+%)$")) then
				item.unique = left
			elseif kind ~= nil and kind == LT.EquipSlot then
				-- with their colours: a rogue's "Two-Hand" and "Mace" are red
				item.slot, item.kind = left, right
				item.slotRgb, item.kindRgb = lc, rc
				item.unusable = item.unusable or isRed(lc) or isRed(rc)
			elseif kind ~= nil and kind == LT.SellPrice then
				local price = plainLine(line.price)
				if not shopping and type(price) == "number" and price > 0 then
					item.price = price
				end
			elseif kind ~= nil and kind == LT.FlavorText then
				item.flavour, item.flavourRgb = left, lc
			elseif kind ~= nil and kind == LT.ItemLevel and left and left:match("(%d+)%s*$") then
				-- the client's own "Item Level 10": said beside the kind
				item.level = left:match("(%d+)%s*$")
			elseif not left or (M.Blank(left) and M.Blank(right)) then
				-- a blank the client spaced with: our own spacing stands in
			elseif kind ~= nil and kind == LT.ItemEnchantmentPermanent then
				item.effects[#item.effects + 1] = { head = "Enchant", text = left, rgb = lc }
			elseif M.TILES_LOOK and not item.set and lc and lc[1] > 0.9 and lc[2] > 0.7 and lc[3] < 0.3
				and bare:match("^.+ %(%d+/%d+%)$") then
				-- A SET, KEPT TOGETHER (Josh 2026-11-17, working down what was
				-- left of the redesign: "Proceed step 6", gems and set pieces).
				-- The game writes a set as its name with a count in gold, "Defias
				-- Leather (2/5)", its pieces under it a little way in, grey
				-- where you do not wear one, then each bonus, grey until you
				-- wear enough. They were read as lines of no kind and came out
				-- in the grey box with other addons' lines. In the look they
				-- are a box of their own (M.WriteItemB). The look before keeps
				-- them where the game put them.
				local name, have, need = bare:match("^(.+) %((%d+)/(%d+)%)$")
				item.set = { name = name, have = tonumber(have), need = tonumber(need), pieces = {}, bonuses = {} }
			elseif item.set and #item.set.bonuses == 0 and left:find("^%s+%S") then
				-- (looked for before the facts: "  Blackened Defias Armor" would
				-- read as an armor figure)
				item.set.pieces[#item.set.pieces + 1] = { text = bare:match("^%s*(.-)%s*$"), worn = lc ~= nil and lc[1] > 0.8 }
			elseif bare:find(P.dps) then
				item.dps = bare:match(P.dps)
			elseif right and bare:find(P.damage) and right:find("%d") then
				local lo, hi = bare:match(P.damage)
				-- "41 - 77 Shadow Damage": the school comes off the top number
				local top, school = hi:match("^([%d%.,]+)%s+(.+)$")
				item.damage, item.speed = ("%s–%s"):format(lo, top or hi), right:match("([%d%.,]+)")
				item.school = school
			elseif bare:find(P.damage) then
				item.extraDamage[#item.extraDamage + 1] = { text = left, rgb = lc }
			elseif bare:find(P.armor) then
				item.armor = bare:match(P.armor)
			elseif bare:find(P.block) then
				item.block = bare:match(P.block)
			elseif bare:find(P.level) then
				item.require = { text = left, rgb = lc }
				item.unusable = item.unusable or isRed(lc)
			elseif bare:find(P.durability) then
				local now, most = bare:match(P.durability)
				item.durability = { now = tonumber(now), most = tonumber(most), text = now .. "/" .. most }
			elseif bare:find(P.maker) then
				item.maker = bare:match(P.maker)
			elseif item.set and (bare:find(P.setBonus) or bare:find(P.setBonusGrey)) then
				item.set.bonuses[#item.set.bonuses + 1] = { text = bare, active = isGreen(lc) }
			elseif bare:find(P.setBonus) or bare:find(P.setBonusGrey) then
				-- a set's bonus stays with the set's name and pieces above it,
				-- in the client's order: green as it is, it is not an enchant
				item.rest[#item.rest + 1] = { text = left, rgb = lc, wrap = true }
			elseif isFootnote(left) then
				item.notes[#item.notes + 1] = left
			else
				local head, text = trigger(left)
				if head then
					-- what sets it off, and the line whole, "Equip:" and all, as the
					-- card writes it with no headings now
					item.effects[#item.effects + 1] = { head = head, text = text, rgb = lc, line = left }
				elseif left:find("^[%+%-]%d") and not isGreen(lc) then
					item.stats[#item.stats + 1] = { text = left, rgb = lc }
				elseif isGreen(lc) and not left:find("^%(") then
					-- a green line nothing else names: an enchant laid on for a
					-- while (Rockbiter)
					item.effects[#item.effects + 1] = { head = "Enchant", text = left, rgb = lc }
				else
					item.rest[#item.rest + 1] = { text = left, rgb = lc, right = right, rrgb = rc,
						wrap = plainLine(line.wrapText) and true or nil }
					-- "Classes: Priest", "Requires Leatherworking (200)"
					item.unusable = item.unusable or isRed(lc)
				end
			end
		end
	end
	if not item.name then
		return nil
	end
	return item
end

-- A RECIPE, AND THE ITEM IT MAKES INSIDE IT (Josh 2026-11-17, of the mockup
-- with a "Makes" box: "Looks great. Proceed."). As this client sends one
-- (his record of Pattern: Filigreed Pristine Circlet and Plans: Iron Shield
-- Spike, 2026-11-17):
--   the recipe's name, and how the recipe itself binds
--   a NestedBlock line: tooltipType 0 (an item), tooltipID the made item's id
--   the made item's own lines, its name first with a line break before it
--   "Use: Teaches you how to craft ..." (ItemSpellTriggerLearn)
--   the materials on one line: "Bolt of Silk Cloth (8), Fine Thread (4)"
--   "Requires Tailoring (125)" (UsageRequirement), red where you fall short
--   "Already known", where you know it; the price
-- Read into the recipe as an item (M.ReadItem, of its own lines) with
-- `recipe` on it: { made = the made item as M.ReadItem reads it, id = its id,
-- profession, skill, short = the requirement was red, known, materials =
-- { { name, need }, ... } }. Nil for anything that is not this shape.
function M.ReadRecipe(data, shopping)
	if type(data) ~= "table" or type(data.lines) ~= "table" then
		return nil
	end
	local LT = (Enum and Enum.TooltipDataLineType) or {}
	if LT.NestedBlock == nil then
		return nil
	end
	local block, teach, madeId = nil, nil, nil
	for i, line in ipairs(data.lines) do
		if type(line) == "table" then
			local kind, left = plainLine(line.type), plainLine(line.leftText)
			if not block then
				if kind == LT.NestedBlock and type(plainLine(line.tooltipID)) == "number"
					and (plainLine(line.tooltipType) or 0) == 0 then
					block, madeId = i, plainLine(line.tooltipID)
				end
			elseif (LT.ItemSpellTriggerLearn ~= nil and kind == LT.ItemSpellTriggerLearn)
				or (type(left) == "string" and M.Bare(left):find("^Use: Teaches you")) then
				teach = i
				break
			end
		end
	end
	if not (block and teach and teach > block + 1) then
		return nil
	end
	local own, inner = {}, {}
	for i = 1, block - 1 do
		own[#own + 1] = data.lines[i]
	end
	for i = block + 1, teach - 1 do
		local line = data.lines[i]
		if type(line) == "table" and #inner == 0 then
			-- the made item's name comes with a line break before it
			local left = plainLine(line.leftText)
			if type(left) == "string" then
				local copy = {}
				for k, v in pairs(line) do
					copy[k] = v
				end
				copy.leftText = left:gsub("^%s+", "")
				line = copy
			end
		end
		inner[#inner + 1] = line
	end
	local r = { id = madeId, materials = {} }
	local known = rawget(_G, "ITEM_SPELL_KNOWN") or "Already known"
	for i = teach + 1, #data.lines do
		local line = data.lines[i]
		local kind = type(line) == "table" and plainLine(line.type)
		local left = type(line) == "table" and plainLine(line.leftText)
		local bare = type(left) == "string" and left ~= "" and M.Bare(left) or nil
		if kind ~= nil and kind == LT.SellPrice then
			own[#own + 1] = line
		elseif not bare then
			-- a blank
		elseif bare == known or bare == "Already known" then
			r.known = true
		elseif bare:find("^Requires .+ %(%d+%)$") and (LT.UsageRequirement == nil or kind == LT.UsageRequirement) then
			local profession, skill = bare:match("^Requires (.+) %((%d+)%)$")
			r.profession, r.skill, r.short = profession, tonumber(skill), isRed(colourOf(line.leftColor))
		elseif #r.materials == 0 and not bare:find("^Requires ") then
			for part in (bare .. ", "):gmatch("(.-), ") do
				local name, need = part:match("^(.-) %((%d+)%)$")
				name = (name or part):gsub("^%s+", ""):gsub("%s+$", "")
				if name ~= "" then
					r.materials[#r.materials + 1] = { name, tonumber(need) or 1 }
				end
			end
		else
			own[#own + 1] = line
		end
	end
	local made = M.ReadItem({ lines = inner }, true)
	local item = M.ReadItem({ lines = own }, shopping)
	if not (made and item) then
		return nil
	end
	made.id = madeId
	r.made = made
	-- (a trainer's: M.TrainerRecipe)
	if type(data.taught) == "string" then
		r.profession, r.trainer = data.taught, true
	end
	item.recipe = r
	return item
end

-- A RECIPE AT A TRAINER (Josh 2026-11-18, of a tailoring trainer's list: "It
-- looks like our tooltips are not showing in the crafting UI"). The trainer
-- shows a recipe as a spell with the made item inside it, and a spell with
-- anything inside it was left as the game wrote it. As this client sends
-- one (his record of Tailoring: Soft-soled Linen Boots, the same day):
--   "Tailoring: Soft-soled Linen Boots", in the game's gold
--   a blank
--   "Reagents: |nBolt of Linen Cloth (5), Light Leather (2), Fine Thread",
--     each one you are short of in red
--   a NestedBlock line: tooltipType 0 (an item), tooltipID the made item's id
--   the made item's own lines, its name first with a line break before it
-- That is a recipe's card with its parts in another order. So the lines are
-- put in the order a recipe item has them (M.ReadRecipe) and the card is
-- written as one. The name takes the made item's colour, for the band. What
-- a trainer's recipe does not say is left off: the skill it needs, and
-- whether you can learn it. Nil for anything that is not this shape.
function M.TrainerRecipe(data)
	if type(data) ~= "table" or type(data.lines) ~= "table" then
		return nil
	end
	local LT = (Enum and Enum.TooltipDataLineType) or {}
	if LT.NestedBlock == nil then
		return nil
	end
	local block = nil
	for i, line in ipairs(data.lines) do
		if type(line) == "table" and plainLine(line.type) == LT.NestedBlock and type(plainLine(line.tooltipID)) == "number"
			and (plainLine(line.tooltipType) or 0) == 0 then
			block = i
			break
		end
	end
	local head = type(data.lines[1]) == "table" and data.lines[1] or nil
	local made = block and type(data.lines[block + 1]) == "table" and data.lines[block + 1] or nil
	local name = head and plainLine(head.leftText)
	if not (block and block > 1 and made and type(name) == "string" and name ~= "") then
		return nil
	end
	local lines = {}
	local first = {}
	for k, v in pairs(head) do
		first[k] = v
	end
	first.leftColor = made.leftColor or head.leftColor
	lines[1] = first
	-- what it is made of: the one line before the item with a list in it
	local materials = nil
	for i = 2, block - 1 do
		local left = type(data.lines[i]) == "table" and plainLine(data.lines[i].leftText)
		if type(left) == "string" and left:find("|n", 1, true) then
			materials = M.Bare((left:gsub("^.-|n", ""))):gsub("^%s+", "")
		end
	end
	for i = block, #data.lines do
		lines[#lines + 1] = data.lines[i]
	end
	lines[#lines + 1] = { type = LT.ItemSpellTriggerLearn, leftText = "Use: Teaches you" }
	if materials and materials ~= "" then
		lines[#lines + 1] = { leftText = materials }
	end
	local out = {}
	for k, v in pairs(data) do
		out[k] = v
	end
	out.lines = lines
	out.id = plainLine(data.lines[block].tooltipID)
	-- ("Tailoring: Soft-soled Linen Boots": the profession is before the colon)
	out.taught = name:match("^(.-):%s") or ""
	return out
end

-- Your rank in a profession, by its name, and whether the game could be
-- asked at all. Nil and true: asked, and you do not have it.
function M.ProfessionRank(name)
	local count, info = rawget(_G, "GetNumSkillLines"), rawget(_G, "GetSkillLineInfo")
	if type(count) ~= "function" or type(info) ~= "function" then
		return nil, false
	end
	local ok, n = pcall(count)
	n = ok and plainLine(n) or nil
	for i = 1, type(n) == "number" and n or 0 do
		local okLine, skill, header, _, rank = pcall(info, i)
		if okLine and plainLine(skill) == name and not plainLine(header) then
			return plainLine(rank), true
		end
	end
	return nil, true
end

-- What a recipe's one tag says, and whether you have its profession:
-- "Already known", "Can learn", or why you cannot.
function M.RecipeState(r)
	-- (a trainer's recipe says nothing of whether you can learn it)
	if r.trainer then
		return nil, true
	end
	local rank, asked = nil, false
	if r.profession then
		rank, asked = M.ProfessionRank(r.profession)
	end
	local have = type(rank) == "number" or (not asked and not r.short)
	if r.known then
		return { "Already known", "quiet" }, true
	elseif not r.short and have then
		return { "Can learn", "good" }, true
	elseif r.profession and asked and type(rank) ~= "number" then
		return { "Needs " .. r.profession, "warn" }, false
	elseif r.profession then
		return { ("Needs %s %s"):format(r.profession, tostring(r.skill or "")):gsub("%s+$", ""), "warn" }, have
	end
	return nil, have
end

-- HOW MANY IN THE STACK, AND HOW MANY A STACK HOLDS (Josh 2026-11-25, Bright
-- Baubles' card: "Are we able to show current and max stack size on item
-- tooltips for stackable items?"). On the foot's left, where a piece of gear
-- has its durability: a stackable item has none. The most a stack holds is
-- the game's (GetItemInfo's eighth value). How many are in this stack is
-- known for an item in a bag, from the slot the tooltip hangs off
-- (C_Container.GetContainerItemInfo's stackCount): "Stack 7/20". Anywhere
-- else, such as a link in chat or a vendor's shelf, there is no stack of
-- yours to count and the line is "Stacks to 20". An item that does not
-- stack has no line.
function M.StackText(tip, id)
	local get = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
	if type(get) ~= "function" or id == nil then
		return nil
	end
	local ok, _, _, _, _, _, _, _, most = pcall(get, id)
	most = ok and plainLine(most) or nil
	if type(most) ~= "number" or most <= 1 then
		return nil
	end
	local held = nil
	local okO, owner = pcall(function() return tip and tip.GetOwner and tip:GetOwner() end)
	local slots = rawget(_G, "C_Container")
	if okO and type(owner) == "table" and type(owner.GetBagID) == "function" and type(owner.GetID) == "function"
		and type(slots) == "table" and type(slots.GetContainerItemInfo) == "function" then
		local okS, info = pcall(function() return slots.GetContainerItemInfo(owner:GetBagID(), owner:GetID()) end)
		local n = okS and type(info) == "table" and plainLine(info.stackCount) or nil
		-- (the slot's item is this one: a tooltip can outlast the slot's)
		local same = okS and type(info) == "table" and plainLine(info.itemID)
		if type(n) == "number" and n >= 1 and (same == nil or same == id) then
			held = n
		end
	end
	if held then
		return ("Stack %d/%d"):format(held, most)
	end
	return ("Stacks to %d"):format(most)
end

-- how many of an item are in your bags, by its name; nil where the game
-- will not say
function M.Carried(name)
	local get = (C_Item and C_Item.GetItemCount) or rawget(_G, "GetItemCount")
	if type(get) ~= "function" then
		return nil
	end
	local ok, n = pcall(get, name)
	n = ok and plainLine(n) or nil
	return type(n) == "number" and n or nil
end

-- a line's text colour as three numbers, where the client lets us read it
local function inkOf(fs)
	if not (fs and fs.GetTextColor) then
		return nil
	end
	local ok, r, g, b = pcall(fs.GetTextColor, fs)
	r, g, b = ok and plainLine(r), ok and plainLine(g), ok and plainLine(b)
	if type(r) == "number" and type(g) == "number" and type(b) == "number" then
		return { r, g, b }
	end
	return nil
end

-- OTHER ADDONS' LINES COME ALONG (2026-10-17, audit). An addon that loaded
-- before BeebMod adds its lines (an auction price) in its own post call,
-- which runs before ours, and the rebuild's clear took them away. They are
-- the lines after the last one the client's data drew, read before the
-- clear, each { text, rgb, right, rrgb } in its own colours; nil for none.
function M.OthersLines(tip, data)
	if not (tip and tip.NumLines and type(data) == "table" and type(data.lines) == "table") then
		return nil
	end
	local most = 0
	for _, line in ipairs(data.lines) do
		local i = type(line) == "table" and plainLine(line.lineIndex) or nil
		if type(i) == "number" and i > most then
			most = i
		end
	end
	-- data that says nothing of where its lines went says nothing of these
	if most == 0 then
		return nil
	end
	local out, gap = nil, false
	for i = most + 1, BT.Pill.Number(tip:NumLines(), 0) do
		local left, right = lineOf(tip, i), lineOf(tip, i, "TextRight")
		local text = left and left.GetText and plainLine(left:GetText())
		if not M.Blank(text) then
			local row = { text = text, rgb = inkOf(left) }
			local said = right and right.IsShown and right:IsShown() and right.GetText and plainLine(right:GetText())
			if type(said) == "string" and said:find("%S") then
				row.right, row.rrgb = said, inkOf(right)
			end
			-- (`gap`: a blank line stood over it, as over an addon's heading)
			row.gap, gap = gap or nil, false
			out = out or {}
			out[#out + 1] = row
		else
			gap = true
		end
	end
	return out
end

-- ONE PRICE FROM TWO ADDONS (Josh 2026-12-29, a Tapered Greatsword with
-- "Auction 1g 89s 40c" from Auctionator and "Auction 1g 89s" from FojjiCore).
-- Two rows with the same words on the left and coins on the right say one
-- thing, so the first is kept. Where an addon has no price ("Auction
-- Unknown") and another has one, the price is kept. Rows without coins are
-- left alone: two addons may each have a "Rank". Adds `row` to `rows`, or
-- doesn't; whether it was added.
local function coinsIn(text)
	if type(text) ~= "string" then
		return false
	end
	-- (the coin pictures: Interface\MoneyFrame\UI-GoldIcon, or the "coin-gold" atlas)
	local low = text:lower()
	return low:find("moneyframe", 1, true) ~= nil or low:find("|acoin", 1, true) ~= nil
end
local function labelOf(row)
	return (M.Bare(row.text):gsub("^%s+", ""):gsub("[%s:]+$", ""):lower())
end
function M.AddOther(rows, row)
	if row.right then
		local label, coins = labelOf(row), coinsIn(row.right)
		for i, had in ipairs(rows) do
			if had.right and labelOf(had) == label then
				local hadCoins = coinsIn(had.right)
				if hadCoins and (coins or not M.Bare(row.right):find("%d")) then
					return false
				elseif coins and not M.Bare(had.right):find("%d") then
					rows[i] = row
					return false
				end
			end
		end
	end
	rows[#rows + 1] = row
	return true
end

-- ONE QUEST FROM TWO ADDONS (Josh 2026-12-31: "proceed with your
-- recommendations"). FojjiCore writes "Needed for: Red Silk Bandanas" under
-- its "Dungeon Journal" heading, and the card has its own Quest row, gold for
-- a quest in your log. So FojjiCore's line goes where the card names the same
-- quest, and stays where it names one the card doesn't. Its heading goes too
-- if nothing else was under it.
-- `rows`: M.OthersLines'; `quests`: M.ItemQuestRows'. Pure but for asking
-- FojjiCore for its own words, which are in the game's language.
function M.WithoutQuests(rows, quests)
	if not (rows and quests and quests[1]) then
		return rows
	end
	local ns = rawget(_G, "FojjiCoreNS")
	local L = type(ns) == "table" and type(ns.DJ) == "table" and ns.DJ.L or nil
	local said = type(L) == "table" and L.NEEDED_FOR or nil
	local before = type(said) == "string" and said:match("^(.-)%%s$") or nil
	if not before or before == "" then
		return rows
	end
	local named = {}
	for _, q in ipairs(quests) do
		if type(q.right) == "string" then
			named[M.Bare(q.right):lower()] = true
		end
	end
	local out, heading = {}, nil
	for i, row in ipairs(rows) do
		local text = M.Bare(row.text)
		if not row.right and text:sub(1, #before) == before and named[text:sub(#before + 1):lower()] then
			-- the heading right above it, and nothing of FojjiCore's below
			local nextRow = rows[i + 1]
			if heading and heading == out[#out] and (nextRow == nil or nextRow.gap) then
				out[#out] = nil
			end
		else
			out[#out + 1] = row
			heading = row.gap and row or nil
		end
	end
	return out
end

-- WHAT A POTION, BANDAGE OR DRINK DOES, AS A FIGURE (Josh 2026-10-17, choosing
-- "Give potions, food and bandages the spell figures"): from its Use line, as
-- a spell's from its description. One that works over time, a second of it
-- ("Heals 66 damage over 6 sec": 11.0 HPS); one that does it at once, the
-- middle of what it does ("Restores 140 to 180 health": 160 HEALING). Nil
-- where it says no amount.
function M.UseFigures(item)
	local use = M.UseAmount(item)
	if use then
		local word, ink = M.PerSecond(use.label)
		if type(use.over) == "number" and use.over > 0 then
			return { { M.Figure(use.amount / use.over), word, ink } }
		elseif not use.over then
			return { { M.Middle(use.amount), use.label, ink } }
		end
	end
	return nil
end

-- A USE LINE'S COOLDOWN, as the client adds it to the line: "(2 Min
-- Cooldown)" (ITEM_COOLDOWN_TOTAL), the words in it captured
function M.CooldownPattern()
	local form = M.Bare(type(_G.ITEM_COOLDOWN_TOTAL) == "string" and _G.ITEM_COOLDOWN_TOTAL or "(%s Cooldown)")
	local holes = form:gsub("%%[%-%d%.]*[sd]", "\1")
	local escaped = holes:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	return "%s*" .. escaped:gsub("\1", "([^()]-)") .. "%s*$"
end

-- A Use line without its cooldown, and the cooldown's words ("2 Min"), or
-- nil for none
function M.WithoutCooldown(text)
	local p = M.CooldownPattern()
	local said = text:match(p)
	if not said then
		return text, nil
	end
	return (text:gsub(p, "")), said
end

-- What the first Use line that says an amount does, as M.SpellAmount reads
-- it, without its cooldown: { effect, label, value, amount, over, after },
-- or nil where none says one
function M.UseAmount(item)
	for _, e in ipairs(item.effects or {}) do
		if e.head == "Use" then
			local text = M.WithoutCooldown(e.text)
			local label, value, amount, over, _, after = M.SpellAmount(text)
			if label and amount then
				return { effect = e, text = text, label = label, value = value, amount = amount, over = over, after = after }
			end
		end
	end
	return nil
end

-- THE TWO FIGURES AT THE RIGHT, AS A SPELL'S (Josh 2026-10-18, picking
-- option 1: "Instead of "Item Level" we can just use "ilvl""): beside the
-- name, a weapon's DPS in red, armour's armor in the body's ink, or what a
-- potion's Use line comes to (M.UseFigures); beside the line under it, the
-- item level. Only what the item has: figures for c.header, or nil for
-- neither.
-- IN CAPITALS, AS ITS NEIGHBOURS (Josh 2026-10-18: "Let's go with ILVL"):
-- it was "ilvl", as players write it, beside DPS and ARMOR.
function M.ItemFigures(item, level)
	local figs = {}
	if item.dps then
		figs[1] = { item.dps, "DPS", M.FIGURE_INK.dps }
	elseif item.armor then
		figs[1] = { item.armor, "Armor", ITEM_INK }
	else
		local use = M.UseFigures(item)
		figs[1] = use and use[1] or nil
	end
	if level then
		figs[2] = { tostring(level), "ilvl", M.FIGURE_INK.level }
	end
	if figs[1] or figs[2] then
		return figs
	end
	return nil
end

-- what an amount is of, in a potion's cell: "70–90 health", as its line
-- says; anything else as a spell's cell says it ("47 absorb")
local USE_WORDS = { Healing = "health" }

-- a number as the cells write it: thousands marked, a decimal left be
local function commas(value)
	if value:find("%.") then
		return value
	end
	return (value:gsub(",", ""):gsub("%d+", U.Commas))
end

-- THE FACTS IN CELLS, AS A SPELL'S (option 1): what it does in a fight, a
-- weapon's damage and speed, or a potion's amount and cooldown; then how it
-- binds (BoE and BoP as players write them, "soulbound" as a word) and the
-- level it asks for. Only what the item has. Returns the facts for
-- M.FactCells, the Use line the cells say all of (or nil), and the Use
-- line whose cooldown is in a cell (or nil).
function M.ItemFacts(item)
	local facts = {}
	local function add(text, rgb, lower)
		facts[#facts + 1] = { text = text, rgb = rgb, lower = lower }
	end
	if item.damage then
		-- a wand's names its school: "17–32 fire damage"
		add(("%s %sdamage"):format(item.damage, item.school and (item.school:lower() .. " ") or ""))
	end
	if item.speed then
		add(item.speed .. " speed")
	end
	-- armor on a weapon, whose figure is its DPS; a shield's block
	if item.armor and item.dps then
		add(item.armor .. " armor")
	end
	if item.block then
		add(item.block .. " block")
	end
	local said = nil
	local use = M.UseAmount(item)
	if use then
		add(("%s %s%s"):format(commas(use.value), USE_WORDS[use.label] or use.label:lower(),
			type(use.over) == "number" and (" over " .. M.Lasting(use.over)) or ""))
		-- A USE LINE THAT SAYS NO MORE GOES, as a spell's description does
		-- (M.SaysNoMore): "Restores 70 to 90 health." is all in the cells
		if M.SaysNoMore(use.text, use.after) then
			said = use.effect
		end
	end
	local timed = nil
	for _, e in ipairs(item.effects) do
		local cooldown = e.head == "Use" and select(2, M.WithoutCooldown(e.text))
		if cooldown then
			add(cooldown .. " cooldown", nil, true)
			timed = e
			break
		end
	end
	if item.require then
		add(M.Bare(item.require.text), warning(item.require.rgb), true)
	end
	return facts, said, timed
end

-- HOW IT BINDS, AS A TAG UNDER WHAT IT IS (Josh 2026-10-18: ""Soulbound",
-- "BoE" and "BoP" should be moved out of the grid somehow, and placed as a
-- tag under the item type. Maybe increase the icon size a bit so everything
-- lines up... This will allow us to remove the grid on non equipment items").
-- An apple's only cell was "soulbound". The binding (BoE, BoP as players
-- write them; Soulbound a word) and whether it is unique are outlined tags
-- on a line of their own under the kind and slot, and the icon grows to the
-- three lines. Each { words, look, keepCase } for T.TagsOnLine.
M.CANT_USE = "Can't use"
function M.ItemTags(item, tip)
	local tags = {}
	-- A QUEST ITEM NO QUEST IN YOUR LOG USES, in the bags (Josh 2026-11-28;
	-- Modules/BagWindow/QuestItems.lua): "Quest done" or "No quest". An item
	-- not on BeebMod's list has no tag
	local bags = tip and BT.GetModule and BT.GetModule("bagwindow")
	local loose = bags and bags.QuestItems and select(2, pcall(bags.QuestItems.TagFor, tip)) or nil
	if type(loose) == "table" then
		tags[#tags + 1] = loose
	end
	-- FIRST, IN RED, WHERE THE CLIENT SAID SO IN RED (Josh 2026-10-23: "we
	-- are not showing the tag for items the player cannot use... I cannot use
	-- two handed maces as a rogue")
	if item.unusable then
		tags[#tags + 1] = { M.CANT_USE, "warn" }
	end
	if item.bind then
		local short = M.BindShort(item.bind)
		tags[#tags + 1] = { short or item.bind, "bound", keepCase = short ~= nil }
	end
	if item.unique then
		tags[#tags + 1] = { item.unique, "bound" }
	end
	return tags
end

-- the quests an item is for, as rows for its card: the quest's name at the
-- right, gold for one in your log and quiet for the rest
M.QUEST_GOLD = { 1, 0.82, 0 }
function M.ItemQuestRows(id)
	local bags = BT.GetModule and BT.GetModule("bagwindow")
	local Q = bags and bags.QuestItems
	if not (Q and Q.RowsFor and type(id) == "number") then
		return {}
	end
	local out = {}
	for _, r in ipairs(Q.RowsFor(id)) do
		local mine = r[3] == "log"
		out[#out + 1] = { text = r[1], rgb = ITEM_SUB, right = r[2], rrgb = mine and M.QUEST_GOLD or ITEM_SUB }
	end
	return out
end

-- an item's icon, by its id
function M.ItemIcon(id)
	id = plainLine(id)
	if type(id) ~= "number" then
		return nil
	end
	for _, fn in ipairs({ C_Item and C_Item.GetItemIconByID or false, _G.GetItemIcon or false }) do
		if fn then
			local ok, icon = pcall(fn, id)
			if ok and icon and not (issecretvalue and issecretvalue(icon)) then
				return icon
			end
		end
	end
	return nil
end

-- what kind of thing an item is, in the client's words, for one with no slot
-- line; nil where the client will not say.
-- THE SUBCLASS ALONE (Josh 2026-10-18, picking option 1, whose potion says
-- "Potion"): a weapon's line says "Axe", not "Weapon · Axe", so a potion's
-- says "Potion" and a bandage's "Bandage"; the class where there is no
-- subclass
function M.ItemClass(id)
	id = plainLine(id)
	local get = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
	if type(id) ~= "number" or type(get) ~= "function" then
		return nil
	end
	local ok, _, kind, sub, loc, _, class, subclass = pcall(get, id)
	if not ok then
		return nil
	end
	-- SOMETHING WORN WHOSE SLOT LINE WAS NOT READ (Josh 2026-11-18, of a
	-- Satchel of Potions whose card said "Miscellaneous": "This item doesn't
	-- say it is a trinket anywhere"). The slot is asked of the game: its word
	-- alone for a trinket, ring or neck, whose kind is "Miscellaneous", and
	-- after the kind for the rest ("Cloth · Chest").
	loc = plainLine(loc)
	local slot = type(loc) == "string" and loc ~= "" and not NOT_WORN[loc] and _G[loc] or nil
	if type(slot) == "string" and slot ~= "" then
		sub = plainLine(sub)
		local plain = plainLine(class) == 4 and plainLine(subclass) == 0
		if plain or type(sub) ~= "string" or sub == "" then
			return { slot }
		end
		return { sub, slot }
	end
	for _, words in ipairs({ plainLine(sub) or false, plainLine(kind) or false }) do
		if type(words) == "string" and words ~= "" then
			return { words }
		end
	end
	return nil
end

-- the price in the game's own coins
function M.Coins(price)
	local C = C_CurrencyInfo
	if C and C.GetCoinTextureString then
		local ok, text = pcall(C.GetCoinTextureString, price, 10)
		if ok and type(text) == "string" then
			return text
		end
	end
	local g, s, c = math.floor(price / 10000), math.floor(price / 100) % 100, price % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "g" end
	if s > 0 then out[#out + 1] = s .. "s" end
	if c > 0 or #out == 0 then out[#out + 1] = c .. "c" end
	return table.concat(out, " ")
end

-- for the files after this one (M.shared, Tooltips.lua)
S.WHITE, S.itemQuality, S.isFootnote, S.shadowTitle, S.quietFooter = WHITE, itemQuality, isFootnote, shadowTitle, quietFooter
S.shownItem, S.itemLevel, S.plainLine, S.shape, S.lineFor = shownItem, itemLevel, plainLine, shape, lineFor
S.ITEM_INK, S.ITEM_SUB, S.ITEM_HEAD, S.ITEM_GREEN, S.ITEM_MAKER = ITEM_INK, ITEM_SUB, ITEM_HEAD, ITEM_GREEN, ITEM_MAKER
S.ITEM_QUIET, S.hex, S.warning, S.colourOf, S.isRed = ITEM_QUIET, hex, warning, colourOf, isRed

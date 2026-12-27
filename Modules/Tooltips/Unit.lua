-- Tooltips: the unit tooltip. The health line along its foot (M.HealthLine),
-- the name band and its tiles (M.UnitLook), the quest marks, the rank and
-- spec lines, the tooltip written again for a unit (M.Compose) and the
-- faction crest (M.Crest).
--
-- The third of the module's seven files (see M.shared in Tooltips.lua).
local _, BT = ...
local CreateFrame = BT.Cpu.For("Modules/Tooltips/Unit.lua")

local M = BT.GetModule("tooltips")

-- the locals of the files before this one (M.shared, Tooltips.lua)
local S = M.shared
local DIM, SPINE, PAD_X, PAD_LEFT, PAD_TOP = S.DIM, S.SPINE, S.PAD_X, S.PAD_LEFT, S.PAD_TOP
local MIN_W, MAX_W, rememberBar, repad, applyEdge = S.MIN_W, S.MAX_W, S.rememberBar, S.repad, S.applyEdge
local skins, tex, BODY_INDENT, indentBody, UNKNOWN_EDGE = S.skins, S.tex, S.BODY_INDENT, S.indentBody, S.UNKNOWN_EDGE
local edgeFor, HEADER, LEVEL, FOOT, sizeLine = S.edgeFor, S.HEADER, S.LEVEL, S.FOOT, S.sizeLine
local classOf, levelText, reactionColor, plainText, plainYes = S.classOf, S.levelText, S.reactionColor, S.plainText, S.plainYes
local addTag, clientLines, questBlock, squeezeBlankTail = S.addTag, S.clientLines, S.questBlock, S.squeezeBlankTail

-- THE HEALTH, AS A LINE (Josh 2026-10-17, the tooltip canvas): two pixels
-- along the bottom edge of something you can fight, filled as far as its
-- health. The client keeps the number from addons, but a bar may be handed it
-- as it is, the unit frames' way. So the bar is ours, asked ten times a
-- second, and the client's own bar under the tooltip stays put away (it
-- recolours itself on every change, and is the client's code to run).
M.HEALTH_H = 2
M.HEALTH = { 0.31, 0.78, 0.42 }
local health

local function paintHealth(bar)
	local unit = bar.unit
	if not unit then
		return
	end
	-- THE POINTER GONE, THE LINE STAYS AS IT WAS (Josh 2026-12-08: "Health
	-- bars on tooltips only show while the mouse is actually hovering over
	-- the player/npc, and aren't in sync with when the tooltip itself goes
	-- away"). The tooltip fades for a moment after the pointer leaves, and
	-- "mouseover" is nobody by then: its health reads 0, so the line emptied
	-- while the tooltip was still up.
	if type(UnitExists) == "function" then
		local ok, there = pcall(UnitExists, unit)
		if ok and not (issecretvalue and issecretvalue(there)) and not there then
			return
		end
	end
	if type(UnitHealthMax) == "function" then
		local ok, most = pcall(UnitHealthMax, unit)
		if ok then
			pcall(bar.SetMinMaxValues, bar, 0, most)
		end
	end
	if type(UnitHealth) == "function" then
		local ok, now = pcall(UnitHealth, unit)
		if ok then
			pcall(bar.SetValue, bar, now)
		end
	end
end

-- along the bottom of `tip` for `unit`, or put away for nil
function M.HealthLine(tip, unit)
	if not unit then
		if health then
			health:Hide()
			health.unit = nil
		end
		return nil
	end
	if not health then
		health = CreateFrame("StatusBar", nil, tip)
		health.beebs = true
		health:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		health:SetStatusBarColor(M.HEALTH[1], M.HEALTH[2], M.HEALTH[3], 1)
		health.wait = 0
		health:SetScript("OnUpdate", function(self, elapsed)
			self.wait = self.wait - (elapsed or 0)
			if self.wait <= 0 then
				self.wait = 0.1
				paintHealth(self)
			end
		end)
	end
	health:SetParent(tip)
	health:ClearAllPoints()
	if M.TILES_LOOK and M.UNIT then
		-- in the foot's strip, with room at each end and over and under it
		-- (M.UnitLook)
		local U2 = M.UNIT
		local lift = 1 + math.floor((U2.STRIP_H - U2.BAR_H) / 2)
		health:SetPoint("BOTTOMLEFT", tip, "BOTTOMLEFT", 1 + SPINE + U2.BAR_INSET, lift)
		health:SetPoint("BOTTOMRIGHT", tip, "BOTTOMRIGHT", -1 - U2.BAR_INSET, lift)
		health:SetHeight(U2.BAR_H)
	else
		health:SetPoint("BOTTOMLEFT", tip, "BOTTOMLEFT", 1 + SPINE, 1)
		health:SetPoint("BOTTOMRIGHT", tip, "BOTTOMRIGHT", -1, 1)
		health:SetHeight(M.HEALTH_H)
	end
	pcall(health.SetFrameLevel, health, BT.Pill.Number(tip.GetFrameLevel and tip:GetFrameLevel(), 1) + 4)
	health.unit = unit
	paintHealth(health)
	health:Show()
	return health
end

-- the tests want it without a tooltip in front of them
function M.HealthFrame()
	return health
end

-- a unit's line goes with its tooltip, whatever comes next
BT.OnUnitTooltipHide(function(tip)
	M.HealthLine(nil, nil)
	M.KillsRule(tip or _G.GameTooltip, nil)
	M.QuestBand(tip or _G.GameTooltip, nil)
end)

-- A UNIT'S TOOLTIP IN THE ITEM CARD'S LOOK (Josh 2026-11-17, with the item
-- and recipe cards in place: "I think we can proceed with the remaining
-- tooltips"; the look is the canvas's "B, chosen" board, which he picked on
-- 2026-11-16). What a unit's tooltip says and in what order is as it was.
-- What changes is how it is dressed:
--   a band behind who it is (the name, its tags, its guild or job), in the
--     class's colour for a player and the reaction's for anything else
--   the level large at the right, with LEVEL under it
--   a darker strip along the foot of something you can fight, with its
--     health as a bar inside it, where the bar had been two pixels on the
--     tooltip's edge
-- The pieces are the tooltip's own, one set a tooltip, put away when it
-- hides or is cleared for something else.
M.UNIT = { NAME = 15, LEVEL = 19, BAND_UNDER = 6, STRIP_H = 14, BAR_H = 4, BAR_INSET = 9, GAP = 7 }
local unitBits = setmetatable({}, { __mode = "k" })
function M.HideUnitBits(tip)
	local u = tip and unitBits[tip]
	if u then
		for _, part in pairs(u) do
			if type(part) == "table" and part.Hide then
				part:Hide()
			end
		end
		-- and a row of tiles another module asked for (M.UnitTiles)
		for _, f in ipairs(u.tb and u.tb.tileBacks or {}) do
			f:Hide()
		end
		u.tiles = nil
	end
end
-- the band from the tooltip's top to under line `last`; false where the
-- game will not say where they are
local function layUnitBand(tip, u, last)
	local top = BT.Pill.Number(tip.GetTop and tip:GetTop(), nil)
	local fs = last and BT.UnitTip.LineOf(tip, last)
	local low = fs and BT.Pill.Number(fs.GetBottom and fs:GetBottom(), nil)
	if not (top and low and top > low) then
		return false
	end
	u.band:ClearAllPoints()
	u.band:SetPoint("TOPLEFT", tip, "TOPLEFT", 1, -1)
	u.band:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -1, -1)
	u.band:SetHeight(top - low + M.UNIT.BAND_UNDER)
	u.band:Show()
	return true
end

-- `colour`: the band's; `last`: the last line of who it is; `level`: true
-- where the level is said; `fighting`: true where the health bar is shown
function M.UnitLook(tip, colour, last, level, fighting)
	if not (M.TILES_LOOK and tip and tip.CreateTexture) then
		return nil
	end
	local T, U2 = BT.UnitTip, M.UNIT
	local u = unitBits[tip]
	if not u then
		-- (a tooltip that will not make them goes without)
		local okBand, band = pcall(tip.CreateTexture, tip, nil, "BORDER")
		local okStrip, strip = pcall(tip.CreateTexture, tip, nil, "BORDER")
		local okCap, cap = pcall(tip.CreateFontString, tip, nil, "OVERLAY")
		if not (okBand and okStrip and okCap and type(band) == "table" and type(strip) == "table" and type(cap) == "table"
			and band.SetColorTexture and cap.SetText) then
			return nil
		end
		u = { band = band, strip = strip, cap = cap }
		unitBits[tip] = u
	end
	u.band:SetColorTexture(colour[1], colour[2], colour[3], colour[4] or M.B.BAND)
	u.whole = nil
	if not layUnitBand(tip, u, last) then
		u.band:Hide()
	end
	local right = level and T.LineOf(tip, 1, "TextRight")
	if right then
		BT.Fonts.Set(u.cap, "name", M.ITEM.FIG_LABEL)
		u.cap:SetText("LEVEL")
		u.cap:SetTextColor(BT.TEXT.dim[1], BT.TEXT.dim[2], BT.TEXT.dim[3])
		u.cap:ClearAllPoints()
		u.cap:SetPoint("TOPRIGHT", right, "BOTTOMRIGHT", 0, -1)
		u.cap:Show()
	else
		u.cap:Hide()
	end
	-- for M.UnitLookEnd, once every module has written its rows
	u.identityEnd, u.fighting = last, fighting and true or false
	u.gapShut = nil
	-- (the last unit's tiles go: whoever wants a row asks again, M.UnitTiles)
	for _, f in ipairs(u.tb and u.tb.tileBacks or {}) do
		f:Hide()
	end
	u.tiles = nil
	if fighting then
		u.strip:ClearAllPoints()
		u.strip:SetPoint("BOTTOMLEFT", tip, "BOTTOMLEFT", 1, 1)
		u.strip:SetPoint("BOTTOMRIGHT", tip, "BOTTOMRIGHT", -1, 1)
		u.strip:SetHeight(U2.STRIP_H)
		u.strip:SetColorTexture(0, 0, 0, M.B.STRIP)
		u.strip:Show()
	else
		u.strip:Hide()
	end
	return u
end
BT.UnitTip.OnGone(M.HideUnitBits)

-- WITH NOTHING UNDER WHO IT IS, THE BAND IS THE WHOLE TOOLTIP (Josh
-- 2026-11-17, a player with no rows: "Players have a black bar on the bottom
-- now"). The gap under the band (M.UNIT.GAP) is for the rows that follow.
-- On a tooltip with none it was a strip of the plain dark fill under the
-- band. So after every module has had its turn at the tooltip, a tooltip
-- whose last line is still that gap has its band run to the bottom, or to
-- the top of the foot's strip where there is one.
function M.UnitLookEnd(tip)
	local u = tip and unitBits[tip]
	if not (M.TILES_LOOK and u and u.band and u.identityEnd) then
		return false
	end
	local lines = BT.Pill.Number(tip.NumLines and tip:NumLines(), 0)
	if lines > u.identityEnd + 1 then
		return false
	end
	-- THE GAP IS NOT PART OF THE BAND (Josh 2026-11-25, a player with no
	-- guild and no rank next to his own tooltip: "Players with no guild or
	-- rank have an unusually large header"). The gap line is room for rows.
	-- With none, the band ran over it and was that much taller than on any
	-- other tooltip. The line is taken down to a point and the tooltip laid
	-- out again. It gets its size back if rows are written later
	-- (M.UnitLookAgain).
	if lines == u.identityEnd + 1 and not u.gapShut then
		u.gapShut = lines
		BT.UnitTip.SizeLine(tip, lines, 1, nil, "text")
		if tip.Show then
			local was = M.composing
			M.composing = true
			pcall(tip.Show, tip)
			M.composing = was
		end
	end
	u.band:ClearAllPoints()
	u.band:SetPoint("TOPLEFT", tip, "TOPLEFT", 1, -1)
	u.band:SetPoint("BOTTOMRIGHT", tip, "BOTTOMRIGHT", -1, u.fighting and (M.UNIT.STRIP_H + 1) or 1)
	u.band:Show()
	u.whole = true
	return true
end

-- LINES WRITTEN LATER END THE WHOLE BAND (Josh 2026-11-17, an NPC whose
-- quest, "[24] Digging Through the Ooze", lay on the band: "the quests
-- should go into a content area as well"). That row is another addon's. It
-- was written after every module here had had its turn, when the tooltip
-- had nothing under who it is and the band had been run to the bottom. The
-- band then grew with the tooltip and lay behind the row. So when the
-- tooltip changes size, a band over the whole of it is looked at again. If
-- lines now follow, it ends under who it is.
function M.UnitLookAgain(tip)
	local u = tip and unitBits[tip]
	if not (u and u.whole and u.identityEnd and u.band.IsShown and u.band:IsShown()) then
		return false
	end
	local lines = BT.Pill.Number(tip.NumLines and tip:NumLines(), 0)
	if lines <= u.identityEnd + 1 then
		return false
	end
	-- the gap its size again, for the rows now under it (M.UnitLookEnd)
	if u.gapShut then
		BT.UnitTip.SizeLine(tip, u.gapShut, M.UNIT.GAP, nil, "text")
		u.gapShut = nil
	end
	if layUnitBand(tip, u, u.identityEnd) then
		u.whole = nil
		return true
	end
	return false
end

-- A QUEST YOU CAN HAND IN HAS THE GAME'S YELLOW MARK (Josh 2026-11-17, an NPC
-- under a yellow "?" whose tooltip row had a pale one: "Can you make the "?"
-- in the tooltip the same yellow as the game world one? Only for completed
-- quests"). The row is Questie's. It draws the "?" as a picture tinted by
-- how hard the quest is for your level, which for an old quest is grey. On a
-- row that says the quest is complete, the tint is changed to the yellow of
-- the mark over the NPC's head. Any other row is left as Questie wrote it.
-- (English only: the row is known by Questie's word "Complete".)
M.QUEST_MARK = "255:209:0"
function M.QuestMarkText(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return nil
	end
	if not (text:find("tooltip_complete.png", 1, true) and text:find("Complete)", 1, true)) then
		return nil
	end
	local out, n = text:gsub("(tooltip_complete%.png:[%d:]-):%d+:%d+:%d+|t", "%1:" .. M.QUEST_MARK .. "|t", 1)
	return (n > 0 and out ~= text) and out or nil
end
function M.QuestMarks(tip)
	local n = 0
	if not (M.TILES_LOOK and tip and tip.NumLines and BT.Enabled("tooltips")) then
		return n
	end
	for i = 2, BT.Pill.Number(tip:NumLines(), 0) do
		local fs = BT.UnitTip.LineOf(tip, i)
		local ok, text = pcall(function() return fs and fs.GetText and fs:GetText() end)
		local yellow = ok and M.QuestMarkText(text) or nil
		if yellow then
			fs:SetText(yellow)
			n = n + 1
		end
	end
	return n
end

-- ANOTHER ADDON'S LONG ROW TAKES MORE LINES TOO (Josh 2026-12-08, a Magram
-- Windchaser with Questie's "Slay Magram centaur to increase your reputation
-- with the Gelkis Clan" on one line, the tooltip twice its width: "Quest
-- text on tooltips still doesnt seem to wrap properly"). M.QuestLines breaks
-- BeebMod's own quest rows. With Questie running the rows are Questie's,
-- written after BeebMod has finished, and nothing broke those. A tooltip's
-- line can't be made two lines, so a line break is written into its words,
-- between words, with the line's own leading spaces after it. Only the lines
-- under BeebMod's own (M.ownEnd), with nothing on their right, and never
-- words kept secret.
--
-- AND IS THE SIZE OF BEEBMOD'S QUEST ROWS (Josh, the same day, of Questie's
-- rows in the game's larger type: "Can you make the questie quest text
-- smaller too? It should match BeebMod quest text"). A row that starts with
-- spaces is an objective (M.QUEST_SIZE); any other is a quest's name
-- (M.QUEST_TITLE_SIZE). Sized before it is measured for breaking. The kills
-- row BeebMod writes again at the end (M.KillsLast) is its own and is left.
M.OTHER_WRAP = 230
M.ownEnd = setmetatable({}, { __mode = "k" })
BT.UnitTip.OnGone(function(tip)
	M.ownEnd[tip] = nil
end)

-- `text` broken to `width`, or nil when it fits or can't be broken.
-- `measure(words)` answers how wide some words are.
function M.WrapText(text, width, measure)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) or text:find("\n", 1, true) then
		return nil
	end
	if measure(text) <= width then
		return nil
	end
	local lead = text:match("^(%s*)") or ""
	local lines, line = {}, nil
	for word in text:gmatch("%S+") do
		local longer = line and (line .. " " .. word) or (lead .. word)
		if line and measure(longer) > width then
			lines[#lines + 1] = line
			line = lead .. word
		else
			line = longer
		end
	end
	lines[#lines + 1] = line
	if #lines < 2 then
		return nil
	end
	return table.concat(lines, "\n")
end

local otherRuler
function M.WrapOthers(tip)
	local from = tip and M.ownEnd[tip]
	if not (from and M.TILES_LOOK and tip.NumLines and BT.Enabled("tooltips")) or M.wrapping then
		return 0
	end
	local changed = 0
	for i = from + 1, BT.Pill.Number(tip:NumLines(), 0) do
		local fs = BT.UnitTip.LineOf(tip, i)
		local right = BT.UnitTip.LineOf(tip, i, "TextRight")
		local okR, rightText = pcall(function() return right and right.IsShown and right:IsShown() and right:GetText() or nil end)
		local ok, text = pcall(function() return fs and fs.GetText and fs:GetText() end)
		local alone = okR and (rightText == nil or (not (issecretvalue and issecretvalue(rightText)) and rightText == ""))
		local kills = M.killsBits[tip]
		local own = kills and i >= kills.from and i <= kills.at
		if ok and alone and not own and type(text) == "string" and not (issecretvalue and issecretvalue(text))
			and not text:match("^%s*$") then
			-- the size of BeebMod's own quest rows
			local want = text:find("^%s") and M.QUEST_SIZE or M.QUEST_TITLE_SIZE
			local _, was = fs:GetFont()
			BT.UnitTip.SizeLine(tip, i, want, nil, "text")
			local _, now = fs:GetFont()
			if was ~= now then
				changed = changed + 1
			end
			if not otherRuler then
				otherRuler = UIParent:CreateFontString(nil, "OVERLAY", "GameTooltipText")
				otherRuler:Hide()
			end
			-- measured in the line's own face and size
			local face, size, flags = fs:GetFont()
			if face and size then
				pcall(otherRuler.SetFont, otherRuler, face, size, flags)
			end
			local broken = M.WrapText(text, M.OTHER_WRAP, function(words)
				otherRuler:SetText(words)
				return BT.Pill.Number(otherRuler.GetStringWidth and otherRuler:GetStringWidth(), #words * 6)
			end)
			if broken then
				fs:SetText(broken)
				changed = changed + 1
			end
		end
	end
	-- the tooltip measures itself again
	if changed > 0 and tip.Show then
		M.wrapping = true
		pcall(tip.Show, tip)
		M.wrapping = nil
	end
	return changed
end

-- YOUR KILLS ARE THE LAST LINE (Josh 2026-11-21, a Bloodscalp Axe Thrower
-- with Questie's "[35] Bloodscalp Ears" under "No kills yet": "Make sure the
-- 'No kills yet' and the number of kills is always at the bottom of the
-- tooltip"). Another addon writes its lines after every module here has had
-- its turn, so they land under the kills. A tooltip's lines can't be put in
-- another order. So when the tooltip grows and words now follow the kills,
-- the old kills line is emptied and shrunk to nothing, and the kills are
-- written again at the end.
M.killsBits = setmetatable({}, { __mode = "k" })
BT.UnitTip.OnGone(function(tip)
	M.killsBits[tip] = nil
end)

function M.KillsLast(tip)
	local k = tip and M.killsBits[tip]
	if not k or k.moving or not tip.NumLines then
		return false
	end
	local n = BT.Pill.Number(tip:NumLines(), 0)
	if n <= k.at then
		return false
	end
	-- only for words: the client's blank line for its health bar is nothing
	local words = false
	for i = k.at + 1, n do
		local fs = BT.UnitTip.LineOf(tip, i)
		local ok, text = pcall(function() return fs and fs.GetText and fs:GetText() end)
		if ok and text ~= nil and ((issecretvalue and issecretvalue(text)) or (type(text) == "string" and not text:match("^%s*$"))) then
			words = true
			break
		end
	end
	if not words then
		return false
	end
	-- still the same enemy to count: the row is asked of the unit again
	if type(UnitExists) == "function" then
		local ok, there = pcall(UnitExists, k.unit)
		if not ok or (issecretvalue and issecretvalue(there)) or not there then
			return false
		end
	end
	k.moving = true
	for i = k.from, k.at do
		for _, side in ipairs({ false, "TextRight" }) do
			local fs = BT.UnitTip.LineOf(tip, i, side or nil)
			if fs and fs.SetText then
				pcall(fs.SetText, fs, side and "" or " ")
			end
			BT.UnitTip.SizeLine(tip, i, 1, side or nil)
		end
	end
	local before = n
	local at = M.KillsRow(tip, k.unit, true)
	if at then
		k.from, k.at = before + 1, at
		if tip.Show then
			pcall(tip.Show, tip)
		end
	else
		M.killsBits[tip] = nil
	end
	k.moving = nil
	return at ~= nil
end

if GameTooltip and GameTooltip.HookScript then
	pcall(GameTooltip.HookScript, GameTooltip, "OnSizeChanged", function(tip)
		local ok, err = pcall(M.UnitLookAgain, tip)
		if not ok then
			BT.Err("tooltips.band: " .. tostring(err))
		end
		ok, err = pcall(M.KillsLast, tip)
		if not ok then
			BT.Err("tooltips.kills: " .. tostring(err))
		end
		ok, err = pcall(M.WrapOthers, tip)
		if not ok then
			BT.Err("tooltips.wrap: " .. tostring(err))
		end
		ok, err = pcall(M.QuestMarks, tip)
		if not ok then
			BT.Err("tooltips.mark: " .. tostring(err))
		end
	end)
end
BT.OnUnitTooltip("tooltips", 99, function(tip)
	M.UnitLookEnd(tip)
	if M.LayUnitTiles then
		M.LayUnitTiles(tip)
	end
end)

-- A WORLD OBJECT'S BAND (Josh 2026-11-17, screenshots of Tin Vein and Solid
-- Chest in the plain look beside the new cards). An object is written by
-- M.ComposeObject, below, which rebuilds one a quest wants and leaves any
-- other as the game drew it. Either way it now has the band: behind its
-- name and the words under it where quest rows follow, and over the whole
-- tooltip where nothing does. `identityEnd`: its last line before the
-- quest's rows, or nil for all of it.
--
-- DARK AMBER, NOT GREY (Josh 2026-11-17, Bruiseweed with "Requires
-- Herbalism" in the game's red: "gray has poor contrast with the red"). The
-- band was a grey wash, which lifted the ground under the red words to a
-- mid grey. It is now the gold of the object's name, thin enough that the
-- ground stays dark: the red reads on it as it does on a plain tooltip.
M.OBJECT_BAND = { 1, 0.82, 0, 0.12 }
function M.ObjectLook(tip, identityEnd)
	if not (M.TILES_LOOK and tip and tip == rawget(_G, "GameTooltip")) then
		return false
	end
	local lines = BT.Pill.Number(tip.NumLines and tip:NumLines(), 0)
	if lines < 1 then
		return false
	end
	local u = M.UnitLook(tip, M.OBJECT_BAND, identityEnd or lines, false, false)
	if not u then
		return false
	end
	if not identityEnd then
		-- all of it: as a unit with nothing under who it is (M.UnitLookEnd)
		u.identityEnd = lines
		M.UnitLookEnd(tip)
	end
	return true
end

-- the gap between the level and the Elite tag beside it, and how much
-- narrower than the tooltip a row of tags is kept
local RANK_GAP, TAG_INSET = 5, 18
-- how much lower than the name's own line the tags hang
M.TAG_DROP = 2

-- a player's PvP rank by name, "Sergeant", where BeebMod knows it
-- (Modules/PvP/PvP.lua, M.UnitRank); counted for What loaded
M.rankTags = 0
function M.RankTag(unit)
	local pvp = BT.GetModule and BT.GetModule("pvp")
	if not (pvp and pvp.UnitRank) then
		return nil
	end
	local ok, _, word = pcall(pvp.UnitRank, unit)
	if ok and type(word) == "string" then
		M.rankTags = M.rankTags + 1
		return word
	end
	return nil
end

-- THE INSIGNIA AFTER THE NAME, IN PLACE OF THE TAG (Josh 2026-11-25, his own
-- tooltip with a grey "Private" tag next to "Dwarf": "Are we able to use the
-- pvp rank icon maybe isntead if "private" tag? It's a bit hard to notice
-- currently"). The game's own picture for the rank, written into the name's
-- line after the name, as the class's picture is written before it. Where
-- the game has no picture, or keeps the name secret, the tag stays.
--
-- A LINE OF ITS OWN UNDER THE BAND (Josh, the same day, the insignia after
-- his name: "I'm thinking move it out of the header into the content area").
-- The insignia and the rank's name, under the guild. Nothing about the rank
-- is on the band now, as a tag or after the name (M.RankLine).
M.RANK_ICON = 16
-- UP A LITTLE (Josh 2026-11-25, the chevron sitting lower than "Private":
-- "Yeah nudge it"). The fifth number of the picture's escape, in pixels.
M.RANK_NUDGE = 2
M.RANK_INK = { 0.89, 0.75, 0.38 }
function M.RankLine(unit)
	-- asked of the game for the next time, or for this one once it answers
	-- (Modules/PvP/PvP.lua, M.AskRank)
	local pvp = BT.GetModule and BT.GetModule("pvp")
	if pvp and pvp.AskRank then
		pcall(pvp.AskRank, unit)
	end
	local word = M.RankTag(unit)
	if not word then
		return nil
	end
	local icon = M.RankIcon(unit)
	return icon and (icon .. " " .. word) or word
end
-- THEIR TALENTS, UNDER THE RANK (Josh 2026-11-25: "it would be nice to show
-- spec on the tooltips"). The tree with the most points, by its name and
-- the game's picture for it, then the points in each tree as players write
-- them: "Retribution 5/8/25". Known for another player once the game has
-- answered about them this session (Modules/PvP/PvP.lua, M.SpecFor).
M.SPEC_ICON = 14
-- up a little, to sit level with the words (Josh 2026-11-25: "Icon and text
-- arent quite vertically aligned")
M.SPEC_NUDGE = 2
M.SPEC_INK = { 0.86, 0.89, 0.87 }
M.SPEC_SPLIT = "|cff7d8a85%s|r"
function M.SpecLine(unit)
	local pvp = BT.GetModule and BT.GetModule("pvp")
	if not (pvp and pvp.SpecFor) then
		return nil
	end
	local ok, spec = pcall(pvp.SpecFor, unit)
	if not (ok and type(spec) == "table" and type(spec.name) == "string") then
		return nil
	end
	local line = spec.name
	if type(spec.icon) == "number" or type(spec.icon) == "string" then
		line = ("|T%s:%d:%d:0:%d:64:64:5:59:5:59|t %s"):format(tostring(spec.icon), M.SPEC_ICON, M.SPEC_ICON, M.SPEC_NUDGE, line)
	end
	if type(spec.spent) == "table" and #spec.spent > 1 then
		line = line .. " " .. M.SPEC_SPLIT:format(table.concat(spec.spent, "/"))
	end
	return line
end

-- THEIR ITEM LEVEL, UNDER THE TALENTS (Josh 2026-12-26: "Can we add ilvl to
-- the tooltips of level 60 players?"). "58 ilvl", as the dock writes yours.
-- At every level (the same day: "maybe we should remove the level 60
-- restriction and just show it on all players"). Known once the game has answered about them (Modules/PvP/PvP.lua, M.GearFor).
M.GEAR_ICON = "Interface\\Icons\\INV_Chest_Chain"
function M.GearLine(unit)
	local pvp = BT.GetModule and BT.GetModule("pvp")
	if not (pvp and pvp.GearFor) then
		return nil
	end
	local ok, v = pcall(pvp.GearFor, unit)
	if not (ok and type(v) == "number") then
		return nil
	end
	return ("|T%s:%d:%d:0:%d:64:64:5:59:5:59|t %d %s"):format(M.GEAR_ICON, M.SPEC_ICON, M.SPEC_ICON, M.SPEC_NUDGE,
		math.floor(v), M.SPEC_SPLIT:format("ilvl"))
end

function M.RankIcon(unit)
	local pvp = BT.GetModule and BT.GetModule("pvp")
	if not (pvp and pvp.UnitRank and pvp.RankArt) then
		return nil
	end
	local ok, n = pcall(pvp.UnitRank, unit)
	if not (ok and type(n) == "number") then
		return nil
	end
	local okA, how, art = pcall(pvp.RankArt, n)
	if not okA then
		return nil
	end
	if how == "atlas" then
		return ("|A:%s:%d:%d:0:%d|a"):format(art, M.RANK_ICON, M.RANK_ICON, M.RANK_NUDGE)
	elseif how == "file" and type(art) == "string" then
		return ("|T%s:%d:%d:0:%d|t"):format(art, M.RANK_ICON, M.RANK_ICON, M.RANK_NUDGE)
	end
	return nil
end

function M.Compose(tip, unit)
	if not (tip.ClearLines and tip.AddDoubleLine) then
		return
	end
	-- THIS ONE IS OURS (Josh 2026-09-21). Marked here rather than deep in the
	-- nameplate code, because it is true of every tooltip we rebuild whether
	-- or not it ends up with a band on it - and it is what says the tight
	-- padding is safe: we write every line, so the client measures the frame
	-- after we are done rather than before.
	if skins[tip] then
		skins[tip].ours = true
	end
	local isPlayer = UnitIsPlayer and UnitIsPlayer(unit)
	local name
	if isPlayer and BT.Collect and BT.Collect.UnitFullName then
		name = BT.Collect.UnitFullName(unit)
	end
	name = name or (GetUnitName and GetUnitName(unit, false)) or (UnitName and UnitName(unit)) or "?"
	local dead = plainYes(UnitIsDead, unit) or plainYes(UnitIsGhost, unit)

	-- the spine keeps who they are; the name of a dead one goes grey
	local sr, sg, sb
	local classFile = nil
	if isPlayer then
		local _, class = UnitClass(unit)
		classFile = not (issecretvalue and issecretvalue(class)) and class or nil
		-- a secret class is no key (2026-10-17, audit)
		local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
		sr, sg, sb = (c and c.r) or 0.9, (c and c.g) or 0.9, (c and c.b) or 0.9
	else
		local c = reactionColor(unit)
		sr, sg, sb = c[1], c[2], c[3]
	end
	local nr, ng, nb = sr, sg, sb
	if dead then
		nr, ng, nb = M.DEAD_INK[1], M.DEAD_INK[2], M.DEAD_INK[3]
	end

	-- READ BEFORE CLEARING (Josh 2026-09-19). An NPC's title only exists as a
	-- line the client already wrote - <Innkeeper> is on the tooltip, not in an
	-- API - so it has to be picked up while it is still there.
	local tags, spoken, about = M.Identity(unit, isPlayer)
	-- a player counts towards none of your quests: their lines are not
	-- looked through for one (2026-10-17, audit)
	local quests, usedByQuests = nil, nil
	if not isPlayer then
		quests, usedByQuests = questBlock(tip, spoken)
	end
	for line in pairs(usedByQuests or {}) do
		spoken[line] = true
	end
	-- and the items a quest wants that the client did not tie to it
	if not isPlayer then
		quests = M.WithItemQuests(unit, quests)
	end
	-- the name may be secret (the width below is not measured for one), and a
	-- secret is never compared: the client's lines are matched against it only
	-- when it is plain
	local plainName = not (issecretvalue and issecretvalue(name)) and name or nil
	local extra = clientLines(tip, spoken, plainName)
	-- WHAT THE CLIENT SAID THAT WE DID NOT: a state it is in (a tag), a race
	-- it says better than ours, or small print - the short ones on one line
	-- between dots, a long one on a line of its own
	local states, small, facts = {}, {}, {}
	if about.faction then
		facts[#facts + 1] = about.faction
	end
	for _, line in ipairs(extra or {}) do
		local kind, words = M.StateOf(line)
		local class = about.class
		if kind then
			states[kind] = words
		elseif class and #line > #class + 1 and line:sub(-(#class + 1)) == " " .. class then
			-- THE CLIENT'S RACE LINE, SAID BY OUR TAG (Josh 2026-10-17:
			-- "Instead of "High order skyborne" is it possible to just say
			-- "Skyborne"?"). It writes "High Order Skyborne Druid" where the
			-- race is Skyborne; the tag keeps the race's own name. (It used to
			-- take the client's longer one, 2026-09-20.)
		elseif #line <= M.TAG_MOST and not line:find("%d") then
			facts[#facts + 1] = line
		else
			small[#small + 1] = line
		end
	end
	-- A PLAYER'S PVP RANK (Josh 2026-11-24: it "should just be on the tooltip
	-- of the player", off the nameplate). A tag after their race.
	local rankLine = isPlayer and M.RankLine(unit) or nil
	local specLine = isPlayer and M.SpecLine(unit) or nil
	local gearLine = isPlayer and M.GearLine(unit) or nil
	-- and what state it is in, after what it is
	if dead then
		addTag(tags, "Dead", "quiet")
	elseif plainYes(UnitIsTapDenied, unit) then
		addTag(tags, "Tapped", "quiet")
	end
	if states.skin then
		addTag(tags, states.skin, "skin")
	end
	if states.pvp or (isPlayer and plainYes(UnitIsPVP, unit)) then
		addTag(tags, "PvP", "pvp")
	end

	local level, lr, lg, lb = levelText(unit, isPlayer, dead)
	local rank = (not isPlayer) and M.RANK_TAG[classOf(unit)] or nil

	-- THE CLASS AS A PICTURE (Josh 2026-10-17: "Maybe for race and class we
	-- could use icons instead of tags?"): the client's own class icon before
	-- a player's name, in place of the class's tag. The race stays a word:
	-- its icons are small faces, one for each sex, and a race of this game's
	-- own may have none. A name the client keeps secret is left as it came.
	local icon = classFile and not (issecretvalue and issecretvalue(name)) and M.ClassIcon(classFile) or nil
	if icon then
		for i = #tags, 1, -1 do
			if tags[i][1] == about.class then
				table.remove(tags, i)
			end
		end
		name = icon .. name
	end

	-- ONE WIDTH, UNLESS THE NAME NEEDS MORE (Josh 2026-09-20). A header that
	-- wraps is the worst line on a tooltip: it is the biggest text there, so
	-- two ragged halves of a name are the first thing you see. The floor is
	-- raised to whatever the name, its level and an Elite tag beside it
	-- measure, up to a point - past that a name is genuinely too long and has
	-- to break somewhere. Worked out first: the tags are laid in rows this
	-- wide. A name the client keeps secret cannot be measured.
	local width = MIN_W
	local rankW = rank and (BT.UnitTip.TagWidth(rank[1]) + RANK_GAP) or 0
	-- (the item card's sizes in its look: M.UNIT)
	local HEADER, LEVEL = HEADER, LEVEL
	if M.TILES_LOOK then
		HEADER, LEVEL = M.UNIT.NAME, M.UNIT.LEVEL
	end
	-- A LONG NAME IS SET SMALLER BEFORE THE TOOLTIP IS MADE WIDER (Josh
	-- 2026-11-17, Highlord Bolvar Fordragon's tooltip half as wide again as a
	-- player's: "Are we able to scale player/npc names similarly to the
	-- items, so tooltips don't increase in width? I'd like to have a
	-- consistent, or at least mostly consistent tooltip width"). As on an
	-- item's card: the name goes down half a point at a time, to
	-- M.B.NAME_LEAST, until it fits the usual width. Only a name still too
	-- long at that size widens the tooltip. What the smaller name gives up
	-- in height is put back below (`lost`), so the tags and the rows stay
	-- where they are on any other unit.
	local lost = 0
	if not (issecretvalue and issecretvalue(name)) then
		local beside = BT.UnitTip.Measure("    " .. level, LEVEL, "name") + rankW + PAD_X + PAD_LEFT + 14
		if M.TILES_LOOK then
			local full = HEADER
			while HEADER > M.B.NAME_LEAST and BT.UnitTip.Measure(name, HEADER, "name") + beside > MIN_W do
				HEADER = math.max(M.B.NAME_LEAST, HEADER - 0.5)
			end
			lost = math.max(0, BT.Fonts.Size(full) - BT.Fonts.Size(HEADER))
		end
		local needs = BT.UnitTip.Measure(name, HEADER, "name") + beside
		width = math.max(MIN_W, math.min(MAX_W, math.floor(needs)))
	end

	M.ClearLines(tip)
	-- the last unit's tags go with its lines (GameTooltip's clearing says so
	-- too; a tooltip of another name does not)
	BT.UnitTip.HideTags(tip)
	tip:AddDoubleLine(name, level, nr, ng, nb, lr, lg, lb)
	sizeLine(tip, 1, HEADER)
	BT.UnitTip.SizeLine(tip, 1, LEVEL, "TextRight", "name")

	-- THE TAGS (Josh 2026-10-17): what it is and what state it is in, in rows
	-- as wide as the tooltip, each row laid over a line kept for it, straight
	-- under the name ("push them a bit tighter against the title")
	local firstTags = nil
	if #tags > 0 then
		for _, row in ipairs(BT.UnitTip.TagRows(tags, width - TAG_INSET)) do
			tip:AddLine(BT.UnitTip.TAG_BLANK)
			local i = BT.Pill.Number(tip:NumLines(), 2)
			firstTags = firstTags or i
			BT.UnitTip.SizeLine(tip, i, BT.UnitTip.TAG_LINE, nil, "text")
			BT.UnitTip.TagsOnLine(tip, i, row)
		end
	end
	-- who they are with, under them, in the guild's own green: a player's
	-- guild, or an NPC's job (Josh 2026-10-17: "Maybe we should have the NPC
	-- <Banker> line in the same style as a guild name for players?")
	-- A PLAYER'S GUILD UNDER THE BAND, NOT ON IT (Josh 2026-11-17: "Thinking
	-- the guild name on player tooltips should be moved into the body instead
	-- of header, so it matches the other tooltips a bit better"). On the band
	-- it was a line of bright green on the class's colour. In the look a
	-- player's band has the name and the tags, and the guild is the first
	-- line under it. (An NPC's job stayed on its band until later that day.)
	-- AND AN NPC'S (Josh 2026-11-17, a hunter's pet with "<Zeheva
	-- Dragonslayer's Pet>" on its band: "The green tag should be moved to the
	-- content area, same as guild names for players"). An NPC's job and a
	-- pet's owner are written by the game the way a guild is, so they go
	-- under the band as well.
	local with = about.guild or about.title
	local guildBelow = M.TILES_LOOK and with ~= nil
	if with and not guildBelow then
		tip:AddLine(M.GUILD:format("<" .. with .. ">"))
		sizeLine(tip, BT.Pill.Number(tip:NumLines(), 2), BT.UnitTip.ROW)
	end
	-- a player's PvP rank, under their guild (M.RankLine)
	local function rankRow(below)
		for _, row in ipairs({ { rankLine, M.RANK_INK }, { specLine, M.SPEC_INK }, { gearLine, M.SPEC_INK } }) do
			if row[1] then
				tip:AddLine(row[1], row[2][1], row[2][2], row[2][3])
				local at = BT.Pill.Number(tip:NumLines(), 2)
				sizeLine(tip, at, BT.UnitTip.ROW)
				if below then
					BT.UnitTip.Indent(tip, at, BODY_INDENT)
				end
			end
		end
	end
	if not M.TILES_LOOK then
		rankRow(false)
	end
	-- whatever else the client had to say, as small print under them
	-- UNDER THE BAND AS WELL, IN THE LOOK (Josh 2026-11-17, an NPC with
	-- "Ironforge" on its band: "I think "Ironforge" and the quests should go
	-- into a content area as well"). The band is the name and the tags. What
	-- the game says besides, such as the faction an NPC belongs to, is
	-- written after the gap, under the guild or job.
	local function smallPrint(below)
		local function one(text)
			tip:AddLine(text, DIM[1], DIM[2], DIM[3])
			local at = BT.Pill.Number(tip:NumLines(), 2)
			sizeLine(tip, at, FOOT)
			if below then
				BT.UnitTip.Indent(tip, at, BODY_INDENT)
			end
		end
		if #facts > 0 then
			one(table.concat(facts, " · "))
		end
		for _, line in ipairs(small) do
			one(line)
		end
	end
	if not M.TILES_LOOK then
		smallPrint(false)
	end
	indentBody(tip)
	-- the last line of who it is: the band ends under it (M.UnitLook)
	local identityEnd = BT.Pill.Number(tip:NumLines(), 1)
	-- ROOM UNDER THE BAND (Josh 2026-11-17, a Giant Wetlands Crocolisk with
	-- its kills row hard under the band and hard over the foot's strip: "This
	-- tooltip looks a bit weird"). The rows began on the line after the tags,
	-- so the band's lower edge ran along the top of the first row's words.
	-- A short blank line parts them, and the kills row is no longer pulled
	-- down toward the foot where the strip is (M.KILLS_TUCK, below).
	-- (a no-break space: a plain blank at the tooltip's end is taken down
	-- to a pixel, squeezeBlankTail, and the Ledger's rows are written under
	-- this one after that has run)
	if M.TILES_LOOK then
		tip:AddLine(BT.UnitTip.TAG_BLANK)
		BT.UnitTip.SizeLine(tip, BT.Pill.Number(tip:NumLines(), 1), M.UNIT.GAP, nil, "text")
	end
	if guildBelow then
		tip:AddLine(M.GUILD:format("<" .. with .. ">"))
		local at = BT.Pill.Number(tip:NumLines(), 2)
		sizeLine(tip, at, BT.UnitTip.ROW)
		BT.UnitTip.Indent(tip, at, BODY_INDENT)
	end
	if M.TILES_LOOK then
		rankRow(true)
		smallPrint(true)
	end
	-- TWO PIXELS MORE ABOVE THE TAGS (Josh 2026-10-17: "Can I get like 2px
	-- more margin above the tags?"): their first line hung that much lower
	-- off the name, and everything under it with it. No spacer line does it:
	-- one that small is one the client may write words into at a size too
	-- small to read.
	if firstTags then
		BT.UnitTip.Indent(tip, firstTags, BODY_INDENT, nil, -M.TAG_DROP)
	end
	-- A SMALLER NAME IN THE SAME ROOM (see `lost`, above): the name half of
	-- what it lost lower, in the middle of its old room; the level beside
	-- it lifted back to where it always is; the line under the name the
	-- other half lower, and every line after it with it.
	if lost > 0 then
		local drop = lost / 2
		BT.UnitTip.Indent(tip, 1, 0, nil, -drop)
		BT.UnitTip.Indent(tip, 1, 0, "TextRight", drop)
		if BT.Pill.Number(tip:NumLines(), 1) >= 2 then
			BT.UnitTip.Indent(tip, 2, BODY_INDENT, nil, -drop - (firstTags == 2 and M.TAG_DROP or 0))
		end
	end

	-- the rows: the quests it counts for, then your kills of it
	local beforeQuests = BT.Pill.Number(tip:NumLines(), 0)
	M.QuestRows(tip, M.QuestieWrites(unit) and {} or quests)
	local beforeKills = BT.Pill.Number(tip:NumLines(), 0)
	local killsAt = M.KillsRow(tip, unit, beforeKills > beforeQuests)
	-- where it is, should another addon write under it (M.KillsLast)
	M.killsBits[tip] = killsAt and { unit = unit, from = beforeKills + 1, at = killsAt } or nil
	-- and where BeebMod's own lines end (M.WrapOthers)
	M.ownEnd[tip] = BT.Pill.Number(tip:NumLines(), 0)

	-- Elite, Rare or Boss, as a tag just before the level
	if rank then
		local levelW = BT.UnitTip.Measure(level, LEVEL, "name")
		BT.UnitTip.PlaceTag(tip, 1, -(levelW + RANK_GAP + BT.UnitTip.TagWidth(rank[1])), { rank[1], rank[2] },
			"TextRight", "RIGHT")
	end

	-- the skin, and the spine in whoever's colour this is
	-- set before dressing: the skin applies whatever edge is remembered on it,
	-- so a rare's silver survives the tooltip showing itself again
	-- AN UNREADABLE ANSWER KEEPS THIS UNIT'S LAST EDGE (2026-10-17, audit).
	-- The client clears the tooltip before every refresh, and the clear
	-- forgets the edge (M.DressPlain), so the edge is kept here by the unit's
	-- GUID instead: the same unit keeps it, the next one does not.
	local edge = edgeFor(unit, isPlayer)
	local guid = plainText(UnitGUID, unit)
	if edge == UNKNOWN_EDGE then
		edge = (guid and M.lastEdge.guid == guid) and M.lastEdge.edge or nil
	else
		M.lastEdge.guid, M.lastEdge.edge = guid, edge
	end
	local worn = skins[tip]
	if worn then
		worn.wantEdge = edge
	end
	local s = M.Dress(tip, true, true)
	if s then
		s.wantEdge = edge
		applyEdge(tip, s)
	end

	if GameTooltipStatusBar then
		rememberBar(GameTooltipStatusBar)
		-- HIDDEN IS NOT GONE (Josh 2026-09-19). The client sizes the tooltip
		-- with room for this bar before we get to it, so hiding it left its
		-- height behind as a band of empty space under the last line. Nothing
		-- can be drawn in one pixel.
		if GameTooltipStatusBar.SetHeight then
			GameTooltipStatusBar:SetHeight(1)
		end
		GameTooltipStatusBar:Hide()
	end
	-- our own line instead, on something alive you can fight
	local fighting = (not isPlayer) and (not dead) and plainYes(UnitCanAttack, "player", unit)
	M.HealthLine(tip, fighting and unit or nil)
	-- the pull-up belongs to a unit tooltip: we wrote every line in it, so
	-- the header may sit as close to the rim as the body does to the sides
	if skins[tip] then
		skins[tip].wantTop = PAD_TOP
		-- and this one is OURS: we wrote every line in it, so it may be
		-- measured tighter than the client would have
		skins[tip].ours = true
		-- and room along the bottom for the health line, when there is one
		-- and the two pixels the tags were dropped by, which the client does
		-- not count when it measures the lines
		local room = (fighting and (M.HEALTH_H + 1) or 0) + (firstTags and M.TAG_DROP or 0)
		-- (and what a smaller name lost, which the client does not count either)
		room = room + lost
		if M.TILES_LOOK and fighting then
			-- (the strip in place of the two pixel line)
			room = room - (M.HEALTH_H + 1) + M.UNIT.STRIP_H + 2
		end
		-- and the kills row, when it is the last line, nearer the bottom
		if killsAt and killsAt == BT.Pill.Number(tip:NumLines(), 0) and not (M.TILES_LOOK and fighting) then
			room = room - M.KILLS_TUCK
		end
		skins[tip].extraBottom = room ~= 0 and room or nil
	end
	if tip.SetMinimumWidth then
		pcall(tip.SetMinimumWidth, tip, width)
	end
	-- the rebuild changed how many lines there are, so the box has to be
	-- measured again or it keeps the height of what it used to say (and
	-- our own Show is not a new tooltip: see M.composing)
	M.composing = true
	pcall(tip.Show, tip)
	M.composing = false
	-- the blank line the client reserves for its health bar, taken down to a
	-- pixel when there is no bar to put in it. Twice: laying the tooltip out is
	-- what adds the line, so the second pass catches one added by the first.
	if squeezeBlankTail(tip) > 0 then
		tip:Show()
		squeezeBlankTail(tip)
	end

	-- and the padding goes on LAST of all: every one of those layouts is the
	-- client putting its room for the health bar back
	repad(tip, skins[tip], true)

	-- A SECOND CHANCE AT THE SKIN (Josh 2026-09-20). The skin is built inside
	-- a pcall: if anything in that build throws - a texture the client is not
	-- ready to hand out on the very first tooltip of a session - `skins[tip]`
	-- is never set and Dress returns nothing. Asking again costs nothing when
	-- the first ask worked.
	worn = skins[tip]
	if not (worn and worn.accent) then
		M.Dress(tip, true)
		worn = skins[tip]
	end
	if worn and worn.accent then
		-- THE SPINE SAYS WHO (Josh 2026-09-22). Class colour for a player,
		-- reaction colour for anything else: the same two-pixel edge the item
		-- tooltip and the quest tracker wear, in the colour of the thing you
		-- are asking about (see the README, "The spine"). Painted here, after
		-- the second chance at the skin, so the first tooltip of a session
		-- gets it too. A dead one keeps its colour here; only its name greys.
		worn.accent:SetColorTexture(sr, sg, sb, 0.9)
		-- NOT ON A RANKED MOB (Josh 2026-09-23): only an NPC is rare or elite,
		-- and the border round it already says what it is; a stripe of its
		-- reaction colour beside the border was two things saying one. The
		-- edge's own left bar comes back in its place (M.LeftBar).
		local ranked = worn.ornament and worn.ornament.style ~= nil
		worn.accent:SetShown(not ranked)
		M.LeftBar(worn)
	end
	-- the band, the level's caption and the foot's strip, now the lines are
	-- where they will be
	M.UnitLook(tip, { sr, sg, sb }, identityEnd, true, fighting)
	-- the side a player is on, behind the words, now the tooltip has a height
	local side = isPlayer and plainText(UnitFactionGroup, unit) or nil
	if not M.Crest(tip, side) and worn and worn.crest then
		worn.crest:Hide()
	end
end

-- THE SIDE THEY ARE ON, BEHIND THE WORDS (Josh 2026-10-17: "Might be cool if
-- we have an Alliance or Horde watermark background on the tooltip").
-- ADDED TO THE FILL, NOT LAID ON IT ("I think the faction icons are behind
-- the background... cant see it"): laid on at 9%, dark art came out as
-- near-black on near-black. Added, it can only lighten what is under it.
-- RED OR BLUE, AND HALF THE CARD ("We should be able to clearly see if it is
-- red or blue (horde or alliance). I think we could also enlarge it quite a
-- bit so it covers like half the card background"). It was the unit frame's
-- PvP badge, greyed, at most 64 pixels. Now it is the side's own logo, the
-- one this client's Inspect window draws 256 pixels wide behind a character
-- (Blizzard_InspectUI/Camelot), greyed and tinted in the side's colour: as
-- big as half the card, centred on its height, with a little of it past the
-- right edge.
M.CREST_FILE = "Interface\\Timer\\%s-Logo"
-- EACH SIDE AS STRONG AS THE OTHER (Josh 2026-10-17: "the Alliance logo is
-- too visible compared to the horde logo"). Greyed and tinted alike at 40%,
-- the Alliance's added about five times the colour the Horde's did, read
-- off his screenshots: the lion is pale silver and the Horde's mark dark red,
-- so greyed the one is light and the other near black, and the blue tint
-- carries more light than the red. So each side has its own: the Alliance's
-- greyed and tinted blue; the Horde's keeps its own red, which greying threw
-- away.
-- SUBTLE, AND EVEN ("Faction logos are way too bright now. The intent here is
-- to just add a subtle background for some design flair... the horde icon is
-- much brighter than the alliance now"). At 30% and 65%, read off his next
-- two screenshots, the brightest tenth of the Alliance's lion stood about 22
-- levels of 255 above the fill and the Horde's mark about 78: its red is
-- bright in thin strokes, so at much the same colour overall it peaks far
-- higher. Both were set for about 9 at that brightest tenth.
-- BY EYE, NOT BY THE NUMBER ("Horde background logo is too dim now...
-- alliance looked fine"). Red that faint hardly shows on the fill's
-- green-grey, so the Horde's is nearly doubled; the Alliance's stays.
M.CREST_LOOK = {
	Alliance = { tint = { 0.25, 0.52, 1.00 }, alpha = 0.12, grey = true },
	Horde = { tint = { 1.00, 0.30, 0.22 }, alpha = 0.15, grey = false },
}
-- how big against the card's height and width (the smaller wins); how much
-- of it runs past the right edge
M.CREST_TALL, M.CREST_WIDE, M.CREST_BLEED = 1.25, 0.62, 0.12
-- what the last player's tooltip got, for What loaded (M.Status)
M.crestSaid = "none yet"

-- for What loaded on the Testing page
function M.Status()
	local line = ("last crest: %s; card parts left over: %d; ranks written: %d"):format(M.crestSaid, M.leftovers,
		M.rankTags or 0)
	-- comparison cards left as the game filled them, and those written a
	-- frame late (M.Spared, M.SettleSpared)
	line = line .. ("; comparison fills left unwritten: %d, written late: %d, placed again: %d"):format(M.spared, M.settled,
		M.replaced or 0)
	return line
end

-- (The timing of each item tooltip's write, built on 2026-11-16 to find
-- why the frame rate fell with a tooltip open, came out on 2026-11-17. It
-- found that the game fills each comparison tooltip several times a redraw,
-- with or without addons. What it led to is M.Spared.)
M.spared, M.settled = 0, 0

-- Lays `faction`'s crest on `tip`; returns it, or nil where there is none
function M.Crest(tip, faction)
	local s = skins[tip]
	if s then
		s.crestSide = nil
	end
	local look = faction and M.CREST_LOOK[faction]
	if not (s and look) then
		return nil
	end
	if not s.crest then
		-- over the fill and under the words
		s.crest = tex(tip, nil, "BORDER")
		s.crest.beebs = true
		-- laid again whenever the card changes size: the rows other parts
		-- add under it after this make it taller
		if tip.HookScript then
			tip:HookScript("OnSizeChanged", function(self)
				local worn = skins[self]
				if worn and worn.crestSide and worn.crest:IsShown() then
					M.LayCrest(self)
				end
			end)
		end
	end
	local c = s.crest
	local file = M.CREST_FILE:format(faction)
	local set, took = pcall(c.SetTexture, c, file)
	if not set or took == false then
		M.crestSaid = ("%s would not load"):format(file)
		return nil
	end
	pcall(c.SetDesaturated, c, look.grey)
	pcall(c.SetBlendMode, c, "ADD")
	c:SetVertexColor(look.tint[1], look.tint[2], look.tint[3])
	c:SetAlpha(look.alpha)
	s.crestSide = faction
	if not M.LayCrest(tip) then
		s.crestSide = nil
		return nil
	end
	c:Show()
	return c
end

-- The crest cut to the card. A texture is not clipped by the frame it is
-- on, so the part past the card's edges is cut off by the texture's own
-- coordinates. Returns false for a card too small to carry one.
function M.LayCrest(tip)
	local s = skins[tip]
	local c = s and s.crest
	if not c then
		return false
	end
	local N = BT.Pill.Number
	local w, h = N(tip.GetWidth and tip:GetWidth(), 0), N(tip.GetHeight and tip:GetHeight(), 0)
	local size = math.min(h * M.CREST_TALL, w * M.CREST_WIDE)
	if size < 24 then
		M.crestSaid = "tooltip too small"
		c:Hide()
		return false
	end
	local left = w - size * (1 - M.CREST_BLEED)
	local top = (h - size) / 2
	-- inside the rim
	local vl, vr = math.max(left, 1), math.min(left + size, w - 1)
	local vt, vb = math.max(top, 1), math.min(top + size, h - 1)
	c:SetTexCoord((vl - left) / size, (vr - left) / size, (vt - top) / size, (vb - top) / size)
	c:ClearAllPoints()
	c:SetPoint("TOPLEFT", tip, "TOPLEFT", vl, -vt)
	c:SetSize(vr - vl, vb - vt)
	M.crestSaid = ("%s, %d px"):format(tostring(s.crestSide), math.floor(size + 0.5))
	return true
end

-- for the files after this one (M.shared, Tooltips.lua)
S.unitBits = unitBits

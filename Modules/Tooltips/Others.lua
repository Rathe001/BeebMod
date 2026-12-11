-- Tooltips: everything that is not a unit, an item or a spell. The client's
-- health bar kept away, a quest object in the world (M.ComposeObject), the
-- compare and chat-link tooltips and their "Equipped" tabs (M.HookOthers,
-- M.SweepTooltips), and the edge taken off as a unit's tooltip goes
-- (M.UnitTooltipHidden).
--
-- The last of the module's seven files (see M.shared in Tooltips.lua).
local _, BT = ...
local CreateFrame, C_Timer = BT.Cpu.For("Modules/Tooltips/Others.lua")

local U = BT.Util
local M = BT.GetModule("tooltips")

-- the locals of the files before this one (M.shared, Tooltips.lua)
local S = M.shared
local rememberBar, SKIN_FILL, SKIN_RIM, applyEdge, skins = S.rememberBar, S.SKIN_FILL, S.SKIN_RIM, S.applyEdge, S.skins
local SUB, lineOf, known, questBlock, itemQuality = S.SUB, S.lineOf, S.known, S.questBlock, S.itemQuality
local shadowTitle, quietFooter = S.shadowTitle, S.quietFooter

-- THE BAR PUTS ITSELF BACK (Josh 2026-09-19). Hiding the health bar once per
-- rebuild is a race we lose: the client shows it again as part of setting the
-- unit, and on a mouseover that re-sets itself the bar is visible for the
-- frame between the two - a green block flickering at the bottom-left corner
-- of the tooltip. It is told no at the moment it asks instead.
if GameTooltipStatusBar and GameTooltipStatusBar.HookScript then
	GameTooltipStatusBar:HookScript("OnShow", function(bar)
		if BT.Enabled("tooltips") then
			rememberBar(bar)
			if bar.SetHeight then
				bar:SetHeight(1)
			end
			bar:Hide()
		end
	end)
end

BT.OnUnitTooltip("tooltips", 0, M.Compose)

-- A QUEST OBJECT IN THE WORLD, IN THE SAME ROWS (Josh 2026-11-10: "regular
-- quest item tooltips don't seem to share the same style", a Sack of Oats
-- reading "Poor Old Blanchy" and "6/8 Handful of Oats" in the client's
-- plain lines). A sack, a crate or a flower is neither a unit nor an item:
-- the client draws it from data of its own kind (TooltipDataType Object),
-- and nothing of ours rebuilt it. When it counts for a quest, it is written
-- again as a unit is: its name as the client drew it, any other line it had,
-- then the quest rows (M.QuestRows). One with no quest is left alone.
function M.ComposeObject(tip, data)
	if tip == nil or tip ~= rawget(_G, "GameTooltip") or M.objecting or not BT.Enabled("tooltips") then
		return 0
	end
	local T = BT.UnitTip
	local first = lineOf(tip, 1)
	local name = first and first.GetText and known(first:GetText())
	if type(name) ~= "string" or name == "" then
		return 0
	end
	T.data = data
	local ok, quests, used = pcall(questBlock, tip, { [name] = true })
	T.data = nil
	if not (ok and type(quests) == "table") then
		return 0
	end
	local objectives = 0
	for _, q in ipairs(quests) do
		if not q.title then
			objectives = objectives + 1
		end
	end
	if objectives == 0 then
		return 0
	end
	local function colour(fs)
		if not (fs and fs.GetTextColor) then
			return 1, 1, 1
		end
		local okC, r, g, b = pcall(fs.GetTextColor, fs)
		r, g, b = okC and known(r), okC and known(g), okC and known(b)
		if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
			return 1, 1, 1
		end
		return r, g, b
	end
	local nr, ng, nb = colour(first)
	local rest = {}
	for i = 2, BT.Pill.Number(tip:NumLines(), 0) do
		local fs = lineOf(tip, i)
		local text = fs and fs.GetText and known(fs:GetText())
		local trimmed = type(text) == "string" and text:match("^%s*(.-)%s*$") or nil
		if trimmed and trimmed ~= "" and not (used or {})[trimmed] then
			local r, g, b = colour(fs)
			rest[#rest + 1] = { trimmed, r, g, b }
		end
	end
	M.objecting = true
	local built, err = pcall(function()
		M.ClearLines(tip)
		tip:AddLine(name, nr, ng, nb)
		for _, l in ipairs(rest) do
			tip:AddLine(l[1], l[2], l[3], l[4], true)
		end
		-- (in the look: a gap under them, where the band ends: M.ObjectLook)
		if M.TILES_LOOK then
			tip:AddLine(T.TAG_BLANK)
			T.SizeLine(tip, BT.Pill.Number(tip:NumLines(), 1), M.UNIT.GAP, nil, "text")
		end
		T.gapped = nil
		M.QuestRows(tip, quests)
		if tip.Show then
			tip:Show()
		end
		M.ObjectLook(tip, 1 + #rest)
	end)
	M.objecting = false
	if not built then
		BT.Err("tooltips.object: " .. tostring(err))
		return 0
	end
	return objectives
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
	and Enum.TooltipDataType.Object then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Object, function(tip, data)
		-- one no quest wants is left as the game drew it, with the band
		-- over all of it
		if M.ComposeObject(tip, data) == 0 and BT.Enabled("tooltips") and not M.objecting then
			pcall(M.ObjectLook, tip, nil)
		end
	end)
end

-- EVERY tooltip wears the skin, not just the unit ones: the border belongs to
-- the whole frame, and an item tooltip with its border hidden and nothing in
-- its place would be a floating block of text. The accent is the exception -
-- it means "this is who you are pointing at", so it only shows on those.
--
-- AND NOT ONLY GameTooltip (Josh 2026-09-19). The one you hover is the one you
-- notice, but the client has a dozen of them, and a compare tooltip in the
-- client's own skin next to one in ours looks like two addons arguing. These
-- are the ones a player actually sees:
--
--   ShoppingTooltip1/2            what you have equipped, beside what you found
--   ItemRefTooltip                an item link clicked in chat
--   ItemRefShoppingTooltip1/2     the compare on one of those
--   EmbeddedItemTooltip           a quest reward inside another tooltip
--   FriendsTooltip                the friends list
--
-- Any that this build does not have are simply skipped. They get the skin, the
-- size and the quality spine here. An item or a spell on one is written again
-- as a card (M.ComposeItem, M.ComposeSpell), the compare included.
local OTHER_TOOLTIPS = {
	"ShoppingTooltip1", "ShoppingTooltip2",
	"ItemRefTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
	"EmbeddedItemTooltip", "FriendsTooltip",
}

M.dressed = {}

-- THE "Equipped" TAB (Josh 2026-09-19). The compare tooltip carries a label
-- above it saying which of the two you already have on, and the client draws
-- it as a gold Blizzard tab - which is the one piece of the old skin left
-- sitting on top of ours.
--
-- It has no documented name, so it is found rather than named: it is a
-- FontString on the tooltip (or on a frame parented to it) that is NOT one of
-- the tooltip's own numbered lines. Those are all called <name>TextLeftN or
-- <name>TextRightN, so anything else with words in it is chrome. The art
-- behind it goes, our own surface takes its place, and the words are set in
-- the same quiet green as every other label in the toolkit.
local TAB_TEXT = BT.TEXT.muted

local function isOwnLine(fs, tipName)
	if not (tipName and fs.GetName) then
		return false
	end
	local n = fs:GetName()
	return type(n) == "string" and n:find(tipName, 1, true) == 1
		and (n:find("TextLeft", 1, true) or n:find("TextRight", 1, true)) ~= nil
end

-- ONE LEVEL DOWN WAS NOT FAR ENOUGH (Josh 2026-09-21). The tab carrying
-- "Equipped" is not always a child of the compare tooltip: on this build it
-- hangs off something that hangs off it, so a scan of the tooltip's own
-- children never saw it and the gold stayed on.
local function holdersOf(tip)
	local holders = { tip }
	local function add(f, depth)
		if depth > 2 or not (f and f.GetChildren) then
			return
		end
		local ok, list = pcall(function()
			return { f:GetChildren() }
		end)
		for _, child in ipairs(ok and list or {}) do
			holders[#holders + 1] = child
			add(child, depth + 1)
		end
	end
	add(tip, 0)
	return holders
end

local function restyleTab(tip)
	local tipName = tip.GetName and tip:GetName()
	local holders = holdersOf(tip)
	M.tabsDressed = M.tabsDressed or 0
	for _, holder in ipairs(holders) do
		-- NOT OUR OWN FRAMES (Josh 2026-10-17: "The compare tooltip is broken.
		-- Looks like the content is under the background?"). The tags and the
		-- item's tiles sit on frames of ours over the whole tooltip, with words
		-- and art on them: taken for the tab, each was given a surface, and
		-- that surface lay over every line the client wrote.
		-- NOR THE "EQUIPPED" HEADER (2026-10-17, audit): it is dressed as
		-- furniture (dressHeader), and a second surface here took its colours
		-- down after the furniture had changed them, so switching the module
		-- off put the furniture's colour back over the client's gold.
		if holder.GetRegions and not holder.beebs and holder ~= tip.CompareHeader then
			local label, art = nil, {}
			for _, region in ipairs({ holder:GetRegions() }) do
				local kind = region.GetObjectType and region:GetObjectType()
				if kind == "FontString" then
					local text = region.GetText and region:GetText()
					if type(text) == "string" and text ~= "" and not isOwnLine(region, tipName) then
						label = region
					end
				elseif kind == "Texture" and not region.beebs then
					art[#art + 1] = region
				end
			end
			-- a holder with a stray label on it and art behind it is the tab;
			-- the tooltip itself has dozens of lines and is never mistaken for
			-- one, because all of its FontStrings are its own numbered lines
			if label and holder ~= tip then
				-- what it was, so OnDisable can give it back
				if not holder.beebsTab then
					local face, size, flags = nil, nil, nil
					if label.GetFont then
						face, size, flags = label:GetFont()
					end
					local r, g, b = 1, 1, 1
					if label.GetTextColor then
						local ok, tr, tg, tb = pcall(label.GetTextColor, label)
						if ok and tr then
							r, g, b = tr, tg, tb
						end
					end
					holder.beebsTab = { art = art, label = label,
						font = { face, size, flags }, color = { r, g, b } }
				end
				M.tabHolders = M.tabHolders or {}
				M.tabHolders[holder] = true
				for _, t in ipairs(art) do
					t:Hide()
				end
				if not holder.beebsSkin then
					holder.beebsSkin = BT.Pill.Surface(holder, "BACKGROUND", 0)
				end
				-- painted every pass, not only when it is built: the colours
				-- are a setting now
				BT.Pill.PaintSurface(holder.beebsSkin, holder, SKIN_FILL, SKIN_RIM)
				BT.Pill.ShowSurface(holder.beebsSkin, true)
				M.tabsDressed = M.tabsDressed + 1
				if label.SetTextColor then
					label:SetTextColor(TAB_TEXT[1], TAB_TEXT[2], TAB_TEXT[3])
				end
				if label.GetFont and label.SetFont then
					local face, _, flags = label:GetFont()
					if face then
						pcall(label.SetFont, label, face, SUB, flags)
					end
				end
			end
		end
	end
end
M.RestyleTab = restyleTab

-- and back: the client's art shown, our surface hidden, the label as it was
function M.UnstyleTabs()
	local n = 0
	for holder in pairs(M.tabHolders or {}) do
		local was = holder.beebsTab
		if was then
			for _, t in ipairs(was.art or {}) do
				pcall(t.Show, t)
			end
			if holder.beebsSkin then
				BT.Pill.ShowSurface(holder.beebsSkin, false)
			end
			local label = was.label
			if label then
				if label.SetTextColor then
					pcall(label.SetTextColor, label, was.color[1], was.color[2], was.color[3])
				end
				if label.SetFont and was.font[1] and was.font[2] then
					pcall(label.SetFont, label, was.font[1], was.font[2], was.font[3])
				end
			end
			holder.beebsTab = nil
			n = n + 1
		end
	end
	M.tabHolders = nil
	return n
end

-- THE "EQUIPPED" TAB (Josh 2026-09-24). A compare tooltip carries a little
-- header of its own above it - "Equipped", "Equipped With" - in the client's
-- art. It is dressed like the client's other furniture: the art off, our
-- surface on, and all of it given back when the module goes off (M.Headers,
-- made at the top of the file).
local function dressHeader(tip)
	local headers = M.Headers
	local h = tip and tip.CompareHeader
	if headers and type(h) == "table" and h.GetRegions and h.CreateTexture then
		local ok, err = pcall(headers.DressRoot, headers, h)
		if not ok then
			BT.Err("tooltips.header: " .. tostring(err))
		end
	end
end

local function dressOther(tip)
	if not (tip and BT.Enabled("tooltips")) then
		return
	end
	dressHeader(tip)
	if skins[tip] then
		skins[tip].wantEdge = nil
	end
	local s = M.Dress(tip, true)
	if s then
		-- the spine in the item's own quality, the same edge the item tooltip
		-- wears: on a compare it answers "is this better" a glance early
		local r, g, b = itemQuality(tip)
		if r then
			s.accent:SetColorTexture(r, g, b, 0.9)
			s.accent:Show()
		else
			s.accent:Hide()
		end
		M.LeftBar(s)
	end
	quietFooter(tip)
	shadowTitle(tip)
	-- NOT HERE (Josh 2026-09-21). Re-anchoring a line the client laid out
	-- detaches it from the layout it was measured in, which is the other half
	-- of how an item tooltip came out with its words outside its own panel.
	-- The two-pixel difference between a header's ink and the body's is worth
	-- less than a tooltip that fits.
	pcall(restyleTab, tip)
end
M.DressOther = dressOther

-- ASK THE UI WHAT IS A TOOLTIP, DO NOT LIST THEM (Josh 2026-09-21). The names
-- above are the ones anybody could think of, and the guild roster's was not
-- among them - hovering a member in Guild & Communities gave you the client's
-- own tooltip sitting beside ours, which is the same "two addons arguing" the
-- compare tooltips used to be. Naming them one at a time is a list that is
-- wrong again the next time a panel is opened for the first time.
--
-- Every tooltip in the game answers "GameTooltip" when asked what it is, and
-- EnumerateFrames walks every frame there is, so the question can be asked
-- rather than guessed. The named list stays as the fast path; the sweep is
-- what catches the ones nobody listed.
-- AND IT CANNOT THROW INTO THE CLIENT (Josh 2026-09-21). This is hooked onto
-- OnShow, so an error here comes out of whatever was showing the tooltip - a
-- Blizzard settings control, in the first case that hit. We are now dressing
-- frames nobody named and nobody has seen, so one of them being unlike the
-- rest has to be survivable: it wears the client's own skin for the session
-- and the reason is on What loaded, rather than taking the panel down with it.
local function hook(tip, key)
	if not (tip and tip.HookScript) or M.dressed[key] then
		return false
	end
	M.dressed[key] = tip
	tip:HookScript("OnShow", function(self)
		local ok, err = pcall(dressOther, self)
		if not ok then
			BT.Err(("tips.dress %s: %s"):format(tostring(key), tostring(err)))
		end
	end)
	return true
end

-- one frame of the walk: 1 if it was a tooltip nobody had hooked yet
local function sweepOne(f)
	if f ~= GameTooltip and f.GetObjectType then
		local okType, kind = pcall(f.GetObjectType, f)
		if okType and kind == "GameTooltip" then
			local name = (f.GetName and f:GetName()) or f
			if hook(f, name) then
				return 1
			end
		end
	end
	return 0
end

-- a walk of every frame in the game, so it is bounded: a client that never
-- returns nil must not take the session with it
local SWEEP_MAX = 20000

function M.SweepTooltips()
	if type(_G.EnumerateFrames) ~= "function" then
		return 0
	end
	local found, f, guard = 0, nil, 0
	repeat
		local ok, nxt = pcall(_G.EnumerateFrames, f)
		if not ok then
			break
		end
		f = nxt
		guard = guard + 1
		if f then
			found = found + sweepOne(f)
		end
	until not f or guard > SWEEP_MAX
	return found
end

-- A FEW HUNDRED FRAMES AT A TIME (Josh 2026-09-24, /bt cpu: the half-minute
-- sweep was one 16 ms frame, landing in the middle of a hover). The same
-- walk, a slice a frame until it is done; nothing waits on its answer. The
-- client never throws a frame away, so where the walk had got to is still
-- there the frame after.
M.SWEEP_SLICE = 400
local slicer

function M.SweepSoon()
	if type(_G.EnumerateFrames) ~= "function" then
		return false
	end
	if not CreateFrame then
		M.SweepTooltips()
		return true
	end
	slicer = slicer or CreateFrame("Frame")
	if slicer.walking then
		return false
	end
	slicer.walking = true
	local f, guard = nil, 0
	local function done(self)
		self:SetScript("OnUpdate", nil)
		self.walking = false
	end
	slicer:SetScript("OnUpdate", function(self)
		for _ = 1, M.SWEEP_SLICE do
			local ok, nxt = pcall(_G.EnumerateFrames, f)
			guard = guard + 1
			if not (ok and nxt) or guard > SWEEP_MAX then
				done(self)
				return
			end
			f = nxt
			sweepOne(f)
		end
	end)
	return true
end
M.Slicer = function() return slicer end

-- Some of these the client builds the first time they are needed, so this is
-- worth another go now and then rather than only at load.
--
-- NOW AND THEN IS NOT EVERY TOOLTIP (Josh 2026-09-22). The named ones are a
-- handful of lookups; the sweep walks every frame in the UI, and it was run
-- from GameTooltip's OnShow - dozens of times a second across a bag. With
-- `cheap` it sweeps at most once every half minute, spread over frames.
--
-- A SLICE A FRAME AFTER A LOADING SCREEN TOO (Josh 2026-09-30, review). The
-- module comes on again with every loading screen, and a panel loaded the
-- first time it opens sets off the watcher below: each walked every frame in
-- the game in one go, a hitch half a second after the screen came up or the
-- auction house opened. With `sliced` the same walk is spread over frames.
-- Only the walk at load, before anything is on screen, is done at once.
local lastSweep = 0
function M.HookOthers(cheap, sliced)
	for _, name in ipairs(OTHER_TOOLTIPS) do
		hook(_G[name], name)
	end
	local now = U.Now()
	if not cheap then
		lastSweep = now
		if sliced then
			M.SweepSoon()
		else
			M.SweepTooltips()
		end
	elseif now - lastSweep >= 30 then
		lastSweep = now
		M.SweepSoon()
	end
	return M.dressed
end

M.HookOthers()

-- AND AGAIN WHEN THERE IS MORE UI THAN THERE WAS (Josh 2026-09-21). The guild
-- panel, the collections journal and the encounter journal are all loaded the
-- first time you open them, and their tooltips do not exist until then.
if CreateFrame then
	M.watcher = CreateFrame("Frame")
	for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD" }) do
		pcall(M.watcher.RegisterEvent, M.watcher, event)
	end
	-- ONE SWEEP FOR A BURST (Josh 2026-09-23, audit): addons load one after
	-- another at login, dozens of ADDON_LOADEDs, and each one walked every
	-- frame in the game. Half a second after the last, once.
	local queued = false
	M.watcher:SetScript("OnEvent", function()
		if not BT.Enabled("tooltips") or queued then
			return
		end
		if C_Timer and C_Timer.After then
			queued = true
			C_Timer.After(0.5, function()
				queued = false
				if BT.Enabled("tooltips") then
					M.HookOthers(false, true)
				end
			end)
		else
			M.HookOthers(false, true)
		end
	end)
end

-- CLEARED, NOT SHOWN (Josh 2026-09-21). Moving the cursor from a mob to a
-- quest item lying in the snow does not HIDE the tooltip - it is written again
-- in place - so OnShow never fires and the leftovers survive. The client
-- clears the tooltip before it writes anything new, whatever the new thing is,
-- and that is the moment the last one's styling stops being true.
--
-- Everything is taken off here; Compose and ComposeItem put back whatever the
-- new thing needs a moment later. Not for a rebuild's own clear (M.ClearLines).
if GameTooltip and GameTooltip.HookScript then
	GameTooltip:HookScript("OnTooltipCleared", function(tip)
		if not M.clearing then
			tip.beebsSpellCard = nil
		end
		if BT.Enabled("tooltips") and not M.clearing then
			-- an error here comes out of whatever was writing the tooltip
			local ok, err = pcall(M.DressPlain, tip)
			if not ok then
				BT.Err("tooltips.cleared: " .. tostring(err))
			end
		end
	end)
end

-- THE CHAT LINK'S WINDOW IS WRITTEN AGAIN IN PLACE TOO (2026-10-17, audit).
-- Click a quest link while an item's card is open in it, and the quest came
-- up held to the card's width with the item's quality down its left: the
-- window stays open, so it never shows itself again (dressOther). Its clear
-- lets the width go and takes the spine off; a card written on it next puts
-- both back.
function M.RefCleared(tip)
	if tip.SetMinimumWidth then
		pcall(tip.SetMinimumWidth, tip, 0)
	end
	local s = skins[tip]
	if s and s.accent then
		s.accent:Hide()
		M.LeftBar(s)
	end
end
if _G.ItemRefTooltip and _G.ItemRefTooltip.HookScript then
	_G.ItemRefTooltip:HookScript("OnTooltipCleared", function(tip)
		if BT.Enabled("tooltips") and not M.clearing then
			local ok, err = pcall(M.RefCleared, tip)
			if not ok then
				BT.Err("tooltips.refcleared: " .. tostring(err))
			end
		end
	end)
end

if GameTooltip and GameTooltip.HookScript then
	local function shown(tip)
		-- THE BAND BELONGS TO A UNIT, AND ONLY WHILE IT IS ON SCREEN
		-- (Josh 2026-09-20). It was taken off when the tooltip HID, which
		-- is not the same thing: go from a mob straight to an item in your
		-- bag and the tooltip never hides, it is just written again - so
		-- the mob's nameplate stayed behind the item's name, sized for the
		-- mob's. That is the band "not expanding to fit the header": it
		-- was never that header's band.
		--
		-- Anything that is not a unit loses it here, and Compose puts it
		-- back for whoever is.
		local unit = nil
		if TooltipUtil and TooltipUtil.GetDisplayedUnit then
			local ok, _, u = pcall(TooltipUtil.GetDisplayedUnit, tip)
			unit = ok and u or nil
		elseif tip.GetUnit then
			local ok, _, u = pcall(tip.GetUnit, tip)
			unit = ok and u or nil
		end
		-- a secret unit (inside an instance) cannot be asked about: it is
		-- drawn as the game gives it, plainly dressed (T.Fill)
		-- (a player under the mouse is drawn as "mouseover": T.Stand)
		-- (and a unit's tooltip that names no unit)
		if unit == nil or (issecretvalue and issecretvalue(unit)) then
			unit = BT.UnitTip and BT.UnitTip.Stand and BT.UnitTip.Stand(tip, unit) or nil
		end
		-- (not while one of ours is showing it: Compose and ComposeItem
		-- have just dressed it, and a plain pass took an item's spine off)
		if not M.composing and not (unit and UnitExists and UnitExists(unit)) then
			M.DressPlain(tip)
		end
		M.Dress(tip)
	end
	-- the late-built tooltips, looked for a frame later rather than in the
	-- middle of this one being shown
	-- ONE LOOK A FRAME (2026-11-11, audit): the tooltip is shown several
	-- times while one card is written, and across a bag dozens of times a
	-- second, and each show set a timer of its own for the same look
	local lateQueued = false
	local function late()
		lateQueued = false
		M.HookOthers(true)
	end
	GameTooltip:HookScript("OnShow", function(tip)
		if BT.Enabled("tooltips") then
			-- the minimap's, under Questie's own: hidden before it is drawn
			local okBlip, hid = pcall(M.BlipUnderQuestie, tip)
			if okBlip and hid then
				return
			end
			local ok, err = pcall(shown, tip)
			if not ok then
				BT.Err("tooltips.shown: " .. tostring(err))
			end
			if C_Timer and C_Timer.After then
				if not lateQueued then
					lateQueued = true
					C_Timer.After(0, late)
				end
			else
				late()
			end
		end
	end)
end
-- THE EDGE BELONGS TO THE UNIT, NOT THE TOOLTIP (Josh 2026-09-19). GameTooltip
-- is one frame the whole client shares: hover an elite, then a quest pin on
-- the map, and the pin's tooltip came up wearing the elite's gold border,
-- because the edge was remembered on the skin and nothing ever took it off.
-- It goes when the tooltip does; a unit puts it back on the way in.
-- OFF STAYS OFF (Josh 2026-09-30, review). Painting the plain edge back
-- shows our fill and rim, so with the module switched off every hover put
-- them back under the client's own border. What the unit asked for is still
-- forgotten; only the painting waits for the module to be on.
function M.UnitTooltipHidden()
	local s = skins[GameTooltip]
	-- (a rebuild's own clear is not the tooltip going: M.ClearLines)
	if s and not M.clearing then
		s.accent:Hide()
		if s.crest then
			s.crest:Hide()
		end
		s.wantEdge = nil
		s.wantTop = nil
		s.extraBottom = nil
		s.ours = nil
		if BT.Enabled("tooltips") then
			applyEdge(GameTooltip, s)
		end
	end
end
BT.OnUnitTooltipHide(M.UnitTooltipHidden)

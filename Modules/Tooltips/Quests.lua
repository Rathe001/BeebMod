-- Tooltips: what an enemy's tooltip says about your quests and your kills.
-- The quest log read once, the objectives an enemy counts for (M.QuestRows,
-- M.QuestBand), Questie's lines, the quest items it drops (M.Drops,
-- M.WithItemQuests) and the kills row (M.KillsRow).
--
-- The second of the module's seven files (see M.shared in Tooltips.lua).
local _, BT = ...
local CreateFrame = BT.Cpu.For("Modules/Tooltips/Quests.lua")

local U = BT.Util
local M = BT.GetModule("tooltips")

-- the locals of the files before this one (M.shared, Tooltips.lua)
local S = M.shared
local lineOf, sizeLine, plainText, plainYes, NOT_A_QUEST = S.lineOf, S.sizeLine, S.plainText, S.plainYes, S.NOT_A_QUEST
local QUEST_TITLE, QUEST_DONE = S.QUEST_TITLE, S.QUEST_DONE

-- THE LOG READ ONCE (2026-10-17, audit): every quest's title, kept until the
-- log changes. A unit's tooltip is written again several times a second
-- while you point at it, and each time it walked the whole quest log.
local questTitles = nil
-- and the item objectives still open, the same way (M.WithItemQuests)
local itemObjectives = nil
function M.ForgetQuests()
	questTitles = nil
	itemObjectives = nil
end
if CreateFrame then
	M.questWatch = CreateFrame("Frame")
	pcall(M.questWatch.RegisterEvent, M.questWatch, "QUEST_LOG_UPDATE")
	M.questWatch:SetScript("OnEvent", M.ForgetQuests)
end

-- a value the client handed over, where it may be read
local function known(v)
	if v == nil or (issecretvalue and issecretvalue(v)) then
		return nil
	end
	return v
end

-- an objective's words, its count and whether it is done; `done` is the
-- client's own word where it gave one
local function objective(trimmed, done)
	-- with or without the client's leading dash
	local body = trimmed:match("^%-%s*(.+)$") or trimmed
	local words, have, need = BT.Quests.SplitObjective(body)
	if done == nil then
		done = (have and need and have >= need) or false
	end
	return { text = words, have = have, need = need, done = done }
end

-- WHOSE NAME A LINE IS: "mine", "theirs", or nil where it is nobody's in your
-- group. The game hands a two-part name back whole in one place and as its
-- first word in another, so a line is somebody's when it is their name or
-- begins with it and a space. A name that is nobody's is read as yours: an
-- objective shown twice is better than yours left out.
local function sameName(line, name)
	return type(name) == "string" and name ~= ""
		and (line == name or line:sub(1, #name + 1) == name .. " " or name:sub(1, #line + 1) == line .. " ")
end
function M.NameOwner(line, me, others)
	if type(line) ~= "string" or line == "" then
		return nil
	end
	if sameName(line, me) then
		return "mine"
	end
	for name in pairs(others or {}) do
		if sameName(line, name) then
			return "theirs"
		end
	end
	return nil
end

-- ONLY YOURS (Josh 2026-11-10: "in dungeons it is used for every group
-- member's quest objectives, which reads quite spammy"). In a group the
-- client writes, under a quest's name, your objectives and then each other
-- member's: their name on a line, their objectives under it. The data the
-- client draws the tooltip from says which line is which (TooltipDataLineType
-- QuestTitle, QuestPlayer, QuestObjective), so the rows are read from it
-- where it has them. A member's name and objectives are used up, so they
-- don't come back as small print. Returns nil where the data has no quest
-- lines; then the words are read instead (questBlock).
function M.TypedQuests(data)
	local lines = type(data) == "table" and type(data.lines) == "table" and data.lines or nil
	local LT = (Enum and Enum.TooltipDataLineType) or {}
	if not (lines and LT.QuestTitle and LT.QuestObjective) then
		return nil
	end
	local any = false
	for _, line in ipairs(lines) do
		local kind = type(line) == "table" and known(line.type) or nil
		if kind ~= nil and (kind == LT.QuestTitle or kind == LT.QuestObjective) then
			any = true
			break
		end
	end
	if not any then
		return nil
	end
	-- YOUR OWN NAME IS A NAME TOO (Josh 2026-11-27, Rog'mar Poacher in a group
	-- of two: "Quest is not showing on the tooltip for these guys"). In a
	-- group the client writes your name over your objectives as it writes a
	-- member's over theirs, and every name was taken for somebody else's, so
	-- your own objectives were dropped. A name line is yours when it is your
	-- name. The name is read above the quest's name or under it: a quest's
	-- name that follows a name line keeps that line's owner.
	local me = UnitName and known(UnitName("player")) or nil
	local others = M.GroupNames()
	local out, used, mine, named, titled = nil, {}, true, false, {}
	for _, line in ipairs(lines) do
		local kind = type(line) == "table" and known(line.type) or nil
		local text = type(line) == "table" and known(line.leftText) or nil
		local trimmed = type(text) == "string" and text:match("^%s*(.-)%s*$") or nil
		if trimmed == "" then
			trimmed = nil
		end
		if kind == nil then
			-- nothing to go by
		elseif kind == LT.QuestTitle then
			if not named then
				mine = true
			end
			named = false
			if trimmed then
				used[trimmed] = true
				if not titled[trimmed] then
					titled[trimmed] = true
					out = out or {}
					out[#out + 1] = { text = trimmed, title = true }
				end
			end
		elseif LT.QuestPlayer and kind == LT.QuestPlayer then
			mine = M.NameOwner(trimmed, me, others) ~= "theirs"
			named = true
			if trimmed then
				used[trimmed] = true
			end
		elseif kind == LT.QuestObjective and trimmed then
			named = false
			used[trimmed] = true
			if mine then
				local done = known(line.completed)
				out = out or {}
				out[#out + 1] = objective(trimmed, type(done) == "boolean" and (done or nil) or nil)
			end
		end
	end
	return out, used
end

-- the others in your group, by name: whose objectives are not yours
function M.GroupNames()
	local names = {}
	local n = GetNumGroupMembers and known(GetNumGroupMembers()) or 0
	if type(n) ~= "number" or n <= 0 or not UnitName then
		return names
	end
	local me = known(UnitName("player"))
	local raid = IsInRaid and IsInRaid()
	for i = 1, raid and 40 or 4 do
		local unit = (raid and "raid" or "party") .. i
		local name = (not UnitExists or UnitExists(unit)) and known(UnitName(unit)) or nil
		if type(name) == "string" and name ~= "" and name ~= me then
			names[name] = true
		end
	end
	return names
end

-- Returns the block, and the set of raw lines it used up so the sweep above
-- does not carry them over a second time. `spoken` is what the tooltip says
-- for the unit itself (M.Identity).
--
-- NOT THE NPC'S OWN TITLE (Josh 2026-11-10, Protector Dorana: her "Level
-- 30", "Stormwind" and "PvP" were quest rows). Her title line reads "The
-- People's Militia", which is also the name of a Westfall quest in the log,
-- so every line under it was read as an objective. A line the tooltip already
-- says for the unit never begins a quest.
local function questBlock(tip, spoken)
	local used = {}
	if not (tip.NumLines and BT.Quests and BT.Quests.Watched) then
		return nil, used
	end
	-- kept for the Testing page's Record button (M.Seen)
	if M.Seen and BT.UnitTip and BT.UnitTip.data then
		pcall(M.Seen, "unit", BT.UnitTip.data)
	end
	local typed, typedUsed = M.TypedQuests(BT.UnitTip and BT.UnitTip.data)
	if typedUsed then
		return typed, typedUsed
	end
	-- every quest in the log, not only the followed ones: a mob can count
	-- towards one you are not tracking, and the client still says so
	if not questTitles then
		local ok, all = pcall(BT.Quests.All)
		if not (ok and all) then
			return nil, used
		end
		questTitles = {}
		for _, title in ipairs(all) do
			questTitles[title] = true
		end
	end
	local titles = questTitles
	if not next(titles) then
		return nil, used
	end
	local others = M.GroupNames()
	-- your own name, which the client writes over your objectives in a group
	local me = next(others) and UnitName and known(UnitName("player")) or nil
	-- inBlock: false, "mine", or "theirs" under a group member's name
	-- named: whose name the line before was, where it was one
	local out, inBlock, named, titled = nil, false, nil, {}
	for i = 2, BT.Pill.Number(tip:NumLines(), 0) do
		local fs = lineOf(tip, i)
		local text = fs and fs.GetText and fs:GetText()
		-- a line the client keeps secret is read as no line
		if issecretvalue and issecretvalue(text) then
			text = nil
		end
		-- THE THREAT LINE ENDS IT TOO (Josh 2026-11-07: "Threat is showing in
		-- the quest highlight"). In a fight the client writes "100% Threat"
		-- under the quest lines, and it was read as one more objective. No
		-- objective begins with a percentage.
		local chrome = type(text) == "string" and text:match("^%s*%d+%%") ~= nil
		if type(text) == "string" and not chrome then
			for _, needle in ipairs(NOT_A_QUEST) do
				if text:find(needle, 1, true) then
					chrome = true
					break
				end
			end
		end
		if chrome or text == "" then
			inBlock = false
		elseif type(text) == "string" then
			local trimmed = text:match("^%s*(.-)%s*$")
			if spoken and spoken[trimmed] then
				inBlock = false
				named = nil
			elseif titles[trimmed] then
				used[trimmed] = true
				if not titled[trimmed] then
					titled[trimmed] = true
					out = out or {}
					out[#out + 1] = { text = trimmed, title = true }
				end
				inBlock = named or "mine"
				named = nil
			elseif me and M.NameOwner(trimmed, me, others) == "mine" then
				used[trimmed] = true
				named = "mine"
				inBlock = inBlock and "mine"
			elseif next(others) and M.NameOwner(trimmed, nil, others) == "theirs" then
				used[trimmed] = true
				named = "theirs"
				inBlock = inBlock and "theirs"
			elseif inBlock then
				named = nil
				used[trimmed] = true
				if inBlock == "mine" then
					out[#out + 1] = objective(trimmed)
				end
			end
		end
	end
	return out, used
end
M.QuestBlock = questBlock

-- THE BAND IS A LINE (Josh 2026-09-19). Measured, finally, rather than
-- reasoned about: the padding was ours all along (r4 b2 l4 t2) and the tooltip
-- simply had a fifth line on it reading " " at ten point. The client reserves
-- room for its health bar by adding a BLANK LINE, and it puts that line back
-- when the tooltip lays itself out - which our own Show() at the end of the
-- rebuild asks it to do.
--
-- Shrinking it is safe in a way that shrinking the "Press F6" line was not:
-- that line has words in it, so when the client rewrote it the words came back
-- in a one-point font. This one is a space. Rewritten or not, a space at one
-- point looks the same as no line at all.
local function squeezeBlankTail(tip)
	if not tip.NumLines then
		return 0
	end
	local ok, n = pcall(tip.NumLines, tip)
	n = ok and BT.Pill.Number(n, 0) or 0
	local squeezed = 0
	for i = n, 2, -1 do
		local fs = lineOf(tip, i)
		local text = fs and fs.GetText and fs:GetText()
		if type(text) == "string" and text:match("^%s*$") then
			sizeLine(tip, i, 1)
			squeezed = squeezed + 1
		else
			break
		end
	end
	return squeezed
end
M.SqueezeBlankTail = squeezeBlankTail

-- THE QUESTS IT COUNTS FOR, AS ROWS (Josh 2026-10-17, the tooltip canvas):
-- each objective led by a mark, its count on the right, green once it is
-- done. The quest's own name only when there is more than one quest to tell
-- apart, with its objectives under it.
-- A BOX, TICKED WHEN DONE (Josh 2026-11-10: the "!" "makes it look like the
-- NPC has a quest"; he chose the box). An objective is an empty box in gold,
-- and a ticked box in green once done. A quest's name has no mark: a box
-- before it would read as one more thing to do.
-- THE NAME AT THE EDGE, ITS OBJECTIVES UNDER IT (Josh 2026-11-10: "Maybe the
-- quest name should be left aligned, and the objectives should be indented
-- under them? Also quest name should be slightly larger or a different
-- color"). With two quests or more, a name starts at the rows' left edge, a
-- size up from its objectives, in gold; its objectives are set in by
-- M.QUEST_INDENT, white. One quest has no name, so its objectives are not set
-- in.
-- (12, from 13, and the objectives 11, from 12: Josh 2026-11-18, of three
-- players' rows under one quest, "Can you reduce quest text size a bit?")
-- (11 and 10: Josh 2026-11-21, "can we further reduce the quest text size in
-- tooltips? It is still pushing the tooltips too wide")
M.QUEST_TITLE_SIZE = 11
M.QUEST_INDENT = 8
--
-- LARGER, ON A BAND OF GOLD (Josh 2026-11-07: "Are we able to highlight or
-- make larger the quest part of tooltips? It still blends in a bit too
-- much... that is the primary thing I am looking for on these"). The rows
-- are a size and a half up from the others, and a faint gold band lies
-- behind them from the tooltip's left to its right.
M.QUEST_SIZE = 10
M.BAND_INK = { 1.00, 0.82, 0.25, 0.10 }
-- how far the band reaches left of the words and in from the right edge
M.BAND_LEFT, M.BAND_RIGHT = 4, 2

-- A BAND A LINE, TILED. A texture can't take its top from one line and its
-- right from the tooltip, so each line has its own: its left from the line,
-- its right from the tooltip, as the kills rule is laid. The client leaves
-- 2 pixels between lines; each band covers its line and 1 above and below,
-- so they meet. The first and the last reach 2 further, for air.
function M.QuestBand(tip, lines)
	local pool = tip and tip.beebsQuestBands
	if pool then
		for _, b in ipairs(pool) do
			b:Hide()
		end
	end
	if not (tip and tip.CreateTexture and lines and #lines > 0) then
		return 0
	end
	if not pool then
		pool = {}
		tip.beebsQuestBands = pool
	end
	local shown = 0
	for n, i in ipairs(lines) do
		local fs = BT.UnitTip.LineOf(tip, i)
		if fs then
			local b = pool[n]
			if not b then
				local ok, made = pcall(tip.CreateTexture, tip, nil, "BACKGROUND", nil, 3)
				if not (ok and type(made) == "table" and made.SetColorTexture) then
					return shown
				end
				b = made
				pool[n] = b
			end
			local c = M.BAND_INK
			b:SetColorTexture(c[1], c[2], c[3], c[4])
			local okH, h = pcall(fs.GetHeight, fs)
			-- a line's height is secret when its text is (taint log, 2026-11-07)
			h = okH and BT.Pill.Number(h, 0) or 0
			h = h > 0 and h or M.QUEST_SIZE
			local above = n == 1 and 3 or 1
			local below = n == #lines and 3 or 1
			b:ClearAllPoints()
			b:SetPoint("LEFT", fs, "LEFT", -M.BAND_LEFT, (above - below) / 2)
			b:SetPoint("RIGHT", tip, "RIGHT", -M.BAND_RIGHT, 0)
			b:SetHeight(h + above + below)
			b:Show()
			shown = shown + 1
		end
	end
	return shown
end

-- QUESTIE'S ROWS, NOT BOTH (Josh 2026-11-21, a Bloodscalp Scout with each
-- quest twice: "Any way we can hide the beebmod quest stuff in tooltips if
-- questie is running? I dont want duplicates"). Questie writes a unit's
-- quests on its tooltip after BeebMod has, so each was there twice. While
-- Questie is loaded and its own tooltips are on, BeebMod leaves the quests to
-- it. With Questie's tooltips switched off in its options, BeebMod's rows
-- are back.
--
-- ONLY WHERE QUESTIE HAS SOMETHING TO WRITE (Josh 2026-11-27, a Rog'mar
-- Poacher in Riverglades with "Hunting the Hunters" in the log: "Quest is not
-- showing on the tooltip for these guys"). Questie's lists don't have the
-- zones new to WoW: Forever, so it wrote nothing there, and BeebMod had left
-- the quests to it. Given a unit, Questie is asked what it has for that
-- creature, the way its own tooltip asks. Nothing: the rows are BeebMod's.
-- Where it can't be asked, it is taken to write them, as before.
function M.QuestieWrites(unit)
	local q = rawget(_G, "Questie")
	if type(q) ~= "table" then
		return false
	end
	local profile = type(q.db) == "table" and q.db.profile or nil
	if type(profile) == "table" and profile.enableTooltips == false then
		return false
	end
	local has = unit and M.QuestieHas(unit)
	if has == false then
		return false
	end
	return true
end

-- whether Questie has lines for this creature: true, false, or nil where it
-- can't be asked
function M.QuestieHas(unit)
	local loader = rawget(_G, "QuestieLoader")
	if not (type(loader) == "table" and type(loader.ImportModule) == "function" and UnitGUID) then
		return nil
	end
	local okGuid, guid = pcall(UnitGUID, unit)
	if not okGuid or guid == nil or (issecretvalue and issecretvalue(guid)) or type(guid) ~= "string" then
		return nil
	end
	local kind, id = guid:match("^(%a+)%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)")
	if not (id and (kind == "Creature" or kind == "Vehicle")) then
		return nil
	end
	local okMod, tips = pcall(loader.ImportModule, loader, "QuestieTooltips")
	if not (okMod and type(tips) == "table" and type(tips.GetTooltip) == "function") then
		return nil
	end
	local ok, lines = pcall(tips.GetTooltip, "m_" .. id)
	if not ok then
		return nil
	end
	return type(lines) == "table" and next(lines) ~= nil
end

-- A LONG OBJECTIVE TAKES MORE LINES (Josh 2026-12-03, a Rift Spawn whose one
-- objective, "Use Cantation of Manifestation to reveal Rift Spawn. Use Chest
-- of Containment Coffers on stunned Rift Spawn", made the tooltip twice the
-- width of the bags: "This tooltip is huge. Can we wrap the quest text?").
-- Broken between words at M.QUEST_WRAP (T.Lines), each line after the first
-- under the first one's words. Words kept secret cannot be measured or cut,
-- and go on one line as they did.
M.QUEST_WRAP = 230
function M.QuestLines(text, size)
	local T = BT.UnitTip
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) or not (T.Lines and T.Measure) then
		return { text }
	end
	local ok, lines = pcall(T.Lines, text, size, M.QUEST_WRAP)
	if ok and type(lines) == "table" and #lines > 0 then
		return lines
	end
	return { text }
end

function M.QuestRows(tip, quests)
	local T = BT.UnitTip
	local lines = {}
	local titles = 0
	for _, q in ipairs(quests or {}) do
		if q.title then
			titles = titles + 1
		end
	end
	local n = 0
	for _, q in ipairs(quests or {}) do
		if q.title then
			if titles > 1 then
				for _, words in ipairs(M.QuestLines(q.text, M.QUEST_TITLE_SIZE)) do
					lines[#lines + 1] = T.Row(tip, "none", QUEST_TITLE, words, QUEST_TITLE,
						nil, nil, nil, M.QUEST_TITLE_SIZE)
				end
				n = n + 1
			end
		else
			local count = (q.have and q.need) and ("%d/%d"):format(q.have, q.need) or nil
			local mark, tint = "quest", QUEST_TITLE
			if q.done then
				mark, tint = "questdone", QUEST_DONE
			end
			-- (the count on the first line; a later line has the room of a
			-- box with nothing in it, so its words start under the first's)
			for at, words in ipairs(M.QuestLines(q.text, M.QUEST_SIZE)) do
				lines[#lines + 1] = T.Row(tip, at == 1 and mark or "blank", tint, words, T.INK, at == 1 and count or nil,
					q.done and QUEST_DONE or QUEST_TITLE, nil, M.QUEST_SIZE, titles > 1 and M.QUEST_INDENT or nil)
			end
			n = n + 1
		end
	end
	M.QuestBand(tip, lines)
	return n
end

-- ITEMS A QUEST ASKS FOR THAT THE CLIENT DOES NOT TIE TO AN ENEMY (Josh
-- 2026-11-04: "Small spider leg should be showing as a quest item on this
-- spider's tooltip"). The client writes a quest line on a tooltip only for a
-- quest-only item; a reagent a quest wants, like Small Spider Leg, has none.
-- Josh chose two ways to tell, either one enough: the item's name shares a
-- word with the enemy's name or family ("Small Spider Leg" on a Spider,
-- "Webwood Venom Sac" on a Webwood Lurker), or you have looted that item from
-- that enemy before. The first may now and then put a row on an enemy that
-- does not drop it. Only an enemy you can attack, and never a player.

-- an NPC's number from its GUID ("Creature-0-…-<npc>-…")
local function npcOf(guid)
	if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then
		return nil
	end
	local kind, npc = guid:match("^(%a+)%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)")
	if kind ~= "Creature" and kind ~= "Vehicle" then
		return nil
	end
	return tonumber(npc)
end
M.NpcOf = npcOf

-- ONLY WHERE IT IS KNOWN TO DROP (Josh 2026-12-08, an Aged Kodo with a "Kodo
-- Bone 0/10" row, where the bones lie on the ground to be picked up: "we
-- only show the quest tooltip line if we're sure it drops"). An item
-- objective used to be matched to an enemy by a word of its name ("kodo")
-- or of its family ("raptor", "crab"), which was a guess and was wrong for
-- the crabs on 2026-11-09, the raptors on 2026-11-17 and the kodos. The
-- guess is gone, with the count of corpses that held nothing which was
-- there to correct it. A row is written for an enemy when:
--   the client writes the quest on its tooltip itself;
--   the database lists the enemy for the item (M.KnownDrops); or
--   you have looted the item from that enemy (M.Drops).
-- Do not bring the match by name back.
-- WHO DROPS IT, FROM THE DATABASE (Josh 2026-11-09: "This quest is showing
-- all crabs dropping the quest item in the tooltip"). The word "crab" in
-- Fine Crab Chunks matched every crab. QuestDropData.lua lists the enemies
-- that drop each Classic quest item (scripts/make-quest-drops.py): Reef
-- Crawlers and Encrusted Tide Crawlers. For an item it lists, only those
-- enemies get the row, plus any you have looted it from yourself. An item
-- it doesn't list, such as one from a quest new to Forever, has a row only
-- where you have looted it. The lists become sets the first time each is
-- asked for.
local knownSets = {}
function M.KnownDrops(name)
	if type(name) ~= "string" or not BT.QuestDrops then
		return nil
	end
	local key = name:lower()
	local set = knownSets[key]
	if set == nil then
		local list = BT.QuestDrops[key]
		set = false
		if list then
			set = {}
			for _, id in ipairs(list) do
				set[id] = true
			end
		end
		knownSets[key] = set
	end
	return set or nil
end

-- what you have looted that a quest wanted, by enemy: { [npc] = { [item] = true } }
-- for the account, since every character's spiders drop the same legs
function M.Drops()
	local s = BT.settings
	if not s then
		return nil
	end
	if type(s.questDrops) ~= "table" then
		s.questDrops = {}
	end
	-- (the corpses counted against a guess, kept until 2026-12-08)
	s.questMisses = nil
	return s.questDrops
end

-- the loot window open: each item a quest still wants, under every enemy it
-- came from. Nothing else is kept.
function M.LearnDrops()
	if not (type(GetNumLootItems) == "function" and type(GetLootSlotInfo) == "function"
		and type(GetLootSourceInfo) == "function" and BT.Quests and BT.Quests.ItemObjectives) then
		return 0
	end
	local ok, objectives = pcall(BT.Quests.ItemObjectives)
	if not (ok and objectives) then
		return 0
	end
	local wanted = {}
	for _, o in ipairs(objectives) do
		wanted[o.text] = true
	end
	if #objectives == 0 then
		return 0
	end
	local drops = M.Drops()
	if not drops then
		return 0
	end
	local n = 0
	local okN, count = pcall(GetNumLootItems)
	for slot = 1, (okN and tonumber(count)) or 0 do
		local okI, _, name = pcall(GetLootSlotInfo, slot)
		local plain = okI and type(name) == "string" and not (issecretvalue and issecretvalue(name))
		local r = { pcall(GetLootSourceInfo, slot) }
		-- guid, quantity, guid, quantity, ...
		for i = 2, #r, 2 do
			local guid = r[1] and r[i] or nil
			local npc = guid and npcOf(guid)
			if npc and not (issecretvalue and issecretvalue(guid)) and plain and wanted[name] then
				drops[npc] = drops[npc] or {}
				if not drops[npc][name] then
					drops[npc][name] = true
					n = n + 1
				end
			end
		end
	end
	return n
end
if CreateFrame then
	M.lootWatch = CreateFrame("Frame")
	pcall(M.lootWatch.RegisterEvent, M.lootWatch, "LOOT_READY")
	M.lootWatch:SetScript("OnEvent", function()
		if BT.Enabled("tooltips") then
			M.LearnDrops()
		end
	end)
end

-- `quests` as questBlock gave it (or nil), with the item objectives this
-- enemy counts towards that the client left out, each under its quest's name
function M.WithItemQuests(unit, quests)
	if not (BT.Quests and BT.Quests.ItemObjectives) then
		return quests
	end
	if plainYes(UnitIsPlayer, unit) or not plainYes(UnitCanAttack, "player", unit) then
		return quests
	end
	if not itemObjectives then
		local ok, list = pcall(BT.Quests.ItemObjectives)
		itemObjectives = ok and list or {}
	end
	if #itemObjectives == 0 then
		return quests
	end
	local said = {}
	for _, q in ipairs(quests or {}) do
		if not q.title then
			said[q.text] = true
		end
	end
	local npc = npcOf(plainText(UnitGUID, unit))
	local learnt = npc and M.Drops() and M.Drops()[npc] or nil
	for _, o in ipairs(itemObjectives) do
		local match = learnt and learnt[o.text]
		if not match and npc then
			local known = M.KnownDrops(o.text)
			match = known and known[npc] or false
		end
		if match and not said[o.text] then
			said[o.text] = true
			quests = quests or {}
			local row = { text = o.text, have = o.have, need = o.need, done = false }
			-- under its quest's name when the client already wrote that quest
			local at = nil
			for i, q in ipairs(quests) do
				if q.title and q.text == o.title then
					at = i
				end
			end
			if at then
				local j = at + 1
				while quests[j] and not quests[j].title do
					j = j + 1
				end
				table.insert(quests, j, row)
			else
				quests[#quests + 1] = { text = o.title, title = true }
				quests[#quests + 1] = row
			end
		end
	end
	return quests
end

-- YOUR KILLS OF IT (Josh 2026-10-17, the tooltip canvas): how many of this
-- enemy the Expedition has from this character, and how far it is to its next
-- mastery, in that mastery's metal. Only for something you can attack, and
-- only while the Expedition is on.
-- QUIETER THAN THE QUESTS (Josh 2026-11-05: "The mastery is secondary
-- content, so I don't want to make users think they have to complete it").
-- The quest rows are in the tooltip's bright ink. This row is in grey, its
-- paw and its metal toned down by M.HUSH, and a row with no kills greyer still.
M.EXPEDITION = { 0.44, 0.64, 0.80 }
M.KILLS_INK = BT.TEXT.quiet
M.NO_KILLS = BT.TEXT.dim
M.HUSH = 0.7

-- AND SMALLER, SET APART (Josh 2026-11-05: "Maybe make the text slightly
-- smaller, and put some margin or a divider above it to separate it from the
-- quest text?"). A point smaller than the quest rows, and under quest rows a
-- short blank line with a faint rule across its middle. With no quest rows
-- above it, the gap under the tags already sets it apart.
M.KILLS_SIZE = 9.5
M.RULE_LINE = 7
M.RULE_INK = { 1, 1, 1, 0.10 }
M.RULE_INSET = 10
-- CENTRED BY EYE (Josh 2026-11-05: "can you vertically center it?"). The
-- middle of the blank line sat low: in his screenshot the quest's letters
-- ended at row 88, the rule was at 96 and the kills began at 101, so 7 rows
-- above it and 4 below. Lifted to the middle.
M.RULE_LIFT = 1.5
-- NEARER THE BOTTOM (Josh 2026-11-05: "Maybe move it closer to the bottom of
-- the tooltip"). Under "2 kills" there were 11 empty rows to the health line,
-- more than the gap above it. As the last line, its margin under it is this
-- much smaller. Its line is as tall as the paw, taller than its words, so the
-- words keep room under them.
M.KILLS_TUCK = 4

-- the faint rule across line `i` of `tip`, or put away for nil
function M.KillsRule(tip, i)
	local rule = tip and tip.beebsKillsRule
	if not i then
		if rule then
			rule:Hide()
		end
		return nil
	end
	local fs = BT.UnitTip.LineOf(tip, i)
	if not fs then
		return nil
	end
	if not rule then
		local ok, made = pcall(tip.CreateTexture, tip, nil, "ARTWORK")
		if not (ok and type(made) == "table" and made.SetColorTexture) then
			return nil
		end
		rule = made
		rule:SetColorTexture(M.RULE_INK[1], M.RULE_INK[2], M.RULE_INK[3], M.RULE_INK[4])
		tip.beebsKillsRule = rule
	end
	rule:ClearAllPoints()
	rule:SetPoint("LEFT", fs, "LEFT", 0, M.RULE_LIFT)
	rule:SetPoint("RIGHT", tip, "RIGHT", -M.RULE_INSET, 0)
	rule:SetHeight(1)
	rule:Show()
	return rule
end

-- `c` toned down toward the tooltip's dark: each part scaled by M.HUSH
function M.Hushed(c)
	if type(c) ~= "table" then
		return c
	end
	return { (c[1] or 1) * M.HUSH, (c[2] or 1) * M.HUSH, (c[3] or 1) * M.HUSH }
end
function M.KillsRow(tip, unit, apart)
	M.KillsRule(tip, nil)
	local J = BT.Expedition
	if not (J and J.GuidNpc and J.Store and BT.Enabled("expedition")) then
		return nil
	end
	if plainYes(UnitIsPlayer, unit) or not plainYes(UnitCanAttack, "player", unit) then
		return nil
	end
	local guid = nil
	if type(UnitGUID) == "function" then
		local ok, g = pcall(UnitGUID, unit)
		guid = (ok and not (issecretvalue and issecretvalue(g))) and g or nil
	end
	local npc = J.GuidNpc(guid)
	local s, c = J.Store(), npc and J.Mine()
	if not (npc and s and c and c.kills) then
		return nil
	end
	-- an enemy of a name the journal has is that page's (J.PageOf)
	local to = s.same and s.same[npc]
	if to and s.enemies[to] then
		npc = to
	end
	local have = c.kills[npc] or 0
	local _, reached, nextOne = J.Mastery(have, s.enemies[npc])
	local words
	if have == 0 then
		words = "No kills yet"
	elseif have == 1 then
		words = "1 kill"
	else
		words = ("%s kills"):format(U.Commas(have))
	end
	local right, rc = nil, nil
	if nextOne then
		right, rc = ("%s %d/%d"):format(nextOne.name, have, nextOne.n), nextOne.color
	elseif reached then
		right, rc = reached.name, reached.color
	end
	local feature = BT.Feature and BT.Feature("expedition")
	if apart then
		tip:AddLine(" ")
		local gap = BT.Pill.Number(tip:NumLines(), 1)
		BT.UnitTip.SizeLine(tip, gap, M.RULE_LINE)
		M.KillsRule(tip, gap)
	end
	local i = BT.UnitTip.Row(tip, "kills", M.Hushed(feature and feature.color or M.EXPEDITION), words,
		have == 0 and M.NO_KILLS or M.KILLS_INK, right, M.Hushed(rc))
	BT.UnitTip.SizeLine(tip, i, M.KILLS_SIZE, nil, "text")
	if right then
		BT.UnitTip.SizeLine(tip, i, M.KILLS_SIZE, "TextRight", "text")
	end
	return i
end

-- for the files after this one (M.shared, Tooltips.lua)
S.known, S.questBlock, S.squeezeBlankTail = known, questBlock, squeezeBlankTail

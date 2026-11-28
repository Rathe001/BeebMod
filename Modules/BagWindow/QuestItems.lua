-- Quest items no quest in your log uses (Josh 2026-11-28: "Is there a way to
-- somehow flag the quest items in my inventory that have no associated quest
-- in my log? I'm not sure which items are safe to delete").
--
-- The game does not say which quest an item is for. BeebMod goes by:
--
--   its own list        which quests each quest item is for, shipped with the
--                       addon (QuestItemData.lua, from the VMaNGOS database).
--                       NOT QUESTIE'S (Josh, the same day: "Any way we can do
--                       this without relying on questie? Most users won't
--                       have that installed")
--   the quest log       each quest's objectives ("Red Silk Bandana: 2/10"),
--                       the item it gives you to use, and its own words,
--                       where they name the item (a parcel to deliver is no
--                       objective)
--
-- NO OTHER ADDON IS ASKED (Josh, later that day: "Can we make sure we depend
-- on no other addons also?"). Questie's lists were read where it was running,
-- which gave its users one answer and everybody else another.
--
-- An item that starts a quest is never marked. An item on the list that no
-- quest in the log answers for wears the mark.
--
-- AN ITEM NOT ON THE LIST IS NEVER MARKED (Josh 2026-11-28: "If the items
-- are completely missing from the db, can we NOT add 'No quest'? I'd rather
-- we accidentally keep items than accidentally delete them"). It wore
-- "No quest?" before. The zones new to WoW: Forever are not on the list.
--
-- HOW SURE, AND WHAT THE TAG SAYS. An item on the list has its quests by
-- number, so the answer is sure, and the game says whether you have done
-- them:
--
--   "Quest done"   every quest it is for is finished
--   "No quest"     none of its quests is in your log, and one is not done
local _, BT = ...
local CreateFrame = BT.Cpu.For("Modules/BagWindow/QuestItems.lua")

local M = BT.GetModule("bagwindow")
local Q = {}
M.QuestItems = Q

Q.MARK = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
Q.MARK_SIZE = 16
Q.WASH = 0.45
Q.TAGS = { done = "Quest done", sure = "No quest" }

local function plain(v)
	if issecretvalue and issecretvalue(v) then
		return nil
	end
	return v
end

local function call(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
	if not ok then
		return nil
	end
	return plain(a), plain(b), plain(c), plain(d), plain(e), plain(f), plain(g), plain(h)
end

-- a name as it is compared: small letters, no colour codes
local function fold(text)
	if type(text) ~= "string" then
		return nil
	end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
	return text
end
Q.Fold = fold

-- ---------------------------------------------------------------------------
-- The quest log
-- ---------------------------------------------------------------------------

-- every quest in the log: { index, id, title }
function Q.Entries()
	local out = {}
	local log = rawget(_G, "C_QuestLog")
	local n = tonumber((call(log and log.GetNumQuestLogEntries))) or tonumber((call(rawget(_G, "GetNumQuestLogEntries")))) or 0
	local title = rawget(_G, "GetQuestLogTitle")
	for i = 1, n do
		local name, isHeader, id
		if type(title) == "function" then
			local t, _, _, header, _, _, _, questID = call(title, i)
			name, isHeader, id = t, header, questID
		end
		if name == nil and log and log.GetInfo then
			local info = call(log.GetInfo, i)
			if type(info) == "table" then
				name, isHeader, id = plain(info.title), plain(info.isHeader), plain(info.questID)
			end
		end
		if name and not isHeader then
			out[#out + 1] = { index = i, id = tonumber(id), title = name }
		end
	end
	return out
end

-- a quest's objective lines, as the game writes them
function Q.Objectives(entry)
	local out = {}
	local count, line = rawget(_G, "GetNumQuestLeaderBoards"), rawget(_G, "GetQuestLogLeaderBoard")
	if type(count) == "function" and type(line) == "function" then
		for j = 1, tonumber((call(count, entry.index))) or 0 do
			local text = call(line, j, entry.index)
			if type(text) == "string" and text ~= "" then
				out[#out + 1] = text
			end
		end
	end
	local log = rawget(_G, "C_QuestLog")
	if #out == 0 and entry.id and log and log.GetQuestObjectives then
		local list = call(log.GetQuestObjectives, entry.id)
		for _, o in ipairs(type(list) == "table" and list or {}) do
			local text = type(o) == "table" and plain(o.text) or nil
			if type(text) == "string" and text ~= "" then
				out[#out + 1] = text
			end
		end
	end
	return out
end

-- the item a quest gives you to use, by its number
function Q.SpecialItem(entry)
	local link = call(rawget(_G, "GetQuestLogSpecialItemInfo"), entry.index)
	if type(link) ~= "string" then
		return nil
	end
	return tonumber(link:match("item:(%d+)"))
end

-- A QUEST'S OWN WORDS, its story and what it asks ("Take the Sealed Parcel
-- to Gryan Stoutmantle"). The game gives them for the selected quest only,
-- so a quest not read yet is selected, read, and the selection put back, as
-- Expedition does for its journal (Expedition.lua, M.ReadQuests). Never while
-- the quest log is open, where it would jump about. A quest is read once.
Q.words = {}
Q.WORD_TRIES = 3
Q.wordTries = {}

local function logOpen()
	for _, name in ipairs({ "QuestLogFrame", "QuestLogDetailFrame", "QuestMapFrame", "WorldMapFrame" }) do
		local f = rawget(_G, name)
		if type(f) == "table" and f.IsShown and f:IsShown() then
			return true
		end
	end
	return false
end

function Q.ReadWords(entries)
	local text = rawget(_G, "GetQuestLogQuestText")
	local pick, picked = rawget(_G, "SelectQuestLogEntry"), rawget(_G, "GetQuestLogSelection")
	if type(text) ~= "function" or type(pick) ~= "function" or logOpen() then
		return 0
	end
	local was, moved, read = call(picked), false, 0
	for _, entry in ipairs(entries) do
		local id = entry.id
		if id and Q.words[id] == nil and (Q.wordTries[id] or 0) < Q.WORD_TRIES and pcall(pick, entry.index) then
			moved = true
			local story, asks = call(text, entry.index)
			local words = {}
			for _, part in ipairs({ story, asks }) do
				if type(part) == "string" and part ~= "" then
					words[#words + 1] = part
				end
			end
			if #words > 0 then
				Q.words[id] = table.concat(words, " ")
				read = read + 1
			else
				Q.wordTries[id] = (Q.wordTries[id] or 0) + 1
			end
		end
	end
	if moved and type(was) == "number" then
		pcall(pick, was)
	end
	return read
end

-- a quest's words: ours, or the ones Expedition kept
function Q.Story(id)
	if id and Q.words[id] then
		return Q.words[id]
	end
	local journal = BT.Expedition
	local store = type(journal) == "table" and type(journal.Store) == "function" and select(2, pcall(journal.Store)) or nil
	local kept = type(store) == "table" and type(store.quests) == "table" and id and store.quests[id] or nil
	return type(kept) == "table" and type(kept.text) == "string" and kept.text or nil
end

-- the quests an item is for, by BeebMod's own list, or nil for one not on it
function Q.QuestsOf(item)
	local list = type(BT.QuestItemQuests) == "table" and BT.QuestItemQuests[item] or nil
	return type(list) == "table" and #list > 0 and list or nil
end

-- whether you have finished a quest: true, false, or nil where the game
-- does not say
function Q.Done(id)
	local log = rawget(_G, "C_QuestLog")
	local ask = (type(log) == "table" and log.IsQuestFlaggedCompleted) or rawget(_G, "IsQuestFlaggedCompleted")
	if type(ask) ~= "function" then
		return nil
	end
	local ok, done = pcall(ask, id)
	done = ok and plain(done)
	if type(done) ~= "boolean" then
		return nil
	end
	return done
end

-- The log, read once for a drawing of the bags:
--   { quests, has = { [quest] = title }, ids = { [item] = title }, texts = { { title, words } } }
function Q.Read()
	local log = { quests = 0, has = {}, ids = {}, texts = {} }
	local entries = Q.Entries()
	pcall(Q.ReadWords, entries)
	for _, entry in ipairs(entries) do
		log.quests = log.quests + 1
		if entry.id then
			log.has[entry.id] = entry.title
		end
		local special = Q.SpecialItem(entry)
		if special then
			log.ids[special] = entry.title
		end
		local words = {}
		for _, text in ipairs(Q.Objectives(entry)) do
			words[#words + 1] = fold(text)
		end
		words[#words + 1] = fold(Q.Story(entry.id))
		words[#words + 1] = fold(entry.title)
		log.texts[#log.texts + 1] = { title = entry.title, words = table.concat(words, "\n") }
	end
	return log
end

-- ---------------------------------------------------------------------------
-- An item's answer
-- ---------------------------------------------------------------------------

function Q.NameOf(id)
	local items = rawget(_G, "C_Item")
	local name = call(items and items.GetItemNameByID, id)
	if type(name) ~= "string" then
		name = call((items and items.GetItemInfo) or rawget(_G, "GetItemInfo"), id)
	end
	return type(name) == "string" and name ~= "" and name or nil
end

-- What a quest item is to the log: "used" and the quest's title, "starts",
-- "loose" and why ("done" or "sure", as Q.TAGS), "unknown" for one that is
-- not on the list and that nothing in the log names (never marked), or nil
-- for an item that is no quest item or has no name yet. `item` is
-- M.ItemIn's.
function Q.Verdict(item, log)
	if not (type(item) == "table" and (item.quest or item.class == 12)) then
		return nil
	end
	if item.questID then
		return "starts"
	end
	if log.ids[item.id] then
		return "used", log.ids[item.id]
	end
	-- on the list: its quests by number
	local quests = Q.QuestsOf(item.id)
	if quests then
		local done = true
		for _, id in ipairs(quests) do
			if log.has[id] then
				return "used", log.has[id]
			end
			if Q.Done(id) ~= true then
				done = false
			end
		end
		return "loose", done and "done" or "sure"
	end
	local name = fold(Q.NameOf(item.id))
	if not name then
		return nil
	end
	for _, quest in ipairs(log.texts) do
		if quest.words:find(name, 1, true) then
			return "used", quest.title
		end
		-- "10 Red Silk Bandanas" for a Red Silk Bandana: the name without its
		-- last letter is looked for too where the name ends in "y" ("Berry",
		-- "Berries")
		if name:sub(-1) == "y" and #name > 3 and quest.words:find(name:sub(1, -2), 1, true) then
			return "used", quest.title
		end
	end
	-- not on the list, and nothing in the log names it: kept, with no mark
	return "unknown"
end

-- ---------------------------------------------------------------------------
-- The mark on a slot
-- ---------------------------------------------------------------------------

Q.marks = setmetatable({}, { __mode = "k" })
-- [slot] = "done" or "sure", for the tooltip's tag
Q.loose = setmetatable({}, { __mode = "k" })
Q.tally = { marked = 0, quest = 0 }

function Q.MarkOf(slot)
	local m = Q.marks[slot]
	if m then
		return m
	end
	m = CreateFrame("Frame", nil, slot)
	m:SetAllPoints(slot)
	m:SetFrameLevel((BT.Pill.Number(slot.GetFrameLevel and slot:GetFrameLevel(), 1)) + 3)
	m:EnableMouse(false)
	m.wash = m:CreateTexture(nil, "ARTWORK")
	m.wash:SetAllPoints(m)
	m.wash:SetColorTexture(0, 0, 0, Q.WASH)
	m.sign = m:CreateTexture(nil, "OVERLAY")
	m.sign:SetSize(Q.MARK_SIZE, Q.MARK_SIZE)
	m.sign:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -1)
	m.sign:SetTexture(Q.MARK)
	m:Hide()
	Q.marks[slot] = m
	return m
end

-- the marks for a drawing of the bags; `items` is M.Categorize's
function Q.Paint(items)
	local log = Q.Read()
	local seen = {}
	Q.tally = { marked = 0, quest = 0, listed = 0, quests = log.quests, done = 0, sure = 0, unknown = 0 }
	for _, item in ipairs(items or {}) do
		local verdict, how = Q.Verdict(item, log)
		if verdict then
			Q.tally.quest = Q.tally.quest + 1
			Q.tally.listed = Q.tally.listed + (Q.QuestsOf(item.id) and 1 or 0)
			Q.tally.unknown = Q.tally.unknown + (verdict == "unknown" and 1 or 0)
		end
		if verdict == "loose" and item.slot then
			seen[item.slot] = true
			Q.loose[item.slot] = how
			Q.tally[how] = (Q.tally[how] or 0) + 1
			Q.MarkOf(item.slot):Show()
			Q.tally.marked = Q.tally.marked + 1
		end
	end
	for slot, m in pairs(Q.marks) do
		if not seen[slot] then
			m:Hide()
			Q.loose[slot] = nil
		end
	end
	return Q.tally.marked
end

function Q.Clear()
	for slot, m in pairs(Q.marks) do
		m:Hide()
		Q.loose[slot] = nil
	end
end

-- the tag for an item tooltip over a marked slot (Tooltips.lua, M.ItemTags)
function Q.TagFor(tip)
	local ok, owner = pcall(function() return tip and tip.GetOwner and tip:GetOwner() end)
	local how = ok and type(owner) == "table" and Q.loose[owner] or nil
	if not how then
		return nil
	end
	local m = Q.marks[owner]
	if not (m and m:IsShown()) then
		return nil
	end
	return { Q.TAGS[how] or Q.TAGS.sure, "warn" }
end

-- for What loaded, on the Testing page
function Q.Said()
	local t = Q.tally
	local read = 0
	for _ in pairs(Q.words) do
		read = read + 1
	end
	return ("quest items %d, on the list %d, marked %d (quest done %d, no quest %d), not on the list and left alone %d · quests in the log %s, words read for %d"):format(
		t.quest or 0, t.listed or 0, t.marked or 0, t.done or 0, t.sure or 0, t.unknown or 0,
		tostring(t.quests or "unread"), read)
end

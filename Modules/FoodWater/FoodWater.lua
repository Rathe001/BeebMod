-- Food and water: the best of each in your bags, and a click to use it
-- (Josh 2026-11-30: "Maybe beebmod could show a metric row for food and
-- water? It would list the highest food and water in your bags, prioritizing
-- mage food water").
--
-- It began as a macro with a /use line for every rank of a mage's food and
-- water, which did not fit in the 255 letters a macro may have.
--
-- One of the Metrics: a cell for food and a cell for water. Each shows the
-- best one you hold and how many. A click eats or drinks it.
--
-- WHICH IS BEST. The game does not say which item is food or how good it is,
-- so the list is shipped (FoodWaterData.lua, from the VMaNGOS database). Of
-- the ones you hold and are of a level to use:
--
--   a mage's conjured one first   it costs nothing and goes when you log out
--   then the highest level        a higher level gives more back
--   then the smallest pile        so the odd ones are used up
--
-- An item not on the list (the zones new to WoW: Forever) is not seen.
--
-- THE CLICK IS A SECURE BUTTON, AND NOT THE DOCK'S. Using an item takes one
-- of the game's own buttons. A frame with such a button under it may not be
-- moved or hidden in a fight (Tracker.lua has the story), so the button is
-- the screen's. It is laid over a cell when the pointer comes to the cell
-- and put away when the pointer leaves. In a fight it is not laid, and the
-- game hides one already there: you cannot eat in a fight anyway.
local _, BT = ...
local CreateFrame = BT.Cpu.For("Modules/FoodWater/FoodWater.lua")

local M = BT.Module({
	key = "foodwater",
	title = "Food and water",
	order = 39.72,
	dock = true,
	-- one of the Metrics, switched from its tab
	part = "metrics",
})

M.KINDS = { "food", "water" }
M.BIT = { food = 1, water = 2 }
M.CONJURED = 4
M.TITLE = { food = "Food", water = "Water" }
M.VERB = { food = "eat", water = "drink" }
M.EMPTY = { food = "Interface\\Icons\\INV_Misc_Food_15", water = "Interface\\Icons\\INV_Drink_07" }
-- the classes with no mana: no water cell unless they carry some
M.NO_MANA = { WARRIOR = true, ROGUE = true }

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
	local ok, a, b = pcall(fn, ...)
	if not ok then
		return nil
	end
	return plain(a), plain(b)
end

local function container(fn)
	local c = rawget(_G, "C_Container")
	return (type(c) == "table" and c[fn]) or rawget(_G, fn)
end

-- what an item on the list is: { level, food, water, conjured }, or nil
function M.Of(id)
	local code = type(BT.FoodWaterItems) == "table" and BT.FoodWaterItems[id] or nil
	if type(code) ~= "number" then
		return nil
	end
	local bits = code % 8
	return {
		level = (code - bits) / 8,
		food = bits % 2 == 1,
		water = math.floor(bits / 2) % 2 == 1,
		conjured = bits >= M.CONJURED,
	}
end

-- how many of each item are in the bags: { [item] = count }, and how many
-- slots were read
function M.Held()
	local out, read = {}, 0
	local slots, idOf, infoOf = container("GetContainerNumSlots"), container("GetContainerItemID"), container("GetContainerItemInfo")
	if type(slots) ~= "function" then
		return out, read
	end
	for bag = 0, tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4 do
		for slot = 1, tonumber((call(slots, bag))) or 0 do
			local id = call(idOf, bag, slot)
			local info, oldCount = call(infoOf, bag, slot)
			if type(info) == "table" then
				id = id or plain(info.itemID)
			end
			if type(id) == "number" then
				read = read + 1
				local n = type(info) == "table" and tonumber(plain(info.stackCount)) or tonumber(oldCount) or 1
				out[id] = (out[id] or 0) + n
			end
		end
	end
	return out, read
end

function M.Level()
	return tonumber((call(rawget(_G, "UnitLevel"), "player"))) or 0
end

-- every food, or every water, you hold and may use, best first:
--   { { id, count, level, conjured }, ... }
function M.Ranked(kind, held, level)
	held, level = held or M.Held(), level or M.Level()
	local out = {}
	for id, count in pairs(held) do
		local what = M.Of(id)
		if what and what[kind] and what.level <= level and count > 0 then
			out[#out + 1] = { id = id, count = count, level = what.level, conjured = what.conjured }
		end
	end
	table.sort(out, function(a, b)
		if a.conjured ~= b.conjured then
			return a.conjured
		end
		if a.level ~= b.level then
			return a.level > b.level
		end
		if a.count ~= b.count then
			return a.count < b.count
		end
		return a.id < b.id
	end)
	return out
end

function M.NameOf(id)
	local items = rawget(_G, "C_Item")
	local name = call(type(items) == "table" and items.GetItemNameByID, id)
	if type(name) ~= "string" then
		name = call((type(items) == "table" and items.GetItemInfo) or rawget(_G, "GetItemInfo"), id)
	end
	return type(name) == "string" and name ~= "" and name or ("Item " .. tostring(id))
end

function M.IconOf(id)
	local items = rawget(_G, "C_Item")
	local icon = call(type(items) == "table" and items.GetItemIconByID, id)
	if icon == nil then
		icon = call(rawget(_G, "GetItemIcon"), id)
	end
	return icon
end

function M.HasMana()
	local _, class = call(rawget(_G, "UnitClass"), "player")
	return not (type(class) == "string" and M.NO_MANA[class])
end

-- LOW (Josh 2026-12-31): amber at this many or fewer,
-- all the food you may use counted together, and not only the best. Three of
-- the best with a stack of the next is not running out.
M.LOW = 5
-- the kinds you have carried since you logged in or reloaded
M.had = {}

-- the two cells' readings: { food = { best, list }, water = { best, list } }
function M.Read()
	local held, read = M.Held()
	local level = M.Level()
	local out = { slots = read }
	for _, kind in ipairs(M.KINDS) do
		local list = M.Ranked(kind, held, level)
		out[kind] = { best = list[1], list = list }
	end
	return out
end

-- a cell's picture and words. None is a grey "0": a warrior with no bread is
-- not in trouble. None after you had some is amber, as the last few were.
function M.Cell(kind, reading)
	local best = reading and reading.best
	if not best then
		if M.had[kind] then
			return { icon = M.EMPTY[kind], text = "0", state = "warn" }
		end
		return { icon = M.EMPTY[kind], text = "0", tint = { 0.6, 0.6, 0.6, 1 } }
	end
	local all = 0
	for _, held in ipairs(reading.list or { best }) do
		all = all + held.count
	end
	return { icon = M.IconOf(best.id) or M.EMPTY[kind], text = tostring(best.count),
		state = all <= M.LOW and "warn" or nil }
end

-- ---------------------------------------------------------------------------
-- The tooltip
-- ---------------------------------------------------------------------------

function M.Tip(kind, owner)
	if not BT.Tip then
		return
	end
	local reading = (M.last or M.Read())[kind]
	BT.Tip.Show(owner or M.chips[kind], { build = function(t)
		local best = reading.best
		if not best then
			t:Header({ icon = M.EMPTY[kind], name = M.TITLE[kind] })
			t:Note(("No %s in your bags that BeebMod knows."):format(kind))
			return
		end
		t:Header({ icon = M.IconOf(best.id), name = M.NameOf(best.id), sub = M.TITLE[kind] })
		t:Headline(best.count, "in your bags")
		if best.conjured then
			t:Row("Conjured", "used first")
		end
		if best.level > 1 then
			t:Row("Level", best.level)
		end
		if #reading.list > 1 then
			t:Section("Also in your bags")
			for i = 2, math.min(#reading.list, 6) do
				local other = reading.list[i]
				t:Row(M.NameOf(other.id), other.count)
			end
		end
		local fight = call(rawget(_G, "InCombatLockdown"))
		t:Foot({ { "Click", fight and "not in a fight" or M.VERB[kind] } })
	end })
end

local function hideTip()
	if BT.Tip and BT.Tip.Hide then
		BT.Tip.Hide()
	elseif GameTooltip then
		GameTooltip:Hide()
	end
end

-- ---------------------------------------------------------------------------
-- The click
-- ---------------------------------------------------------------------------

M.chips, M.buttons = {}, {}
M.tally = { laid = 0, refused = 0 }

local function inFight()
	return call(rawget(_G, "InCombatLockdown")) and true or false
end

function M.Button(kind)
	if M.buttons[kind] then
		return M.buttons[kind]
	end
	local b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
	b:Hide()
	-- one use a press (Tracker.lua, 2026-09-24): whichever the action bars
	-- act on
	if b.RegisterForClicks then
		local onDown = type(GetCVarBool) == "function" and GetCVarBool("ActionButtonUseKeyDown")
		b:RegisterForClicks(onDown and "AnyDown" or "AnyUp")
	end
	if b.SetAttribute then
		b:SetAttribute("type", "item")
	end
	b:SetScript("OnEnter", function(self)
		M.Tip(kind, self)
	end)
	b:SetScript("OnLeave", function(self)
		hideTip()
		M.PutAway(kind)
	end)
	M.buttons[kind] = b
	return b
end

-- the button over its cell, set to the best item; false where it may not be
function M.Lay(kind)
	local chip = M.chips[kind]
	local best = M.last and M.last[kind] and M.last[kind].best
	if not (chip and best) then
		return false
	end
	if inFight() then
		M.tally.refused = M.tally.refused + 1
		return false
	end
	local b = M.Button(kind)
	local num = BT.Pill.Number
	local l, t = num(chip:GetLeft(), nil), num(chip:GetTop(), nil)
	local cs, bs = num(chip:GetEffectiveScale(), 0), num(b:GetEffectiveScale(), 0)
	if not (l and t and cs > 0 and bs > 0) then
		return false
	end
	local k = cs / bs
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * k, t * k)
	b:SetSize(num(chip:GetWidth(), 0) * k, num(chip:GetHeight(), 0) * k)
	pcall(b.SetFrameStrata, b, chip:GetFrameStrata() or "MEDIUM")
	pcall(b.SetFrameLevel, b, (num(chip:GetFrameLevel(), 1)) + 4)
	if b.SetAttribute then
		b:SetAttribute("item", "item:" .. best.id)
	end
	b.item = best.id
	-- gone when a fight starts, by the game's own hand
	local driver = rawget(_G, "RegisterStateDriver")
	if type(driver) == "function" then
		pcall(driver, b, "visibility", "[combat] hide; show")
	end
	b:Show()
	M.tally.laid = M.tally.laid + 1
	return true
end

function M.PutAway(kind)
	local b = M.buttons[kind]
	if not b or inFight() then
		return false
	end
	local driver = rawget(_G, "UnregisterStateDriver")
	if type(driver) == "function" then
		pcall(driver, b, "visibility")
	end
	b:Hide()
	return true
end

-- ---------------------------------------------------------------------------
-- The cells
-- ---------------------------------------------------------------------------

function M.Build()
	if M.chips.food then
		return M.chips
	end
	for i, kind in ipairs(M.KINDS) do
		local c = BT.Dock.Chip("foodwater", kind, i)
		c:SetScript("OnEnter", function(self)
			-- the button takes the pointer from here where it is laid
			if not M.Lay(kind) then
				M.Tip(kind, self)
			end
		end)
		c:SetScript("OnLeave", hideTip)
		M.chips[kind] = c
	end
	return M.chips
end

function M.Update()
	if not M.chips.food then
		return
	end
	local on = BT.Enabled("foodwater")
	M.last = M.Read()
	for _, kind in ipairs(M.KINDS) do
		local reading = M.last[kind]
		if reading.best then
			M.had[kind] = true
		end
		M.chips[kind]:Set(M.Cell(kind, reading))
		-- food for everybody; water for a class with mana, or anyone carrying it
		local wanted = kind == "food" or reading.best ~= nil or M.HasMana()
		M.chips[kind]:Want(on and wanted)
		-- a button left over an item that is gone
		local b = M.buttons[kind]
		if b and b.IsShown and b:IsShown() and not inFight() then
			if reading.best and b.SetAttribute then
				b:SetAttribute("item", "item:" .. reading.best.id)
				b.item = reading.best.id
			elseif not reading.best then
				M.PutAway(kind)
			end
		end
	end
end

-- once a burst of bag changes, as Bags.lua
M.events = CreateFrame("Frame")
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED" }) do
	pcall(M.events.RegisterEvent, M.events, event)
end
M.events:SetScript("OnEvent", function(_, event)
	-- A BUTTON LEFT BY A FIGHT (the review, 2026-12-01). The pointer on a
	-- cell lays the button, a fight starts and the game hides it, and the
	-- pointer leaving cannot put it away in a fight. When the fight ended
	-- the game showed it again where the cell had been, with nothing on it
	-- to see, and a click there ate. It is put away when the fight ends,
	-- unless the pointer is on it.
	if event == "PLAYER_REGEN_ENABLED" then
		for _, kind in ipairs(M.KINDS) do
			local b = M.buttons[kind]
			if b and not (b.IsMouseOver and b:IsMouseOver()) then
				M.PutAway(kind)
			end
		end
	end
	if not BT.Enabled("foodwater") then
		return
	end
	local ok, err = pcall(M.Update)
	if not ok then
		BT.Err("foodwater.update: " .. tostring(err))
	end
end)

-- for What loaded, on the Testing page
function M.Status()
	local r = M.last or M.Read()
	local function said(kind)
		local best = r[kind].best
		if not best then
			return kind .. " none"
		end
		return ("%s %s x%d of %d known"):format(kind, M.NameOf(best.id), best.count, #r[kind].list)
	end
	local listed = 0
	for _ in pairs(type(BT.FoodWaterItems) == "table" and BT.FoodWaterItems or {}) do
		listed = listed + 1
	end
	return ("food and water: %s · %s · bag slots read %d, on the list %d · button laid %d, refused in a fight %d"):format(
		said("food"), said("water"), r.slots or 0, listed, M.tally.laid, M.tally.refused)
end

function M:OnEnable()
	M.Build()
	M.Update()
	BT.Dock.Relayout()
end

M.OnBind = M.OnEnable

function M:OnDisable()
	for _, kind in ipairs(M.KINDS) do
		if M.chips[kind] then
			M.chips[kind]:Want(false)
		end
		M.PutAway(kind)
	end
	BT.Dock.Relayout()
end

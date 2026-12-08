-- Gold farming: the best drop to farm here and in the world (Josh
-- 2026-12-08; the sum and his rules are in Modules/Farm/Rank.lua).
--
-- TWO LINES ON THE MONEY TOOLTIP, AND NO CELL (Josh 2026-12-08). It began
-- as a cell of the dock with the best drop's gold an hour ("it currently is
-- confusing with my gold"), then a bag with no number ("kind worthless"),
-- with the top three of the zone and of the world on its hover. Of four
-- mockups he picked A, "One line each" ("I like option A. Let's try that"):
-- the gold cell's tooltip has a Farming section, the best drop of your zone
-- and the best of the world, each with its picture and its gold an hour. Its enemy, zone and drop rate
-- came under it the same day. The top-three lists went with the cell. M.Read still works them out.
--
-- WHERE EACH NUMBER COMES FROM (Josh, the same day: "Can we use real game
-- data where possible rather than a 3rd party database?").
--   From the game: an item's name and vendor price (GetItemInfo), your level,
--     your zone, and the zone maps the enemies are sorted into.
--   From Auctionator: the auction price, from your own last scan. An addon
--     can only see the auction house while it is open, so the prices have to
--     be kept by something that scans it, and Auctionator already does.
--   From the VMaNGOS database: drop rates, and where and how often enemies
--     spawn. The game keeps both on its servers and tells no addon. They are
--     Classic's numbers; nothing says WoW: Forever kept them.
--   From Forever Drop Tables, when it is installed: the drop rates players
--     counted in WoW: Forever, blended with the above (R.Blend). Its data
--     addon is read in game and nothing of it is copied into BeebMod: the
--     counts are under CC BY-SA 4.0, credited to the Forever Drop Tables
--     contributors, https://github.com/valcheffnet/DropTables.
local _, BT = ...
local CreateFrame, C_Timer = BT.Cpu.For("Modules/Farm/Farm.lua")

local R = BT.Farm

local M = BT.Module({
	key = "farm",
	title = "Gold farming",
	order = 39.2,
	-- no cell of its own: a section of the gold cell's tooltip, switched with
	-- the other Metrics
	dock = true,
	part = "metrics",
})

-- the name Auctionator knows us by
M.CALLER = "BeebMod"
M.UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local function call(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, a, b, c, d, e, f, g, h, i, j, k = pcall(fn, ...)
	if ok then
		return a, b, c, d, e, f, g, h, i, j, k
	end
	return nil
end

-- ---------------------------------------------------------------------------
-- Prices
-- ---------------------------------------------------------------------------

local function auctionator()
	local a = rawget(_G, "Auctionator")
	local api = type(a) == "table" and type(a.API) == "table" and a.API.v1 or nil
	return type(api) == "table" and api or nil
end

-- whether Auctionator is there to ask
function M.HasAuctions()
	local api = auctionator()
	return api ~= nil and type(api.GetAuctionPriceByItemID) == "function"
end

-- What Auctionator kept of an item's scanned days, newest first:
-- { { lowest price, how many for sale }, ... }. Its API has the price and
-- not the count, so this reads its database's own GetPriceHistory; should
-- that go, there is no history and so no auction price.
function M.History(item)
	local a = rawget(_G, "Auctionator")
	local db = type(a) == "table" and a.Database or nil
	if not (type(db) == "table" and type(db.GetPriceHistory) == "function") then
		return nil
	end
	local list = call(db.GetPriceHistory, db, tostring(item))
	if type(list) ~= "table" then
		return nil
	end
	local days = {}
	for _, day in ipairs(list) do
		if type(day) == "table" then
			days[#days + 1] = { day.minSeen, day.available }
		end
	end
	return days
end

-- An item's auction price in copper, or nil: the lowest of Auctionator's
-- last scan, when enough were for sale and it is no outlier (R.Market).
-- Then how many were for sale in that scan.
function M.Auction(item)
	local api = auctionator()
	if not api then
		return nil
	end
	local price = call(api.GetAuctionPriceByItemID, M.CALLER, item)
	if not (type(price) == "number" and price > 0) then
		return nil
	end
	local days = M.History(item)
	local market = R.Market(price, days)
	if not market then
		return nil
	end
	return market, tonumber(days[1][2])
end

-- ---------------------------------------------------------------------------
-- Drop rates counted in game
-- ---------------------------------------------------------------------------

local function dropTables()
	local d = rawget(_G, "DropTablesData")
	return type(d) == "table" and type(d.GetChance) == "function" and d or nil
end

-- whether Forever Drop Tables Data is there to ask
function M.HasCounts()
	return dropTables() ~= nil
end

-- The chance (0 to 1) that a kill of `npc` drops `item`, as players counted
-- it in WoW: Forever, and the looted corpses it rests on. Nil without the
-- addon or without a looted corpse of that enemy.
function M.Seen(npc, item)
	local d = dropTables()
	if not d then
		return nil
	end
	local percent, corpses = call(d.GetChance, npc, item)
	if type(percent) ~= "number" or type(corpses) ~= "number" or corpses <= 0 or percent < 0 then
		return nil
	end
	return math.min(1, percent / 100), corpses
end

-- whether an item is junk (grey): the game's word when it has the item
-- loaded, the data's when it has not
function M.Junk(item, row)
	local items = rawget(_G, "C_Item")
	local get = (items and items.GetItemInfo) or _G.GetItemInfo
	local name, _, quality = call(get, item)
	if name and type(quality) == "number" then
		return quality == 0
	end
	return row and row[4] == true or false
end

-- an item's vendor price: the game's when it has the item loaded, the data's
-- (the client's own item table, as of the build the data was made from) when
-- it has not
function M.Vendor(item, row)
	local items = rawget(_G, "C_Item")
	local get = (items and items.GetItemInfo) or _G.GetItemInfo
	local name, _, _, _, _, _, _, _, _, _, sell = call(get, item)
	if name and type(sell) == "number" then
		return sell
	end
	return row and row[2] or 0
end

-- what one is worth and where it sells, for R.Rank; counts the items an
-- auction price was found for
function M.Price(item, row)
	local bound, junk = row and row[3] == true, M.Junk(item, row)
	-- junk and bound items never go to auction, so none is looked up
	local auction, listed
	if not (bound or junk) then
		auction, listed = M.Auction(item)
	end
	if auction then
		M.priced = (M.priced or 0) + 1
	end
	local vendor = M.Vendor(item, row)
	local worth, sells = R.Worth(vendor, auction, bound, junk)
	return worth, sells, vendor, listed
end

-- An item as the game shows it: its name (the data's until the game has
-- it), its quality's colour and its picture.
function M.Item(item, fallback)
	local items = rawget(_G, "C_Item")
	local get = (items and items.GetItemInfo) or _G.GetItemInfo
	local name, _, quality = call(get, item)
	local colour
	if type(quality) == "number" then
		local r, g, b = call((items and items.GetItemQualityColor) or _G.GetItemQualityColor, quality)
		if type(r) == "number" and type(g) == "number" and type(b) == "number" then
			colour = { r, g, b }
		end
	end
	local icon = call((items and items.GetItemIconByID) or _G.GetItemIcon, item)
	return type(name) == "string" and name ~= "" and name or fallback, colour, icon or M.UNKNOWN_ICON
end

-- ---------------------------------------------------------------------------
-- You
-- ---------------------------------------------------------------------------

-- THE ZONES NEW TO WOW: FOREVER (Josh 2026-12-08: "New zones dont seem to
-- show for the farming areas"; the sum is R.RankCounted's). Their maps, from
-- the client's UiMap table. The data has no enemy of them; Forever Drop
-- Tables' counts are all there is.
M.NEW_ZONES = { [2482] = "Mount Hyjal", [2521] = "Zephras Isle", [2548] = "Riverglades", [2652] = "Shen'dralas",
	[2665] = "Zephras Isle" }

-- a zone's name: the data's, or a new zone's
function M.ZoneName(zone)
	local data = BT.FarmData
	return zone and ((data and data.zones[zone]) or M.NEW_ZONES[zone]) or nil
end

-- Drop Tables' own table of enemies, or nil: only the layout this was
-- written for (its Api.lua: "format ... raised only when the layout changes")
function M.Counts()
	local d = rawget(_G, "DropTablesData")
	if type(d) == "table" and d.format == 1 and type(d.mobs) == "table" then
		return d.mobs
	end
	return nil
end

-- An item the data has no row for, as the game knows it: { name, vendor
-- price, binds on pickup, junk }. Nil for a quest item, and for one the game
-- has not loaded yet (it is asked for, and is there the next time).
function M.GameRow(item)
	local items = rawget(_G, "C_Item")
	local get = (items and items.GetItemInfo) or _G.GetItemInfo
	-- (pcall itself: `call` hands back eleven values, and the class and the
	-- binding are the twelfth and fourteenth)
	if type(get) ~= "function" then
		return nil
	end
	local ok, name, _, quality, _, _, _, _, _, _, _, sell, class, _, bind = pcall(get, item)
	if not ok or type(name) ~= "string" then
		if items and items.RequestLoadItemDataByID then
			call(items.RequestLoadItemDataByID, item)
		end
		return nil
	end
	-- 12: a quest item; bind 4: binds to a quest
	if class == 12 or bind == 4 then
		return nil
	end
	return { name, type(sell) == "number" and sell or 0, bind == 1, quality == 0 }
end

-- The zone you are in, as the data knows it: your map, or the first map
-- above it that is a zone (a cave or a town has a map of its own). A zone
-- new to WoW: Forever is answered too.
function M.Zone()
	local data = BT.FarmData
	local maps = rawget(_G, "C_Map")
	if not (data and maps and maps.GetBestMapForUnit) then
		return nil
	end
	local id = call(maps.GetBestMapForUnit, "player")
	for _ = 1, 6 do
		if type(id) ~= "number" or id <= 0 then
			return nil
		end
		if data.zones[id] or M.NEW_ZONES[id] then
			return id
		end
		local info = call(maps.GetMapInfo, id)
		id = type(info) == "table" and info.parentMapID or nil
	end
	return nil
end

function M.Level()
	local level = call(_G.UnitLevel, "player")
	return type(level) == "number" and level > 0 and level or nil
end

-- ---------------------------------------------------------------------------
-- The lists
-- ---------------------------------------------------------------------------

-- The top drops of your zone and of the world, for your level, at today's
-- prices. Worked out again when your zone or level changes, when Auctionator
-- has new prices, and each time the tooltip opens.
function M.Read()
	local data, level = BT.FarmData, M.Level()
	if not (data and level) then
		return nil
	end
	local zone = M.Zone()
	M.priced = 0
	local seen = M.HasCounts() and M.Seen or nil
	local world = R.Rank(data, level, nil, M.Price, seen)
	local new = zone and M.NEW_ZONES[zone] ~= nil
	local here = zone and not new and R.Rank(data, level, zone, M.Price, seen) or {}
	-- the new zones, from Drop Tables' counts alone
	local mobs = M.Counts()
	if mobs then
		world = R.Merge(world, R.RankCounted(mobs, level, M.NEW_ZONES, nil, M.Price, M.GameRow))
		if new then
			here = R.RankCounted(mobs, level, M.NEW_ZONES, zone, M.Price, M.GameRow)
		end
	end
	local out = {
		level = level, zone = zone, zoneName = M.ZoneName(zone), new = new or false,
		world = R.First(world), here = R.First(here),
		auctions = M.HasAuctions(), priced = M.priced, counts = seen ~= nil,
	}
	M.last = out
	return out
end

-- ---------------------------------------------------------------------------
-- The section
-- ---------------------------------------------------------------------------

-- Two lines: the item's picture, its name and its gold an hour, then the
-- enemy that drops it, its zone and how often it drops, small and grey.
-- THE ENEMY IS SAID (Josh 2026-12-08; mockup A had the item and its zone on
-- one line, and "Desolace" was cut short: "I think we need to also show
-- what mob drops the item. Maybe decrease the font size and padding so we
-- can fit more info here?").
-- WHERE IT SELLS IS SAID TOO (Josh, the same day: "We still need to
-- indicate if it is an AH or vendor"): after the drop rate.
-- A HEADING OVER EACH, WITH ITS ZONE (Josh, the same day; three lines to a
-- picture had come first, for a zone name cut short: "maybe each row should
-- have a full width header for the zone name 'The Barrens (current zone)'
-- and 'World' or something?"). The zone went up into the heading, so the
-- enemy, the drop rate and where it sells fit one line under the name.
-- THE GOLD IS THE SIZE OF THE CHARACTERS' GOLD (the same message: "Can we
-- make the gold values the same font size as the character gold totals?").
local function line(t, d, heading)
	local name, colour, icon = M.Item(d.item, d.name)
	t:Subhead(heading)
	t:Entry({
		icon = icon, iconSize = 22, name = name, nameColor = colour,
		value = BT.Coins(d.perHour, true), size = 11, valueSize = BT.Tip.ROW,
		sub = ("%s · %s drop · %s"):format(d.enemy, R.Percent(d.chance),
			d.sells == "auction" and "auction" or "vendor"),
		subSize = 9,
	})
end

-- The Farming section of the gold cell's tooltip (Modules/Currency calls it):
-- the best drop of your zone, then the best of the world. Nothing when it is
-- switched off or there is nothing to farm. Whether it drew anything.
function M.Section(t)
	if not BT.Enabled("farm") then
		return false
	end
	local d = M.Read()
	local here, world = d and d.here[1], d and d.world[1]
	if not (here or world) then
		return false
	end
	t:Section("Farming · gold per hour")
	-- the same drop from the same enemy is said once
	local same = here and world and here.item == world.item and here.npc == world.npc
	if here then
		line(t, here, (M.ZoneName(here.zone) or "Here") .. (same and " · best here and in the world" or " · your zone"))
	elseif d.new then
		-- A NEW ZONE WITH NOTHING TO SHOW SAYS WHY (Josh 2026-12-08, in
		-- Shen'dralas with only the world's line)
		t:Subhead(d.zoneName .. " · your zone")
		t:Note(M.Counts() and "Too few kills counted here yet." or "No drop rates for this zone. Forever Drop Tables has them.")
	end
	if world and not same then
		local zone = M.ZoneName(world.zone)
		line(t, world, zone and ("World · " .. zone) or "World")
	end
	if not d.auctions then
		t:Note("Vendor prices only. Auction prices need Auctionator.")
	elseif d.priced == 0 then
		t:Note("Vendor prices only. Scan the auction house with Auctionator.")
	end
	return true
end

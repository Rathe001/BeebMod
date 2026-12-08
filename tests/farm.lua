-- Run from the BeebMod folder: lua tests/farm.lua
-- (tests/run.lua runs it too.)
--
-- The gold farming sum (Modules/Farm/Rank.lua) on a made-up world, then a
-- few facts about the real data (Modules/Farm/Data.lua).
local BT = {}
assert(loadfile("Modules/Farm/Rank.lua"))("BeebMod", BT)
local R = BT.Farm

local failed = 0
local function check(what, ok, got)
	if ok then
		print("ok   " .. what)
	else
		failed = failed + 1
		print("FAIL " .. what .. (got ~= nil and (": " .. tostring(got)) or ""))
	end
end

print("what one is worth")
do
	local w, s = R.Worth(100, 1000, false)
	check("the auction price less the 5% cut", w == 950 and s == "auction", w)
	w, s = R.Worth(100, 104, false)
	check("the vendor when the cut leaves less", w == 100 and s == "vendor", w)
	w, s = R.Worth(100, nil, false)
	check("the vendor with no auction price", w == 100 and s == "vendor", w)
	w, s = R.Worth(100, 5000, true)
	check("an item that binds on pickup only goes to a vendor", w == 100 and s == "vendor", w)
	-- (Josh 2026-12-08: an Empty Dew Gland listed at 99 silver, 46 copper at a vendor)
	w, s = R.Worth(46, 9900, false, true)
	check("junk goes by its vendor price whatever the auction says", w == 46 and s == "vendor", w)
end

print("an auction price has to be a market")
do
	check("enough for sale, one day: the lowest price", R.Market(500, { { 500, 40 } }) == 500)
	check("fewer than 5 for sale: no price", R.Market(500, { { 500, 4 } }) == nil)
	check("no count kept: no price", R.Market(500, { { 500, nil } }) == nil)
	check("no history: no price", R.Market(500, nil) == nil and R.Market(500, {}) == nil)
	check("the count is the newest day's", R.Market(500, { { 500, 2 }, { 480, 90 } }) == nil)
	check("a price over the middle of the days' lows is an outlier",
		R.Market(9900, { { 9900, 12 }, { 500, 30 }, { 520, 25 }, { 480, 40 }, { 510, 22 } }) == 510,
		R.Market(9900, { { 9900, 12 }, { 500, 30 }, { 520, 25 }, { 480, 40 }, { 510, 22 } }))
	check("a price under it stands: it is the lowest",
		R.Market(400, { { 400, 12 }, { 500, 30 }, { 520, 25 } }) == 400)
	check("two days are too few to call an outlier", R.Market(900, { { 900, 12 }, { 500, 30 } }) == 900)
end

-- Two zones. Cloth drops from a common enemy in zone 1 and a scarce one in
-- zone 2. A gem drops in zone 2 only, from an enemy of level 30.
local data = {
	items = {
		[10] = { "Cloth", 10 },
		[20] = { "Gem", 500 },
		[30] = { "Bound Trophy", 2000, true },
		[40] = { "Junk", 0 },
	},
	zones = { [1] = "Near", [2] = "Far" },
	npcs = {
		[100] = { "Bandit", 10, 11, { 1, 400 }, { 10, 0.4, 0.6, 40, 0.5, 0.5 } },
		[200] = { "Hermit", 12, 12, { 2, 6 }, { 10, 0.8, 1.6 } },
		[300] = { "Ogre", 29, 30, { 2, 300 }, { 20, 0.05, 0.05, 30, 0.02, 0.02 } },
		[400] = { "Wanderer", 10, 10, { 1, 20, 2, 90 }, { 20, 0.1, 0.1 } },
	},
}
local prices = { [10] = 100 }
local function price(item, row)
	return R.Worth(row[2], prices[item], row[3])
end

print("the best drops")
do
	local world = R.Rank(data, 60, nil, price)
	-- cloth: 95 x 0.6 x 120 = 6840 from the Bandit; the Hermit's 6 kills an
	-- hour give 95 x 1.6 x 6 = 912
	local cloth = world[1]
	check("cloth first, at its auction price and 120 kills an hour", cloth.name == "Cloth" and cloth.perHour == 6840
		and cloth.enemy == "Bandit" and cloth.sells == "auction" and cloth.worth == 95 and cloth.zone == 1,
		cloth.name .. " " .. cloth.perHour)
	check("the bound trophy sells to a vendor: 2000 x 0.02 x 120",
		world[2].name == "Bound Trophy" and world[2].perHour == 4800 and world[2].sells == "vendor",
		world[2].name .. " " .. world[2].perHour)
	-- Ogre: 500 x 0.05 x 120 = 3000; Wanderer in zone 2: 500 x 0.1 x 90 = 4500
	check("an item is listed once, from the enemy and zone that pay best",
		world[3].name == "Gem" and world[3].enemy == "Wanderer" and world[3].perHour == 4500 and world[3].zone == 2
		and #world == 3, world[3].enemy .. " " .. world[3].perHour)
	for _, d in ipairs(world) do
		check("nothing worth nothing is listed: " .. d.name, d.perHour > 0)
	end

	local far = R.Rank(data, 60, 2, price)
	local farCloth
	for _, d in ipairs(far) do
		if d.name == "Cloth" then farCloth = d end
	end
	check("in one zone, only that zone's enemies", farCloth and farCloth.enemy == "Hermit", farCloth and farCloth.enemy)
	check("scarce spawns set the kills an hour: 95 x 1.6 x 6", farCloth and math.abs(farCloth.perHour - 912) < 1e-6 and farCloth.kills == 6,
		farCloth and farCloth.perHour)
	local near = R.Rank(data, 60, 1, price)
	local nearGem
	for _, d in ipairs(near) do
		if d.name == "Gem" then nearGem = d end
	end
	check("an enemy of two zones counts its spawns here: 500 x 0.1 x 20", nearGem and nearGem.perHour == 1000,
		nearGem and nearGem.perHour)
end

print("only as many sell as were for sale")
do
	check("fewer drops than were for sale: all at the auction price", R.Hour(10, 95, "auction", 10, 40) == 950)
	check("more: the rest go to a vendor", R.Hour(100, 95, "auction", 10, 40) == 40 * 95 + 60 * 10,
		R.Hour(100, 95, "auction", 10, 40))
	check("no count: all at the price", R.Hour(100, 95, "auction", 10, nil) == 9500)
	check("vendor sales have no limit", R.Hour(100, 10, "vendor", 10, 3) == 1000)
	-- the Bandit gives 0.6 x 120 = 72 cloth an hour; 12 were for sale
	local list = R.Rank(data, 60, 1, function(item, row)
		local w, s2 = R.Worth(row[2], prices[item], row[3])
		return w, s2, row[2], 12
	end)
	local cloth
	for _, d in ipairs(list) do
		if d.name == "Cloth" then cloth = d end
	end
	check("in the list: 12 x 95 + 60 x 10", cloth and cloth.perHour == 12 * 95 + 60 * 10, cloth and cloth.perHour)
end

print("drop rates counted in game")
do
	local function near(a, b) return math.abs(a - b) < 1e-9 end
	check("nothing counted: the data's rate", R.Blend(0.85, nil, 0) == 0.85 and R.Blend(0.85, 0.1, 0) == 0.85)
	check("20 corpses weigh as much as the data", near(R.Blend(0.8, 0.2, 20), 0.5), R.Blend(0.8, 0.2, 20))
	check("a few barely move it", near(R.Blend(0.8, 0, 5), 0.64), R.Blend(0.8, 0, 5))
	check("many decide it", math.abs(R.Blend(0.85, 0.1, 2000) - 0.1) < 0.01, R.Blend(0.85, 0.1, 2000))
	-- the Wanderer's gem: 10% in the data, 2% over 180 corpses in game
	local asked = {}
	local list = R.Rank(data, 60, 2, price, function(npc, item)
		asked[#asked + 1] = npc .. "/" .. item
		if npc == 400 and item == 20 then return 0.02, 180 end
		return nil
	end)
	local gem
	for _, d in ipairs(list) do
		if d.name == "Gem" then gem = d end
	end
	-- blended: (0.1 x 20 + 0.02 x 180) / 200 = 0.028, and the Ogre's
	-- 500 x 0.05 x 120 = 3000 now beats the Wanderer's 500 x 0.028 x 90 = 1260
	check("a counted rate moves the list", gem and gem.enemy == "Ogre" and gem.perHour == 3000 and gem.corpses == nil,
		gem and (gem.enemy .. " " .. gem.perHour))
	local near2 = R.Rank(data, 60, 1, price, function(npc, item)
		if npc == 400 and item == 20 then return 0.02, 180 end
	end)
	for _, d in ipairs(near2) do
		if d.name == "Gem" then gem = d end
	end
	check("the count per kill follows the chance: 500 x 0.028 x 20",
		gem and near(gem.perHour, 280) and near(gem.chance, 0.028) and gem.corpses == 180, gem and gem.perHour)
	local junk
	for _, k in ipairs(asked) do
		if k:find("/40$") then junk = true end
	end
	check("nothing worth nothing is asked about", not junk)
end

print("the new zones, from counted kills alone")
do
	-- (Josh 2026-12-08, in Shen'dralas: "New zones dont seem to show")
	local new = { [900] = "New Vale", [901] = "New Isle" }
	local mobs = {
		-- 40 kills, 30 lootable, 20 looted: silk 10 times (15 in all), a mace once
		[1] = { name = "Valley Witch", minLevel = 42, maxLevel = 43, maps = { [900] = 40 },
			buckets = { [1] = { kills = 40, lootable = 30, opened = 20,
				items = { [10] = { drops = 10, qty = 15 }, [20] = { drops = 1, qty = 1 }, [50] = { drops = 9, qty = 9 } } } } },
		-- too few looted corpses
		[2] = { name = "Valley Rat", minLevel = 40, maxLevel = 40, maps = { [900] = 9 },
			buckets = { [1] = { kills = 9, lootable = 9, opened = 9, items = { [20] = { drops = 9, qty = 9 } } } } },
		-- another new zone, two group sizes
		[3] = { name = "Isle Crab", minLevel = 8, maxLevel = 9, maps = { [901] = 30, [5] = 99 },
			buckets = { [1] = { kills = 20, lootable = 20, opened = 10, items = { [20] = { drops = 2, qty = 2 } } },
				[2] = { kills = 10, lootable = 10, opened = 10, items = { [20] = { drops = 2, qty = 2 } } } } },
		-- an old zone only: the data's business
		[4] = { name = "Old Wolf", minLevel = 10, maxLevel = 10, maps = { [5] = 500 },
			buckets = { [1] = { kills = 500, lootable = 500, opened = 500, items = { [20] = { drops = 400, qty = 400 } } } } },
	}
	local rows = { [10] = { "Cloth", 10 }, [20] = { "Gem", 500 } }
	local function row(id) return rows[id] end
	local function vendor(_, r) local w, s = R.Worth(r[2]) return w, s, r[2] end
	local vale = R.RankCounted(mobs, 60, new, 900, vendor, row)
	-- silk: 30/40 lootable x 15/20 a corpse = 0.5625 a kill, x 120 x 10 copper
	check("one drop: the enemy's counted item", #vale == 1 and vale[1].name == "Cloth" and vale[1].enemy == "Valley Witch"
		and math.abs(vale[1].perHour - 0.5625 * 120 * 10) < 1e-6 and vale[1].corpses == 20 and vale[1].zone == 900
		and math.abs(vale[1].chance - 0.375) < 1e-9 and vale[1].lo == 42 and vale[1].hi == 43,
		#vale .. " " .. (vale[1] and vale[1].perHour or ""))
	check("an item seen once or twice is luck, and left out; so is one the game has no row for", #vale == 1)
	local all = R.RankCounted(mobs, 60, new, nil, vendor, row)
	-- crab: 4 gems in 20 corpses, every kill lootable: 0.2 x 120 x 500
	check("every new zone: the crab's gems lead, summed over group sizes",
		all[1].name == "Gem" and all[1].enemy == "Isle Crab" and all[1].zone == 901 and math.abs(all[1].perHour - 12000) < 1e-6
		and #all == 2, all[1].enemy .. " " .. all[1].perHour)
	check("an enemy of the old zones is not taken from the counts", all[1].enemy ~= "Old Wolf" and all[2].enemy ~= "Old Wolf")
	check("the level rule holds", #R.RankCounted(mobs, 38, new, 900, vendor, row) == 0
		and #R.RankCounted(mobs, 39, new, 900, vendor, row) == 1)
	check("no counts, no list", #R.RankCounted(nil, 60, new, nil, vendor, row) == 0)
	local merged = R.Merge({ { item = 20, perHour = 9000 }, { item = 30, perHour = 100 } }, all)
	check("merged with the data's list: an item once, from where it pays more",
		#merged == 3 and merged[1].item == 20 and merged[1].perHour == all[1].perHour and merged[3].item == 30, #merged)
end

print("your level")
do
	local function has(list, enemy)
		for _, d in ipairs(list) do
			if d.enemy == enemy then return true end
		end
		return false
	end
	check("an enemy 4 levels above you counts", has(R.Rank(data, 26, 2, price), "Ogre"))
	check("one 5 levels above you does not", not has(R.Rank(data, 25, 2, price), "Ogre"))
	check("every enemy under your level counts", has(R.Rank(data, 60, 1, price), "Bandit"))
	check("the first three", #R.First(R.Rank(data, 60, nil, price)) == 3)
	check("fewer when there are fewer", #R.First(R.Rank(data, 5, 2, price)) == 0)
end

print("how it is said")
do
	check("38%", R.Percent(0.3833) == "38%", R.Percent(0.3833))
	check("2.5%", R.Percent(0.025) == "2.5%", R.Percent(0.025))
	check("1%", R.Percent(0.01) == "1%", R.Percent(0.01))
	check("one level", R.Levels(14, 14) == "14")
	check("a range", R.Levels(14, 15) == "14-15")
end

print("the real data")
do
	local real = {}
	assert(loadfile("Modules/Farm/Data.lua"))("BeebMod", real)
	local d = real.FarmData
	local pillager = d.npcs[589]
	check("Defias Pillager is in Westfall", pillager and pillager[1] == "Defias Pillager" and pillager[4][1] == 1436
		and d.zones[1436] == "Westfall")
	local linen
	for i = 1, #pillager[5], 3 do
		if pillager[5][i] == 2589 then linen = pillager[5][i + 1] end
	end
	check("it drops Linen Cloth about 4 kills in 10", linen and linen > 0.3 and linen < 0.5, linen)
	local bad
	for npc, e in pairs(d.npcs) do
		if type(e[1]) ~= "string" or e[2] > e[3] or #e[4] % 2 ~= 0 or #e[5] % 3 ~= 0 or #e[4] == 0 or #e[5] == 0 then
			bad = npc
		end
		for i = 1, #e[4], 2 do
			if not d.zones[e[4][i]] or e[4][i + 1] <= 0 then bad = npc end
		end
		for i = 1, #e[5], 3 do
			if not d.items[e[5][i]] or e[5][i + 1] < 0.01 or e[5][i + 1] > 1 or e[5][i + 2] < e[5][i + 1] - 0.0002 then
				bad = npc
			end
		end
	end
	check("every enemy has a name, levels, zones the data names, and drops of 1% or more", bad == nil, bad)
	local list = R.Rank(d, 60, nil, function(_, row) return R.Worth(row[2], nil, row[3]) end)
	check("Empty Dew Gland is junk, Linen Cloth is not", d.items[9242] == nil or d.items[9242][4] == true)
	local dew
	for id, row in pairs(d.items) do
		if row[1] == "Empty Dew Gland" then dew = row end
	end
	check("Empty Dew Gland is marked junk", dew and dew[4] == true and d.items[2589][4] == nil)
	check("at vendor prices a level 60 has a top three", #R.First(list) == 3 and list[1].perHour > 0)
	check("a level 1 has one too", #R.First(R.Rank(d, 1, nil, function(_, row) return R.Worth(row[2]) end)) == 3)
end

if failed > 0 then
	print(failed .. " FAILED")
else
	print("ALL FARM TESTS PASSED")
end
if ... == "from run.lua" then
	return failed
end
if failed > 0 then
	os.exit(1)
end

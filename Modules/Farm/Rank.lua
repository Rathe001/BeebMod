-- Gold farming: which drops pay best, worked out (Josh 2026-12-08: "I'd like
-- to create a gold making addon that tells me the most profitable items to
-- farm for. It should show both world and current zone. It should take into
-- account auction house price, vendor price, and drop rate. We should list
-- the top 3 best world farmable drops, and top 3 best farmable zone drops, as
-- well as show an estimated gold per hour if I were to farm it").
--
-- No game calls in this file: the tests run it as it is (tests/farm.lua).
-- Modules/Farm/Farm.lua asks the game for prices, your level and your zone.
--
-- THE SUM, FOR ONE ITEM FROM ONE ENEMY IN ONE ZONE:
--
--   gold an hour = what one is worth x how many a kill gives x kills an hour
--
-- ONLY THAT ITEM (Josh, the same day, asked what the gold per hour should
-- count: "Only that item"). The enemy's other loot and its coin are left out.
--
-- WHAT ONE IS WORTH. The auction price less the auction house's cut, or the
-- vendor price when that is more. An item that binds on pickup can only go
-- to a vendor.
--
-- JUNK GOES BY ITS VENDOR PRICE (Josh 2026-12-08, of an Empty Dew Gland
-- listed at 99 silver that vendors for 46 copper: "We need to make sure junk
-- only goes by vendor value, because by definition it should have no in-game
-- use, therefore be worthless on AH").
--
-- AN AUCTION PRICE HAS TO BE A MARKET (the same message: "we need to make
-- sure we use a lowest price rather and that a certain number of listing
-- exist (we shouldnt use outliers)"). R.Market takes the lowest price of the
-- last scan and what Auctionator kept of the days before it:
--   - fewer than R.MIN_LISTED of the item up for sale in the last scan that
--     saw it: no auction price. Auctionator keeps how many were for sale,
--     not how many auctions, so one stack of 20 counts as 20.
--   - with R.HISTORY_DAYS or more days of scans, a price above the middle one
--     of those days' lows is an outlier, and the middle one is used.
--
-- KILLS AN HOUR. R.KILLS_PER_HOUR is a guess at what one player does: a kill
-- every 30 seconds, with the walking and looting. Where an enemy's spawns in
-- the zone come back slower than that, the spawns set the number (the data's
-- "most kills an hour"): a rare with one spawn gives a kill or two an hour.
--
-- WHICH ENEMIES (Josh, the same day: "We should include anything under my
-- level, but only about +4 levels above me. So a level 60 should see all
-- possible farmable items"). An enemy whose highest level is more than
-- R.ABOVE over yours is left out. Elites and dungeons are not in the data.
--
-- AN ITEM IS LISTED ONCE, with the enemy and zone that pay best for it.
--
-- ONLY AS MANY SELL AS WERE FOR SALE (Josh 2026-12-08, of Elemental Air at
-- 100 gold an hour: "That seems very high"). The sum had every drop of the
-- hour selling at the lowest listing. Now the drops of an hour sell at the
-- auction price up to the number that was for sale in the last scan. The
-- rest count at the vendor price. R.Hour does it.
--
-- DROP RATES LEAN ON WHAT PLAYERS COUNTED IN WOW: FOREVER (Josh, the same
-- day: "Is there a Forever or Classic specific database we could use
-- instead?"). The data's rates are Classic's, from VMaNGOS, and CMaNGOS has
-- the same numbers to four decimals. Forever Drop Tables counts real loot in
-- this game, and its data addon tells any addon the chance and the corpses
-- it rests on. The counts are thin: a month in, a quarter of the enemies
-- here had 20 kills. So the two are blended (R.Blend): the data's rate
-- counts as R.PRIOR looted corpses, and Forever's corpses are added to it.
-- Five corpses barely move a rate; two hundred decide it.
local _, BT = ...

local R = {}
BT.Farm = R

R.KILLS_PER_HOUR = 120
R.ABOVE = 4
-- the auction house keeps this share of a sale
R.AH_CUT = 0.05
R.TOP = 3
R.MIN_LISTED = 5
R.HISTORY_DAYS = 3
-- the data's drop rate weighs as much as this many looted corpses
R.PRIOR = 20

-- A drop rate between the data's and the one counted in game. `base` and
-- `seen` are chances from 0 to 1; `corpses` is how many looted corpses
-- `seen` rests on.
function R.Blend(base, seen, corpses)
	base, seen, corpses = tonumber(base) or 0, tonumber(seen), tonumber(corpses) or 0
	if not seen or corpses <= 0 then
		return base
	end
	return (base * R.PRIOR + seen * corpses) / (R.PRIOR + corpses)
end

-- The copper of an hour's drops. `count` drop in the hour, each worth
-- `worth`. When they sell at auction and `listed` were for sale, only that
-- many sell there, and the rest go to a vendor at `vendor` each.
function R.Hour(count, worth, sells, vendor, listed)
	listed = tonumber(listed)
	if sells ~= "auction" or not listed or count <= listed then
		return worth * count
	end
	return worth * listed + (tonumber(vendor) or 0) * (count - listed)
end

-- The auction price to trust, or nil. `last` is the lowest price of the last
-- scan; `days` is { { low, listed }, ... }, newest first: each scanned day's
-- lowest price and how many were for sale.
function R.Market(last, days)
	last = tonumber(last)
	local newest = type(days) == "table" and days[1] or nil
	if not (last and last > 0 and newest) then
		return nil
	end
	if (tonumber(newest[2]) or 0) < R.MIN_LISTED then
		return nil
	end
	if #days >= R.HISTORY_DAYS then
		local lows = {}
		for _, d in ipairs(days) do
			if tonumber(d[1]) then
				lows[#lows + 1] = tonumber(d[1])
			end
		end
		table.sort(lows)
		local middle = lows[math.ceil(#lows / 2)]
		if middle and middle < last then
			return middle
		end
	end
	return last
end

-- What one of an item is worth, and where to sell it. `vendor` and `auction`
-- are copper or nil; `bound` is an item that binds on pickup; `junk` is a
-- grey item.
function R.Worth(vendor, auction, bound, junk)
	vendor = tonumber(vendor) or 0
	auction = (not bound) and (not junk) and tonumber(auction) or nil
	local net = auction and math.floor(auction * (1 - R.AH_CUT)) or 0
	if net > vendor then
		return net, "auction"
	end
	return vendor, "vendor"
end

-- The best drops for a character of `level`: every one, best first, an item
-- once. `zone` is a map id for one zone's enemies, or nil for the world.
-- `price(item, row)` answers what one is worth and where it sells, then its
-- vendor price and how many were for sale (both for R.Hour, both optional).
-- `seen(npc, item)`, optional, answers the chance counted in game (0 to 1)
-- and the looted corpses behind it.
-- Each: { item, name, perHour, worth, sells, chance, corpses, npc, enemy,
--   lo, hi, zone, kills }; `chance` is the blended one, `corpses` what was
--   counted in game for it, or nil
function R.Rank(data, level, zone, price, seen)
	local best, order = {}, {}
	local worth, sells, vendor, listed = {}, {}, {}, {}
	local cap = (tonumber(level) or 0) + R.ABOVE
	for npc, e in pairs(data.npcs) do
		if e[3] <= cap then
			local where, drops = e[4], e[5]
			-- the zone asked for, or the zone where its spawns allow most
			local at, kills
			for i = 1, #where, 2 do
				if (zone == nil or where[i] == zone) and (not kills or where[i + 1] > kills) then
					at, kills = where[i], where[i + 1]
				end
			end
			if kills then
				kills = math.min(R.KILLS_PER_HOUR, kills)
				for i = 1, #drops, 3 do
					local item = drops[i]
					if worth[item] == nil then
						local w, s, v, n = price(item, data.items[item])
						worth[item], sells[item], vendor[item], listed[item] = tonumber(w) or 0, s, v, n
					end
					-- nothing worth nothing is asked about
					local chance, count, corpses = drops[i + 1], drops[i + 2], nil
					if seen and worth[item] > 0 and chance > 0 then
						local c, n = seen(npc, item)
						if c and n and n > 0 then
							corpses = n
							local blended = R.Blend(chance, c, n)
							-- the count per kill follows the chance
							chance, count = blended, count * blended / chance
						end
					end
					local perHour = R.Hour(count * kills, worth[item], sells[item], vendor[item], listed[item])
					local b = best[item]
					if perHour > 0 and (not b or perHour > b.perHour
						or (perHour == b.perHour and npc < b.npc)) then
						if not b then
							b = { item = item }
							best[item] = b
							order[#order + 1] = b
						end
						b.perHour, b.chance, b.corpses, b.npc, b.enemy = perHour, chance, corpses, npc, e[1]
						b.lo, b.hi, b.zone, b.kills = e[2], e[3], at, kills
					end
				end
			end
		end
	end
	for _, b in ipairs(order) do
		local row = data.items[b.item]
		b.name = row and row[1] or ("#" .. b.item)
		b.worth, b.sells = worth[b.item], sells[b.item]
	end
	table.sort(order, function(a, b)
		if a.perHour ~= b.perHour then
			return a.perHour > b.perHour
		end
		return a.item < b.item
	end)
	return order
end

-- THE ZONES NEW TO WOW: FOREVER HAVE ONLY WHAT PLAYERS COUNTED (Josh
-- 2026-12-08, in Shen'dralas with no line for his zone: "New zones dont
-- seem to show for the farming areas"). The data has no enemy of Mount
-- Hyjal, Zephras Isle, Riverglades or Shen'dralas: Classic's databases never
-- had them. Forever Drop Tables has, as counts of kills and loot, with the
-- map each kill was on. R.RankCounted makes a list from those alone: an
-- enemy counts once R.MIN_CORPSES of its corpses were looted (Drop Tables
-- waits for 10 too, since a lucky drop in the first few looks like a
-- fortune), at R.KILLS_PER_HOUR, since nothing says how its spawns come
-- back. An item counts once it dropped R.MIN_DROPS times from that enemy:
-- on today's counts a Blunting Mace seen once in 16 corpses led
-- Shen'dralas.
--
-- `mobs` is Drop Tables' own table, format 1: [npc] = { name, minLevel,
-- maxLevel, maps = { [map] = kills }, buckets = { [group size] = { kills,
-- lootable, opened, items = { [item] = { drops, qty } } } } }.
-- `zones` is the set of maps to take (the new zones), `zone` one of them or
-- nil for all. `item(id)` answers the row R.Rank's price is given
-- ({ name, vendor, bound, junk }), or nil for an item to leave out.
-- The list is R.Rank's, best first, an item once.
R.MIN_CORPSES = 10
R.MIN_DROPS = 3
function R.RankCounted(mobs, level, zones, zone, price, item)
	local best, order = {}, {}
	local worth, sells, vendor, listed, rows = {}, {}, {}, {}, {}
	local cap = (tonumber(level) or 0) + R.ABOVE
	for npc, mob in pairs(mobs or {}) do
		local hi = type(mob) == "table" and tonumber(mob.maxLevel) or nil
		-- the map asked for, or the new zone it was killed in most
		local at, most
		if hi and hi <= cap and type(mob.maps) == "table" and type(mob.buckets) == "table" then
			for map, kills in pairs(mob.maps) do
				if zones[map] and (zone == nil or map == zone) and (not most or kills > most) then
					at, most = map, kills
				end
			end
		end
		if at then
			local kills, lootable, opened, items = 0, 0, 0, {}
			for _, b in pairs(mob.buckets) do
				kills, lootable, opened = kills + (b.kills or 0), lootable + (b.lootable or 0), opened + (b.opened or 0)
				for id, it in pairs(b.items or {}) do
					local sum = items[id] or { 0, 0 }
					sum[1], sum[2] = sum[1] + (it.drops or 0), sum[2] + (it.qty or 0)
					items[id] = sum
				end
			end
			if opened >= R.MIN_CORPSES then
				-- as Drop Tables works a chance out: the share of kills that
				-- left something to loot, times the share of looted corpses
				local share = kills > 0 and math.min(1, lootable / kills) or 1
				for id, sum in pairs(items) do
					if rows[id] == nil and sum[1] >= R.MIN_DROPS then
						rows[id] = item(id) or false
						if rows[id] then
							local w, s, v, n = price(id, rows[id])
							worth[id], sells[id], vendor[id], listed[id] = tonumber(w) or 0, s, v, n
						end
					end
					if rows[id] and sum[1] >= R.MIN_DROPS then
						local chance, count = share * sum[1] / opened, share * sum[2] / opened
						local perHour = R.Hour(count * R.KILLS_PER_HOUR, worth[id], sells[id], vendor[id], listed[id])
						local b = best[id]
						if perHour > 0 and (not b or perHour > b.perHour or (perHour == b.perHour and npc < b.npc)) then
							if not b then
								b = { item = id }
								best[id] = b
								order[#order + 1] = b
							end
							b.perHour, b.chance, b.corpses, b.npc, b.enemy = perHour, chance, opened, npc, mob.name or ("#" .. npc)
							b.lo, b.hi, b.zone, b.kills = tonumber(mob.minLevel) or hi, hi, at, R.KILLS_PER_HOUR
							b.name, b.worth, b.sells, b.counted = rows[id][1], worth[id], sells[id], true
						end
					end
				end
			end
		end
	end
	table.sort(order, function(a, b)
		if a.perHour ~= b.perHour then
			return a.perHour > b.perHour
		end
		return a.item < b.item
	end)
	return order
end

-- two lists as one, best first; an item once, from the list that pays more
function R.Merge(a, b)
	local out, at = {}, {}
	for _, list in ipairs({ a or {}, b or {} }) do
		for _, d in ipairs(list) do
			local i = at[d.item]
			if not i then
				out[#out + 1] = d
				at[d.item] = #out
			elseif d.perHour > out[i].perHour then
				out[i] = d
			end
		end
	end
	table.sort(out, function(x, y)
		if x.perHour ~= y.perHour then
			return x.perHour > y.perHour
		end
		return x.item < y.item
	end)
	return out
end

-- the first `n` of a list
function R.First(list, n)
	local out = {}
	for i = 1, math.min(n or R.TOP, #list) do
		out[i] = list[i]
	end
	return out
end

-- "14" or "14-15"
function R.Levels(lo, hi)
	if lo == hi then
		return tostring(lo)
	end
	return lo .. "-" .. hi
end

-- a chance as a player reads it: "38%", "2.5%"
function R.Percent(chance)
	local pct = (tonumber(chance) or 0) * 100
	if pct >= 10 then
		return ("%d%%"):format(math.floor(pct + 0.5))
	end
	return (("%.1f"):format(pct):gsub("%.0$", "")) .. "%"
end

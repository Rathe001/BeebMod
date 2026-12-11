-- Tooltips: a spell's or a buff's tooltip, read (M.ReadSpell), its amount a
-- second and a point of mana worked out (M.SpellAmount), and written again as
-- a card (M.WriteSpell, M.ComposeSpell). The Testing page's records of what
-- was read are here too (M.BookRead, M.ClassesRead, M.Dump).
--
-- The sixth of the module's seven files (see M.shared in Tooltips.lua).
local _, BT = ...

local U = BT.Util
local M = BT.GetModule("tooltips")

-- the locals of the files before this one (M.shared, Tooltips.lua)
local S = M.shared
local MAX_W, repad, skins, lineOf, known = S.MAX_W, S.repad, S.skins, S.lineOf, S.known
local shadowTitle, quietFooter, plainLine, shape, ITEM_INK = S.shadowTitle, S.quietFooter, S.plainLine, S.shape, S.ITEM_INK
local ITEM_QUIET, colourOf, card = S.ITEM_QUIET, S.colourOf, S.card

-- ---------------------------------------------------------------------------
-- A SPELL OR A BUFF, WRITTEN AGAIN (Josh 2026-10-17: "Yes, spell and buff
-- tooltips should get the same look")
-- ---------------------------------------------------------------------------
--
--   [icon] the spell's name
--          Rank 3                       a buff's: Magic · 29 min remaining
--   [30 MANA] [35 yd RANGE] [2.5 sec CAST] [8 sec COOLDOWN]
--   Requires Cat Form                   anything else, in the client's colours
--   what it does, in the body's ink
--
-- The client writes a spell's numbers as plain lines in two halves, "30 Mana"
-- on the left and "35 yd range" on the right, with nothing to say which is
-- which. So each half is read by its words. A line with a half that nothing
-- here knows stays a row, as the client wrote it.

-- (the client's sentences are made patterns by `shape`, by the items' own)

-- each kind of half: the patterns it is written in, its tile's label, and
-- what follows the number in the tile
M.SPELL_HALVES = {
	{ "Range", { { shape("SPELL_RANGE", "%s yd range"), " yd" } } },
	{ "Cast", { { shape("SPELL_CAST_TIME_SEC", "%s sec cast"), " sec" },
		{ shape("SPELL_CAST_TIME_MIN", "%s min cast"), " min" } } },
	{ "Cooldown", { { shape("SPELL_RECAST_TIME_SEC", "%s sec cooldown"), " sec" },
		{ shape("SPELL_RECAST_TIME_MIN", "%s min cooldown"), " min" },
		{ shape("SPELL_RECAST_TIME_HOURS", "%s hrs cooldown"), " hrs" },
		{ shape("SPELL_RECAST_TIME_DAYS", "%s days cooldown"), " days" } } },
}
-- halves that are a word, not a number
local function spellWords()
	return {
		[_G.SPELL_CAST_TIME_INSTANT or "Instant"] = { "Cast", "Instant" },
		[_G.SPELL_CAST_TIME_INSTANT_NO_MANA or "Instant"] = { "Cast", "Instant" },
		["Instant cast"] = { "Cast", "Instant" },
		[_G.SPELL_CAST_CHANNELED or "Channeled"] = { "Cast", "Channeled" },
		[_G.SPELL_ON_NEXT_SWING or "Next melee"] = { "Cast", "Next melee" },
		[_G.SPELL_ON_NEXT_RANGED or "Next ranged"] = { "Cast", "Next ranged" },
		[_G.MELEE_RANGE or "Melee Range"] = { "Range", "Melee" },
		[_G.SPELL_RANGE_UNLIMITED or "Unlimited range"] = { "Range", "Unlimited" },
	}
end
-- what a spell may cost, in the client's words
local function powerWords()
	local out = {}
	for _, pair in ipairs({ { "MANA", "Mana" }, { "RAGE", "Rage" }, { "ENERGY", "Energy" }, { "FOCUS", "Focus" },
		{ "HEALTH", "Health" }, { "RUNIC_POWER", "Runic Power" }, { "COMBO_POINTS", "Combo Points" } }) do
		local word = type(_G[pair[1]]) == "string" and _G[pair[1]] or pair[2]
		out[word:lower()] = word
		out[pair[2]:lower()] = pair[2]
	end
	return out
end

-- Reads one half of a line: its tile's label and value, or nil
function M.SpellHalf(text)
	if type(text) ~= "string" or text == "" then
		return nil
	end
	local word = spellWords()[text]
	if word then
		return word[1], word[2]
	end
	for _, kind in ipairs(M.SPELL_HALVES) do
		for _, p in ipairs(kind[2]) do
			local n = text:match(p[1])
			if n and n ~= "" then
				return kind[1], n .. p[2]
			end
		end
	end
	-- a cost: "30 Mana", or "12% of base mana"
	local n, what = text:match("^([%d,%.]+)%s+(.+)$")
	local powers = powerWords()
	if n and powers[what:lower()] then
		return powers[what:lower()], n
	end
	n, what = text:match("^([%d%.]+%%) of base (.+)$")
	if n and powers[what:lower()] then
		return powers[what:lower()], n
	end
	return nil
end

-- how long a buff has left, in the client's words ("29 min remaining")
local function isRemaining(text)
	if type(text) ~= "string" then
		return false
	end
	for _, key in ipairs({ "SPELL_TIME_REMAINING_SEC", "SPELL_TIME_REMAINING_MIN", "SPELL_TIME_REMAINING_HOURS",
		"SPELL_TIME_REMAINING_DAYS" }) do
		if type(_G[key]) == "string" and text:find(shape(key, "")) then
			return true
		end
	end
	return text:find(" remaining$") ~= nil
end

-- (`hex` is with the items' colours, by M.FactCells, which writes both
-- cards' cells)

-- the game's gold, which a spell's description is written in
local function isGold(c)
	return c ~= nil and c[1] > 0.95 and c[2] > 0.7 and c[2] < 0.9 and c[3] < 0.2
end

-- a number as the client writes it, its thousands marked ("1,234")
local function number(s)
	return type(s) == "string" and tonumber((s:gsub(",", ""))) or nil
end

-- The client's lines, sorted into what the tooltip shows; nil for a shape
-- this does not know. `kind`: "spell" or "aura". `fresh`: lines fetched,
-- not drawn, so none says which tooltip line it went on; all are shown.
-- `enemy`: an enemy's ability, whose DPS goes by its cooldown.
-- `head`: the name, its colour, what goes under it and any rows before the
-- spell's own, where the tooltip wrote them above the spell's lines
-- (M.AppendedHead); the spell's first line is then not its name.
function M.ReadSpell(data, kind, fresh, enemy, head)
	if type(data) ~= "table" or type(data.lines) ~= "table" then
		return nil
	end
	local LT = (Enum and Enum.TooltipDataLineType) or {}
	local spell = { tiles = {}, rows = {}, sub = {}, facts = {} }
	if head then
		spell.name, spell.nameRgb = head.name, head.rgb
		for _, s in ipairs(head.sub or {}) do
			spell.sub[#spell.sub + 1] = s
		end
		for _, r in ipairs(head.rows or {}) do
			spell.rows[#spell.rows + 1] = r
		end
	end
	local labels = {}
	for _, line in ipairs(data.lines) do
		local shown = type(line) == "table" and (fresh or plainLine(line.lineIndex))
		if shown then
			local k = plainLine(line.type)
			if k ~= nil and (k == LT.NestedBlock or k == LT.LearnableSpell) then
				return nil
			end
			local left, right = plainLine(line.leftText), plainLine(line.rightText)
			left = type(left) == "string" and left ~= "" and left or nil
			right = type(right) == "string" and right ~= "" and right or nil
			local lc, rc = colourOf(line.leftColor), colourOf(line.rightColor)
			if not spell.name then
				if not left then
					return nil
				end
				-- a spell's rank on the right of its name; a debuff's kind
				spell.name, spell.nameRgb = left, lc
				if right then
					spell.sub[#spell.sub + 1] = right
					spell.dispel = kind == "aura" and right or nil
				end
			elseif not (left or right) then
				-- a blank the client spaced with: ours stands in
			elseif (k ~= nil and k == LT.SpellPassive) or left == _G.SPELL_PASSIVE then
				spell.sub[#spell.sub + 1] = left
			elseif kind == "aura" and left and not right and isRemaining(left) then
				spell.remaining = left
			else
				local la, lv = M.SpellHalf(left)
				local ra, rv = M.SpellHalf(right)
				if la and (not right or ra) and not labels[la] and not (ra and labels[ra]) then
					-- RANGE UNDER THE NAME, NOT IN A TILE (Josh 2026-10-17:
					-- ""Range" is not a really important stat"): the tiles go to
					-- what it does and what it costs
					local function add(label, value, c, text)
						labels[label] = true
						if label == "Range" then
							spell.range = value
							-- (and as the client said it: M.WriteSpellB)
							spell.rangeText = text
						else
							local tile = { value, label, (c and not isGold(c) and c[2] < 0.5) and c or nil }
							spell.tiles[#spell.tiles + 1] = tile
							-- and as the client said it, for the line of plain facts
							local fact = { text = text, rgb = tile[3], lower = true, label = label }
							spell.facts[#spell.facts + 1] = fact
							if label == "Cast" then
								spell.cast = value
							elseif label == "Cooldown" then
								spell.cooldown = value
							else
								spell.cost = tile
							end
						end
					end
					add(la, lv, lc, left)
					if ra then
						add(ra, rv, rc, right)
					end
				else
					local desc = (k ~= nil and k == LT.SpellDescription) or plainLine(line.wrapText) and true or false
					-- the description in the body's ink, not the game's gold;
					-- anything coloured on purpose (red, green) keeps it
					spell.rows[#spell.rows + 1] = { text = left or " ", rgb = (lc == nil or isGold(lc)) and ITEM_INK or lc,
						right = right, rrgb = rc, wrap = desc or nil, desc = desc }
				end
			end
		end
	end
	if not spell.name then
		return nil
	end
	if spell.range then
		spell.sub[#spell.sub + 1] = spell.range
	end
	-- WHAT IT DOES, AND WHAT THAT COMES TO (Josh 2026-10-17: "It would be
	-- better if we could show damage/healing/absorb", then on a "Damage per
	-- mana" and a dps stat, "Yes, build it"). The amount is read off its
	-- description.
	-- ONLY WHAT IT COMES TO IN THE TILES ("I think the "per mana" and "per
	-- second" stats are actually far more important. Maybe we should only
	-- have those stats in the boxes, the other stats (healing, cast time,
	-- cost, etc) should be moved to plain text at the top"): the amount, the
	-- cost, the cast and the cooldown are a line of plain facts under the
	-- name, and the tiles are the figures worked out from them.
	-- AND WHAT IT TAKES (picked the same day: "Resource spent per second",
	-- "Casts from full mana"), in one row of four: per mana, DPS or HPS
	-- ("I think we can use "HPS" for healing and absorbs per second, and
	-- "DPS" for damage per second. Should save a little room"), mana a
	-- second, and casts from full. Each tile is faintly its own colour: DPS
	-- red, HPS green, and what is about the resource in the resource's
	-- ("The resource related boxes should be colored blue, yellow, or red
	-- (different shade) depending on resource").
	-- A BUFF AS WELL (Josh 2026-10-17, choosing "Give buffs a facts row"):
	-- what it does and how long it has left, in the same cells, and what it
	-- comes to a second where it works over time; it costs nothing, so has
	-- no per mana
	do
		local label, value, amount, over, weapon, after, bonus, hit, points
		local found = nil
		for _, r in ipairs(spell.rows) do
			label, value, amount, over, weapon, after, bonus, hit, points = M.SpellAmount(r.text, M.IsShot(spell.range))
			if label then
				found = r
				break
			end
		end
		-- THE MIDDLE, NOT THE RANGE ("To simplify the tooltip, maybe we should
		-- just use an "average" damage number rather than the range... Instead
		-- of 25-32, we'd use 28.5"): the figures were worked out on the middle
		-- already. And how long it lasts, where it works over time, so the
		-- description can go when it says no more than this.
		-- ONLY WHAT IT ADDS, ON YOUR NEXT SWING (Josh 2026-10-17, choosing
		-- "Make Heroic Strike's and Maul's DPS honest"): Heroic Strike and Maul
		-- take the place of a swing you would have made anyway, so what they
		-- do over it is their bonus, "+11 damage", and their DPS and per rage
		-- are worked out on that
		local adds = false
		if bonus and M.IsNextSwing(spell.cast) then
			amount, value, weapon, adds = bonus, "+" .. bonus, false, true
		end
		if label then
			spell.amount = { value, label }
			local said = amount and ((adds and "+" or "") .. M.Middle(amount)) or value
			-- (a finishing move's, with how many combo points it is for)
			table.insert(spell.facts, 1, { text = ("%s %s%s%s%s"):format(said, label:lower(),
				type(over) == "number" and (" over " .. M.Lasting(over)) or "", weapon and " with your weapon" or "",
				points and (" at %d point%s"):format(points, points == 1 and "" or "s") or ""),
				amount = true })
			-- A DESCRIPTION THAT SAYS NO MORE GOES (Josh 2026-10-17: "Let's go
			-- with your recommendation for hidin the paragraph descriptions"):
			-- one sentence, and after its amount nothing but how long
			if found.desc and not points and M.SaysNoMore(found.text, after) then
				found.hidden = true
			end
		end
		local cost = spell.cost and number(spell.cost[1])
		local power = spell.cost and spell.cost[2]
		local secs = M.CastSeconds(spell.cast)
		-- a channel's seconds are the ones it says it lasts
		if not secs and spell.cast == (_G.SPELL_CAST_CHANNELED or "Channeled") and type(over) == "number" then
			secs = over
		end
		local gcd = M.GCD
		-- DPS OR HPS AT THE TOP RIGHT (Josh 2026-10-17, choosing option B of the
		-- spell tooltip canvas: "if we don't have the boxes like in option A, I
		-- think we can get rid of "Throughput" and move "HPS" or "DPS" down"):
		-- per second of casting, an instant counting the global cooldown; for
		-- one that works over time, per second of the time it lasts ("DoTs
		-- seem to be missing the dps box"): Shadow Word: Pain's 30 over 18 sec
		-- is 1.7
		-- BY WHAT RUNS OUT FIRST (Josh 2026-10-17: "Backstab would have higher
		-- burst, but is is really the best in the course of an entire fight,
		-- given the 15 additional energy cost?", then "Yeah let's build that").
		-- A rogue cannot press an ability every global cooldown: two Sinister
		-- Strikes empty the bar, and then energy coming back is the limit. So
		-- an energy ability's DPS is its damage per energy times the energy
		-- you get back a second (the client's own figure, so talents and
		-- Adrenaline Rush count). A caster can cast every cast, until the mana
		-- runs out, so theirs stays per second of casting.
		-- AND RAGE THE SAME WAY (Josh 2026-10-17: "I dont really like the rage
		-- update... let's add dps back in so warriors and bears have something
		-- to look at"). Rage comes at no steady rate, so it was left without:
		-- per second of the global cooldown it is again, and an ability on
		-- your next swing (Heroic Strike, Maul) per second of the swing.
		local each = nil
		local resource = M.PowerKind(power)
		if not secs then
			secs = M.SwingSeconds(spell.cast)
		end
		if resource == "energy" then
			each = amount and cost and cost > 0 and amount / cost * M.EnergyRegen() or nil
			-- A BLEED IS NO FASTER THAN IT TICKS (2026-10-17, audit): energy
			-- would let you put Garrote's 144 over 18 sec on every 5 sec, but
			-- one bleed does 8 a second, so the slower of the two
			if each and type(over) == "number" and over > 0 then
				each = math.min(each, amount / over)
			end
		elseif amount and type(over) == "number" and over > 0 then
			each = amount / over
		elseif amount and secs and not over then
			each = amount / math.max(secs, gcd)
		end
		-- AN ENEMY'S NO FASTER THAN ITS COOLDOWN (Josh 2026-10-18: "yes, use the
		-- cooldown for enemy abilities"): Stitches's Aura of Rot does its 38
		-- once every 3 sec, 12.7 a second, not 25.3 by the global cooldown. A
		-- spell of yours keeps the figure for casting it as fast as you can.
		local cd = enemy and M.CastSeconds(spell.cooldown)
		if each and cd and cd > 0 then
			each = math.min(each, amount / cd)
		end
		-- BOTH FIGURES AT THE TOP RIGHT (Josh 2026-10-17: "I'm also not 100%
		-- sold on the healing per mana and casts to empty line... Just go ahead
		-- and build it"): DPS or HPS beside the name, in red or green, and
		-- what it comes to for each point it costs beside the rank, in the
		-- resource's colour ("I think I prefer the old "damage per energy""),
		-- energy's as well as mana's and rage's. The casts to empty are gone
		-- ("I think we should just remove the total number of casts as well...
		-- not really valuable").
		-- NEITHER FOR DAMAGE ON A HIT (Josh 2026-10-18: "I'm not sure the 'per
		-- mana' makes sense here though, since it is a buff"): Thorns does its
		-- 3 on each of many hits, so it has no DPS and no per mana
		-- (M.ON_A_HIT). With no figures, the name and rank are written as for
		-- a spell that says no amount, with no room kept at their right.
		local figs = {}
		if each and not hit then
			local word, ink = M.PerSecond(label)
			figs[1] = { M.Figure(each), word, ink }
		end
		if amount and cost and cost > 0 and not hit then
			figs[2] = { ("%.2f"):format(math.floor(amount / cost * 100 + 0.5) / 100), "per " .. power:lower(),
				M.FIGURE_INK[resource] or ITEM_INK }
		end
		if figs[1] or figs[2] then
			spell.figs = figs
		end
		if spell.remaining then
			spell.facts[#spell.facts + 1] = { text = spell.remaining }
		end
	end
	return spell
end

-- per second of an amount, as its figure says it: HPS for a heal or an
-- absorb, MPS for mana, DPS for damage; and the colour it is in
function M.PerSecond(label)
	if label == "Healing" or label == "Absorb" then
		return "HPS", M.FIGURE_INK.hps
	elseif label == "Mana" then
		return "MPS", M.FIGURE_INK.mana
	end
	return "DPS", M.FIGURE_INK.dps
end

-- how long, as the line of facts says it: "18 sec", "1 min"
function M.Lasting(secs)
	if secs >= 60 and secs % 60 == 0 then
		return ("%d min"):format(secs / 60)
	end
	return ("%d sec"):format(secs)
end

-- words that say a spell reaches more than its target: a description with
-- one of these says something the line of facts does not. Whole words, so
-- a fiery "ball" is not "all".
M.SCOPE_WORDS = { "yards?", "all", "party", "raid", "nearby", "targets", "enemies", "allies", "up to", "jumps?",
	"chain", "bounces?", "each enemy", "each target" }

-- Whether a description says no more than its amount (and how long): one
-- sentence, nothing after the amount but a length of time, and no word
-- that it reaches anybody else. `after` is the text after its amount.
function M.SaysNoMore(text, after)
	if type(text) ~= "string" or type(after) ~= "string" then
		return false
	end
	-- a second sentence
	if text:find("%.%s+%S") then
		return false
	end
	local lower = text:lower()
	for _, word in ipairs(M.SCOPE_WORDS) do
		if lower:find("%f[%a]" .. word .. "%f[%A]") then
			return false
		end
	end
	-- ("absorbs 47 damage", "47 physical damage"): the word the amount is in
	local rest = after:gsub("^%s*%a*%s*damage%f[%A]", ""):gsub("^%s*%a*%s*over %d+ %a+", "")
		:gsub("^%s*%a*%s*each second for %d+ sec", "")
		:gsub("^%s*%a*%s*every %d+ sec%.? for %d+ sec", "")
	return rest:find("^%s*%.?%s*$") ~= nil
end

-- the global cooldown, which an instant spell still takes (an energy
-- ability's DPS goes by the energy coming back instead)
M.GCD = 1.5

-- an amount's middle as the line of facts says it: 28.5, or 51 where it is
-- whole; a whole one with its thousands marked, "1,400" (2026-10-17, audit)
function M.Middle(n)
	n = M.Tenths(n)
	if n == math.floor(n) then
		return U.Commas(n)
	end
	return ("%.1f"):format(n)
end

-- to the nearest tenth, a half always up (the C library's own rounding of
-- "%.1f" sends an exact half to the even tenth: 95.25 to 95.2)
function M.Tenths(n)
	return math.floor(n * 10 + 0.5) / 10
end

-- a worked-out figure as a tile shows it: one place under a hundred, and
-- whole with its thousands marked above
function M.Figure(n)
	if n < 100 then
		return ("%.1f"):format(M.Tenths(n))
	end
	return U.Commas(math.floor(n + 0.5))
end

-- a figure's own colour at the top right of a card; an item's level a
-- quiet grey, under its DPS or armor
M.FIGURE_INK = {
	dps = { 1.00, 0.54, 0.48 }, hps = { 0.50, 0.91, 0.60 },
	mana = { 0.56, 0.71, 1.00 }, energy = { 1.00, 0.88, 0.48 }, rage = { 1.00, 0.44, 0.53 },
	level = BT.TEXT.soft,
}

-- which of mana, energy and rage the word the client wrote a cost in is,
-- or nil
function M.PowerKind(power)
	if type(power) ~= "string" then
		return nil
	end
	local word = power:lower()
	for key, global in pairs({ mana = "MANA", energy = "ENERGY", rage = "RAGE" }) do
		if word == key or word == (type(_G[global]) == "string" and _G[global]:lower()) then
			return key
		end
	end
	return nil
end

-- whether an ability lands on your next swing ("Next melee", "Next ranged")
function M.IsNextSwing(cast)
	return cast ~= nil and (cast == (_G.SPELL_ON_NEXT_SWING or "Next melee") or cast == (_G.SPELL_ON_NEXT_RANGED or "Next ranged"))
end

-- the seconds of your swing, for an ability on your next one ("Next melee",
-- "Next ranged"); nil for anything else or a speed the client will not say
function M.SwingSeconds(cast)
	local ranged = cast == (_G.SPELL_ON_NEXT_RANGED or "Next ranged")
	if not M.IsNextSwing(cast) then
		return nil
	end
	local fn = ranged and _G.UnitRangedDamage or _G.UnitAttackSpeed
	if type(fn) ~= "function" then
		return nil
	end
	local ok, speed = pcall(fn, "player")
	speed = ok and plainLine(speed) or nil
	return type(speed) == "number" and speed > 0 and speed or nil
end

-- the energy you get back a second: the client's own figure while energy
-- is what you use, the game's usual 10 otherwise (a warrior reading a
-- linked Sinister Strike)
M.ENERGY_REGEN = 10
local function usesEnergy()
	local energy = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3
	if type(UnitPowerType) ~= "function" then
		return nil
	end
	local ok, kind = pcall(UnitPowerType, "player")
	return ok and plainLine(kind) == energy and energy or nil
end
function M.EnergyRegen()
	if usesEnergy() and type(GetPowerRegen) == "function" then
		local ok, _, active = pcall(GetPowerRegen)
		active = ok and plainLine(active) or nil
		if type(active) == "number" and active > 0 then
			return active
		end
	end
	return M.ENERGY_REGEN
end
-- a cast tile's value in seconds ("2.5 sec", "Instant"), or nil for one
-- that is not a time (Channeled, Next melee)
function M.CastSeconds(value)
	if type(value) ~= "string" then
		return nil
	end
	if value == "Instant" then
		return 0
	end
	local n, unit = value:match("^([%d%.]+) (%a+)$")
	n = tonumber(n)
	if not n then
		return nil
	end
	-- (a cooldown may be hours or days)
	local scale = { min = 60, hrs = 3600, days = 86400 }
	return n * (scale[unit] or 1)
end

-- WHAT A SPELL DOES, IN NUMBERS: the client says it only in its description,
-- in words ("absorbing 47 damage", "causes 56 to 73 Fire damage", "Heals 66
-- damage over 6 sec"). Read in this order, because an absorb and a heal are
-- also written with the word "damage". Each is a pattern with the amount, or
-- the lowest and the highest, in its captures.
-- ALSO "OF", "LIFE", "6-11" AND "TRANSFERS" (2026-10-17, audit): Renew's
-- first rank "Heals the target of 45 damage", a Healthstone's "restores 100
-- life", a finishing move's "1 point: 6-11 damage" (its middle, not the 11)
-- and Drain Life's "Transfers 10 health". A number standing alone starts
-- where no other number does, so the 5 of "2.5 additional damage" is not one.
-- EVERY CLASS'S SPELLS, AS THIS GAME WORDS THEM (Josh 2026-11-17: "Was this
-- only paladin? What about all the other classes?"; his record of 1,938
-- class spells, each beside what was read from it). What was missed or
-- misread, and is read now:
--   "Healed for 250 to 269" (Holy Shock), "to be healed for 49" (Judgement
--     of Light, Devour Magic)
--   "Heals your pet 116 health every second" (Mend Pet), "Gives 89 health
--     to the caster's pet" (Health Funnel), "recovering 1,930 health"
--     (Consume Shadows), "restore 1,440 health" (Create Healthstone)
--   "deals 52 Frost Damage", with a capital (Frozen Orb)
--   a percent is not an amount: "healing you for 10% of your maximum
--     health" read 10 and hid Victory Rush's 44 damage; so did "absorbing
--     15% of the amount healed" and five more (M.NOT_AMOUNTS)
--   nor is "1 Shadow damage for each point of Mana" (Feedback), nor
--     "Restores 5 mana per 5 sec"
--   "281 to 318, then jumps" (Chain Heal) kept its comma: "281–318,"
--   the amount said first is the spell's, whichever kind it is: Holy Nova
--     "causing 179 to 206 Holy damage ... and healing all party members ...
--     for 295 to 342" read as a heal, because heals were looked for before
--     damage (M.SpellAmount)
M.AMOUNTS = {
	{ "Absorb", { "[Aa]bsorbing ([%d,]+)", "[Aa]bsorbs? ([%d,]+)", "[Ss]hields up to ([%d,]+)" } },
	{ "Healing", { "[Hh]eal[singed]* [^%.]-for ([%d,]+) to ([%d,]+)", "[Hh]eal[singed]* [^%.]-for ([%d,]+)",
		"[Hh]eals? ([%d,]+)", "[Hh]eals? [^%.]-of ([%d,]+)", "[Rr]estores? ([%d,]+) to ([%d,]+) health",
		"[Rr]estores? ([%d,]+) health", "[Rr]estores ([%d,]+) to ([%d,]+) life", "[Rr]estores ([%d,]+) life",
		"[Hh]eals [%a ]-([%d,]+) health", "[Gg]ives ([%d,]+) health", "[Rr]ecover[sing]* ([%d,]+) health" } },
	-- a drink, or a mana potion
	{ "Mana", { "[Rr]estores ([%d,]+) to ([%d,]+) mana", "[Rr]estores ([%d,]+) mana" } },
	{ "Damage", { "%f[%d%.,]([%d,]+) to ([%d,]+) [%a ]-[Dd]amage", "%f[%d%.,]([%d,]+)%-([%d,]+) [%a ]-[Dd]amage",
		"%f[%d%.,]([%d,]+) %a* ?[Dd]amage", "[Tt]ransfers ([%d,]+) health" } },
}

-- NOT AN AMOUNT (2026-10-17, audit): a number followed by a length of time
-- or a distance, or by the rest of a decimal. Healing Stream Totem lasts
-- "for 1 min that heals ... for 6": the 1 is how long, and the 6 is the heal.
-- NOR A PERCENT, NOR ONE "FOR EACH POINT" OR "PER" SOMETHING (2026-11-17, the
-- record of every class's spells; see M.AMOUNTS)
M.NOT_AMOUNTS = { "^%.%d", "^%s*sec", "^%s*min", "^%s*hours?%f[%A]", "^%s*yards?%f[%A]", "^%s*yd%f[%A]",
	"^%%", "^%s*for each point", "^%s*per %d" }
local function notAnAmount(after)
	for _, p in ipairs(M.NOT_AMOUNTS) do
		if after:find(p) then
			return true
		end
	end
	return false
end

-- How long a description says it lasts, in seconds: the first "for 15 sec",
-- "Lasts 5 sec" or "for 1 min" in it; nil where it says none
function M.LastsFor(text)
	local best, at = nil, nil
	for _, p in ipairs({ "()for (%d+) (%a+)", "()[Ll]asts (%d+) (%a+)" }) do
		for pos, n, unit in text:gmatch(p) do
			if unit:find("^sec") or unit:find("^min") then
				if not at or pos < at then
					best, at = tonumber(n) * (unit:find("^min") and 60 or 1), pos
				end
				break
			end
		end
	end
	return best
end

-- AT NO RATE YOU SET (2026-10-17, audit): a totem that attacks as often as
-- it likes (Searing Totem). It works over time at a rate the words do not
-- give, so it has no DPS.
-- NOR PER MANA (2026-10-18, as Thorns): its 10 is one attack of the dozen
-- or so it makes for the mana, so 0.40 per mana said a twelfth of it.
M.NO_RATE = { "repeatedly" }

-- ON A HIT, NO RATE AT ALL (Josh 2026-10-18: "I'm not sure the 'per mana'
-- makes sense here though, since it is a buff"). Thorns does its 3 each
-- time an enemy strikes the target, so 3 for 35 mana counts one hit of
-- many, and its 10 minutes say nothing of how often. Damage to whoever
-- strikes you (Lightning Shield, Retribution Aura, Fire Shield,
-- Shadowguard), on a block (Holy Shield) and on each swing of your weapon
-- (Seal of Righteousness, Flametongue Weapon) is the same. Such a spell
-- keeps its amount, what one hit does, and has no DPS and no per mana.
-- It is read by the words, so every rank is covered. "A hammer that
-- strikes an enemy" is a hit of your own, and Overpower's "cannot be
-- blocked" and Revenge's "must follow a block" are not damage on a block.
-- AND ON A CHANCE (Josh 2026-11-26: "All ranks of seal of command say 94.7
-- dps"). Seal of Command "gives the Paladin a chance to deal additional Holy
-- damage equal to 70% of normal weapon damage" at every rank; only its
-- Judgement grows. The 94.7 was one such hit over the global cooldown, as
-- if casting the seal did the damage.
M.ON_A_HIT = { "when hit", "when struck", "attackers?", "any %a+ that strikes", "who strikes", "attacks? blocked",
	"each melee attack", "each hit", "chance to deal",
	-- THE REST OF THEM (the same day: "Can we double check all other spells
	-- to make sure we don't have issues like seal of command?"). Every class
	-- spell in the game's own tables was read again, 983 of them, and six
	-- more land on somebody's hit and were given a DPS: Seal of Fury ("causing
	-- melee attacks to deal an additional 11"), Seal of Martyrdom ("each of
	-- your melee attacks"), Earth Shield ("causing attacks to heal"), Sacred
	-- Shield ("each time the target takes damage"), Blessing of Sacrifice
	-- ("damage taken per hit") and a pet's Furious Howl ("their next
	-- Physical attack").
	"melee attacks to deal", "each of your melee attacks", "attacks to heal", "each time the target takes damage",
	"per hit", "next physical attack" }

-- whether `text` has one of `words` in it, each a whole word or words
local function says(text, words)
	local lower = text:lower()
	for _, word in ipairs(words) do
		if lower:find("%f[%a]" .. word .. "%f[%A]") then
			return true
		end
	end
	return false
end

-- A MELEE OR RANGED ABILITY ADDS TO YOUR WEAPON (Josh 2026-10-17, picking
-- "Count weapon damage"). "Causes 3 damage in addition to your normal weapon
-- damage" is the weapon's hit and 3, so the weapon's own damage - the
-- character sheet's, from UnitDamage - is added in; without it a Sinister
-- Strike's per energy was worked out on 3. Read before the spells' patterns,
-- which would take the 3 alone. Each: the pattern, and what it adds to -
-- "plus" the weapon and the number, "share" a share of the weapon and the
-- number, "weapon" the weapon alone.
--
-- A SHARE WITH A POINT IN IT, AND A RANGE ADDED (Josh 2026-11-16, two
-- screenshots: "I think somehow the rank tooltips are reversed... rank 1
-- should be the weakest"). Holy Strike rank 1, "causes 30% weapon damage
-- plus an additional 9 to 12 as Holy damage", read 61; rank 4, "43.2%
-- weapon damage plus an additional 19 to 22", read 4.1. The share was read
-- from digits alone, so 43.2% was taken as 2%. The "additional 9 to 12" was
-- not read at all. Now a share may have a point, and the range is added.
M.WEAPON_AMOUNTS = {
	{ "([%d,]+) damage in addition to your normal weapon damage", "plus" },
	{ "(%d[%d,%.]*)%% weapon damage plus an additional ([%d,]+) to ([%d,]+)", "share" },
	{ "(%d[%d,%.]*)%% weapon damage plus an additional ([%d,]+)", "share" },
	{ "(%d[%d,%.]*)%% weapon damage plus ([%d,]+)", "share" },
	{ "weapon damage plus ([%d,]+)", "plus" },
	{ "[Ii]ncreases ranged damage by ([%d,]+)", "plus", ranged = true },
	{ "[Ii]ncreases melee damage by ([%d,]+)", "plus" },
	{ "[Nn]ext attack by ([%d,]+) damage", "plus" },
	{ "(%d[%d,%.]*)%% weapon damage", "share" },
	-- Seal of Command, "Holy damage equal to 70% of normal weapon damage"
	-- (the spellbook as recorded 2026-11-16: its Judgement's 80 to 85 was
	-- shown as the seal's)
	{ "(%d[%d,%.]*)%% of normal weapon damage", "share" },
	-- Divine Storm, "causes 110% of weapon damage" (the record of every
	-- class's spells, 2026-11-17)
	{ "(%d[%d,%.]*)%% of weapon damage", "share" },
	{ "causing weapon damage", "weapon" },
	{ "deals weapon damage", "weapon" },
}

-- your weapon's lowest and highest hit, as the character sheet says them;
-- nil where the client will not say
function M.WeaponDamage(ranged)
	local fn = ranged and _G.UnitRangedDamage or _G.UnitDamage
	if type(fn) ~= "function" then
		return nil
	end
	local said = { pcall(fn, "player") }
	if not said[1] then
		return nil
	end
	-- the ranged one says its speed first
	local lo, hi = plainLine(said[ranged and 3 or 2]), plainLine(said[ranged and 4 or 3])
	if type(lo) ~= "number" or type(hi) ~= "number" or hi <= 0 then
		return nil
	end
	return lo, hi
end

-- A HUNTER'S SHOT IS THE RANGED WEAPON'S (Josh 2026-11-17, of Chimera Shot
-- and Kill Shot worked out from the melee weapon: "Can we fix the hunter
-- spells as well?"). "You deal 135% weapon damage" does not say which
-- weapon. The spell's range does: a hunter's ability that reaches past
-- M.SHOT_FROM yards is a shot, and one at melee range (Raptor Strike, Carve,
-- Mongoose Bite) is a strike. Only for a hunter: a rogue's Shadowstrike
-- reaches 20 yards and hits with the weapon in hand.
-- `range`: the spell's range as its tooltip says it ("8-35 yd range").
M.SHOT_FROM = 10
function M.IsShot(range)
	if type(range) ~= "string" or type(UnitClass) ~= "function" then
		return false
	end
	local ok, _, class = pcall(UnitClass, "player")
	if not ok or plainLine(class) ~= "HUNTER" then
		return false
	end
	local far = 0
	for n in range:gmatch("%d+") do
		far = math.max(far, tonumber(n) or 0)
	end
	return far > M.SHOT_FROM
end

local function weaponAmount(text, shot)
	for _, w in ipairs(M.WEAPON_AMOUNTS) do
		local _, last, a, b, c = text:find(w[1])
		-- (not a share for each of something: Lacerate bleeds "for 20 damage
		-- over 15 sec plus 10% weapon damage per existing application", and
		-- was read as a hit for 10% of the weapon; 2026-11-17)
		if last and text:find("^ per ", last + 1) then
			last = nil
		end
		if last then
			-- plus: the least it adds; top: the most, where it says a range
			local share, plus = 1, 0
			if w[2] == "plus" then
				plus = number(a) or 0
			elseif w[2] == "share" then
				share, plus = (number(a) or 100) / 100, b and number(b) or 0
			end
			local top = c and number(c) or plus
			-- what it adds to a whole hit of the weapon, for an ability that takes
			-- the place of a swing (M.ReadSpell)
			local bonus = (share == 1 and plus > 0) and plus or nil
			local lo, hi = M.WeaponDamage(w.ranged or shot)
			if not lo then
				-- the weapon unknown: what it adds, and no figures
				return "Damage", plus > 0 and ("+" .. plus) or "weapon", nil, false, false, text:sub(last + 1), bonus
			end
			-- the range in whole numbers, the middle from the weapon's own
			-- (Josh 2026-10-17: "Are we using real spell calculations? Like
			-- backstab says it does 150% weapon damage plus 30"): the middle of
			-- the rounded ends was up to half a point under the sum
			local l, h = math.floor(lo * share + plus), math.floor(hi * share + top + 0.5)
			return "Damage", l == h and tostring(l) or (l .. "–" .. h), (lo + hi) / 2 * share + (plus + top) / 2, false, true,
				text:sub(last + 1), bonus
		end
	end
	return nil
end

-- One amount M.SpellAmount found, as it returns it. An amount each second,
-- or every few, for so long is the whole of it: "26 Arcane damage each
-- second for 3 sec" is 78.
-- EVERY FEW SECONDS, HOWEVER IT SAYS HOW LONG (2026-10-17, audit): "every 1
-- sec. Lasts 15 sec." (Hellfire), "every 1 sec, and ... Lasts 10 sec."
-- (Hurricane), "every 1 second for 6 sec" (Volley), and a totem's "for 1 min
-- that heals ... for 6 every 2 seconds", which says how long before it.
local function amountOf(label, text, lo, hi, after)
	-- how many times it lands, and for how long, where the words say
	local times, lasts = 1, nil
	local each = after:match("^%s*%a*%s*each second for (%d+) sec")
	local every, rest = after:match("^[^%.]-every (%d+) sec%a*%.?(.*)$")
	-- "every second" is every 1 sec (Drain Life, as the Classic database
	-- words it: 2026-10-18)
	if not every then
		rest = after:match("^[^%.]-every second%.?(.*)$")
		every = rest and 1 or nil
	end
	every = tonumber(every)
	if each then
		times, lasts = tonumber(each), tonumber(each)
	elseif every and every > 0 then
		local long = M.LastsFor(rest) or M.LastsFor(text)
		if long then
			times, lasts = math.floor(long / every), long
		end
	end
	if not lasts then
		local n, unit = after:match("^%s*%a*%s*over (%d+) (%a+)")
		-- AFTER SO LONG IS OVER SO LONG (Josh 2026-11-26, the same check).
		-- Bane of Doom "causing 3200 Shadow damage after 1 min" was worked
		-- out over the global cooldown, as if it could be cast again at once.
		if not n then
			n, unit = after:match("^%s*%a*%s*%a*%s*after (%d+) (%a+)")
		end
		if n then
			lasts = tonumber(n) * (unit:find("^min") and 60 or 1)
		end
	end
	-- over time: for how many seconds, or only that it is (M.NO_RATE,
	-- M.ON_A_HIT)
	local hit = says(text, M.ON_A_HIT) or says(text, M.NO_RATE)
	local over = lasts
		or (times > 1 or after:find("^%s*%a*%s*each second") ~= nil or every ~= nil or hit)
	local a, b = number(lo), hi and number(hi)
	if not (a and (not hi or b)) then
		return nil
	end
	local value
	if times > 1 then
		value = b and (a * times .. "–" .. b * times) or tostring(a * times)
	else
		value = (hi and hi ~= lo) and (lo .. "–" .. hi) or lo
	end
	return label, value, ((a + (b or a)) / 2) * times, over, false, after, nil, hit
end

-- Reads what a description does: its tile's label and value ("56–73"), the
-- amount in one number (the middle of a range), whether it works over time
-- (for how many seconds, where it says, or true), whether your weapon's
-- damage is in it, what follows the amount, what it adds to a plain hit of
-- the weapon where that is a number, and whether it lands on a hit, so has
-- no rate (M.ON_A_HIT). Nil where it says no amount.
-- A FINISHING MOVE AT ITS MOST POINTS (Josh 2026-11-17, working down what
-- was left: "Proceed"). A finishing move lists what it does at each number
-- of combo points:
--     1 point  : 6-10 damage
--     ...
--     5 points: 26-30 damage
-- The first amount in the words was taken, so Eviscerate's card said what
-- it does at 1 point, which is how it is used least. The line with the
-- most points is read now, and the card says how many points that is.
-- A line with a percent in it is not such a list (Death Mark's "60% stored,
-- 1,605 damage cap"), and is left to be read as before.
-- Returns how many points, and that line's words; nil where there is no list.
function M.FinisherLine(text)
	local most, words = nil, nil
	for points, rest in text:gmatch("(%d) points?%s*:%s*([^\n]*)") do
		points = tonumber(points)
		if rest:find("%%") then
			return nil
		end
		if points and (not most or points > most) then
			most, words = points, rest
		end
	end
	return most, words
end

-- `shot`: the weapon in it is the ranged one (M.IsShot).
-- For a finishing move, a ninth answer: how many combo points the amount
-- is for (M.FinisherLine).
function M.SpellAmount(text, shot)
	if type(text) ~= "string" then
		return nil
	end
	local points, line = M.FinisherLine(text)
	if points and line and not line:find("%d points?%s*:") then
		local label, value, amount, over, weapon, after, bonus, hit = M.SpellAmount(line, shot)
		if label then
			return label, value, amount, over, weapon, after, bonus, hit, points
		end
	end
	local wl, wv, wa, wo, ww, wafter, wbonus = weaponAmount(text, shot)
	if wl then
		return wl, wv, wa, wo, ww, wafter, wbonus, says(text, M.ON_A_HIT)
	end
	-- AND WHICHEVER KIND IT IS (2026-11-17, Holy Nova: see M.AMOUNTS). Where
	-- two kinds start at the same number, "Heals 66 damage", the kind
	-- listed first has it, as before.
	local best
	for _, kind in ipairs(M.AMOUNTS) do
		-- THE AMOUNT SAID FIRST, WHICHEVER PATTERN FINDS IT (the spellbook as
		-- recorded 2026-11-16). Seal of Fury: "melee attacks ... deal an
		-- additional 11 Holy damage ... Unleashing this Seal's energy inflicts
		-- 54 to 57 Holy damage". The patterns were tried in turn over the
		-- whole description, so the range, which is its Judgement's, was
		-- taken before the 11, which is the seal's. Seal of Righteousness
		-- says a range first and was read as the seal. Now each pattern's
		-- first amount is found and the one that comes first in the words is
		-- kept; where two start at the same place, the earlier pattern's.
		for _, p in ipairs(kind[2]) do
			-- a pattern's first match that is an amount; one that is a length
			-- of time or a distance is passed over (M.NOT_AMOUNTS)
			local from = 1
			while true do
				local first, last, lo, hi = text:find(p, from)
				if not first then
					break
				end
				local after = text:sub(last + 1)
				-- (a comma alone is no amount: "the friendly target, reducing
				-- damage" in Blessing of Sanctuary, 2026-10-18)
				if lo and lo:find("%d") and not notAnAmount(after) then
					-- where the amount itself starts, not the words before it
					local at = text:find(lo, first, true) or first
					if not best or at < best.at then
						-- (without the comma a list goes on with: "281 to 318, then")
						best = { at = at, lo = lo:gsub(",+$", ""), hi = hi and hi:gsub(",+$", ""), after = after, kind = kind[1] }
					end
					break
				end
				from = first + 1
			end
		end
	end
	do
		if best then
			local label, value, amount, over, weapon, after, bonus, hit = amountOf(best.kind, text, best.lo, best.hi, best.after)
			-- AND WHAT THE FIRST FEW ENEMIES TAKE BESIDES (the same record).
			-- Consecration: "doing 16 Holy damage over 8 sec to enemies who
			-- enter the area. The first 4 enemies who enter the area will take
			-- an additional 50 damage over 8 sec." It read 16. One enemy takes
			-- 66, so the 50 is added.
			local more = label == "Damage" and type(amount) == "number" and not best.hi
				and number(best.after:match("[Tt]he first %d+ enemies [^%.]-an additional ([%d,]+) damage"))
			if more then
				amount = amount + more
				value = amount == math.floor(amount) and ("%d"):format(amount) or tostring(amount)
			end
			return label, value, amount, over, weapon, after, bonus, hit
		end
	end
	return nil
end

-- a spell's icon, by its id
function M.SpellIcon(id)
	id = plainLine(id)
	if type(id) ~= "number" then
		return nil
	end
	for _, fn in ipairs({ C_Spell and C_Spell.GetSpellTexture or false, _G.GetSpellTexture or false }) do
		if fn then
			local ok, icon = pcall(fn, id)
			if ok and icon and not (issecretvalue and issecretvalue(icon)) then
				return icon
			end
		end
	end
	return nil
end

-- a spell's icon, by its name (a macro's tooltip, whose id is the macro's)
function M.SpellIconByName(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, name)
		local icon = ok and type(info) == "table" and plainLine(info.iconID) or nil
		if icon then
			return icon
		end
	end
	if _G.GetSpellTexture then
		local ok, icon = pcall(_G.GetSpellTexture, name)
		if ok and icon and not (issecretvalue and issecretvalue(icon)) then
			return icon
		end
	end
	return nil
end

-- the spell a tooltip is showing: its data's id, or the tooltip's answer
local function spellOf(tip, data)
	local id = plainLine(type(data) == "table" and data.id or nil)
	if type(id) == "number" then
		return id
	end
	if tip.GetSpell then
		local ok, _, found = pcall(tip.GetSpell, tip)
		found = ok and plainLine(found) or nil
		if type(found) == "number" then
			return found
		end
	end
	return nil
end

-- the spine and the icon's edge: the theme's accent, or a debuff's own
-- colour (blue magic, purple curse) where the client names its kind
local function spellColour(spell)
	local d = spell and spell.dispel and _G.DebuffTypeColor and _G.DebuffTypeColor[spell.dispel]
	if type(d) == "table" and type(d.r) == "number" then
		return { d.r, d.g, d.b }
	end
	local a = BT.Widgets.ACCENT
	return { a[1], a[2], a[3] }
end

-- Writes `spell` on `tip` (from M.ReadSpell). Returns true.
function M.WriteSpell(tip, spell, icon)
	local I = M.ITEM
	local c = card(tip)
	local sub = table.concat(spell.sub, " · ")
	c.header(spell.name, spell.nameRgb or ITEM_INK, icon, sub, spellColour(spell), spell.figs)
	-- as wide as the name and the line under it, each with its figure, need
	local floor = spell.figs and I.MIN_W or I.PLAIN_W
	local needs = math.min(MAX_W, c.needs(spell.name, sub, spell.figs))
	-- the plain facts - what it does, what it costs, how long it takes - in
	-- cells, their numbers brighter than their words, a cost you cannot pay
	-- in the client's red, in rows as wide as the card (M.FactCells, which
	-- an item's cells are written by too)
	if #spell.facts > 0 then
		c.spacer()
		c.cells(M.FactCells(spell.facts), math.max(floor, needs) - I.INSET)
	end
	-- what it asks of you, then what it does, then anything after: each run
	-- with a little room before it; a description that says no more than
	-- the line of facts is left out
	local was = nil
	for _, r in ipairs(spell.rows) do
		if not r.hidden then
			if r.desc ~= was then
				c.spacer()
				was = r.desc
			end
			-- what it does, beyond the figures, a little smaller and quieter
			-- than they are
			c.row(r.text, r.desc and ITEM_QUIET or r.rgb, r.right, r.rrgb, r.wrap)
			if r.desc then
				BT.UnitTip.SizeLine(tip, c.last(), I.QUIET, nil, "text")
			end
		end
	end
	c.finish(floor, needs)
	return true
end

-- A SPELL OR A BUFF IN THE ITEM CARD'S LOOK (Josh 2026-11-17: "I think we
-- can proceed with the remaining tooltips"; the canvas's "B, chosen" boards
-- have Holy Light and Blessing of Might). Written by the item's card
-- (M.WriteItemB), handed the spell as that card takes things:
--   the band in the spell's colour (a debuff's kind, or the accent), with
--     its picture, its name and the line under it
--   its two figures (damage or healing a second, and per mana) as tiles
--   what it asks of you and what it does, as lines
--   what it costs, how long it takes and how far it reaches, in the foot,
--     where they had been a grid of cells
-- M.WriteSpell is the card before, and is written if this one fails.
-- LAID OUT AS THE GAME'S OWN, AND NO WIDER (Josh 2026-11-17, six
-- screenshots beside the game's Holy Strike: "Some tooltips seem way too
-- wide. Also not sure how I feel about the footer. I think maybe spells
-- content should be arranged more like the default tooltip"). The cost, the
-- cast time, the cooldown and the damage had been one line in the foot,
-- "97.1 damage with your weapon · 13 mana · instant · 10 sec cooldown", and
-- that line made Holy Strike's card 400 wide. The foot is gone from a
-- spell's card. Under the tiles its facts are two to a line as the game
-- has them, in the game's words:
--     13 Mana                 Melee Range
--     Instant              10 sec cooldown
-- then what it comes to ("97.1 damage with your weapon"), then what it
-- does. The range is on its line again and out from under the name.
function M.WriteSpellB(tip, spell, icon)
	local colour = spellColour(spell)
	local sub = {}
	for _, words in ipairs(spell.sub) do
		if not (spell.rangeText and words == spell.range) then
			sub[#sub + 1] = words
		end
	end
	local item = { name = spell.name, quality = spell.nameRgb or ITEM_INK, bandRgb = colour, edgeRgb = colour,
		subText = table.concat(sub, " · "), stats = {}, effects = {}, rest = {}, notes = {}, extraDamage = {},
		rows = {} }
	local group = {}
	for i = 1, 2 do
		local f = spell.figs and spell.figs[i]
		if type(f) == "table" and f[1] then
			group[#group + 1] = { value = f[1], label = f[2], rgb = f[3] }
		end
	end
	if #group > 0 then
		item.more = { tiles = { group } }
	end
	-- the facts in the game's order: what it costs and how far it reaches,
	-- how long it takes and how long until it can be cast again, then any
	-- other (a buff's time left)
	local cost, cast, cooldown, amount, others = nil, nil, nil, nil, {}
	for _, f in ipairs(spell.facts) do
		if f.amount then
			amount = f
		elseif f.label == "Cast" then
			cast = f
		elseif f.label == "Cooldown" then
			cooldown = f
		elseif f.label and not cost then
			cost = f
		else
			others[#others + 1] = f
		end
	end
	local halves = {}
	for _, f in ipairs({ cost or false, spell.rangeText and { text = spell.rangeText } or false, cast or false,
		cooldown or false }) do
		if f then
			halves[#halves + 1] = f
		end
	end
	for _, f in ipairs(others) do
		halves[#halves + 1] = f
	end
	for i = 1, #halves, 2 do
		local left, right = halves[i], halves[i + 1]
		item.rows[#item.rows + 1] = { text = left.text, rgb = left.rgb or ITEM_INK, right = right and right.text or nil,
			rrgb = right and (right.rgb or ITEM_INK) or nil }
	end
	local gap = #item.rows > 0
	if amount then
		item.rows[#item.rows + 1] = { text = amount.text, rgb = ITEM_INK, gap = gap }
		gap = false
	end
	local first = true
	for _, r in ipairs(spell.rows) do
		if not r.hidden then
			item.rows[#item.rows + 1] = { text = r.text, rgb = r.desc and ITEM_QUIET or r.rgb, right = r.right, rrgb = r.rrgb,
				wrap = r.wrap, small = r.desc, gap = first and (gap or amount ~= nil) }
			first = false
		end
	end
	return M.WriteItemB(tip, item, icon, nil)
end

-- WHAT THE CLIENT WROTE, FOR CLAUDE (the Testing page's Record button). The
-- spell and buff tooltips were built from the client's strings without one
-- in hand, so the last few of each kind are kept as they came, and written
-- into the saved file on Record.
M.SEEN_MOST = 6
M.seen = { item = {}, spell = {}, aura = {}, macro = {}, object = {}, unit = {} }
function M.Seen(kind, data)
	local list = M.seen[kind]
	if not (list and type(data) == "table" and type(data.lines) == "table") then
		return
	end
	local first = type(data.lines[1]) == "table" and plainLine(data.lines[1].leftText) or nil
	for i = #list, 1, -1 do
		if list[i].first == first then
			table.remove(list, i)
		end
	end
	table.insert(list, 1, { first = first, data = data })
	while #list > M.SEEN_MOST do
		table.remove(list)
	end
end

-- EVERY SPELL IN YOUR SPELLBOOK, AND WHAT WAS READ FROM IT (Josh 2026-11-16,
-- after Holy Strike's "43.2% weapon damage" was read as 2%: "Are you sure all
-- the other spells are working, or will we find similar bugs?"). The reader
-- was written from other games' wordings, and this game words some spells
-- its own way. So Record also writes each spell's name, rank and words as
-- the client gives them, beside the label, value and amount M.SpellAmount
-- took from them, for the two to be compared out of the game. It goes in
-- the tooltips' own record, as `book` (a module has one record).
function M.BookRead()
	if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemInfo
		and C_Spell and C_Spell.GetSpellDescription) then
		return nil
	end
	local out = { spells = {} }
	local lo, hi = M.WeaponDamage()
	out.weapon = lo and { lo, hi } or nil
	local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
	for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
		if type(info) == "table" then
			local first = (info.itemIndexOffset or 0) + 1
			for index = first, first + (info.numSpellBookItems or 0) - 1 do
				local ok, item = pcall(C_SpellBook.GetSpellBookItemInfo, index, bank)
				local id = ok and type(item) == "table" and plainLine(item.actionID or item.spellID) or nil
				if type(id) == "number" then
					local okText, text = pcall(C_Spell.GetSpellDescription, id)
					text = okText and plainLine(text) or nil
					local one = { id = id, name = plainLine(item.name), rank = plainLine(item.subName),
						passive = plainLine(item.isPassive), words = text }
					if type(text) == "string" then
						local okRead, label, value, amount, over, weapon = pcall(M.SpellAmount, text)
						if okRead then
							one.label, one.value, one.amount, one.over, one.weapon = label, value, amount, over, weapon
						else
							one.err = tostring(label)
						end
					end
					out.spells[#out.spells + 1] = one
				end
			end
		end
	end
	return out
end

-- AND EVERY OTHER CLASS'S (Josh 2026-11-16: "Was this only paladin? What
-- about all the other classes?"). The game describes any spell by its id,
-- whoever asks. BT.ClassSpells (ClassSpellData.lua, made from the client's
-- own tables) has the id of every spell in every class's skill lines, so
-- one character's Record writes them all: each skill line's spells with
-- their words and what M.SpellAmount took from them.
--
-- The game has not always got a spell's words ready the first time it is
-- asked. Those are asked for and counted in `waiting`; a second Record a few
-- seconds later has them.
--
-- THE LIST OF IDS IS NOT SHIPPED (2026-11-17, the check done). It is 35 KB
-- that a player has no use for. With no BT.ClassSpells this does nothing.
-- To run the check again, after a patch that rewords spells: make the list
-- with scripts/make-class-spells.py and add Modules\Tooltips\ClassSpellData.lua
-- to BeebMod.toc above this file, for as long as the check takes.
--
-- A SPELL WITH NO WORDS IS NOT ONE TO WAIT FOR (Josh 2026-11-17, a screenshot
-- of six Records: "1937 class spells read, 1619 not ready", then 1997 and
-- 1559, then 1937 and 1619 again: "Not sure this is working"). About 1,600
-- of the ids are spells the game has and describes with nothing: passives,
-- hidden parts of other spells. Every one with a name and no words was
-- counted as not ready, so the count could never reach 0. Now the game is
-- asked whether it has the spell's data (C_Spell.IsSpellDataCached). With
-- the data and no words, the spell is counted in `wordless` and not waited
-- for.
function M.ClassesRead()
	if not (BT.ClassSpells and C_Spell and C_Spell.GetSpellDescription) then
		return nil
	end
	local out = { lines = {}, waiting = 0, spells = 0, wordless = 0 }
	for _, line in ipairs(BT.ClassSpells) do
		local list = {}
		for _, id in ipairs(line[2]) do
			local okText, text = pcall(C_Spell.GetSpellDescription, id)
			text = okText and plainLine(text) or nil
			local okName, name = pcall(C_Spell.GetSpellName or tostring, id)
			name = okName and plainLine(name) or nil
			if type(text) == "string" and text ~= "" then
				local one = { id = id, name = name, words = text }
				if C_Spell.GetSpellSubtext then
					local okRank, rank = pcall(C_Spell.GetSpellSubtext, id)
					one.rank = okRank and plainLine(rank) or nil
				end
				local okRead, label, value, amount, over, weapon = pcall(M.SpellAmount, text)
				if okRead then
					one.label, one.value, one.amount, one.over, one.weapon = label, value, amount, over, weapon
				else
					one.err = tostring(label)
				end
				list[#list + 1] = one
				out.spells = out.spells + 1
			elseif name then
				local okHas, has = false, nil
				if C_Spell.IsSpellDataCached then
					okHas, has = pcall(C_Spell.IsSpellDataCached, id)
				end
				if okHas and plainLine(has) == true then
					-- the game has all it has of this spell, and no words
					out.wordless = out.wordless + 1
				elseif C_Spell.RequestLoadSpellData then
					-- a spell the game has, its words not ready
					pcall(C_Spell.RequestLoadSpellData, id)
					out.waiting = out.waiting + 1
				end
			end
		end
		out.lines[#out.lines + 1] = { name = line[1], spells = list }
	end
	return out
end

function M.Dump()
	local out = { at = U.Now(), build = (GetBuildInfo and select(1, GetBuildInfo())) or "?" }
	local n = 0
	for kind, list in pairs(M.seen) do
		out[kind] = {}
		for _, seen in ipairs(list) do
			local lines = {}
			for _, line in ipairs(seen.data.lines) do
				if type(line) == "table" then
					lines[#lines + 1] = {
						type = plainLine(line.type), shown = plainLine(line.lineIndex),
						-- what a macro's line names, where it names something
						tooltipType = plainLine(line.tooltipType), tooltipID = plainLine(line.tooltipID),
						left = plainLine(line.leftText), right = plainLine(line.rightText),
						leftColor = colourOf(line.leftColor), rightColor = colourOf(line.rightColor),
						wrap = plainLine(line.wrapText),
					}
				end
			end
			out[kind][#out[kind] + 1] = { id = plainLine(seen.data.id), type = plainLine(seen.data.type), lines = lines }
			n = n + 1
		end
	end
	local okBook, book = pcall(M.BookRead)
	out.book = okBook and book or nil
	local okClasses, classes = pcall(M.ClassesRead)
	out.classes = okClasses and classes or nil
	if out.classes then
		U.Print(("Records: %d class spells read, %d with no description, %d not ready. %s"):format(classes.spells,
			classes.wordless, classes.waiting,
			classes.waiting > 0 and "Press Record again in a few seconds." or "That is all of them."))
	end
	BT.EnsureBound()
	BeebModDB.tooltipsDump = out
	return n
end
BT.Record("tooltipsDump", M.Dump, "tooltips")

-- A WORLD OBJECT'S TOOLTIP, KEPT FOR THE RECORD as the others are. The game
-- hands an object's tooltip to addons under a type of its own.
do
	local DT = Enum and Enum.TooltipDataType
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and DT and DT.Object ~= nil then
		pcall(TooltipDataProcessor.AddTooltipPostCall, DT.Object, function(_, data)
			if BT.Enabled("tooltips") then
				pcall(M.Seen, "object", data)
			end
		end)
	end
end

-- Whether the tooltip shows an enemy's ability: the Expedition's enemy pages
-- mark their ability icons so (Modules/Expedition/Window.lua, V.SpellIcons)
function M.ShowsEnemyAbility(tip)
	if not tip.GetOwner then
		return false
	end
	local ok, owner = pcall(tip.GetOwner, tip)
	return ok and type(owner) == "table" and owner.beebEnemyAbility == true
end

-- A TALENT'S NAME (Josh 2026-11-10: "Seem to be missing skill names on some
-- talent tooltips", Seal of Command named "60 Mana"). The talent window
-- writes a talent's name and rank itself, then adds the spell's lines under
-- them (Blizzard_TalentDisplay.lua, AppendInfo "GetTraitEntry"). The spell's
-- lines start with its cost, so the card took the cost for the name. When a
-- spell's first line is not the tooltip's first, the lines above it are read
-- off the tooltip: the first is the name, a rank goes under it, and any
-- other line comes before the spell's rows.
-- Returns the head for M.ReadSpell; false when the spell's lines come first;
-- nil when the lines above cannot be read.
M.RANK_LINES = { shape("TALENT_BUTTON_TOOLTIP_RANK_FORMAT", "Rank %s/%s"),
	shape("TALENT_BUTTON_TOOLTIP_RANK_NO_MAX_FORMAT", "Rank %s"), "^Rank %d+/%d+$", "^Rank %d+$" }
function M.AppendedHead(tip, data)
	local first = nil
	for _, line in ipairs(type(data) == "table" and type(data.lines) == "table" and data.lines or {}) do
		local i = type(line) == "table" and plainLine(line.lineIndex) or nil
		if type(i) == "number" then
			first = i
			break
		end
	end
	if not first or first <= 1 then
		return false
	end
	local head = { sub = {}, rows = {} }
	for i = 1, first - 1 do
		local fs = lineOf(tip, i)
		local text = fs and fs.GetText and known(fs:GetText())
		local words = type(text) == "string" and M.Bare(text):match("^%s*(.-)%s*$") or ""
		if words ~= "" then
			local rgb = nil
			if fs.GetTextColor then
				local ok, r, g, b = pcall(fs.GetTextColor, fs)
				rgb = ok and colourOf({ r = r, g = g, b = b }) or nil
			end
			local rank = false
			for _, p in ipairs(M.RANK_LINES) do
				rank = rank or words:find(p) ~= nil
			end
			if not head.name then
				head.name, head.rgb = words, rgb
			elseif rank then
				head.sub[#head.sub + 1] = words
			else
				head.rows[#head.rows + 1] = { text = words, rgb = (rgb == nil or isGold(rgb)) and ITEM_INK or rgb,
					wrap = true, desc = false }
			end
		end
	end
	return head.name and head or nil
end

function M.ComposeSpell(tip, data, kind)
	-- appended under lines the tooltip already had (a talent): read their
	-- name. A second block the same tooltip adds ("Next rank:") is left as
	-- the client wrote it, under the card.
	local head = nil
	-- a trainer's recipe, with the made item inside it: a recipe's card
	if kind == "spell" and M.TILES_LOOK then
		local recipe = M.TrainerRecipe(data)
		if recipe and M.ReadRecipe(recipe, false) then
			M.ComposeItem(tip, recipe)
			return
		end
	end
	if kind == "spell" then
		head = M.AppendedHead(tip, data)
		if head == nil or (head and tip.beebsSpellCard) then
			return
		end
		head = head or nil
	end
	-- whatever a unit left on the tooltip goes, as for an item
	local s = skins[tip]
	if s then
		s.wantEdge, s.wantTop, s.extraBottom, s.ours = nil, nil, nil, nil
	end
	if tip.SetMinimumWidth then
		pcall(tip.SetMinimumWidth, tip, 0)
	end
	M.Seen(kind, data)
	-- another addon's lines, read off the lines the data drew before a macro's
	-- data is swapped for its spell's (M.OthersLines)
	local others = M.OthersLines(tip, data)
	-- A MACRO SHOWING A SPELL is written as the spell; one showing an item,
	-- or only its own name, is left as the client drew it. Its data's id is
	-- the macro's, not the spell's, so its picture is found by the spell's
	-- name.
	-- NAMED, NOT WRITTEN (Josh 2026-10-17: "The macro tooltip #showtooltip is
	-- still not using our tooltip"): the client's data for a macro may only
	-- name what it shows, as its first line's tooltipType and tooltipID; a
	-- spell named so is read from the spell's own tooltip, whose lines say
	-- nothing of where they were drawn (`fresh`)
	local byName, fresh, id = false, false, nil
	if kind == "macro" then
		local LT = (Enum and Enum.TooltipDataLineType) or {}
		local DT = (Enum and Enum.TooltipDataType) or {}
		local lines = type(data) == "table" and type(data.lines) == "table" and data.lines or {}
		local head = type(lines[1]) == "table" and lines[1] or {}
		local namedType, namedID = plainLine(head.tooltipType), plainLine(head.tooltipID)
		local first = plainLine(head.type)
		if namedType ~= nil and DT.Spell ~= nil and namedType == DT.Spell and type(namedID) == "number"
			and C_TooltipInfo and C_TooltipInfo.GetSpellByID then
			local ok, own = pcall(C_TooltipInfo.GetSpellByID, namedID)
			if not (ok and type(own) == "table") then
				return
			end
			data, fresh, id = own, true, namedID
		elseif (namedType ~= nil and namedType ~= DT.Spell) or #lines < 2 or (first ~= nil and first == LT.ItemName) then
			-- an item, or only the macro's own name: the client's
			return
		else
			byName = true
		end
		kind = "spell"
	end
	local spell = M.ReadSpell(data, kind, fresh, M.ShowsEnemyAbility(tip), head)
	if spell then
		for _, row in ipairs(others or {}) do
			spell.rows[#spell.rows + 1] = { text = row.text, rgb = row.rgb or ITEM_INK, right = row.right, rrgb = row.rrgb,
				desc = false }
		end
	end
	if spell and tip.ClearLines and tip.AddLine then
		local icon = (id and M.SpellIcon(id)) or (byName and M.SpellIconByName(spell.name))
			or M.SpellIcon(spellOf(tip, data))
		-- the new look first, the card before if it fails (as an item's)
		local ok, err = false, nil
		if M.TILES_LOOK then
			ok, err = pcall(M.WriteSpellB, tip, spell, icon)
			if not ok then
				BT.Err("tooltips.WriteSpellB: " .. tostring(err))
			end
		end
		if not ok then
			ok, err = pcall(M.WriteSpell, tip, spell, icon)
		end
		if not ok then
			BT.Err("tooltips.spell: " .. tostring(err))
		end
		-- until the tooltip is cleared for something else
		if head then
			tip.beebsSpellCard = true
		end
	end
	-- dressed after the rebuild, as an item is (M.ComposeItem)
	s = M.Dress(tip, true)
	if s then
		local a = spellColour(spell)
		s.accent:SetColorTexture(a[1], a[2], a[3], 0.9)
		s.accent:Show()
		M.LeftBar(s)
	end
	quietFooter(tip)
	shadowTitle(tip)
	if tip.Show then
		M.composing = true
		pcall(tip.Show, tip)
		M.composing = false
	end
	repad(tip, skins[tip], true)
end

BT.OnSpellTooltip("tooltips", 0, M.ComposeSpell)

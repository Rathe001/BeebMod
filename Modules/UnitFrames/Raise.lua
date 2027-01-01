-- Who is being brought back right now (Josh 2026-12-31: "I'd also like an
-- indicator to show if a player is in the process of getting resurrected.
-- Right now we only show if they have a pending one").
--
-- The resurrection icon on a cell comes from UnitHasIncomingResurrection,
-- and nothing in the client says that one is being cast. But every group
-- cell can hear its own member's casts, a friend's spell id reads plainly,
-- and the member's target says who it is for. So: a member starts one of the
-- spells below, and the dead cell they have targeted gets the same icon,
-- pulsing, until the cast ends. The steady icon is then the client's.
--
-- WHAT IT CANNOT SEE: a cast by somebody out of range (the client sends
-- none), and one aimed by mouseover, since the caster's target is then
-- somebody else. Your own cast says its target's name (UNIT_SPELLCAST_SENT),
-- so yours is right either way.
--
-- WHETHER TWO UNITS ARE ONE CAN BE A SECRET. The answer is then kept as it
-- came, and only handed to a texture's alpha (F.AlphaFrom). Two healers can
-- be casting at once and secrets cannot be added up, so each cast has a
-- texture of its own on the cell.
-- NOT SEEN IN GAME YET.
local _, BT = ...
local CreateFrame, C_Timer = BT.Cpu.For("Modules/UnitFrames/Raise.lua")

local F = BT.UnitFrames
local R = {}
F.Raise = R

-- every spell with a cast time that brings a dead player back, from the
-- client's tables (SpellEffect 329 and 18, build 1.60.1.71619). Not the
-- soulstones, which are put on the living.
R.SPELLS = {}
for _, id in ipairs({
	2006, 2010, 10880, 10881, 20770, 1284777, 1326514, -- Resurrection
	7328, 10322, 10324, 20772, 20773, 1326265, 1326612, 1326615, -- Redemption
	2008, 20609, 20610, 20776, 20777, 1326267, 1326618, 1326619, -- Ancestral Spirit
	20484, 20739, 20742, 20747, 20748, -- Rebirth
	437138, 1237948, 1237949, 1237950, 1237951, 1326266, 1326597, 1326604, -- Revive
	8342, 22999, 435532, 10850, 430318, -- jumper cables, a staff, smelling salts, Reintegration
}) do
	R.SPELLS[id] = true
end

R.MAX = 4 -- casts shown at once
R.LONGEST = 15 -- seconds, after which a cast whose end was never heard is over
R.PULSE, R.LOW = 0.6, 0.25

-- { who = the caster's unit, guid = the cast's, on = { [unit] = true, false
-- or a secret } }
R.casts = {}

local function secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function ask(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, v = pcall(fn, ...)
	if ok then
		return v
	end
	return nil
end

-- an answer that can be compared, or nil
local function plain(fn, ...)
	local v = ask(fn, ...)
	if secret(v) then
		return nil
	end
	return v
end

-- whether the caster's spell is for this unit: true, false, a secret, or nil
function R.IsFor(caster, unit, sent)
	if sent then
		local src = F.Source(unit)
		local full, short = src:FullName(), src:Name()
		if not secret(full) and not secret(short) and (full or short) then
			return sent == full or sent == short
		end
	end
	local target = F.TargetOf(caster)
	local a, b = plain(UnitGUID, target), plain(UnitGUID, unit)
	if a and b then
		return a == b
	end
	return ask(UnitIsUnit, target, unit)
end

local function cells()
	local mod = BT.GetModule("unitframes")
	return mod and mod.GroupCells and mod.GroupCells() or {}
end

-- the cells it may be on: the dead, and any still showing it
local function repaint()
	for _, b in ipairs(cells()) do
		if b.raise and b:IsVisible() then
			local src = F.Source(b.bmUnit)
			if b.raise:IsShown() or src:Dead() then
				F.Paint(b, src)
			end
		end
	end
end

local function drop(who)
	for i = #R.casts, 1, -1 do
		if R.casts[i].who == who then
			table.remove(R.casts, i)
			return true
		end
	end
	return false
end

function R.Clear()
	if #R.casts > 0 then
		R.casts = {}
		repaint()
	end
end

function R.Start(who, guid, spellID)
	local had = drop(who)
	if spellID == nil or secret(spellID) or not R.SPELLS[spellID] then
		if had then
			repaint()
		end
		return false
	end
	local cast = { who = who, guid = not secret(guid) and guid or nil, on = {} }
	local function aim(sent)
		local found = false
		for _, b in ipairs(cells()) do
			local unit = b.bmUnit
			if b.raise and F.Source(unit):Dead() then
				local v = R.IsFor(who, unit, sent)
				cast.on[unit] = v
				found = found or secret(v) or v == true
			end
		end
		return found
	end
	-- your own by the name it was sent to; if that is nobody here (a name
	-- written some other way), by your target as anyone's is
	if not (who == "player" and R.sent and aim(R.sent)) then
		aim(nil)
	end
	R.casts[#R.casts + 1] = cast
	while #R.casts > R.MAX do
		table.remove(R.casts, 1)
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(R.LONGEST, function()
			for i, c in ipairs(R.casts) do
				if c == cast then
					table.remove(R.casts, i)
					repaint()
					return
				end
			end
		end)
	end
	repaint()
	return true
end

function R.Stop(event, who, guid)
	for _, c in ipairs(R.casts) do
		if c.who == who then
			-- another key pressed mid-cast fails that spell, not this one
			local same = c.guid ~= nil and guid ~= nil and not secret(guid) and c.guid == guid
			if event == "UNIT_SPELLCAST_FAILED" and not same then
				return false
			end
			drop(who)
			repaint()
			return true
		end
	end
	return false
end

-- a cell's own member casting (F.OnUnitEvent). You are "raid7" on your raid
-- cell and "player" on your own frame: one caster, not two.
R.EVENTS = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_FAILED = true,
	UNIT_SPELLCAST_INTERRUPTED = true }
function R.Hear(event, unit, guid, spellID)
	if event ~= "UNIT_SPELLCAST_START" and #R.casts == 0 then
		return false
	end
	-- the spell first: this is heard for every cast of forty people
	if event == "UNIT_SPELLCAST_START" and #R.casts == 0
		and (spellID == nil or secret(spellID) or not R.SPELLS[spellID]) then
		return false
	end
	if unit ~= "player" and plain(UnitIsUnit, unit, "player") then
		unit = "player"
	end
	if event == "UNIT_SPELLCAST_START" then
		return R.Start(unit, guid, spellID)
	end
	return R.Stop(event, unit, guid)
end

-- the icon's place on a cell, made once (F.Dress)
function R.Dress(b, side)
	local f = CreateFrame("Frame", nil, b.top)
	f:SetAllPoints()
	f.icons = {}
	for i = 1, R.MAX do
		local t = f:CreateTexture(nil, "OVERLAY")
		t:SetSize(side, side)
		t:SetPoint("CENTER", b.health, "CENTER")
		F.SetIcon(t, F.CALL.rez)
		t:Hide()
		f.icons[i] = t
	end
	local ok, group = pcall(f.CreateAnimationGroup, f)
	if ok and group then
		pcall(function()
			local fade = group:CreateAnimation("Alpha")
			fade:SetFromAlpha(1)
			fade:SetToAlpha(R.LOW)
			fade:SetDuration(R.PULSE)
			group:SetLooping("BOUNCE")
			f.pulse = group
		end)
	end
	f:Hide()
	b.raise = f
	return f
end

-- the cell's icons from the casts going on. True when one is plainly for
-- them: the steady icon gives way to it (F.Paint).
function R.Paint(b, src)
	local f = b.raise
	local dead = src:Dead()
	local any, sure = false, false
	for i, t in ipairs(f.icons) do
		local v = nil
		if dead then
			if src.Raising then
				v = i == 1 and src:Raising() or nil
			elseif R.casts[i] then
				v = R.casts[i].on[b.bmUnit]
			end
		end
		local show = false
		if v ~= nil then
			show = secret(v) or v == true
			sure = sure or (not secret(v) and v == true)
		end
		if show then
			F.AlphaFrom(t, v, 1, 0)
			any = true
		end
		t:SetShown(show)
	end
	if any ~= f:IsShown() then
		f:SetShown(any)
		if f.pulse then
			if any then
				f.pulse:Play()
			else
				f.pulse:Stop()
			end
		end
	end
	return sure
end

-- your own cast names its target before it starts
R.ear = CreateFrame("Frame")
pcall(R.ear.RegisterUnitEvent, R.ear, "UNIT_SPELLCAST_SENT", "player")
-- everybody's token can be somebody else's after this
pcall(R.ear.RegisterEvent, R.ear, "GROUP_ROSTER_UPDATE")
R.ear:SetScript("OnEvent", function(_, event, _, target)
	if event == "UNIT_SPELLCAST_SENT" then
		R.sent = nil
		if type(target) == "string" and not secret(target) and target ~= "" then
			R.sent = target
		end
	else
		R.Clear()
	end
end)

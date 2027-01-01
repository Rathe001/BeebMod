-- Enemy nameplates in the toolkit's clothes (Josh 2026-10-03).
--
-- "I think it's time we make a Nameplates module. We can make these much
-- cleaner than the default so they are easier to read." The look is D on the
-- nameplates design canvas: the level in a tab at the left, the name and the
-- health's share inside the bar, and the rest the unit frames' own - the
-- threat ring, the white outline round your target, gold or silver brackets
-- on an elite or a rare, the cast bar under it, and your damage over time in
-- short lanes above it.
--
-- THE GAME'S PLATE, OUR FRAME ON IT. The plate is still the client's: it
-- finds the enemy, places, scales and fades the plate, and takes the click.
-- What it draws on the plate is a "unit frame" it lends each plate from a
-- pool while the enemy is in view; that is put at no alpha, and one of our
-- unit frames (Modules/UnitFrames/Unit.lua, kind "plate") sits on the plate in
-- its place, reading the same secret health the same way and hearing the
-- same events as every other frame of ours. When the enemy goes the client's
-- frame goes back to its pool as it came.
--
-- MADE BEFORE A FIGHT. The lanes are the client's aura containers, which may
-- only be made out of combat, so a frame is made for each of the M.PLATES
-- tokens ("nameplate1" and on, all forty since 2026-11-11) when the module
-- comes on, and after that only moved, shown and hidden - which the client
-- allows in a fight. An enemy whose frame could not be made yet (the module
-- switched on in a fight) keeps the game's own plate until the fight ends.
--
-- A FRIEND'S PLATE IS ITS NAME (Josh 2026-10-04: "Can we add friendly
-- nameplates as well? They should look distinct and more simple than enemy
-- nameplates to reduce clutter on screen"; A on the friendly nameplates
-- canvas, "look good... lets proceed"). No bar, no figures: a player's name
-- in their class colour, an NPC's in the friendly green, and a white line
-- under your target's. A player's level stands before the name (the same
-- day: "Can we add level to friendly players?"), and under an NPC's name its
-- title, or a pet's owner (M.OwnerTag). Below full health a thin bar shows
-- under the name (M.PaintFriendHealth). A plate the client keeps from addons (a
-- "forbidden" one, as a friend's in an instance) is left as the game draws it.
local _, BT = ...
local CreateFrame, C_Timer, hooksecurefunc = BT.Cpu.For("Modules/Nameplates/Nameplates.lua")

local F = BT.UnitFrames

local M = BT.Module({
	key = "nameplates",
	feature = "unitframes",
	title = "Nameplates",
	order = 58.6,
})

-- how many enemies at once wear ours.
-- ALL FORTY (2026-11-11, audit): it was twenty, and the game hands out forty
-- plates (M.MAX_PLATES) to enemies and friends alike. With friends' names and
-- minions on, an enemy often came in on a plate past the twentieth and kept
-- the game's own plate, beside others wearing ours.
M.PLATES = 40
-- how far the others step back while you have a target
M.DIM = 0.7
-- the alpha the client gives the highlight on its target's plate (its XML)
local HIGHLIGHT = 0.25

-- [token] = our frame for that plate
M.skins = {}
-- [token] = the client's frame we put away, to give back
M.lent = {}

local function inCombat()
	return InCombatLockdown and InCombatLockdown() or false
end

-- FIXED, NOT ASKED (the settings canvas, Josh 2026-10-04: "This addon is
-- supposed to be an opinionated solution, not fully customizable"). The other enemies dimmed while you have a target.
M.FIXED = { dim = true }

local function opt(name, fallback)
	if M.FIXED[name] ~= nil then
		return M.FIXED[name]
	end
	local s = BT.settings and BT.settings.nameplates
	if not s or s[name] == nil then
		return fallback
	end
	return s[name]
end
M.Opt = opt

function M.SetOpt(name, value)
	BT.EnsureBound()
	BT.settings.nameplates = BT.settings.nameplates or {}
	BT.settings.nameplates[name] = value
end

-- THE OTHERS STEP BACK (always, since the settings canvas fixed it on,
-- 2026-10-04): read by a plate's paint (Unit.lua, paintRange), the alpha the
-- others go to, or nil for none
F.PlateDim = function()
	if not BT.Enabled("nameplates") then
		return nil
	end
	return M.DIM
end

function M.Token(i)
	return "nameplate" .. i
end

-- WHERE YOUR TARGET'S DAMAGE GOES (2026-10-17, audit): true while your
-- target's plate wears ours with lanes on it, so the target frame puts its
-- own out of sight (Timers.lua, T.PaintTargetDots). The plate is matched as a
-- frame: a plate's own token is empty on this client.
F.TargetOnPlate = function()
	if not BT.Enabled("nameplates") then
		return false
	end
	local plate = M.PlateOf("target")
	if not plate then
		return false
	end
	for _, s in pairs(M.skins) do
		if s.bmPlate == plate and s:IsShown() then
			local set = s.bmAuras
			return (set and set.timers and set.timers.dot) and true or false
		end
	end
	return false
end

-- the target frame's lanes told, after a plate came, went or changed hands
local function targetDots()
	if F.Timers and F.Timers.PaintTargetDots then
		F.Timers.PaintTargetDots()
	end
end

-- ---------------------------------------------------------------------------
-- Our frames, made once
-- ---------------------------------------------------------------------------

-- the frame for one token, made out of combat only
function M.Make(token)
	local s = M.skins[token]
	if s or inCombat() then
		return s
	end
	s = F.Build(UIParent, "plate", nil, false)
	-- the plate takes the click, not us
	s:EnableMouse(false)
	s:Hide()
	s.bmUnit = token
	-- the lanes, on the same token (Auras.lua, Timers.lua)
	if F.Auras then
		F.Auras.Attach(s, "plate")
	end
	F.Bind(s, token)
	M.skins[token] = s
	return s
end

function M.MakeAll()
	if inCombat() then
		M.makeAfter = true
		return 0
	end
	M.makeAfter = nil
	local n = 0
	for i = 1, M.PLATES do
		if M.Make(M.Token(i)) then
			n = n + 1
		end
	end
	-- your stacks on an enemy, on every plate: asked what you have ONCE (the
	-- review, 2026-12-01: each of the forty plates asked as it was made)
	if M.StackRows then
		pcall(M.StackRows)
	end
	return n
end

-- ---------------------------------------------------------------------------
-- On a plate, and off it
-- ---------------------------------------------------------------------------

-- the client's plate for a token, or nil (a forbidden one is not handed out)
function M.PlateOf(token)
	local np = _G.C_NamePlate
	if not (np and np.GetNamePlateForUnit) then
		return nil
	end
	local ok, p = pcall(np.GetNamePlateForUnit, token)
	if ok and type(p) == "table" then
		return p
	end
	return nil
end

-- AND KEPT AT NO ALPHA (Josh 2026-10-03: "the default bar is not hidden").
-- The client sets its frame's alpha itself: CompactUnitFrame_UpdateCenterStatusIcon
-- ends by putting it back to full, and that runs when the enemy's flags
-- change - as it goes into a fight - and as it crosses a distance. So each
-- of its frames we have put away is watched, and put back to nothing
-- whenever anything sets it while it is ours.
M.away = setmetatable({}, { __mode = "k" })
local watched = setmetatable({}, { __mode = "k" })
local holding = false

local function keepAway(uf)
	if holding or not M.away[uf] then
		return
	end
	holding = true
	pcall(uf.SetAlpha, uf, 0)
	holding = false
end

-- the client's frame we put away for a token, back as it came, to go back
-- to the client's pool
local function giveBack(token)
	local uf = M.lent[token]
	if not uf then
		return
	end
	M.lent[token] = nil
	-- not ours any more: let go before it is set, or the watch puts it away again
	M.away[uf] = nil
	pcall(uf.SetAlpha, uf, 1)
	local glow = uf.selectionHighlight
	if type(glow) == "table" and glow.SetAlpha then
		pcall(glow.SetAlpha, glow, HIGHLIGHT)
	end
end

-- the client's own frame on the plate, at no alpha; its target highlight
-- ignores its parent's alpha, so that is put away by itself
local function lend(token, plate)
	local uf = plate.UnitFrame
	if type(uf) ~= "table" or not uf.SetAlpha then
		return false
	end
	-- a token handed a new frame without the old one taken back first
	if M.lent[token] and M.lent[token] ~= uf then
		giveBack(token)
	end
	M.away[uf] = true
	if not watched[uf] and hooksecurefunc then
		watched[uf] = true
		pcall(hooksecurefunc, uf, "SetAlpha", keepAway)
	end
	keepAway(uf)
	local glow = uf.selectionHighlight
	if type(glow) == "table" and glow.SetAlpha then
		pcall(glow.SetAlpha, glow, 0)
	end
	M.lent[token] = uf
	return true
end

-- WHERE THE GAME DRAWS ITS BAR (Josh 2026-10-03: "needs moved down a bit so
-- it is in the same spot as the default one"). Centred on the plate, ours sat
-- above the game's: the client draws its health bar low in the plate, on top
-- of the room it keeps for a cast bar. So ours is centred on what the game
-- draws - from its health bar's top left to the top right of its cast bar's
-- room, which is as wide as the bar and the level badge beside it - and lands
-- where the plate always was, whatever size plates are set to. The plate's
-- middle is the fallback, for a build that names those parts differently.
function M.Place(s, plate)
	s:ClearAllPoints()
	local uf = plate.UnitFrame
	local bars = type(uf) == "table" and uf.HealthBarsContainer or nil
	local casts = type(uf) == "table" and uf.CastBarsContainer or nil
	if type(bars) == "table" and type(casts) == "table" then
		local spot = s.bmSpot or CreateFrame("Frame", nil, plate)
		s.bmSpot = spot
		pcall(spot.SetParent, spot, plate)
		spot:ClearAllPoints()
		local ok = pcall(spot.SetPoint, spot, "TOPLEFT", bars, "TOPLEFT", 0, 0)
			and pcall(spot.SetPoint, spot, "BOTTOMRIGHT", casts, "TOPRIGHT", 0, 0)
		if ok then
			s:SetPoint("CENTER", spot, "CENTER", 0, 0)
			return "bar"
		end
		spot:ClearAllPoints()
	end
	s:SetPoint("CENTER", plate, "CENTER", 0, 0)
	return "plate"
end

-- ---------------------------------------------------------------------------
-- Friends: the name and nothing else
-- ---------------------------------------------------------------------------

-- [token] = the name we put on a friend's plate. Plain frames, with no aura
-- containers, so made when they are first wanted, in a fight too.
M.friends = {}

function M.Friend(token)
	local f = M.friends[token]
	if f then
		return f
	end
	f = CreateFrame("Frame", nil, UIParent)
	f:SetSize(200, 16)
	f:EnableMouse(false)
	f.name = f:CreateFontString(nil, "OVERLAY")
	BT.Fonts.Set(f.name, "name", M.FRIEND_SIZE.player, "")
	f.name:SetShadowColor(0, 0, 0, 1)
	f.name:SetShadowOffset(1, -1)
	f.name:SetWordWrap(false)
	f.name:SetPoint("CENTER", f, "CENTER", 0, 0)
	-- a player's level, a size down, before the name; the name stays centred
	f.level = f:CreateFontString(nil, "OVERLAY")
	BT.Fonts.Set(f.level, "name", M.FRIEND_SIZE.level, "")
	f.level:SetShadowColor(0, 0, 0, 1)
	f.level:SetShadowOffset(1, -1)
	f.level:SetPoint("RIGHT", f.name, "LEFT", -3, 0)
	-- your group's dot or your raid's ring, before the level (M.PaintGroup)
	f.group = f:CreateTexture(nil, "OVERLAY")
	f.group:SetSize(M.GROUP_DOT, M.GROUP_DOT)
	f.group:SetPoint("RIGHT", f.level, "LEFT", -3, 0)
	f.group:SetTexture(M.GROUP_ART)
	f.group:Hide()
	-- an NPC's title or a pet's owner, a size down again, under the name and
	-- your target's line
	f.sub = f:CreateFontString(nil, "OVERLAY")
	BT.Fonts.Set(f.sub, "text", M.FRIEND_SIZE.sub, "")
	f.sub:SetShadowColor(0, 0, 0, 1)
	f.sub:SetShadowOffset(1, -1)
	f.sub:SetWordWrap(false)
	-- their health, under the name, seen only below full (M.PaintFriendHealth)
	local hp = M.FRIEND_HP
	f.hpBack = f:CreateTexture(nil, "BACKGROUND")
	f.hpBack:SetTexture("Interface\\Buttons\\WHITE8X8")
	f.hpBack:SetSize(hp.w + 2, hp.h + 2)
	f.hpBack:SetPoint("TOP", f.name, "BOTTOM", 0, -hp.gap)
	f.hpBack:SetVertexColor(0, 0, 0, 0)
	f.hp = CreateFrame("StatusBar", nil, f)
	f.hp:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	f.hp:SetSize(hp.w, hp.h)
	f.hp:SetPoint("CENTER", f.hpBack, "CENTER", 0, 0)
	f.hp:SetMinMaxValues(0, 1)
	f.hp:SetValue(0)
	f.hp:EnableMouse(false)
	f.hpFill = f.hp:GetStatusBarTexture()
	if f.hpFill then
		f.hpFill:SetVertexColor(0, 0, 0, 0)
	end
	f.sub:SetPoint("TOP", f.hpBack, "BOTTOM", 0, -2)
	-- your target's: a white line under the name
	-- what an NPC does, before its name (M.RoleOf)
	f.role = f:CreateTexture(nil, "OVERLAY")
	f.role:SetSize(M.ROLE_SIZE, M.ROLE_SIZE)
	f.role:SetPoint("RIGHT", f.name, "LEFT", -4, 0)
	f.role:Hide()
	f.under = f:CreateTexture(nil, "OVERLAY")
	f.under:SetColorTexture(1, 1, 1, 1)
	f.under:SetHeight(1)
	f.under:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -1)
	f.under:SetPoint("TOPRIGHT", f.name, "BOTTOMRIGHT", 0, -1)
	-- A RAID MARK OVER THE NAME (Josh 2026-11-06: "Adding markers to targets
	-- does not seem to work with the nameplates"): only an enemy's plate had
	-- one, so a skull on a friendly NPC or a player showed nowhere. Above the
	-- name, where the game puts its own.
	f.marker = f:CreateTexture(nil, "OVERLAY")
	f.marker:SetSize(M.MARK_SIZE, M.MARK_SIZE)
	f.marker:SetPoint("BOTTOM", f.name, "TOP", 0, 3)
	f.marker:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	f.marker:Hide()
	-- a player's title, over the name, the size of the line under it; a
	-- raid mark goes over the title while there is one (M.PaintTitle)
	f.title = f:CreateFontString(nil, "OVERLAY")
	BT.Fonts.Set(f.title, "text", M.FRIEND_SIZE.sub, "")
	f.title:SetShadowColor(0, 0, 0, 1)
	f.title:SetShadowOffset(1, -1)
	f.title:SetWordWrap(false)
	f.title:SetPoint("BOTTOM", f.name, "TOP", 0, 1)
	f:Hide()
	f.bmUnit = token
	M.friends[token] = f
	return f
end

-- a player's class colour, lifted to read on the ground; an NPC's green.
-- AN NPC STEPS BACK (Josh 2026-10-04: "Able to make NPCs distinct from
-- players? They should be less noticeable, but still readable"): a softer
-- green, in the lighter face, a size down; a player's name stays the name
-- face at 11. A pet or a minion is not a player, so it is drawn as an NPC.
M.FRIEND_NPC = { 0.56, 0.74, 0.60 }
-- (a player's name 13 and its level 12, Josh 2026-10-04: "can you increase
-- player nameplate name text size?")
M.FRIEND_SIZE = { player = 13, npc = 10, level = 12, sub = 9 }

-- ONE SIZE AT EVERY DISTANCE (Josh 2026-11-21: "Anything we can do about the
-- abrupt text scaling of nameplates?"). The game scales a plate with its
-- distance, and a name on the plate was scaled with it. The game draws text
-- at whole sizes, so the name jumped from one size to the next as a player
-- walked. A friend's name leaves the plate's scale alone and keeps the scale
-- of the rest of the interface. The plate still places it and fades it.
-- LARGER WHEN IT IS YOUR TARGET (Josh 2026-11-26: "When clicking nameplates
-- to select them, it used to zoom slightly. Can we add that back in?"). The
-- game draws its target's plate larger, by its setting nameplateSelectedScale
-- (1.2 as it comes), and a name that left the plate's scale alone lost that
-- with the rest. The name of your target is drawn larger by the same setting.
-- `target`: whether this name is your target's.
M.SELECTED_CVAR, M.SELECTED = "nameplateSelectedScale", 1.2
function M.SelectedScale()
	local get = (_G.C_CVar and _G.C_CVar.GetCVar) or _G.GetCVar
	local ok, said = pcall(function()
		return get and get(M.SELECTED_CVAR)
	end)
	local n = ok and tonumber(said) or nil
	if not n or n < 1 or n > 2 then
		return M.SELECTED
	end
	return n
end

function M.Steady(f, target)
	if type(f.SetIgnoreParentScale) ~= "function" then
		return false
	end
	if not pcall(f.SetIgnoreParentScale, f, true) then
		return false
	end
	local scale = BT.Pill.Number(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale(), 1)
	scale = scale > 0 and scale or 1
	pcall(f.SetScale, f, scale * (target and M.SelectedScale() or 1))
	return true
end

-- the interface's scale changed: every name up now takes the new one (review,
-- 2026-11-21: they kept the old one until their plate came round again)
M.scaleWatch = CreateFrame("Frame")
for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
	pcall(M.scaleWatch.RegisterEvent, M.scaleWatch, event)
end
M.scaleWatch:SetScript("OnEvent", function()
	for token, f in pairs(M.friends or {}) do
		if f.IsShown and f:IsShown() then
			pcall(function()
				M.Steady(f, F.Source(token):IsTarget())
			end)
		end
	end
end)
-- the line under an NPC's name, grey (Josh 2026-10-04: "Can you make the NPC
-- titles gray?"): light enough to read on the ground at its small size
M.FRIEND_SUB = BT.TEXT.quiet
-- and a player's guild under theirs, in the guild chat's green, as on their
-- tooltip (Modules/Tooltips/Tooltips.lua, M.GUILD)
M.FRIEND_GUILD = { 0.25, 1, 0.25 }
function M.FriendColour(src)
	if src:IsPlayer() then
		local r, g, b = BT.Util.ClassColor(src:Class())
		return BT.Util.Bright({ r, g, b })
	end
	return M.FRIEND_NPC[1], M.FRIEND_NPC[2], M.FRIEND_NPC[3]
end

-- A FRIEND'S HEALTH BELOW FULL (Josh 2026-11-07: "Possible to show a health
-- bar on friendly nameplates if they are below 100%?"). A thin bar under the
-- name in the name's colour, on a dark edge. Health is secret, so BeebMod
-- cannot ask whether it is full. The client answers instead: UnitHealthPercent
-- reads the health through a step curve that is the colour below 1 and clear
-- at 1, as it picks a debuff's colour (Modules/UnitFrames/Auras.lua). The
-- space under the name is kept either way, since nothing may move on a
-- secret.
M.FRIEND_HP = { w = 64, h = 3, gap = 3, edge = 0.75 }
M.hpCurves = {}
-- the step curve for a colour (r, g, b, a below full), or nil without curves
function M.HealthCurve(r, g, b, a)
	local key = ("%.3f %.3f %.3f %.3f"):format(r, g, b, a)
	local c = M.hpCurves[key]
	if c ~= nil then
		return c or nil
	end
	M.hpCurves[key] = false
	pcall(function()
		local curve = C_CurveUtil.CreateColorCurve()
		curve:SetType(Enum.LuaCurveType.Step)
		curve:AddPoint(0, CreateColor(r, g, b, a))
		curve:AddPoint(1, CreateColor(r, g, b, 0))
		M.hpCurves[key] = curve
	end)
	return M.hpCurves[key] or nil
end

local function tintBy(tex, token, curve)
	if not (tex and curve) then
		return false
	end
	local ok, done = pcall(function()
		local colour = _G.UnitHealthPercent(token, false, curve)
		tex:SetVertexColor(colour:GetRGBA())
		return true
	end)
	return ok and done == true
end

-- true when the client was given the bar; false leaves it unseen
function M.PaintFriendHealth(f, src)
	if not (f.hp and f.bmUnit) then
		return false
	end
	local token, hp = f.bmUnit, M.FRIEND_HP
	local max, now = src:HealthMax(), src:Health()
	if max ~= nil and now ~= nil then
		pcall(f.hp.SetMinMaxValues, f.hp, 0, max)
		pcall(f.hp.SetValue, f.hp, now)
	end
	local r, g, b = M.FriendColour(src)
	-- (the curve of a colour is found by words made from it: only when the
	-- colour is another one)
	local c = f.bmCurves
	if not (c and c.of == M.hpCurves and c.fill and c.back and c.r == r and c.g == g and c.b == b) then
		c = { of = M.hpCurves, r = r, g = g, b = b, fill = M.HealthCurve(r, g, b, 1), back = M.HealthCurve(0, 0, 0, hp.edge) }
		f.bmCurves = c
	end
	local fill, back = c.fill, c.back
	local shown = max ~= nil and now ~= nil and tintBy(f.hpFill, token, fill) and tintBy(f.hpBack, token, back)
	if not shown then
		if f.hpFill then
			f.hpFill:SetVertexColor(0, 0, 0, 0)
		end
		f.hpBack:SetVertexColor(0, 0, 0, 0)
	end
	return shown and true or false
end

-- ---------------------------------------------------------------------------
-- Whose pet
-- ---------------------------------------------------------------------------
--
-- WHOSE PET (Josh 2026-10-04: "Under player pets, can we tag <Luigi's
-- pet>?"). The game writes the owner on a pet's tooltip, on the line under its
-- name: "Luigi's Pet", "Luigi's Minion". Its own strings for that line
-- (UNITNAME_TITLE_PET and the rest) say which lines are an owner's, in the
-- client's language, so that line is read for a unit a player controls and
-- shown under its name, the kind in lower case as Josh wrote it.
M.OWNER_TITLES = { "UNITNAME_TITLE_PET", "UNITNAME_TITLE_MINION", "UNITNAME_TITLE_GUARDIAN",
	"UNITNAME_TITLE_CHARM", "UNITNAME_TITLE_COMPANION", "UNITNAME_TITLE_CREATION" }
-- and the English ones, for a client missing any
M.OWNER_FORMS = { "%s's Pet", "%s's Minion", "%s's Guardian" }

-- "<Luigi's pet>" from the line "Luigi's Pet", or nil for any other line
-- the patterns an owner's line is matched against, built once (2026-10-05,
-- audit: built again, nine of them, every time a pet's plate was painted)
local ownerPatterns
local function patterns()
	if ownerPatterns then
		return ownerPatterns
	end
	local forms = {}
	for _, key in ipairs(M.OWNER_TITLES) do
		local form = _G[key]
		if type(form) == "string" and form:find("%s", 1, true) then
			forms[#forms + 1] = form
		end
	end
	for _, form in ipairs(M.OWNER_FORMS) do
		forms[#forms + 1] = form
	end
	ownerPatterns = {}
	for i, form in ipairs(forms) do
		ownerPatterns[i] = "^" .. (form:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("%%%%s", "(.+)", 1)) .. "$"
	end
	return ownerPatterns
end

function M.OwnerTag(line)
	if type(line) ~= "string" or F.Secret(line) then
		return nil
	end
	for _, pattern in ipairs(patterns()) do
		local owner = line:match(pattern)
		if owner then
			return "<" .. owner .. line:sub(#owner + 1):lower() .. ">"
		end
	end
	return nil
end

-- whether a player controls this unit: the game's word, or a hunter's pet's
-- GUID where that is hidden
local OWNED_ASKS = { "UnitIsMinion", "UnitPlayerControlled" }
function M.Owned(token)
	-- "a pet, totem, or guardian", the client's own documentation says
	for _, ask in ipairs(OWNED_ASKS) do
		local v = F.Plain(_G[ask], token)
		if v ~= nil then
			return v and true or false
		end
	end
	local guid = F.Plain(UnitGUID, token)
	return type(guid) == "string" and guid:find("^Pet%-") ~= nil
end

-- YOURS GOES UNSAID (Josh 2026-10-04, "Let's do 1-4"): "<Beeb's pet>" under
-- your own pet tells you nothing
function M.Mine(token)
	local v = F.Plain(_G.UnitIsOwnerOrControllerOfUnit, "player", token)
	if v ~= nil then
		return v and true or false
	end
	return F.Plain(UnitIsUnit, token, "pet") == true
end

-- NO TOTEMS (Josh 2026-10-04, "Let's do 1-4"): the pets and minions switch
-- may give every shaman's totems a plate, four names each; a friendly
-- totem's plate shows nothing. A totem is the game's creature type 11.
M.TOTEM = 11
function M.IsTotem(token)
	local ok, _, id = pcall(_G.UnitCreatureType or error, token)
	return ok and not F.Secret(id) and id == M.TOTEM or false
end

-- ---------------------------------------------------------------------------
-- What an NPC does
-- ---------------------------------------------------------------------------
--
-- A PICTURE FOR WHAT AN NPC DOES (Josh 2026-10-04: "Could we put
-- vendor/trainer/directions icons on NPCs that have them? That is much more
-- important than their name"). The game gives addons no role for an NPC; the
-- subtitle under its name on its tooltip says it ("<Innkeeper>", "<Warrior
-- Trainer>"), so that is read, as the game writes it in English, and a city
-- guard - who gives directions - is known by the last word of its name. One
-- picture, the most useful role first; the game's own minimap tracking and
-- gossip pictures. Learned once for each kind of NPC.
local TRACK, GOSSIP = "Interface\\Minimap\\Tracking\\", "Interface\\GossipFrame\\"
-- LARGER THAN THE NAME (the same day: "Can we make all the icons larger?"):
-- 16 read as a speck beside a 10-point name
M.ROLE_SIZE = 24
-- THE TRACKING MENU'S OWN PICTURES (the same day: "Can we do the same for
-- all the trackable icons that go on NPCs?", with the minimap's tracking
-- menu): a role the menu lists names its entry in `track`, and wears the
-- picture the game gives that entry (M.TrackIcons); `icon` is the old
-- picture, for a client that lists none. Battlemasters joined them.
M.ROLES = {
	{ key = "flight", track = "Flight Master", icon = TRACK .. "FlightMaster",
		words = { "Flight Master", "Gryphon Master", "Wind Rider Master", "Hippogryph Master", "Bat Handler" } },
	-- (not an assistant innkeeper, Josh 2026-10-04: "Oddly enough, you cannot
	-- interact with <assistant innkeeper>")
	{ key = "inn", track = "Innkeeper", icon = TRACK .. "Innkeeper", words = { "Innkeeper" }, except = { "Assistant" } },
	{ key = "bank", track = "Banker", icon = TRACK .. "Banker", words = { "Banker" } },
	{ key = "auction", track = "Auctioneer", icon = TRACK .. "Auctioneer", words = { "Auctioneer" } },
	{ key = "stable", track = "Stable Master", icon = TRACK .. "StableMaster", words = { "Stable Master" } },
	{ key = "battle", track = "Battlemaster", icon = TRACK .. "BattleMaster", words = { "Battlemaster" } },
	-- (a Weapon Master trains weapon skills, and comes before repair's "Weapon")
	{ key = "class", track = "Class Trainer", icon = TRACK .. "Class", words = { "Warrior Trainer", "Paladin Trainer",
		"Hunter Trainer", "Rogue Trainer", "Priest Trainer", "Shaman Trainer", "Mage Trainer", "Warlock Trainer",
		"Druid Trainer", "Weapon Master" } },
	{ key = "trainer", track = "Profession Trainers", icon = TRACK .. "Profession", words = { "Trainer" } },
	-- REPAIR, BEFORE A MERCHANT (the same day: "Repair NPCs should use the
	-- repair icon not the bag icon", at a <Weapon Merchant>): the weapon and
	-- armour sellers - Weapon, Armor (Leather Armor Merchant too), Shield -
	-- are the ones who repair
	{ key = "repair", track = "Repair", icon = TRACK .. "Repair",
		words = { "Armorer", "Armorsmith", "Weaponsmith", "Blacksmith", "Repair", "Weapon", "Armor", "Shield" } },
	{ key = "food", icon = TRACK .. "Food", words = { "Food", "Drink", "Baker", "Butcher", "Cook", "Fruit", "Fishmonger" } },
	{ key = "reagents", icon = TRACK .. "Reagents", words = { "Reagent" } },
	{ key = "poisons", icon = TRACK .. "Poisons", words = { "Poison" } },
	{ key = "ammo", icon = TRACK .. "Ammunition", words = { "Bowyer", "Gunsmith", "Ammunition", "Arrow", "Bullet" } },
	{ key = "vendor", icon = GOSSIP .. "VendorGossipIcon",
		words = { "Merchant", "Vendor", "Supplies", "Supplier", "Goods", "Trader", "Tradesman", "Provisioner" } },
}
-- [the tracking menu's entry name] = its picture, read from the game once it
-- lists any
function M.TrackIcons()
	if M.trackIcons then
		return M.trackIcons
	end
	local mm = _G.C_Minimap
	if not (mm and mm.GetNumTrackingTypes and mm.GetTrackingInfo) then
		return {}
	end
	local ok, n = pcall(mm.GetNumTrackingTypes)
	local out, any = {}, false
	for i = 1, ok and type(n) == "number" and n or 0 do
		local okI, info = pcall(mm.GetTrackingInfo, i)
		if okI and type(info) == "table" and type(info.name) == "string" and info.texture then
			out[info.name] = info.texture
			any = true
		end
	end
	if any then
		M.trackIcons = out
	end
	return out
end

-- the picture a role wears: the tracking menu's, or its own
function M.RoleIcon(role)
	return role.track and M.TrackIcons()[role.track] or role.icon
end

-- a city guard, who gives directions: the last word of its name, and only
-- in a capital (the same day: "The directions are only available in major
-- cities") - Auberdine's sentinels guard, and send nobody anywhere
M.GUARDS = { Guard = true, Sentinel = true, Grunt = true, Deathguard = true, Bluffwatcher = true, Mountaineer = true }
-- Stormwind, Orgrimmar, Ironforge, Thunder Bluff, Darnassus, Undercity: by
-- their map IDs, and by the names the game gives the zone, for a client
-- whose map IDs are not Classic's (the same day: "Not seeing the icons on
-- these guards", Ironforge Guards in Ironforge)
M.CAPITALS = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
M.CAPITAL_NAMES = { ["Stormwind City"] = true, Ironforge = true, Darnassus = true, Orgrimmar = true,
	["Thunder Bluff"] = true, Undercity = true }
-- ASKED NOW AND THEN, NOT FOR EVERY PLATE (2026-10-05, audit): an NPC with no
-- role asked it each time its plate was painted, a map lookup and the zone's
-- name, several times a second walking through a city. The answer is kept
-- for M.CAPITAL_EVERY seconds; a capital is not left in less.
M.CAPITAL_EVERY = 5
function M.InCapital()
	local now = type(GetTime) == "function" and GetTime() or nil
	if now and M.capitalAt and now - M.capitalAt < M.CAPITAL_EVERY then
		return M.capital
	end
	M.capital = M.ReadCapital()
	M.capitalAt = now
	return M.capital
end

function M.ReadCapital()
	local get = C_Map and C_Map.GetBestMapForUnit
	if get then
		local ok, map = pcall(get, "player")
		if ok and M.CAPITALS[map] then
			return true
		end
	end
	for _, fn in ipairs({ _G.GetRealZoneText, _G.GetZoneText }) do
		local ok, zone = pcall(fn or error)
		if ok and type(zone) == "string" and not F.Secret(zone) and M.CAPITAL_NAMES[zone] then
			return true
		end
	end
	return false
end
M.DIRECTIONS = { key = "directions", icon = "Interface\\Icons\\INV_Misc_Map_01" }

-- the title under an NPC's name on its tooltip, plain, or nil: its second
-- line, with or without angle brackets (Core/Util.lua, U.NpcTitle); and the
-- name on its first, plain, or nil
function M.Subtitle(token)
	local get = C_TooltipInfo and C_TooltipInfo.GetUnit
	if not get then
		return nil
	end
	local ok, data = pcall(get, token)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then
		return nil
	end
	local first = type(data.lines[1]) == "table" and data.lines[1].leftText or nil
	local second = type(data.lines[2]) == "table" and data.lines[2].leftText or nil
	if F.Secret(first) or type(first) ~= "string" then
		first = nil
	end
	return BT.Util.NpcTitle(second), first
end

-- what an NPC does, by its title, as an entry of M.ROLES, or nil
function M.RoleFor(subtitle)
	if type(subtitle) == "string" then
		for _, role in ipairs(M.ROLES) do
			-- a title with one of the role's `except` words is not that role
			local barred = false
			for _, word in ipairs(role.except or {}) do
				if subtitle:find(word, 1, true) then
					barred = true
				end
			end
			for _, word in ipairs(barred and {} or role.words) do
				if subtitle:find(word, 1, true) then
					return role
				end
			end
		end
	end
	return nil
end

-- A ROLE IN THE NAME ITSELF (the same day: "Not seeing auctioneer", at
-- Auctioneer Lympkin): Classic names some NPCs by what they do, "Auctioneer
-- Lympkin", "Innkeeper Firebrew", with no title under the name. A name that
-- starts with a role's word, then a space, has that role.
function M.RoleInName(name)
	if type(name) ~= "string" then
		return nil
	end
	for _, role in ipairs(M.ROLES) do
		for _, word in ipairs(role.words) do
			if name:sub(1, #word + 1) == word .. " " then
				return role
			end
		end
	end
	return nil
end

-- a guard who gives directions: the last word of its name, in a capital
function M.GivesDirections(name, inCapital)
	if not inCapital or type(name) ~= "string" then
		return false
	end
	local last = name:match("(%S+)$")
	return last and M.GUARDS[last] or false
end

-- ---------------------------------------------------------------------------
-- Which role: what you learned, the game's cursor, then the words
-- ---------------------------------------------------------------------------
--
-- THREE WAYS, THE SUREST FIRST (Josh 2026-10-04: "maybe a mix of these 3
-- methods will make it work as expected. If anything, it should tell us
-- whether the NPC gets an icon at all"). The record showed the game's cursor
-- answering for any plate in view, not only the soft target - an Ironforge
-- banker's "Cursor Crosshair_UnableBuy_64", the buy cursor while too far to
-- use it - and nothing for a pet.
--   1. what you learned: talking to an NPC, the game says what it is (a
--      merchant, and whether it repairs; a trainer, a flight master, a
--      banker, an innkeeper, an auctioneer, a stable master, a battlemaster),
--      kept for every NPC of that kind, in the saved file (BeebModDB.npcRoles)
--   2. the game's cursor for it, from its flags: none, the words decide; repair,
--      flight, inn or stable say the role outright; a trainer's or a buy
--      cursor says the family, and the words pick which (a banker and an
--      auctioneer both get the buy cursor); a talk or quest cursor leaves it
--      to the words
--   3. the words: the title, or a name like "Auctioneer Lympkin", where the
--      cursor cannot be asked at all
M.BY_KEY = {}
for _, role in ipairs(M.ROLES) do
	M.BY_KEY[role.key] = role
end

-- PROFESSION PICTURES (Josh 2026-10-04: "is it possible to use the profession
-- icons for their respective trainers?"). A trainer's title names its craft -
-- "Alchemy Trainer", "Expert Blacksmith" - so once an NPC is known to be a
-- profession trainer, the title picks that craft's own icon (M.Sharpen). The
-- words are read only then, so "Blacksmith" on a merchant still means repair.
-- A trainer whose title names no craft keeps the tracking menu's picture.
local ICONS = "Interface\\Icons\\"
M.PROFESSIONS = {
	{ key = "alchemy", icon = ICONS .. "Trade_Alchemy", words = { "Alchem" } },
	{ key = "blacksmithing", icon = ICONS .. "Trade_BlackSmithing", words = { "Blacksmith", "Armorsmith", "Weaponsmith" } },
	{ key = "enchanting", icon = ICONS .. "Trade_Engraving", words = { "Enchant" } },
	{ key = "engineering", icon = ICONS .. "Trade_Engineering", words = { "Engineer" } },
	{ key = "herbalism", icon = ICONS .. "INV_Misc_Flower_02", words = { "Herbalis" } },
	{ key = "leatherworking", icon = ICONS .. "INV_Misc_ArmorKit_17", words = { "Leatherwork" } },
	{ key = "mining", icon = ICONS .. "Trade_Mining", words = { "Mining", "Miner" } },
	{ key = "skinning", icon = ICONS .. "INV_Misc_Pelt_Wolf_01", words = { "Skinn" } },
	{ key = "tailoring", icon = ICONS .. "Trade_Tailoring", words = { "Tailor" } },
	{ key = "cooking", icon = ICONS .. "INV_Misc_Food_15", words = { "Cook", "Chef" } },
	{ key = "firstaid", icon = ICONS .. "Spell_Holy_SealOfSacrifice", words = { "First Aid", "Physician", "Surgeon" } },
	{ key = "fishing", icon = ICONS .. "Trade_Fishing", words = { "Fish", "Angler" } },
}
for _, p in ipairs(M.PROFESSIONS) do
	p.profession = true
	M.BY_KEY[p.key] = p
end

-- the craft a title names, as an entry of M.PROFESSIONS, or nil
function M.ProfessionOf(title)
	if type(title) ~= "string" or F.Secret(title) then
		return nil
	end
	for _, p in ipairs(M.PROFESSIONS) do
		for _, word in ipairs(p.words) do
			if title:find(word, 1, true) then
				return p
			end
		end
	end
	return nil
end

-- CLASS PICTURES (Josh 2026-10-04: "would it be possible to use class icons
-- for the class trainers?"), the same way: a class trainer's title names its
-- class, and it wears the game's own icon for it - the "classicon-mage"
-- pictures the client's UI draws (GetClassAtlas), or, on a client without
-- them, that class's square on the old character-creation sheet, cut round.
-- A weapon master teaches no one class and keeps the menu's picture.
M.CLASS_SHEET = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
M.CLASS_TRAINERS = {}
for _, c in ipairs({
	{ "WARRIOR", "Warrior", { 0, 0.25, 0, 0.25 } }, { "MAGE", "Mage", { 0.25, 0.49609375, 0, 0.25 } },
	{ "ROGUE", "Rogue", { 0.49609375, 0.7421875, 0, 0.25 } }, { "DRUID", "Druid", { 0.7421875, 0.98828125, 0, 0.25 } },
	{ "HUNTER", "Hunter", { 0, 0.25, 0.25, 0.5 } }, { "SHAMAN", "Shaman", { 0.25, 0.49609375, 0.25, 0.5 } },
	{ "PRIEST", "Priest", { 0.49609375, 0.7421875, 0.25, 0.5 } }, { "WARLOCK", "Warlock", { 0.7421875, 0.98828125, 0.25, 0.5 } },
	{ "PALADIN", "Paladin", { 0, 0.25, 0.5, 0.75 } },
}) do
	local role = { key = "class-" .. c[2]:lower(), class = c[1], words = { c[2] }, atlas = "classicon-" .. c[2]:lower(),
		icon = M.CLASS_SHEET, coords = c[3], profession = true }
	M.CLASS_TRAINERS[#M.CLASS_TRAINERS + 1] = role
	M.BY_KEY[role.key] = role
end

-- the class a title names, as an entry of M.CLASS_TRAINERS, or nil
function M.ClassOf(title)
	if type(title) ~= "string" or F.Secret(title) then
		return nil
	end
	for _, c in ipairs(M.CLASS_TRAINERS) do
		if title:find(c.words[1], 1, true) then
			return c
		end
	end
	return nil
end

-- a trainer made particular by its title: its class, or its craft; any other
-- role as it is
function M.Sharpen(role, title)
	if role and role.key == "class" then
		return M.ClassOf(title) or role
	elseif role and role.key == "trainer" then
		return M.ProfessionOf(title) or role
	end
	return role
end
-- the cursors that name a role outright, and the families the words choose in
M.CURSOR_ROLE = { Repairnpc = "repair", Repair = "repair", Taxi = "flight", Innkeeper = "inn", Stablemaster = "stable" }
M.CURSOR_FAMILY = {
	Trainer = { class = true, trainer = true },
	Buy = { bank = true, auction = true, repair = true, food = true, reagents = true, poisons = true, ammo = true,
		vendor = true },
}
M.CURSOR_FALLBACK = { Trainer = "trainer", Buy = "vendor" }

-- the game's cursor for a unit: the cursor's name with any "Unable" (too
-- far) taken off ("Buy", "Repairnpc", "Trainer", "Speak", "Point"...), true
-- for one whose name cannot be read, nil for none, false when the game will
-- not be asked
function M.CursorOf(token)
	local set = _G.SetUnitCursorTexture
	if type(set) ~= "function" then
		return false
	end
	-- NOT IN A FIGHT (Josh 2026-10-04, "Let's do 1-4"): whether the game
	-- blocks this call in combat is not known, and a blocked call is
	-- "Interface action failed because of an AddOn", as CheckInteractDistance
	-- was. What you learned and the words answer until the fight ends.
	if inCombat() then
		return false
	end
	local probe = M.probeTexture
	if not probe then
		probe = UIParent:CreateTexture(nil, "BACKGROUND")
		probe:Hide()
		M.probeTexture = probe
	end
	-- THE GAMEPAD'S PICTURE, THEN THE MOUSE'S (the same day: "The game does
	-- have a hover cursor for the flightmaster though"): the game's own
	-- soft-target icon asks for the gamepad's set, the "Crosshair" pictures,
	-- and that answered nothing for a flight master; the mouse's set is the
	-- cursor you see when you point at it
	-- (the two tries made once, not with every NPC that comes into view)
	local tries = M.cursorTries
	if not tries then
		local mouse = Enum and Enum.CursorStyle and Enum.CursorStyle.Mouse or 0
		tries = { { nil, true }, { mouse, false } }
		M.cursorTries = tries
	end
	local ok, has
	for _, try in ipairs(tries) do
		pcall(probe.SetTexture, probe, nil)
		ok, has = pcall(set, probe, token, try[1], nil, try[2])
		if not ok then
			return false
		end
		if not F.Secret(has) and has then
			break
		end
	end
	if F.Secret(has) or not has then
		return nil
	end
	local okT, tex = pcall(probe.GetTexture, probe)
	tex = okT and tex or nil
	if F.Secret(tex) or type(tex) ~= "string" then
		return true
	end
	return M.CursorName(tex) or true
end

-- a cursor's kind from its picture's name: "Cursor Crosshair_UnableBuy_64"
-- (the gamepad's) or "Interface\\Cursor\\Taxi" (the mouse's), with any
-- "Unable" (too far) taken off, or nil
function M.CursorName(tex)
	if type(tex) ~= "string" then
		return nil
	end
	local mode = tex:match("Crosshair_(%a+)_") or tex:match("[Cc]ursor[\\/ _]+(%a+)%.?%a*$")
	if not mode then
		return nil
	end
	mode = mode:gsub("^[Uu]nable", "")
	-- the mouse set's names start in lower or upper case alike
	return mode:sub(1, 1):upper() .. mode:sub(2)
end

-- [npc id] = the role learned by talking to it, kept in the saved file
function M.Learned()
	if type(BeebModDB) ~= "table" then
		return {}
	end
	BeebModDB.npcRoles = BeebModDB.npcRoles or {}
	return BeebModDB.npcRoles
end

local function npcOf(guid)
	return type(guid) == "string" and not F.Secret(guid) and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)") or nil
end

-- [npc id] = its title, as the game writes it, once read
M.titles = {}
-- an NPC's title, from its tooltip the first time and kept after; nil for
-- none, or for a tooltip not ready yet, which is asked again next time
-- NO TITLE IS AN ANSWER TOO (2026-10-05, audit): most guards and townsfolk
-- have none, and every time one's plate came up its tooltip was built again
-- to find that out. Once the tooltip has said the name, its having no title
-- is kept (as false) for that NPC, as a title is.
function M.TitleOf(token)
	local npc = npcOf(F.Plain(UnitGUID, token))
	local kept = npc and M.titles[npc]
	if kept ~= nil then
		return kept or nil
	end
	local title, name = M.Subtitle(token)
	if type(title) ~= "string" or F.Secret(title) then
		if npc and name then
			M.titles[npc] = false
		end
		return nil
	end
	if npc then
		M.titles[npc] = title
	end
	return title
end

-- [npc id] = the role the cursor and the words gave, or false for none,
-- for the session: a quest cursor is not kept, since a quest comes and goes
M.roles = {}
function M.RoleOf(token)
	local npc = npcOf(F.Plain(UnitGUID, token))
	local learned = npc and M.Learned()[npc]
	if learned and M.BY_KEY[learned] then
		-- a trainer kept before its class or craft was read (Priestess
		-- Josetta, the same day): read from its title now, and kept so
		if learned == "class" or learned == "trainer" then
			local sharp = M.Sharpen(M.BY_KEY[learned], M.TitleOf(token))
			if sharp.key ~= learned then
				M.Learned()[npc] = sharp.key
			end
			return sharp
		end
		return M.BY_KEY[learned]
	end
	local role, tipName
	if npc and M.roles[npc] ~= nil then
		role = M.roles[npc] or nil
	else
		local title
		title, tipName = M.Subtitle(token)
		if npc and type(title) == "string" and not F.Secret(title) then
			M.titles[npc] = title
		end
		local words = M.RoleFor(title) or M.RoleInName(F.Plain(UnitName, token) or tipName)
		local cursor = M.CursorOf(token)
		local keep = true
		if cursor == false or cursor == true then
			-- the game not asked, or its cursor not read: the words alone
			role = words
		elseif cursor == nil or cursor == "Point" then
			-- NO CURSOR IS NOT NO ROLE (the same day: "Not seeing an icon for
			-- the flightmaster", Gryth Thurden, <Gryphon Master>, in Ironforge):
			-- the game gave a flight master no cursor, so a title or a name
			-- that says what an NPC does still counts; the cursor only adds
			-- one the words miss, and sharpens one they find
			role = words
		elseif M.CURSOR_ROLE[cursor] then
			role = M.BY_KEY[M.CURSOR_ROLE[cursor]]
		elseif M.CURSOR_FAMILY[cursor] then
			local family = M.CURSOR_FAMILY[cursor]
			role = words and family[words.key] and words or M.BY_KEY[M.CURSOR_FALLBACK[cursor]]
		else
			-- talking, or a quest: the words say what else it does
			role = words
			keep = not cursor:find("^Quest") and not cursor:find("^CampaignQuest")
		end
		role = M.Sharpen(role, title)
		-- in a fight it was the words alone: asked again once it is over
		if npc and keep and not inCombat() then
			M.roles[npc] = role or false
		end
	end
	if not role and M.InCapital() then
		-- the name as the game gives it, or off the tooltip when that is hidden
		local name = F.Plain(UnitName, token)
		if not name then
			name = tipName or select(2, M.Subtitle(token))
		end
		if M.GivesDirections(name, true) then
			role = M.DIRECTIONS
		end
	end
	return role
end

-- what talking to an NPC says it is, by the game's interaction types
M.INTERACTION = { [6] = "flight", [8] = "bank", [20] = "inn", [21] = "auction", [22] = "stable", [23] = "battle" }
M.MERCHANT, M.VENDOR, M.TRAINER = 5, 12, 7
-- learned from the NPC you are talking to; every plate of its kind repainted
function M.Learn(kind)
	local npc = npcOf(F.Plain(UnitGUID, "npc"))
	if not npc then
		return nil
	end
	local key = M.INTERACTION[kind]
	if kind == M.MERCHANT or kind == M.VENDOR then
		local ok, repairs = pcall(_G.CanMerchantRepair or error)
		if ok and not F.Secret(repairs) and repairs then
			key = "repair"
		else
			-- a merchant who does not repair: what its words say it sells
			local words = M.RoleFor(M.Subtitle("npc")) or M.RoleInName(F.Plain(UnitName, "npc"))
			key = words and M.CURSOR_FAMILY.Buy[words.key] and words.key ~= "repair" and words.key or "vendor"
		end
	elseif kind == M.TRAINER then
		local title = M.Subtitle("npc")
		local words = M.RoleFor(title)
		key = M.Sharpen(words and words.key == "class" and words or M.BY_KEY.trainer, title).key
	end
	if not key then
		return nil
	end
	BT.EnsureBound()
	M.Learned()[npc] = key
	for token, f in pairs(M.friends) do
		if f:IsShown() and npcOf(F.Plain(UnitGUID, token)) == npc then
			M.PaintFriend(f, F.Source(token))
		end
	end
	return key
end

-- the whole name where the game gives it; nothing tested that may be hidden
-- a friend's raid mark: drawn by the client from what it gives, a secret
-- mark included, and never read
M.MARK_SIZE = 18
function M.PaintFriendMark(f, src)
	if not f.marker then
		return false
	end
	local mark = src and src.Marker and src:Marker() or nil
	local shown = false
	if mark ~= nil and (F.Secret(mark) or (type(mark) == "number" and mark >= 1 and mark <= 8)) then
		shown = F.DrawMarker(f.marker, mark) and true or false
	end
	f.marker:SetShown(shown)
	return shown
end

-- YOUR GROUP AND YOUR RAID (Josh 2026-11-06: "Is there a way we can indicate
-- on nameplates players that belong to my group, and players that belong to
-- my raid?"; A on the "Group and raid on nameplates" canvas). A dot before a
-- player's level: filled in the party chat's blue for someone in your group,
-- a ring in the raid chat's orange for someone elsewhere in your raid. In a
-- raid, your group is your own group of five in it. The game draws friendly
-- plates itself in dungeons, raids and battlegrounds, so this is the open
-- world's.
M.GROUP_DOT = 10
M.GROUP_ART = "Interface\\AddOns\\BeebMod\\Art\\groupdots.tga"
M.GROUP_CELL = { group = { 0, 0.5, 0, 1 }, raid = { 0.5, 1, 0, 1 } }
M.GROUP_COLOUR = { group = { 0.67, 0.67, 1 }, raid = { 1, 0.5, 0 } }

-- the group of five a raid member is in, by unit, or nil
local function subgroupOf(unit)
	local n = F.Plain(_G.GetNumGroupMembers)
	if type(n) ~= "number" or type(_G.GetRaidRosterInfo) ~= "function" then
		return nil
	end
	-- THE GAME KNOWS WHICH ONE (2027-01-01, audit). Every friend's plate in a
	-- raid asked about all forty, twice, and again for each plate whenever the
	-- raid changed. UnitInRaid gives the place on the list, as the game's own
	-- raid frames read it; checked, and the whole list walked only if it is
	-- not theirs.
	local at = F.Plain(_G.UnitInRaid, unit)
	if type(at) == "number" and at >= 1 and at <= 40 and F.Plain(_G.UnitIsUnit, "raid" .. at, unit) then
		local ok, _, _, sub = pcall(_G.GetRaidRosterInfo, at)
		return ok and type(sub) == "number" and not F.Secret(sub) and sub or nil
	end
	for i = 1, math.min(n, 40) do
		if F.Plain(_G.UnitIsUnit, "raid" .. i, unit) then
			local ok, _, _, sub = pcall(_G.GetRaidRosterInfo, i)
			if ok and type(sub) == "number" and not F.Secret(sub) then
				return sub
			end
			return nil
		end
	end
	return nil
end

-- "group", "raid", or nil for a player not grouped with you (or you)
function M.GroupOf(unit)
	if type(unit) ~= "string" or F.Plain(_G.UnitIsUnit, unit, "player") then
		return nil
	end
	if F.Plain(_G.IsInRaid) then
		if not F.Plain(_G.UnitInRaid, unit) then
			return nil
		end
		local theirs, mine = subgroupOf(unit), subgroupOf("player")
		return theirs and theirs == mine and "group" or "raid"
	end
	return F.Plain(_G.UnitInParty, unit) and "group" or nil
end

function M.PaintGroup(f, src)
	if not f.group then
		return nil
	end
	local kind = src:IsPlayer() and M.GroupOf(f.bmUnit) or nil
	if kind then
		local cell, c = M.GROUP_CELL[kind], M.GROUP_COLOUR[kind]
		f.group:SetTexCoord(cell[1], cell[2], cell[3], cell[4])
		f.group:SetVertexColor(c[1], c[2], c[3])
	end
	f.group:SetShown(kind ~= nil)
	return kind
end

-- A PLAYER'S TITLE, OVER THE NAME (Josh 2026-11-23: "Can we put the player's
-- title above their nameplate name?"). The game has no call for a title by
-- itself: UnitPVPName gives the name with the title on it ("Private Aeki",
-- "Aeki the Patient"), as the character window writes it. The title is what
-- is left with the name taken out. Their whole name is looked for first,
-- then the given name alone, since which of the two the game puts the title
-- on has not been seen. A name the game keeps secret gives no title.
function M.TitleFrom(titled, full, given)
	if type(titled) ~= "string" or titled == "" then
		return nil
	end
	for _, name in ipairs({ full or false, given or false }) do
		if type(name) == "string" and name ~= "" then
			local from, to = titled:find(name, 1, true)
			if from then
				local rest = titled:sub(1, from - 1) .. titled:sub(to + 1)
				rest = rest:gsub("^[%s,]+", ""):gsub("[%s,]+$", "")
				return rest ~= "" and rest or nil
			end
		end
	end
	return nil
end

function M.PlayerTitle(unit, full)
	if type(unit) ~= "string" then
		return nil
	end
	-- (not from UnitHonorLevel either: for somebody else it said 1 of a rank
	-- 3 player, Josh's dump 2026-11-23)
	return M.TitleFrom(F.Plain(_G.UnitPVPName, unit), (not F.Secret(full)) and full or nil, F.Plain(UnitName, unit))
end

function M.PaintTitle(f, src, full)
	if not f.title then
		return nil
	end
	local title = src:IsPlayer() and M.PlayerTitle(f.bmUnit, full) or nil
	-- NO PVP RANK ON A PLATE (Josh 2026-11-24, after a day of the rank's
	-- insignia on plates: "I think we should remove the pvp rank from the
	-- nameplate. It should just be on the tooltip of the player instead. I
	-- dont want the nameplates getting too cluttered"). The insignia is
	-- gone. A title that is a rank's name ("Corporal", as a battleground
	-- gives it) is left off too. The rank is a tag on their tooltip
	-- (Modules/Tooltips/Unit.lua, M.RankTag).
	local pvp = BT.GetModule and BT.GetModule("pvp")
	if title and pvp and pvp.RankOfTitle and pvp.RankOfTitle(title) then
		title = nil
	end
	f.title:SetText(title or "")
	f.title:SetTextColor(M.FRIEND_SUB[1], M.FRIEND_SUB[2], M.FRIEND_SUB[3])
	-- the raid mark over whichever is on top
	if f.marker then
		f.marker:ClearAllPoints()
		f.marker:SetPoint("BOTTOM", title and f.title or f.name, "TOP", 0, 3)
	end
	return title
end

function M.PaintFriend(f, src)
	M.PaintFriendMark(f, src)
	M.PaintGroup(f, src)
	M.PaintFriendHealth(f, src)
	local name = src:FullName()
	if not F.Secret(name) and name == nil then
		name = src:Name()
	end
	if not F.Secret(name) and name == nil then
		name = ""
	end
	local player = src:IsPlayer()
	if f.bmPlayer ~= player then
		f.bmPlayer = player
		BT.Fonts.Set(f.name, player and "name" or "text", player and M.FRIEND_SIZE.player or M.FRIEND_SIZE.npc, "")
	end
	f.name:SetText(name)
	f.name:SetTextColor(M.FriendColour(src))
	M.PaintTitle(f, src, name)
	-- coloured by how far from yours, as on the unit frames (F.LevelTag)
	f.level:SetText(player and F.LevelTag(src) or "")
	F.AlphaFrom(f.under, src:IsTarget(), 1, 0)
	-- a pet: its owner under the name, and nothing it sells
	local owned = not player and f.bmUnit and M.Owned(f.bmUnit) or false
	local role = not player and not owned and f.bmUnit and M.RoleOf(f.bmUnit) or nil
	-- UNDER THE NAME (Josh 2026-10-04: "I think NPCs still need their tag
	-- under their nameplates as well", "<Priest trainer> <Physician> etc"): a
	-- pet's owner, or an NPC's title as the game writes it - its capitals
	-- too, since a title can hold a place, as in "Warsong Gulch Battlemaster"
	local line, colour = "", M.FRIEND_SUB
	if owned then
		line = not M.Mine(f.bmUnit) and M.OwnerTag((M.Subtitle(f.bmUnit))) or ""
	elseif player and f.bmUnit then
		-- A PLAYER'S GUILD (Josh 2026-10-17: "Can we add guild names to player
		-- nameplates? Same size as the pet text, but green"): the same line
		-- a pet's owner is on, in green. A guild the game has not sent yet
		-- comes with the name (UNIT_NAME_UPDATE paints the plate again).
		local guild = F.Plain(_G.GetGuildInfo, f.bmUnit)
		if type(guild) == "string" and guild ~= "" then
			line, colour = "<" .. guild .. ">", M.FRIEND_GUILD
		end
	elseif not player and f.bmUnit then
		local title = M.TitleOf(f.bmUnit)
		line = title and ("<" .. title .. ">") or ""
	end
	f.sub:SetText(line)
	f.sub:SetTextColor(colour[1], colour[2], colour[3])
	if role then
		if role.atlas and M.HasAtlas(role.atlas) and f.role.SetAtlas then
			f.role:SetAtlas(role.atlas)
			M.Round(f, "atlas")
		else
			f.role:SetTexture(M.RoleIcon(role))
			M.Round(f, role.profession and "square" or nil, role.coords)
		end
		f.role:Show()
	else
		f.role:Hide()
	end
end

-- whether the client has a picture by that atlas name
function M.HasAtlas(name)
	local get = _G.C_Texture and _G.C_Texture.GetAtlasInfo
	if type(get) ~= "function" then
		return false
	end
	local ok, info = pcall(get, name)
	return ok and type(info) == "table"
end

-- A PROFESSION'S ICON IS CUT ROUND. It is a square picture with its own
-- edge, where the tracking menu's are shapes on nothing; trimmed, cut to a
-- circle and a size down, it sits beside them as one of the set. `shape` is
-- "square" for such a picture (`coords`, the part of a sheet that is it),
-- "atlas" for one the game cuts out itself, nil for the menu's.
M.PROFESSION_SIZE = 20
M.ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
function M.Round(f, shape, coords)
	local on = shape ~= nil
	local size = on and M.PROFESSION_SIZE or M.ROLE_SIZE
	f.role:SetSize(size, size)
	-- an atlas sets its own corners; anything else is set every time, since
	-- a picture keeps the last one's
	if shape ~= "atlas" and f.role.SetTexCoord then
		local c = coords or { 0, 1, 0, 1 }
		if on then
			local w, h = (c[2] - c[1]) * 0.08, (c[4] - c[3]) * 0.08
			f.role:SetTexCoord(c[1] + w, c[2] - w, c[3] + h, c[4] - h)
		else
			f.role:SetTexCoord(c[1], c[2], c[3], c[4])
		end
	end
	if on and not f.roleMask and f.CreateMaskTexture then
		local ok, mask = pcall(f.CreateMaskTexture, f)
		if ok and mask then
			pcall(mask.SetTexture, mask, M.ROUND_MASK, "CLAMPTOBLACKADDITIONAL", "CLAMPTOBLACKADDITIONAL")
			mask:SetAllPoints(f.role)
			f.roleMask = mask
		end
	end
	if f.roleMask and (f.bmRound or false) ~= on then
		f.bmRound = on
		local apply = on and f.role.AddMaskTexture or f.role.RemoveMaskTexture
		if apply then
			pcall(apply, f.role, f.roleMask)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Pets and minions: the game's own switch
-- ---------------------------------------------------------------------------
--
-- PLATES FOR PETS (Josh 2026-10-04: "can we add nameplates for player
-- pets/minions?"). Whether a pet has a plate at all is the game's to say,
-- with its own setting - Interface, Nameplates, Friendly players, Minions -
-- and once it has one, it is a friend's like any other. So BeebMod's switch
-- turns the game's on, and puts back what you had when it goes off. The game
-- will not have its plate settings changed in a fight, so a change asked for
-- then is made when the fight ends.
M.MINION_CVAR = "nameplateShowFriendlyPlayerMinions"

local function cvar(name, value)
	local c = _G.C_CVar
	if value == nil then
		local get = c and c.GetCVar or _G.GetCVar
		return get and get(name) or nil
	end
	local set = c and c.SetCVar or _G.SetCVar
	if set then
		pcall(set, name, value)
	end
end

-- on or off; true when made, false when it waits for the fight to end or
-- the client has no such setting
function M.ShowMinions(on)
	if inCombat() then
		M.minionsAfter = on and true or false
		return false
	end
	M.minionsAfter = nil
	local now = cvar(M.MINION_CVAR)
	if now == nil then
		return false
	end
	if on then
		if now ~= "1" and opt("minionsWas", nil) == nil then
			M.SetOpt("minionsWas", now)
		end
		cvar(M.MINION_CVAR, "1")
	else
		local was = opt("minionsWas", nil)
		if was ~= nil then
			cvar(M.MINION_CVAR, was)
			M.SetOpt("minionsWas", nil)
		end
	end
	return true
end

-- THE MARK ABOVE A PLAYER IN A DUNGEON TOO (Josh 2026-12-29, Dire Maul:
-- "Target markers are still to the left. They should be above the players").
-- In an instance the game keeps friends' plates from addons, so M.Friend's
-- name with the mark over it is not there, and the game hangs the mark off
-- the left end of its own health bar. The game's "show only name" setting
-- puts it over the name (Blizzard_NamePlateUnitFrame.lua, UpdateAnchors) and
-- is the one thing that moves it. It also takes away that plate's health
-- bar, level and buffs, and the plate can't be clicked. So it is on only
-- in a dungeon or a raid, where ours can't be, and what you had is put back
-- when you leave. Not in a battleground, which is an instance too (review,
-- 2027-01-01): the switch does not name it, and the health bars count there. Secure as the others are: owed until a fight ends. True when
-- made.
-- OFF UNLESS ASKED FOR (the same day: "Now the health bars are missing").
-- The game has the two places and no other, so it is one or the other.
M.ONLY_NAME_CVAR = "nameplateShowOnlyNameForFriendlyPlayerUnits"
function M.NamesInside()
	if inCombat() then
		M.namesOwed = true
		return false
	end
	M.namesOwed = nil
	local now = cvar(M.ONLY_NAME_CVAR)
	if now == nil then
		return false
	end
	local inside = false
	if type(_G.IsInInstance) == "function" then
		local ok, is, kind = pcall(_G.IsInInstance)
		inside = ok and is and (kind == "party" or kind == "raid") or false
	end
	if inside and BT.Enabled("nameplates") and opt("friends", true) and opt("namesInside", false) then
		if now ~= "1" then
			M.SetOpt("onlyNameWas", now)
			cvar(M.ONLY_NAME_CVAR, "1")
		end
	else
		local was = opt("onlyNameWas", nil)
		if was ~= nil then
			cvar(M.ONLY_NAME_CVAR, was)
			M.SetOpt("onlyNameWas", nil)
		end
	end
	return true
end

-- ---------------------------------------------------------------------------
-- How many plates the game has out
-- ---------------------------------------------------------------------------
--
-- FORTY AT MOST (Josh 2026-10-17: "Fonra Silverblade is missing
-- nameplates"). The record from that moment said the distance was never the
-- trouble: this client draws plates out to 45 yards (its nameplateMaxDistance,
-- 40 for players, both secure), and asking for 41 changed nothing, so that
-- was taken out again. What it did say: the game had forty plates out, which
-- is all the tokens there are (nameplate1 to nameplate40), and nineteen of
-- them were pets, minions and friendly NPCs. A player past the forty gets no
-- plate from the game, and so no name from us.
M.MAX_PLATES = 40

-- how many of the forty the game is using now
function M.InUse()
	local n = 0
	for i = 1, M.MAX_PLATES do
		if M.PlateOf(M.Token(i)) then
			n = n + 1
		end
	end
	return n
end

-- for What loaded, on the Testing page
function M.Status()
	local okStacks, stacks = pcall(function() return M.StackSaid() end)
	local okMana, mana = pcall(function() return M.ManaSaid() end)
	return ("%d of %d plates in use%s%s"):format(M.InUse(), M.MAX_PLATES, okStacks and (" · " .. stacks) or "",
		okMana and (" · " .. mana) or "")
end

-- THE MANA LINE, FOR WHAT LOADED: how many plates have one, and for each
-- plate up (the first three) what its last paint read and how the line
-- stands now
function M.ManaSaid()
	local made, parts = 0, {}
	for token, s in pairs(M.skins) do
		local p = s.power
		if p then
			made = made + 1
			if s:IsShown() and #parts < 3 then
				local said = p.bmSaid or {}
				-- (a secret is named, not written: the line's alpha is one
				-- after a secret most was given to it; the review)
				local function try(fn, ...)
					local ok, v = pcall(function(...)
						local got = fn(...)
						if issecretvalue and issecretvalue(got) then
							return "secret"
						end
						return tostring(got)
					end, ...)
					return ok and v or "?"
				end
				parts[#parts + 1] = ("%s show %s max %s alpha %s; now shown %s alpha %s %sx%s level %s over health %s"):format(
					token, tostring(said.show), tostring(said.max), tostring(said.alpha),
					try(p.IsShown, p), try(p.GetAlpha, p), try(function() return math.floor(p:GetWidth() + 0.5) end),
					try(function() return math.floor(p:GetHeight() + 0.5) end), try(p.GetFrameLevel, p),
					try(s.health.GetFrameLevel, s.health))
			end
		end
	end
	return ("mana lines: %s, made on %d plates%s"):format(opt("mana", true) and "on" or "switched off", made,
		#parts > 0 and (" · " .. table.concat(parts, " · ")) or " · no plate up")
end

-- our frames off a token's plate, without giving the client's back
local function hideSkin(token)
	local s = M.skins[token]
	if s then
		s:Hide()
		s.bmPlate = nil
		pcall(s.SetParent, s, UIParent)
		-- nothing of ours left hanging off the client's frame, which goes
		-- back to its pool for another plate
		s:ClearAllPoints()
		if s.bmSpot then
			s.bmSpot:ClearAllPoints()
			pcall(s.bmSpot.SetParent, s.bmSpot, s)
		end
	end
end
local function hideFriend(token)
	local f = M.friends[token]
	if f then
		f.bmOwed = nil
		f:Hide()
		pcall(f.SetParent, f, UIParent)
		f:ClearAllPoints()
		if f.bmSpot then
			f.bmSpot:ClearAllPoints()
			pcall(f.bmSpot.SetParent, f.bmSpot, f)
		end
	end
end

-- FRIEND OR ENEMY AS THE GAME DECIDES (Josh 2026-10-18: "I feel like we
-- should use UnitIsFriend if that's what the game uses"). The client's own
-- plate asks UnitIsFriend("player", unit) (Blizzard_NamePlateUnitFrame.lua,
-- UpdateIsFriend), where this asked whether you can attack the unit. The two
-- part ways over a unit you cannot attack that is no friend either: a neutral
-- NPC in yellow, or a player of the other faction who is not flagged for PvP.
-- Both had a friend's name, and wear an enemy's frame now, as the game gives
-- them its enemy plate. The client asks one more thing of a player in your
-- party: one you can attack (of the other faction, out of an instance) is an
-- enemy. In a duel the client counts on your opponent being no friend while
-- it lasts, and asks again on UNIT_FACTION, as M.Recheck does. With no answer
-- (no such call, or a hidden one), whether you can attack them decides, as
-- before.
function M.IsFriend(token)
	local friend = F.Plain(_G.UnitIsFriend, "player", token)
	if friend == nil then
		return not F.Source(token):CanAttack()
	end
	if friend and (F.Plain(UnitIsPlayer, token) or F.Plain(_G.UnitTreatAsPlayerForDisplay, token))
		and F.Plain(_G.UnitInParty, token) and F.Source(token):CanAttack() then
		return false
	end
	return friend and true or false
end

-- A CROWD A FEW NAMES AT A TIME (Josh 2027-01-01: "lag when many players are
-- around in major cities"). A friend's name is some five hundred calls, and a
-- turn of the camera in a city brings forty of them in one frame. The first
-- M.NAMES_A_FRAME of a frame are written at once. The rest are written over
-- the next frames, and stay hidden until then: the frame still holds the name
-- of whoever had it last. Enemies are never made to wait, nor is your target.
M.NAMES_A_FRAME = 8
M.owed = {}
local namesAt, namesDone = nil, 0

-- whether another name may be written in this frame (always, on a client
-- that won't say the time)
local function roomForName()
	local now = type(GetTime) == "function" and GetTime() or nil
	if now == nil or not (C_Timer and C_Timer.After) then
		return true
	end
	if now ~= namesAt then
		namesAt, namesDone = now, 0
	end
	if namesDone >= M.NAMES_A_FRAME then
		return false
	end
	namesDone = namesDone + 1
	return true
end

local function writeName(f, src)
	f.bmOwed = nil
	M.Steady(f, src:IsTarget())
	f:Show()
	M.PaintFriend(f, src)
end

-- the names owed, the longest waiting first, until this frame's are used up
function M.PayNames()
	M.paying = nil
	local owed, left = M.owed, {}
	M.owed = left
	for i, f in ipairs(owed) do
		-- (gone from view, or written since by another event: nothing owed)
		if f.bmOwed then
			if #left == 0 and roomForName() then
				local ok, err = pcall(writeName, f, F.Source(f.bmUnit))
				if not ok then
					BT.Err("nameplates.name: " .. tostring(err))
				end
			else
				left[#left + 1] = f
			end
		end
		owed[i] = nil
	end
	if #left > 0 then
		M.paying = true
		C_Timer.After(0, M.PayNames)
	end
end

-- a friend's name on its plate: now, or in one of the next frames. True when
-- it was written now.
function M.Name(f, src)
	local mine = F.Plain(_G.UnitIsUnit, f.bmUnit, "target") == true
	if mine or (#M.owed == 0 and roomForName()) then
		writeName(f, src)
		return true
	end
	-- (a name already up is somebody's who is still there: it stays)
	if not f.bmOwed then
		f.bmOwed = true
		M.owed[#M.owed + 1] = f
	end
	if not M.paying then
		M.paying = true
		C_Timer.After(0, M.PayNames)
	end
	return false
end

-- A plate came into view: ours on it, the client's put away - an enemy's
-- whole frame, or a friend's name. True when ours is on.
function M.Added(token)
	if not BT.Enabled("nameplates") then
		return false
	end
	local src = F.Source(token)
	local friend = M.IsFriend(token)
	-- which way it was drawn, for M.Recheck
	M.side[token] = friend
	local s = M.skins[token]
	if friend and not opt("friends", true) or not friend and not s then
		-- a friend with their names switched off, or an enemy past the first
		-- M.PLATES: the game's own
		M.Removed(token)
		return false
	end
	local plate = M.PlateOf(token)
	if not plate then
		return false
	end
	if not lend(token, plate) then
		-- THE CLIENT FIRST. Its own handler for the event lends the plate its
		-- frame, and it runs before ours; should ours ever come first, the
		-- plate is dressed a frame later, once the client's is there.
		-- (a friend past the first M.PLATES tokens has no enemy frame: its
		-- name's frame waits instead)
		local waiter = s or M.Friend(token)
		if C_Timer and C_Timer.After and not waiter.bmWaiting then
			waiter.bmWaiting = true
			C_Timer.After(0, function()
				waiter.bmWaiting = nil
				if M.PlateOf(token) == plate then
					M.Added(token)
					targetDots()
				end
			end)
		end
		return false
	end
	if friend then
		-- an enemy's frame off a token that is a friend's now, the name on
		hideSkin(token)
		if M.IsTotem(token) then
			-- a totem: the game's frame is away, and nothing goes in its place
			hideFriend(token)
			return true
		end
		local f = M.Friend(token)
		if not pcall(f.SetParent, f, plate) then
			pcall(f.SetParent, f, UIParent)
		end
		M.Place(f, plate)
		-- (out of sight until it is theirs: M.Name)
		f:Hide()
		M.Name(f, src)
		return true
	end
	hideFriend(token)
	-- on the plate itself, so it is placed, scaled and faded with it
	if not pcall(s.SetParent, s, plate) then
		pcall(s.SetParent, s, UIParent)
	end
	M.Place(s, plate)
	s.bmPlate = plate
	-- somebody new: the bars jump to them, and the lanes read them afresh
	F.Fresh(s)
	-- ONE PAINT (2026-10-17, audit): a skin that was hidden is painted by its
	-- own OnShow (Unit.lua, F.Dress), so only one already up is painted here
	local up = s:IsShown()
	s:Show()
	if up then
		F.Paint(s, src)
	end
	M.PaintEnemyGuild(s, src)
	if F.Auras then
		F.Auras.Refresh(s)
	end
	return true
end

-- AN ENEMY PLAYER'S GUILD (Josh 2026-10-17: "Enemy players should also show
-- guild"): under their bar in the green a friend's guild is in, where their
-- cast bar goes; it steps aside while they cast
function M.PaintEnemyGuild(s, src)
	if not s.bmGuild then
		local g = s:CreateFontString(nil, "OVERLAY")
		BT.Fonts.Set(g, "text", M.FRIEND_SIZE.sub, "")
		g:SetShadowColor(0, 0, 0, 1)
		g:SetShadowOffset(1, -1)
		g:SetWordWrap(false)
		local gap = (F.KINDS.plate and F.KINDS.plate.castGap) or 5
		g:SetPoint("TOP", s, "BOTTOM", 0, -gap)
		g:SetTextColor(M.FRIEND_GUILD[1], M.FRIEND_GUILD[2], M.FRIEND_GUILD[3])
		s.bmGuild = g
		if s.cast and s.cast.HookScript then
			s.cast:HookScript("OnShow", function()
				g:Hide()
			end)
			s.cast:HookScript("OnHide", function()
				g:SetShown((g:GetText() or "") ~= "")
			end)
		end
	end
	local g = s.bmGuild
	local guild = src:IsPlayer() and s.bmUnit and F.Plain(_G.GetGuildInfo, s.bmUnit) or nil
	local line = (type(guild) == "string" and guild ~= "") and ("<" .. guild .. ">") or ""
	g:SetText(line)
	local casting = s.cast and s.cast.IsShown and s.cast:IsShown()
	g:SetShown(line ~= "" and not casting)
	return line
end

-- the plate went (or is somebody else's now): ours off it, the client's back
function M.Removed(token)
	hideSkin(token)
	hideFriend(token)
	giveBack(token)
end

-- FRIEND OR ENEMY, AGAIN (2026-10-17, audit). Which frame a plate wears is
-- chosen when it is added, and the client restyles its own plate in place
-- when a unit's faction changes, without taking it away and adding it again:
-- a guildmate who starts a duel kept a friend's name with no health bar, and
-- an enemy who flagged for PvP the same. [token] = whether it was drawn as a
-- friend; a plate is dressed again only when that has changed. The side is
-- the game's (M.IsFriend), asked again on UNIT_FACTION as the client's own
-- plate does, and on UNIT_FLAGS as well.
M.side = {}
function M.Recheck(token)
	local was = M.side[token]
	if was == nil or not F.Plain(UnitExists, token) then
		return false
	end
	local friend = M.IsFriend(token)
	if friend == was then
		return false
	end
	if M.PlateOf(token) then
		M.Added(token)
	else
		-- a plate the client keeps from addons now: nothing of ours left on it
		M.side[token] = friend
		M.Removed(token)
	end
	return true
end

-- every plate in view, dressed or given back as the module is now.
-- ALL FORTY (2026-10-17, audit): a friend's name and a totem's frame put
-- away can be on any plate, not only the first M.PLATES, and the sweep
-- stopped at those; a friend past them kept the game's style until they left
-- view, and a totem's frame stayed at no alpha with the module off.
function M.Sweep()
	local on = BT.Enabled("nameplates")
	local n = 0
	for i = 1, M.MAX_PLATES do
		local token = M.Token(i)
		if on and F.Plain(UnitExists, token) then
			if M.Added(token) then
				n = n + 1
			end
		else
			M.Removed(token)
			M.side[token] = nil
		end
	end
	-- and any frame of the client's still put away for a plate that is gone
	local left = {}
	for token in pairs(M.lent) do
		if not (on and F.Plain(UnitExists, token)) then
			left[#left + 1] = token
		end
	end
	for _, token in ipairs(left) do
		M.Removed(token)
	end
	targetDots()
	return n
end

-- a new target: every plate in view says again whether it is the one
function M.TargetChanged()
	for token, s in pairs(M.skins) do
		if s:IsShown() then
			F.PaintRange(s, F.Source(token))
		end
	end
	for token, f in pairs(M.friends) do
		if f:IsShown() then
			local target = F.Source(token):IsTarget()
			F.AlphaFrom(f.under, target, 1, 0)
			M.Steady(f, target)
		end
	end
	targetDots()
end

-- every plate's lanes reading while the module is on, and put away while it
-- is off (A.Pause in Auras.lua, out of combat only)
local function pauseAll(paused)
	if F.Auras then
		for _, s in pairs(M.skins) do
			F.Auras.Pause(s, paused)
			-- and your stacks on the enemy (M.StackRow)
			if s.bmStacks and not inCombat() then
				pcall(s.bmStacks.SetEnabled, s.bmStacks, not paused)
			end
		end
	end
end

M.events = CreateFrame("Frame")
for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
	"PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "UNIT_NAME_UPDATE", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
	"UNIT_LEVEL", "RAID_TARGET_UPDATE", "UNIT_FACTION", "UNIT_FLAGS", "GROUP_ROSTER_UPDATE",
	"UNIT_HEALTH", "UNIT_MAXHEALTH", "SPELLS_CHANGED", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE" }) do
	pcall(M.events.RegisterEvent, M.events, event)
end
M.events:SetScript("OnEvent", function(_, event, token)
	if event == "NAME_PLATE_UNIT_REMOVED" then
		-- given back even with the module off: nothing of ours stays on a
		-- plate the client is about to hand to somebody else
		if type(token) == "string" then
			M.Removed(token)
			M.side[token] = nil
		end
		targetDots()
		return
	end
	if event == "PLAYER_REGEN_ENABLED" then
		-- (before the module's own switch: one turned off in a fight still
		-- owes you your setting)
		if M.namesOwed then
			M.NamesInside()
		end
		-- PAUSED AS THE MODULE IS (2026-10-17, audit): the client refuses a
		-- pause in a fight and nothing asked again, so a module switched on
		-- in one left every plate's lanes put away, and one switched off left
		-- them reading
		pauseAll(not BT.Enabled("nameplates"))
	end
	if not BT.Enabled("nameplates") then
		return
	end
	-- a talent moved or a spell learned: your stacks on enemies, made again
	if event == "SPELLS_CHANGED" or event == "TRAIT_CONFIG_UPDATED" or event == "PLAYER_TALENT_UPDATE" then
		-- (a talent moved: read again, whichever frame hears it first)
		if event ~= "SPELLS_CHANGED" and F.Timers and F.Timers.DropTalents then
			F.Timers.DropTalents()
		end
		pcall(M.StackRows)
		return
	end
	if event == "PLAYER_REGEN_ENABLED" and M.stacksOwed then
		pcall(M.StackRows)
	end
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		-- a friend's health bar; an enemy's frame hears its own
		local f = type(token) == "string" and M.friends[token]
		if f and f:IsShown() then
			M.PaintFriendHealth(f, F.Source(token))
		end
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		if type(token) == "string" then
			M.Added(token)
		end
		targetDots()
	elseif event == "UNIT_FACTION" or event == "UNIT_FLAGS" then
		-- a duel, a PvP flag: friend or enemy again, for that plate - or for
		-- every plate when it is yours that changed
		if token == "player" then
			local all = {}
			for t in pairs(M.side) do
				all[#all + 1] = t
			end
			for _, t in ipairs(all) do
				M.Recheck(t)
			end
			targetDots()
		elseif type(token) == "string" and M.side[token] ~= nil and M.Recheck(token) then
			targetDots()
		end
	elseif event == "RAID_TARGET_UPDATE" then
		-- THE SKULL MOVES ON (2026-10-17, audit): only the unit frames heard
		-- this, so mid-pull the next enemy's plate showed no mark and the last
		-- one kept it until it died. The marks alone, on every plate up.
		for t, s in pairs(M.skins) do
			if s:IsShown() then
				F.PaintMarker(s, F.Source(t))
			end
		end
		-- and on the friends' names
		for t, f in pairs(M.friends) do
			if f:IsShown() then
				M.PaintFriendMark(f, F.Source(t))
			end
		end
	elseif event == "GROUP_ROSTER_UPDATE" then
		-- someone joined, left or changed groups: every friend's dot again
		for t, f in pairs(M.friends) do
			if f:IsShown() then
				M.PaintGroup(f, F.Source(t))
			end
		end
	elseif event == "PLAYER_TARGET_CHANGED" then
		M.TargetChanged()
	elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
		-- talking to an NPC: what it is, learned (M.Learn); `token` is the type
		if type(token) == "number" then
			M.Learn(token)
		end
	elseif event == "UNIT_NAME_UPDATE" then
		-- a friend's name the game had not sent yet, or an enemy's guild
		local f = type(token) == "string" and M.friends[token]
		if f and f:IsShown() then
			M.Name(f, F.Source(token))
		end
		local s = type(token) == "string" and M.skins[token]
		if s and s:IsShown() then
			M.PaintEnemyGuild(s, F.Source(token))
		end
	elseif event == "UNIT_LEVEL" then
		-- a friend's new level; yours changes the colour of everyone's
		for t, f in pairs(M.friends) do
			if f:IsShown() and (token == "player" or t == token) then
				M.PaintFriend(f, F.Source(t))
			end
		end
		-- an enemy's level tab too (2026-10-17, audit); its own new level it
		-- hears itself
		if token == "player" then
			for t, s in pairs(M.skins) do
				if s:IsShown() and s.levelText then
					s.levelText:SetText(F.LevelTag(F.Source(t)))
				end
			end
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		-- switched on in a fight: made now it is over
		if M.makeAfter then
			M.MakeAll()
			M.Sweep()
		end
		if M.minionsAfter ~= nil then
			M.ShowMinions(M.minionsAfter)
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		M.Sweep()
		M.NamesInside()
	end
end)

-- ---------------------------------------------------------------------------
-- The NPC record (the Testing page's Record button)
-- ---------------------------------------------------------------------------
--
-- WHAT THE GAME SAYS AN NPC IS (Josh 2026-10-04: "Is there a better way to
-- handle this besides name matching? Do NPCs have a flag or something else in
-- the API we could use?", then "Let's do that"). No flag reaches an addon, but
-- the cursor the game shows over a unit is chosen from its flags - buy,
-- repair, trainer, taxi, innkeeper, stable master - and SetUnitCursorTexture
-- draws it onto a texture: the call the game's own soft-target icons make.
-- The game makes it only for the unit you soft-target, so whether it answers
-- for any plate in view is what this finds out. For each friendly NPC's plate
-- in view: its name, the title read, the role BeebMod picks, whether the game
-- calls it interactable, and the cursor it draws, with and without the
-- low-priority ones; and the zone and its map, for the capitals.
local function describe(v)
	if F.Secret(v) then
		return "SECRET(" .. type(v) .. ")"
	end
	if type(v) == "string" then
		return ("%q"):format(v:sub(1, 40))
	end
	return tostring(v)
end

-- EVERY PLATE THE GAME HAS (Josh 2026-10-17: "Seems like the nameplates
-- still aren't always appearing"). A missing name is one of three things: the
-- game made no plate (its distance, its settings), it made one and faded it
-- (behind a wall, far off), or it made one and ours is not on it. So the
-- record says how the game is set to draw them - every setting whose name
-- starts "nameplate", with its default and whether an addon may change it -
-- and then each plate it has, with whether ours is on it and how faded the
-- game has made it.
M.PLATE_CVARS = { "nameplateMaxDistance", "nameplateShowAll", "nameplateShowFriends", "nameplateShowFriendlyNPCs",
	"nameplateShowEnemies", "nameplateMotion", "nameplateOccludedAlphaMult", "nameplateMinAlpha",
	"nameplateMinAlphaDistance", "nameplateMaxAlphaDistance", "nameplateTargetBehindMaxDistance" }

function M.DumpPlates(lines)
	local names = {}
	if type(_G.ConsoleGetAllCommands) == "function" then
		local ok, all = pcall(_G.ConsoleGetAllCommands)
		for _, c in ipairs(ok and type(all) == "table" and all or {}) do
			local n = type(c) == "table" and c.command or nil
			if type(n) == "string" and n:lower():find("^nameplate") then
				names[#names + 1] = n
			end
		end
	end
	if #names == 0 then
		names = M.PLATE_CVARS
	end
	table.sort(names)
	for _, n in ipairs(names) do
		local said = nil
		local get = _G.C_CVar and _G.C_CVar.GetCVarInfo
		if type(get) == "function" then
			local ok, value, default, _, _, locked, secure = pcall(get, n)
			if ok and value ~= nil then
				said = ("%s (default %s%s%s)"):format(describe(value), describe(default),
					locked and ", locked" or "", secure and ", secure" or "")
			end
		end
		lines[#lines + 1] = ("cvar %s = %s"):format(n, said or describe(cvar(n)))
	end
	-- each token's plate, asked for by token: a plate frame on this client
	-- does not say whose it is (its namePlateUnitToken came back empty)
	local plates, players = 0, 0
	for t = 1, M.MAX_PLATES do
		local token = M.Token(t)
		local plate = M.PlateOf(token)
		if plate then
			plates = plates + 1
			local player = F.Plain(UnitIsPlayer, token)
			if player then
				players = players + 1
			end
			local ours = "none"
			if M.friends[token] and M.friends[token]:IsShown() then
				ours = "name"
			elseif M.skins[token] and M.skins[token]:IsShown() then
				ours = "frame"
			end
			local alpha = BT.Pill.Number(plate.GetEffectiveAlpha and plate:GetEffectiveAlpha(), -1)
			-- WHY A SIDE (Josh 2026-11-13: "Nameplates dont seem to be showing for
			-- enemy faction players. All their names are just yellow"): what the
			-- game says of the unit, and how faded our own frame on the plate is
			local up = (M.friends[token] and M.friends[token]:IsShown() and M.friends[token])
				or (M.skins[token] and M.skins[token]:IsShown() and M.skins[token]) or nil
			local oursAlpha = BT.Pill.Number(up and up.GetEffectiveAlpha and up:GetEffectiveAlpha(), -1)
			-- how large the game draws the plate, and ours on it (M.Steady)
			local scale = BT.Pill.Number(plate.GetEffectiveScale and plate:GetEffectiveScale(), -1)
			local oursScale = BT.Pill.Number(up and up.GetEffectiveScale and up:GetEffectiveScale(), -1)
			lines[#lines + 1] = ("%s %s player=%s friend=%s ours=%s alpha=%.2f oursAlpha=%.2f scale=%.2f oursScale=%.2f reaction=%s attack=%s pvp=%s class=%s"):format(
				token, describe(F.Plain(UnitName, token)), describe(player), describe(M.IsFriend(token)),
				ours, alpha, oursAlpha, scale, oursScale, describe(F.Plain(_G.UnitReaction, token, "player")),
				describe(F.Plain(_G.UnitCanAttack, "player", token)), describe(F.Plain(_G.UnitIsPVP, token)),
				M.ClassSaid(token))
		end
	end
	lines[#lines + 1] = ("plates: %d of %d in use, %d of them players"):format(plates, M.MAX_PLATES, players)
	return plates
end

-- a plate's class for the record: its token, or that the game keeps it
-- secret (Unit.lua, F.HiddenClassColour)
function M.ClassSaid(token)
	local src = F.Source(token)
	if src:HiddenClass() then
		return "secret"
	end
	return tostring(src:Class())
end

function M.Dump()
	local lines = {}
	local probe = M.probeTexture
	if not probe then
		probe = UIParent:CreateTexture(nil, "BACKGROUND")
		probe:Hide()
		M.probeTexture = probe
	end
	local function cursor(token, low, style, gamepad)
		local set = _G.SetUnitCursorTexture
		if type(set) ~= "function" then
			return "no SetUnitCursorTexture"
		end
		if inCombat() then
			return "not asked in a fight"
		end
		pcall(probe.SetTexture, probe, nil)
		local ok, has = pcall(set, probe, token, style, low, gamepad)
		if not ok then
			return "error " .. tostring(has):sub(1, 60)
		end
		local okT, tex = pcall(probe.GetTexture, probe)
		local okA, atlas = false, nil
		if probe.GetAtlas then
			okA, atlas = pcall(probe.GetAtlas, probe)
		end
		return ("has=%s tex=%s atlas=%s"):format(describe(has), describe(okT and tex or nil), describe(okA and atlas or nil))
	end
	local map
	if C_Map and C_Map.GetBestMapForUnit then
		local ok, m = pcall(C_Map.GetBestMapForUnit, "player")
		map = ok and m or nil
	end
	local zone = _G.GetRealZoneText and _G.GetRealZoneText() or nil
	lines[#lines + 1] = ("zone=%s map=%s capital=%s"):format(describe(zone), describe(map), tostring(M.InCapital()))
	M.DumpPlates(lines)
	for i = 1, 40 do
		local token = M.Token(i)
		local src = F.Source(token)
		-- the NPCs that wear a friend's name, where a role's picture goes
		if F.Plain(UnitExists, token) and M.IsFriend(token) and not src:IsPlayer() then
			local title, tipName = M.Subtitle(token)
			local role = M.RoleOf(token)
			local interactable = F.Raw(_G.UnitIsInteractable, token)
			-- and whether a player controls it, for a pet's owner line (M.Owned)
			local controlled = F.Raw(_G.UnitPlayerControlled, token)
			lines[#lines + 1] = ("%s %s | title=%s | role=%s | controlled=%s | owner=%s | interactable=%s | cursor %s | low %s"):format(token,
				describe(F.Plain(UnitName, token) or tipName), describe(title), role and role.key or "none",
				describe(controlled), describe(M.OwnerTag(title)), describe(interactable),
				cursor(token, nil, nil, true), cursor(token, true, nil, true))
			-- and the mouse's pictures, which the gamepad's may not have
			local mouse = Enum and Enum.CursorStyle and Enum.CursorStyle.Mouse or 0
			lines[#lines + 1] = ("    mouse %s | mouse low %s | kind %s"):format(cursor(token, nil, mouse, false),
				cursor(token, true, mouse, false), tostring(M.CursorOf(token)))
		end
	end
	BT.EnsureBound()
	BeebModDB.nameplatesDump = { at = BT.Util.Now(), lines = lines }
	return #lines
end

BT.Record("nameplatesDump", M.Dump, "nameplates")

-- ---------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------

function M:OnEnable()
	M.MakeAll()
	pcall(M.StackRows)
	-- the lanes read again, if they were put away with the module
	pauseAll(false)
	-- (the sweep tells the target frame whether its plate carries your
	-- damage now: Timers.lua, T.PaintTargetDots)
	M.Sweep()
	if opt("minions", true) then
		M.ShowMinions(true)
	end
	M.NamesInside()
end

function M:OnBind()
	if BT.Enabled("nameplates") then
		M:OnEnable()
	end
end

-- every plate back as the game draws it, and the lanes stop reading
function M:OnDisable()
	-- (and your target's damage back over the target frame, by the sweep)
	M.Sweep()
	pauseAll(true)
	-- the game's pet plates as you had them
	M.ShowMinions(false)
	-- and its names-only setting
	M.NamesInside()
end

-- ---------------------------------------------------------------------------
-- Your stacks on an enemy
-- ---------------------------------------------------------------------------

-- THE STACKS YOU PUT ON AN ENEMY (Josh 2026-12-01, after the stacks of his
-- own buffs went on the resource display: "there are talents that use
-- similar stacks, but they go on enemies instead of the player. Can we add
-- those stack counts to our enemy nameplates? Just need to make sure they
-- don't overlap the dot timers").
--
-- A small picture for each, with the stack count on it, to the RIGHT of the
-- plate. Your damage over time is in lanes above the plate and the cast bar
-- is under it, so the right is the side with nothing on it. They start past
-- the bracket an elite or a rare wears there.
--
-- NOTHING HERE READS AN AURA. It is one of the client's aura containers
-- (Modules/UnitFrames/Auras.lua) on the plate's enemy, told to show only
-- these debuffs and only yours, and the CLIENT writes the count. It writes
-- no number for one stack, as on every buff in the game.
--
-- WHICH DEBUFFS. From the client's spell tables (build 1.60.1.71139): the
-- debuffs a class puts on an enemy that stack. Each is there only when you
-- have the talent or the spell of that name (the resource display's check,
-- M.StackKnown there). A rogue's poisons are on the weapon and in no
-- spellbook, so a rogue always has them (`always`).
M.ENEMY_STACKS = {
	PRIEST = { { name = "Shadow Weaving", ids = { 15258 } } },
	MAGE = {
		{ name = "Winter's Chill", ids = { 12579 } },
		{ name = "Improved Scorch", ids = { 22959 } },
	},
	WARRIOR = { { name = "Sunder Armor", ids = { 7386, 7405, 8380, 11596, 11597 } } },
	ROGUE = {
		{ name = "Deadly Poison", ids = { 2818, 2819, 11353, 11354, 25349 }, always = true },
		{ name = "Wound Poison", ids = { 13218, 13222, 13223, 13224 }, always = true },
	},
	DRUID = { { name = "Lacerate", ids = { 414644, 414647, 1235826, 1235827, 1328616, 1328617 } } },
	-- NO CRUSADER STRIKE (Josh 2026-12-01: "Not seeing crusader strike?",
	-- then the debuff's tooltip: "is this why? the name is different"). The
	-- debuff on his target was Judgement of the Crusader, which does not
	-- stack. Crusader Strike is in the client's tables from older games and
	-- is no talent and no class spell of Forever's, so a paladin has nothing
	-- here. The judgement has a timer above the plate
	-- (Modules/UnitFrames/Timers.lua). scripts/audit-stacks.py checks this
	-- table against the client's.
}
-- how big a picture is, how many at most, and how far right of the plate
-- the first starts (the bracket is 6 wide, 6 out)
M.STACK_SIZE, M.STACK_MAX, M.STACK_OUT = 16, 3, 16
M.stackSaid = { made = 0, refused = nil }

-- the debuffs you can put on an enemy: { [spell] = true }, and their names
-- as a word to tell a change by; nil where there are none or they are
-- switched off
function M.StackIds()
	if not opt("stacks", true) then
		return nil, "off"
	end
	local ok, _, class = pcall(UnitClass, "player")
	local all = ok and type(class) == "string" and M.ENEMY_STACKS[class] or nil
	if not all then
		return nil, ""
	end
	-- (the talents and the check are the timers', kept until a talent moves:
	-- Modules/UnitFrames/Timers.lua, T.Talents and T.Known)
	local T = F.Timers
	local talents = T and T.Talents and T.Talents() or {}
	-- THE SPELL'S OWN RANKS FROM YOUR BOOK AS WELL (Josh 2026-12-01, a
	-- paladin hitting a Zanzil Hunter: "Not seeing crusader strike?"). A
	-- strike that leaves its own debuff leaves it under the number of the
	-- rank you cast, and the tables did not say which ranks Forever teaches.
	-- So every rank of that name in your spellbook is asked for too.
	local book = F.Timers and F.Timers.Ids
	local ids, names, said = {}, {}, {}
	for _, spec in ipairs(all) do
		local known = spec.always or (T and T.Known and T.Known(spec, talents)) or false
		local mine = 0
		if known then
			names[#names + 1] = spec.name
			for _, id in ipairs(spec.ids) do
				ids[id] = true
			end
			-- IN ORDER (the review, 2026-12-01): the word that says whether
			-- a row must be made again had the ranks as the book's table
			-- gave them, which is no order, so the same spells could read
			-- as a change and every plate's row be made again
			local ranks = {}
			for id in pairs(book and book(spec.name) or {}) do
				ids[id] = true
				ranks[#ranks + 1] = id
			end
			table.sort(ranks)
			for _, id in ipairs(ranks) do
				names[#names + 1] = tostring(id)
			end
			mine = #ranks
		end
		said[#said + 1] = ("%s %s"):format(spec.name, known and ("yours, %d ranks in your book"):format(mine) or "not yours")
	end
	M.stackSaid.each = table.concat(said, "; ")
	if #names == 0 then
		return nil, ""
	end
	return ids, table.concat(names, ",")
end

-- one plate's row, made or made again for new talents; out of a fight
function M.StackRow(s, ids, sig)
	if not (s and F.Auras and F.Auras.Container) then
		return nil
	end
	if s.bmStackSig == sig then
		return s.bmStacks
	end
	if s.bmStacks then
		pcall(s.bmStacks.SetEnabled, s.bmStacks, false)
		s.bmStacks:Hide()
		s.bmStacks = nil
	end
	s.bmStackSig = sig
	if not ids then
		return nil
	end
	-- A ROW IS KEPT AND USED AGAIN (the review, 2026-12-01). The switch
	-- thrown off and on, or a talent taken out and put back, made a new row
	-- on every one of the forty plates each time, and the game never frees a
	-- frame. A row is kept by the debuffs it was made for and brought back
	-- when they are wanted again.
	s.bmStackRows = s.bmStackRows or {}
	local kept = s.bmStackRows[sig]
	if kept then
		pcall(kept.SetEnabled, kept, BT.Enabled("nameplates") and true or false)
		kept:Show()
		s.bmStacks = kept
		M.stackSaid.again = (M.stackSaid.again or 0) + 1
		return kept
	end
	local ok, c = pcall(F.Auras.Container, s, {
		key = "enemyStacks", max = M.STACK_MAX, size = M.STACK_SIZE,
		filter = "HARMFUL|PLAYER",
		candidate = { includeSpellIDs = ids },
		-- quiet: no dispel ring; click-through: the plate takes the click;
		-- no sweep: the lanes above the plate are what run down
		init = F.Auras.IconButton(M.STACK_SIZE, true, true, nil, true),
	}, s.bmUnit)
	if not (ok and c) then
		M.stackSaid.refused = ok and "the game made no container" or tostring(c)
		return nil
	end
	c:ClearAllPoints()
	c:SetPoint("LEFT", s, "RIGHT", M.STACK_OUT, 0)
	c:SetSize(M.STACK_MAX * (M.STACK_SIZE + 2), M.STACK_SIZE)
	pcall(c.SetEnabled, c, BT.Enabled("nameplates") and true or false)
	c:Show()
	s.bmStacks = c
	s.bmStackRows[sig] = c
	M.stackSaid.made = M.stackSaid.made + 1
	return c
end

-- every plate's row, after a talent moved, a spell was learned or the
-- switch was thrown; owed after a fight where one is on
function M.StackRows()
	if inCombat() then
		M.stacksOwed = true
		return false
	end
	M.stacksOwed = nil
	local ids, sig = M.StackIds()
	M.stackSaid.sig = sig
	for _, s in pairs(M.skins) do
		M.StackRow(s, ids, sig)
	end
	return true
end

-- talents the game had not loaded at login (Modules/UnitFrames/Timers.lua)
if F.Timers and F.Timers.OnTalents then
	F.Timers.OnTalents(function()
		if BT.Enabled("nameplates") then
			M.StackRows()
		end
	end)
end

-- for What loaded, on the Testing page
function M.StackSaid()
	local s = M.stackSaid
	local sig = s.sig
	if sig == nil then
		sig = select(2, M.StackIds())
	end
	local up = 0
	for _, skin in pairs(M.skins) do
		if skin.bmStacks then
			up = up + 1
		end
	end
	return ("stacks on enemies: %s (%s), on %d plates, rows made %d%s%s"):format(
		sig == "off" and "switched off" or (sig ~= "" and sig or "none for you"), s.each or "class not read", up, s.made,
		M.stacksOwed and ", owed after the fight" or "", s.refused and (", refused: " .. s.refused:sub(1, 80)) or "")
end

-- whether an enemy's plate shows its mana (Unit.lua asks, in paintPower)
F.PlateMana = function()
	return opt("mana", true) and true or false
end

-- ---------------------------------------------------------------------------
-- Its parts
-- ---------------------------------------------------------------------------

-- THE NAMEPLATES' PARTS, under their row on the Unit frames page (the
-- settings canvas, Josh 2026-10-04)
function M:Parts()
	return {
		{ label = "Friendly players and NPCs", field = "friends",
			get = function() return opt("friends", true) and true or false end,
			set = function(on)
				-- on is the default, so only off is written down (written out:
				-- `(not on) and false or nil` is nil either way)
				if on then
					M.SetOpt("friends", nil)
				else
					M.SetOpt("friends", false)
				end
				M.Sweep()
				M.NamesInside()
			end },
		{ label = "Only names in dungeons and raids",
			blurb = "Raid markers sit above players there. Their nameplates lose the health bar and level",
			field = "namesInside",
			get = function() return opt("namesInside", false) and true or false end,
			set = function(on)
				M.SetOpt("namesInside", on and true or nil)
				M.NamesInside()
			end },
		{ label = "Pets and minions", field = "minions",
			get = function() return opt("minions", true) and true or false end,
			set = function(on)
				if on then
					M.SetOpt("minions", nil)
				else
					M.SetOpt("minions", false)
				end
				M.ShowMinions(on)
			end },
		-- (Josh 2026-12-03: "Can we add a mana bar to enemy nameplates?" The
		-- line is the frame's own power bar: Unit.lua, `manaLine`)
		{ label = "Mana on enemies", blurb = "Blue mana line along the bottom of an enemy's health bar",
			field = "mana",
			get = function() return opt("mana", true) and true or false end,
			set = function(on)
				if on then
					M.SetOpt("mana", nil)
				else
					M.SetOpt("mana", false)
				end
				for token, s in pairs(M.skins) do
					if s:IsShown() and F.PaintPower then
						pcall(F.PaintPower, s, F.Source(token))
					end
				end
			end },
		-- (Josh 2026-12-01: your stacks on an enemy, M.StackRow)
		{ label = "Your stacks on enemies", blurb = "Your stacking debuffs to the right of the nameplate", field = "stacks",
			get = function() return opt("stacks", true) and true or false end,
			set = function(on)
				if on then
					M.SetOpt("stacks", nil)
				else
					M.SetOpt("stacks", false)
				end
				M.StackRows()
			end },
	}
end

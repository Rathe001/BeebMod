-- Action bars, in the same clothes as everything else (Josh 2026-09-20).
--
-- The toolkit's window, dock and tooltips are all one surface: a near-black
-- fill, a hairline rim, flat squares. The action bars are the one thing left
-- on screen still wearing the client's gilt-edged art, and they are the
-- biggest block of interface a player looks at.
--
-- WHAT THIS DOES AND DOES NOT TOUCH. An action button is a SECURE frame: the
-- client owns where it is, how big it is, and what happens when you press it,
-- and an addon that moves or resizes one in combat is an addon that stops
-- working. Nothing here touches position, size, or a single attribute - only
-- textures and fonts, which are not protected and never taint anything.
--
--   the gilt border      hidden; our own fill and rim in its place
--   the icon             cropped, because every icon ships with its own
--                        border baked into the corners of the image
--   pushed / checked     flat colour instead of the client's bevels
--   the hotkey           small, quiet, and in the corner
--   the macro name       shown, and a small square in the top left corner
--                        marks a button that holds a macro
--
-- It is a module like any other, so it can be switched off and the client's
-- art comes straight back.
local _, BT = ...
local CreateFrame, C_Timer, hooksecurefunc = BT.Cpu.For("Modules/Bars/Bars.lua")
local unpack = unpack or table.unpack

local U = BT.Util

local M = BT.Module({
	key = "bars",
	feature = "interface",
	title = "Action bars",
	order = 50,
})

-- ---------------------------------------------------------------------------
-- What counts as an action button
-- ---------------------------------------------------------------------------

-- The client builds these by name, and which of them exist depends on the
-- build and on what the player has switched on. Any that are not there are
-- simply skipped - asking is cheaper than keeping a list per client version.
local BAR_NAMES = {
	"ActionButton",
	"MultiBarBottomLeftButton",
	"MultiBarBottomRightButton",
	"MultiBarRightButton",
	"MultiBarLeftButton",
	"MultiBar5Button",
	"MultiBar6Button",
	"MultiBar7Button",
	"PetActionButton",
	"StanceButton",
	"ShapeshiftButton",
	"PossessButton",
	"OverrideActionBarButton",
}
local PER_BAR = 12

-- ICONS COME WITH THEIR OWN BORDER (Josh 2026-09-20). Every spell icon in the
-- game is drawn with a dark bevelled frame around the edge of the image, on
-- the assumption that the button's own art will cover it. Ours does not, so
-- the outer twelfth is trimmed off and what is left is the picture.
local CROP = 0.08

local FILL = BT.Widgets.FILL
local RIM = BT.Widgets.RIM
local ACCENT = BT.Widgets.ACCENT

local styled = setmetatable({}, { __mode = "k" })
-- the buttons wearing ours now (see DRESSED ONCE below)
local dressed = setmetatable({}, { __mode = "k" })

-- the tests look at what a button is wearing
function M.Skins()
	return styled
end

-- FIXED, NOT ASKED (the settings canvas, Josh 2026-10-04: "This addon is
-- supposed to be an opinionated solution, not fully customizable"). Hotkeys
-- shown. (2026-10-05, cleanup) Nothing reads the old switches now, so the
-- code that read them is gone. Macro names were hidden until 2026-11-14 (see
-- A MACRO SAYS SO below).

-- ---------------------------------------------------------------------------
-- One button
-- ---------------------------------------------------------------------------

-- The client keeps these in half a dozen places depending on the build: on the
-- button, under a global of its own name, or behind a getter. Ask every way we
-- know and take the first answer.
local function piece(button, key, suffix)
	if button[key] then
		return button[key]
	end
	local name = button.GetName and button:GetName()
	if name and suffix then
		return _G[name .. suffix]
	end
	return nil
end

local function skin(button)
	local s = styled[button]
	if s then
		return s
	end
	if not (button and button.CreateTexture) then
		return nil
	end
	-- A RIM IS A RING, NOT A RECTANGLE UNDER THE FILL (Josh 2026-09-21). The
	-- fill is translucent, so a rim drawn full-size underneath it bled twelve
	-- percent of the border colour through the whole surface - set the border
	-- red and the background went red. See UI/Pill.lua.
	-- BACKGROUND, so it sits under the icon the client puts at BORDER
	s = BT.Pill.Surface(button, "BACKGROUND", -8)
	styled[button] = s
	return s
end

-- What a texture of the client's showed, so it can show it again: an atlas
-- or a file, and the part of the file it was showing.
local function snapshot(t)
	local snap = {}
	if t.GetAtlas then
		local ok, atlas = pcall(t.GetAtlas, t)
		snap.atlas = (ok and type(atlas) == "string" and atlas ~= "") and atlas or nil
	end
	if t.GetTexture then
		local ok, file = pcall(t.GetTexture, t)
		if ok and (type(file) == "string" or type(file) == "number") then
			snap.file = file
		end
	end
	if t.GetTexCoord then
		local ok, a, b, c, d, e, f, g, h = pcall(t.GetTexCoord, t)
		if ok and type(a) == "number" then
			snap.coords = { a, b, c, d, e, f, g, h }
		end
	end
	return snap
end

local function restoreTex(t, snap)
	if not (t and snap) then
		return
	end
	if snap.atlas and t.SetAtlas then
		pcall(t.SetAtlas, t, snap.atlas)
	elseif snap.file and t.SetTexture then
		pcall(t.SetTexture, t, snap.file)
		if snap.coords and t.SetTexCoord then
			pcall(t.SetTexCoord, t, unpack(snap.coords))
		end
	end
end
M.SnapshotTexture, M.RestoreTexture = snapshot, restoreTex

-- Everything the client draws round the outside. Hidden rather than removed:
-- switching the module off has to give every one of them back. (Border is
-- the green edge on an equipped item: ours stands in for it, see equipped.)
local ART = {
	{ "NormalTexture", "NormalTexture" },
	{ "SlotBackground", nil },
	{ "SlotArt", nil },
	{ "IconMask", nil },
	{ "Border", "Border" },
	{ "FloatingBG", "FloatingBG" },
}

local function hideArt(button, hide)
	for _, pair in ipairs(ART) do
		local art = piece(button, pair[1], pair[2])
		if art and art.SetAlpha then
			-- alpha rather than Hide: the client shows some of these itself on
			-- every update, and a hidden texture it shows again is visible,
			-- while a transparent one it shows again is still transparent
			art:SetAlpha(hide and 0 or 1)
		end
	end
	-- the one that is a method rather than a region on some builds: what it
	-- was is remembered the first time, and put back on `plain`
	if button.SetNormalTexture then
		if hide then
			if button.beebsNormal == nil then
				local ok, snap = pcall(function()
					local t = button.GetNormalTexture and button:GetNormalTexture()
					return t and snapshot(t) or false
				end)
				button.beebsNormal = ok and snap or false
			end
			pcall(button.SetNormalTexture, button, nil)
		elseif button.beebsNormal then
			local snap = button.beebsNormal
			if snap.atlas then
				pcall(function() button:GetNormalTexture():SetAtlas(snap.atlas) end)
			elseif snap.file then
				pcall(button.SetNormalTexture, button, snap.file)
				pcall(function() restoreTex(button:GetNormalTexture(), snap) end)
			end
			button.beebsNormal = nil
		end
	end
end

-- AND THEIR OWN COLOUR BACK (2026-10-17, audit). The hotkey and the count
-- were given ours and never the client's again, so with the module off they
-- kept ours until /reload. What each was is written down the first time.
local function tint(fs, colour, plain)
	if not (fs and fs.SetTextColor) then
		return
	end
	if plain then
		local was = fs.beebsColour
		if was then
			fs:SetTextColor(was[1], was[2], was[3], was[4])
		end
		fs.beebsColour = nil
		return
	end
	if fs.beebsColour == nil then
		local ok, r, g, b, a = pcall(function() return fs:GetTextColor() end)
		fs.beebsColour = (ok and type(r) == "number") and { r, g, b, a } or false
	end
	fs:SetTextColor(colour[1], colour[2], colour[3])
end

local function styleText(button, hide)
	local name = button.GetName and button:GetName()
	local hotkey = piece(button, "HotKey", "HotKey")
	if hotkey then
		-- shown either way: ours are only a quieter colour
		hotkey:SetAlpha(1)
		tint(hotkey, { 0.55, 0.63, 0.59 }, hide)
	end
	local macro = piece(button, "Name", "Name")
	if macro then
		-- shown either way (they were hidden until 2026-11-14): ours are only
		-- the count's colour
		macro:SetAlpha(1)
		tint(macro, { 0.87, 0.92, 0.89 }, hide)
	end
	tint(piece(button, "Count", "Count"), { 0.87, 0.92, 0.89 }, hide)
	if name then
		local border = _G[name .. "FloatingBG"]
		if border and border.SetAlpha then
			border:SetAlpha(hide and 1 or 0)
		end
	end
end

-- Flat states instead of the client's bevels: one colour for "pressed", the
-- toolkit's green for "this one is on".
--
-- AND BACK AGAIN (Josh 2026-09-22). The highlight, pushed and checked
-- textures were replaced with flat colour and never put back, so with the
-- module off a pressed button or an active stance stayed a flat block until
-- /reload. What each was is written down the first time it is touched.
local STATES = {
	{ "Highlight", { 1, 1, 1, 0.12 } },
	{ "Pushed", { 0, 0, 0, 0.35 } },
	{ "Checked", nil }, -- the accent, read when it is painted
}

local function styleStates(button, plain)
	local was = button.beebsStates
	if plain then
		if was then
			for _, st in ipairs(STATES) do
				local snap = was[st[1]]
				local get, set = button["Get" .. st[1] .. "Texture"], button["Set" .. st[1] .. "Texture"]
				if snap and set then
					if snap.atlas then
						pcall(function() get(button):SetAtlas(snap.atlas) end)
					else
						pcall(set, button, snap.file)
						pcall(function() restoreTex(get(button), snap) end)
					end
				end
			end
			button.beebsStates = nil
		end
		return
	end
	if not was then
		was = {}
		for _, st in ipairs(STATES) do
			local get = button["Get" .. st[1] .. "Texture"]
			local ok, snap = pcall(function()
				local t = get and get(button)
				return t and snapshot(t) or nil
			end)
			was[st[1]] = ok and snap or nil
		end
		button.beebsStates = was
	end
	for _, st in ipairs(STATES) do
		local get, set = button["Get" .. st[1] .. "Texture"], button["Set" .. st[1] .. "Texture"]
		if set then
			pcall(set, button, "Interface\\Buttons\\WHITE8X8")
			local t = get and get(button)
			if t and t.SetColorTexture then
				local c = st[2] or { ACCENT[1], ACCENT[2], ACCENT[3], 0.30 }
				t:SetColorTexture(c[1], c[2], c[3], c[4])
				t:SetAllPoints()
			end
		end
	end
end

-- THE GREEN EDGE ON AN EQUIPPED ITEM (2026-10-17, audit). Border is not
-- frame art: the client shows it, tinted green, round a trinket or a weapon
-- you wear, and hides it on every other action. It was see-through with the
-- rest of the art, so nothing on a bar said what you had on. Its picture is
-- the client's bevelled frame, so it stays see-through, and a one-pixel ring
-- of ours in its colour shows while the client shows it, the way the bag
-- window rings an item's quality.
local equipped = setmetatable({}, { __mode = "k" })

local function paintEquipped(button)
	local e = equipped[button]
	local border = piece(button, "Border", "Border")
	if not (e and border) then
		return
	end
	-- the hooks cannot be taken off: switched off, ours stays down
	local ok, shown = pcall(function() return border:IsShown() end)
	if e.on and BT.Enabled("bars") and ok and shown then
		local okC, r, g, b = pcall(function() return border:GetVertexColor() end)
		if not (okC and type(r) == "number") then
			r, g, b = 0, 1, 0
		end
		BT.Pill.PaintRing(e.ring, { r, BT.Pill.Number(g, 1), BT.Pill.Number(b, 0), 1 })
	else
		BT.Pill.HideRing(e.ring)
	end
end
M.PaintEquipped = paintEquipped

local function styleEquipped(button, plain)
	local border = piece(button, "Border", "Border")
	local e = equipped[button]
	if not (border and (e or not plain)) then
		return
	end
	if not e then
		e = { ring = BT.Pill.Ring(button, "OVERLAY", 7) }
		equipped[button] = e
		-- the client shows it or hides it on every update of the action
		if type(hooksecurefunc) == "function" then
			for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
				if type(border[method]) == "function" then
					pcall(hooksecurefunc, border, method, function()
						paintEquipped(button)
					end)
				end
			end
		end
	end
	e.on = not plain
	if e.on then
		BT.Pill.PlaceRing(e.ring, button, 0, 1, 0)
	end
	paintEquipped(button)
end

-- A MACRO SAYS SO (Josh 2026-11-14: "We should show them. I can't tell which
-- icons are macros. If possible, some other visual indicator would be nice as
-- well so I can tell which buttons are macros at a glance"). The names show
-- again (styleText), and a button holding a macro wears a small square in the
-- accent colour in its top left corner, on a dark edge so it reads on any
-- icon. The hotkey has the top right and the count the bottom right. The
-- client writes the name on every update of the action (ActionButton.lua,
-- Update), so that is when the slot is asked what it holds.
M.MACRO_MARK = { size = 5, inset = 2 }
local marks = setmetatable({}, { __mode = "k" })

local function paintMacro(button)
	local m = marks[button]
	if not m then
		return
	end
	local is = false
	-- the hook cannot be taken off: switched off, ours stays down
	if m.on and BT.Enabled("bars") and type(_G.GetActionInfo) == "function" then
		local ok, kind = pcall(_G.GetActionInfo, button.action)
		is = ok and kind == "macro"
	end
	if is then
		m.mark:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
	end
	m.edge:SetShown(is)
	m.mark:SetShown(is)
end
M.PaintMacro = paintMacro

-- true while the button wears the mark, for the tests
function M.MacroMarked(button)
	local m = marks[button]
	return m and m.mark:IsShown() or false
end

local function styleMacro(button, plain)
	local name = piece(button, "Name", "Name")
	local m = marks[button]
	-- a button with no name to write (a pet's, a stance's) holds no macro
	if not (name and (m or not plain)) then
		return
	end
	if not m then
		local k = M.MACRO_MARK
		m = { edge = button:CreateTexture(nil, "OVERLAY", nil, 5), mark = button:CreateTexture(nil, "OVERLAY", nil, 6) }
		m.edge:SetColorTexture(0, 0, 0, 0.9)
		m.edge:SetSize(k.size + 2, k.size + 2)
		m.edge:SetPoint("TOPLEFT", button, "TOPLEFT", k.inset - 1, -(k.inset - 1))
		m.mark:SetSize(k.size, k.size)
		m.mark:SetPoint("TOPLEFT", button, "TOPLEFT", k.inset, -k.inset)
		marks[button] = m
		if type(hooksecurefunc) == "function" and type(name.SetText) == "function" then
			pcall(hooksecurefunc, name, "SetText", function()
				paintMacro(button)
			end)
		end
	end
	m.on = not plain
	paintMacro(button)
end

-- `plain` puts the client's own look back rather than applying ours.
function M.StyleButton(button, plain)
	if not (button and button.GetName) then
		return false
	end
	local icon = piece(button, "icon", "Icon") or piece(button, "Icon", "Icon")
	hideArt(button, not plain)
	styleText(button, plain)
	styleStates(button, plain)
	styleEquipped(button, plain)
	styleMacro(button, plain)

	local s = skin(button)
	if s then
		BT.Pill.PaintSurface(s, button, FILL, RIM)
		BT.Pill.ShowSurface(s, not plain)
	end

	if icon and icon.SetTexCoord then
		if plain then
			icon:SetTexCoord(0, 1, 0, 1)
		else
			icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
		end
		if icon.ClearAllPoints and icon.SetPoint then
			icon:ClearAllPoints()
			if plain then
				icon:SetAllPoints()
			else
				-- inside the rim, so the hairline reads all the way round
				icon:SetPoint("TOPLEFT", 1, -1)
				icon:SetPoint("BOTTOMRIGHT", -1, 1)
			end
		end
	end
	dressed[button] = not plain or nil
	return true
end

-- ---------------------------------------------------------------------------
-- All of them
-- ---------------------------------------------------------------------------

function M.Buttons()
	local out = {}
	for _, base in ipairs(BAR_NAMES) do
		for i = 1, PER_BAR do
			local button = _G[base .. i]
			if button then
				out[#out + 1] = button
			end
		end
	end
	return out
end

-- Returns how many it dressed, which is what the settings tab reports and what
-- the tests count.
function M.StyleAll(plain)
	local n = 0
	for _, button in ipairs(M.Buttons()) do
		if M.StyleButton(button, plain) then
			n = n + 1
		end
	end
	M.lastCount = n
	return n
end

-- IN COMBAT, NOTHING (Josh 2026-09-20). None of this is protected, but the
-- client rebuilds buttons as you fight - a spell going on cooldown, a stance
-- changing the whole bar - and re-dressing thirty-six buttons in the middle of
-- that is work nobody asked for. It waits for the fight to end, then dresses
-- them all.
local pending = false

-- DRESSED ONCE (Josh 2026-11-09, the stutter watch). Every event restyled
-- every button, over a hundred of them, and that took 30 to 39 ms. Some event
-- fired more than once a second, and each was a hitch. The client's own
-- updates of a button change its icon, count, cooldown and checked state
-- (Blizzard_ActionBar ActionButton.lua and PetActionBar.lua). None of them
-- undoes ours, and the equipped edge has hooks of its own. So an event only
-- dresses buttons not dressed yet, such as a pet bar's first showing. New
-- bindings recolour the hotkeys. A new theme or the switch turned on still
-- dresses them all (M.Restyle).
M.heard = {}

-- what waits for the next frame: everything, the undressed, the hotkeys
local want = { all = false, dress = false, text = false }

local function restyle()
	local all, dress, text = want.all, want.dress, want.text
	want.all, want.dress, want.text = false, false, false
	if not BT.Enabled("bars") then
		return
	end
	if InCombatLockdown and InCombatLockdown() then
		-- still wanted when it ends (2026-12-21, review: a colour or a binding
		-- changed in a fight was forgotten)
		want.all, want.dress, want.text = all, dress, text
		pending = true
		return
	end
	if pending then
		pending, dress = false, true
	end
	if all then
		M.StyleAll()
		return
	end
	if dress then
		for _, button in ipairs(M.Buttons()) do
			if not dressed[button] then
				M.StyleButton(button)
			end
		end
	end
	if text then
		for _, button in ipairs(M.Buttons()) do
			styleText(button, false)
		end
	end
end
M.Restyle = function()
	want.all = true
	restyle()
end

function M.Watch()
	if M.events then
		return M.events
	end
	M.events = CreateFrame("Frame")
	for _, event in ipairs({
		"PLAYER_ENTERING_WORLD", "ACTIONBAR_PAGE_CHANGED", "ACTIONBAR_SLOT_CHANGED",
		"UPDATE_BINDINGS", "UPDATE_SHAPESHIFT_FORMS", "PET_BAR_UPDATE",
		"PLAYER_REGEN_ENABLED",
	}) do
		pcall(M.events.RegisterEvent, M.events, event)
	end
	-- ONCE A FRAME (Josh 2026-09-23, audit): a slot changes one event at a
	-- time, and a talent swap or a page filled by hand is dozens of them in a
	-- row. They are gathered, then handled once.
	local queued = false
	M.events:SetScript("OnEvent", function(_, event)
		M.heard[event] = (M.heard[event] or 0) + 1
		if event == "PLAYER_REGEN_ENABLED" and not pending then
			return
		elseif event == "UPDATE_BINDINGS" then
			want.text = true
		else
			want.dress = true
		end
		if queued then
			return
		end
		if C_Timer and C_Timer.After then
			queued = true
			C_Timer.After(0, function()
				queued = false
				restyle()
			end)
		else
			restyle()
		end
	end)
	return M.events
end

function M:OnEnable()
	M.Watch()
	M.Restyle()
end

-- AND AT LOGIN, NOT ONLY WHEN SWITCHED ON (Josh 2026-09-20). OnEnable fires
-- when a module goes from off to on, which never happens to one that was
-- already on - so the bars kept the client's art until something opened the
-- tab. OnBind is the login hook: it runs for every live module once the book
-- is bound.
M.OnBind = M.OnEnable

function M:OnDisable()
	-- the client's own art, straight back
	M.StyleAll(true)
end

-- ---------------------------------------------------------------------------
-- What it is doing
-- ---------------------------------------------------------------------------

-- WHAT IT IS DOING, for the Testing page's What loaded (it was a line at the
-- foot of the Action bars page until the settings canvas, 2026-10-04)
-- and which events it heard most, so a busy one can be named
function M.Status()
	local line = ("%d buttons redrawn"):format(M.lastCount or 0)
	local heard = {}
	for event, n in pairs(M.heard) do
		heard[#heard + 1] = { event = event, n = n }
	end
	table.sort(heard, function(a, b) return a.n > b.n end)
	local bits = {}
	for i = 1, math.min(3, #heard) do
		bits[i] = ("%s %d"):format(heard[i].event, heard[i].n)
	end
	if #bits > 0 then
		line = line .. " · heard " .. table.concat(bits, ", ")
	end
	return line
end

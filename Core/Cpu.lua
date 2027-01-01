-- Where the toolkit's time goes (Josh 2026-09-23), measured from the Testing
-- page's CPU row since 2026-09-28.
--
-- This times what RUNS BY ITSELF - updates, events and timers - by the file
-- that made them, which is where CPU is spent unasked.
--
-- The game's own count said BeebMod was a quarter to a third of the CPU the
-- interface uses, with nothing to say which part. This measures it: every
-- file after this one takes its CreateFrame and C_Timer from here (one line
-- under its header), so each frame and timer it makes is known by the file
-- that made it. For a set time the updates, events and timers of all of them
-- are timed, and the costliest are listed.
--
-- NOTHING IS WRAPPED UNTIL IT IS MEASURED. A frame of ours only remembers the
-- OnUpdate and OnEvent it is given; when measuring starts they are swapped
-- for timed ones, and when it ends the plain ones go back - so the rest of
-- the time it costs nothing at all. A timer carries a check of one flag,
-- and so does a hook placed with the hooksecurefunc this hands out (since
-- 2026-11-09). A script hooked onto one of the game's own frames is seen
-- only where it is wrapped in P.Watch. The game's figure for the whole addon
-- is shown beside the total, so the gap is plain.
--
-- NEVER THE GAME'S SECURE FRAMES: a frame made from a Secure template, and
-- the client's aura containers, are handed back exactly as the client made
-- them - wrapping what secure code touches would spread taint into it.
local _, BT = ...

local P = { on = false, stats = {}, owned = setmetatable({}, { __mode = "k" }),
	-- this frame so far, for the stutter watch (Core/Stutter.lua), which
	-- reads and clears them once a frame
	frameMs = 0, frameTopMs = 0, frameTop = nil, workMs = 0, pastMs = 0 }
BT.Cpu = P

-- a run this long is counted as slow on its own
P.SLOW = 5

-- the scripts worth timing: the ones that run on their own
P.SCRIPTS = { OnUpdate = true, OnEvent = true }

local function now()
	if type(debugprofilestop) == "function" then
		return debugprofilestop()
	end
	return os.clock() * 1000
end

local function record(key, ms)
	local s = P.stats[key]
	if not s then
		s = { ms = 0, calls = 0, peak = 0, slow = 0 }
		P.stats[key] = s
	end
	s.ms = s.ms + ms
	s.calls = s.calls + 1
	if ms > s.peak then
		s.peak = ms
	end
	if ms >= P.SLOW then
		s.slow = s.slow + 1
	end
	P.frameMs = P.frameMs + ms
	-- (by frame: GetTime does not move within one. P.Frames)
	local t = GetTime and GetTime() or 0
	if t ~= P.workAt then
		P.pastAt, P.pastMs = P.workAt, P.workMs
		P.workAt, P.workMs = t, 0
	end
	P.workMs = P.workMs + ms
	if ms > P.frameTopMs then
		P.frameTopMs, P.frameTop = ms, key
	end
end
P.Record = record

-- fn, timed under `label` (events under their own name as well); a timed
-- handler someone kept hold of after measuring stopped goes back to plain
local function timed(fn, label, byEvent)
	return function(...)
		if not P.on then
			return fn(...)
		end
		local t0 = now()
		local a, b, c, d = fn(...)
		local key = label
		if byEvent then
			local event = select(2, ...)
			key = label .. " " .. tostring(event)
		end
		record(key, now() - t0)
		return a, b, c, d
	end
end

-- fn, timed only while measuring (for what cannot be unwrapped: timers, hooks);
-- the timed wrapper is made the first time it is needed, not with every timer
-- ONLY IN A COPY TO WORK ON (2026-11-11, audit): the measurements start from
-- the Testing page, which a player's copy does not have, and every hook,
-- timer and hooksecurefunc of theirs still went through a wrapper that could
-- never be switched on. There, the function is handed back as it came.
local function whenOn(fn, label, byEvent)
	if not BT.DEV then
		return fn
	end
	local t
	return function(...)
		if P.on then
			t = t or timed(fn, label, byEvent)
			return t(...)
		end
		return fn(...)
	end
end

local function secure(template)
	return type(template) == "string" and template:find("Secure") ~= nil
end

-- a frame of ours: its self-running scripts remembered, to be timed on request
local function own(f, label)
	if type(f) ~= "table" or type(f.SetScript) ~= "function" then
		return f
	end
	local set = f.SetScript
	local rec = { label = label, scripts = {}, set = set }
	P.owned[f] = rec
	local name = f.GetName and f:GetName()
	if type(name) == "string" then
		rec.label = label .. " " .. name
	end
	f.SetScript = function(self, script, fn)
		if P.SCRIPTS[script] then
			rec.scripts[script] = fn
			if fn and P.on then
				return set(self, script, timed(fn, rec.label .. " " .. script, script == "OnEvent"))
			end
		end
		return set(self, script, fn)
	end
	local hook = f.HookScript
	if type(hook) == "function" then
		f.HookScript = function(self, script, fn)
			if P.SCRIPTS[script] and type(fn) == "function" then
				fn = whenOn(fn, rec.label .. " " .. script .. " (hook)", script == "OnEvent")
			end
			return hook(self, script, fn)
		end
	end
	return f
end

-- this file's CreateFrame and C_Timer, labelled with its name
function P.For(file)
	local label = tostring(file):gsub("%.lua$", "")
	local function createFrame(kind, name, parent, template, id)
		local f = _G.CreateFrame(kind, name, parent, template, id)
		if kind == "AuraContainer" or secure(template) then
			return f
		end
		-- and anything the client made protected, whatever its template is
		-- called: secure code calling SetScript must never run ours
		if f and f.IsProtected then
			local okP, protected = pcall(f.IsProtected, f)
			if okP and protected then
				return f
			end
		end
		return own(f, label)
	end
	-- ONE WRAPPER A KIND, MADE ONCE (Josh 2026-09-30, review). The usual
	-- guard, `if C_Timer and C_Timer.After then C_Timer.After(0, f) end`,
	-- reads the proxy twice, and each read made a new wrapper and its label:
	-- about 600 bytes of garbage a timer, on paths that set one per event.
	-- Whether the client has the function is still asked at every read, so a
	-- test that takes C_Timer away sees nil here as before.
	local wrappers = {}
	local timer = setmetatable({}, { __index = function(_, key)
		local real = _G.C_Timer
		local fn = real and real[key]
		if type(fn) ~= "function" then
			return fn
		end
		if key == "NewTicker" or key == "NewTimer" or key == "After" then
			local w = wrappers[key]
			if not w then
				local kind = label .. " " .. (key == "After" and "timer" or "ticker")
				w = function(delay, cb, ...)
					if type(cb) == "function" then
						cb = whenOn(cb, kind)
					end
					-- the client's function as it is now: the tests swap it
					local current = _G.C_Timer and _G.C_Timer[key]
					return (current or fn)(delay, cb, ...)
				end
				wrappers[key] = w
			end
			return w
		end
		return fn
	end })
	-- HOOKS TOO (Josh 2026-11-09, the stutter watch). A hook on the game's
	-- code runs when the game's code does, and the timer could not see it: a
	-- 33 ms frame with the bags open showed 3 ms of timed parts. This is the
	-- client's hooksecurefunc, with the hook timed while measuring. Whether
	-- the client has it is asked at each call, as the tests swap it. True
	-- when the hook was placed.
	local function hook(a, b, c)
		local real = _G.hooksecurefunc
		if type(real) ~= "function" then
			return false
		end
		if c ~= nil then
			if type(c) == "function" then
				c = whenOn(c, label .. " hook " .. tostring(b))
			end
			real(a, b, c)
			return true
		end
		if type(b) == "function" then
			b = whenOn(b, label .. " hook " .. tostring(a))
		end
		real(a, b)
		return true
	end
	return createFrame, timer, hook
end

-- fn, timed under `label` while measuring: for a script hooked onto one of
-- the game's own frames, which the frames of ours above don't cover
function P.Watch(fn, label)
	if type(fn) ~= "function" then
		return fn
	end
	return whenOn(fn, label)
end

-- WHAT A THING ALREADY TIMED SPENDS ITS TIME ON (Josh 2027-01-01, an item's
-- tooltip at 6 ms a write). `fn` runs inside something above, so it is kept
-- apart and not added to the total. Measured while measuring only, and handed
-- back as it came in a player's copy.
P.parts = {}
function P.Part(fn, label)
	if not BT.DEV or type(fn) ~= "function" then
		return fn
	end
	local function done(t0, ...)
		local s = P.parts[label] or { ms = 0, calls = 0 }
		P.parts[label] = s
		s.ms, s.calls = s.ms + now() - t0, s.calls + 1
		return ...
	end
	return function(...)
		if not P.on then
			return fn(...)
		end
		return done(now(), fn(...))
	end
end

-- ---------------------------------------------------------------------------
-- Measuring
-- ---------------------------------------------------------------------------

-- every remembered script swapped for its timed self, or back
local function swap(on)
	for f, rec in pairs(P.owned) do
		for script, fn in pairs(rec.scripts) do
			if fn then
				local use = on and timed(fn, rec.label .. " " .. script, script == "OnEvent") or fn
				pcall(rec.set, f, script, use)
			end
		end
	end
end

-- the game's own figure for the whole addon, in ms a frame, where it has one
function P.GameFigure()
	local prof = C_AddOnProfiler
	local metric = Enum and Enum.AddOnProfilerMetric
	if not (prof and prof.GetAddOnMetric and metric) then
		return nil
	end
	local ok, v = pcall(prof.GetAddOnMetric, "BeebMod", metric.RecentAverageTime or metric.SessionAverageTime)
	return ok and type(v) == "number" and v or nil
end

-- HOW LONG THE FRAMES THEMSELVES TOOK (Josh 2027-01-01, lag with a comparison
-- up). BeebMod's own time says what it adds, not whether that is what is
-- felt. The frames in which BeebMod worked for P.BUSY ms or more are
-- counted apart from the rest: what they took longer by, less BeebMod's
-- part, is the game's and the other addons'.
P.BUSY = 2
local clock
-- a frame that began at `from` has ended at `to`
function P.Frame(from, to)
	local f = P.frames
	local took = (to - from) * 1000
	local ours = (P.workAt == from and P.workMs) or (P.pastAt == from and P.pastMs) or 0
	local into = ours >= P.BUSY and f.busy or f.rest
	into.n, into.ms, into.ours = into.n + 1, into.ms + took, into.ours + ours
	into.top = math.max(into.top, took)
	return into == f.busy
end
-- WHICH ADDON WAS AT WORK IN THEM (Josh's reading, 2027-01-01: a frame that
-- writes a tooltip took 13.6 ms longer, 5.2 of it BeebMod's). The game keeps
-- each addon's time for its latest tick. That may be the frame that has
-- ended or the one before, so it is read twice, a frame apart, and the
-- reading with more of BeebMod in it is the busy frame's.
function P.Shares(a, b)
	local one = (b["BeebMod"] or 0) > (a["BeebMod"] or 0) and b or a
	local f = P.frames
	f.shares, f.read = f.shares or {}, (f.read or 0) + 1
	for name, ms in pairs(one) do
		f.shares[name] = (f.shares[name] or 0) + ms
	end
end
function P.FrameLines()
	local lines = {}
	for _, e in ipairs({ { P.frames.rest, "Other frames" },
		{ P.frames.busy, ("Frames with %d ms or more of BeebMod"):format(P.BUSY) } }) do
		local s = e[1]
		if s.n > 0 then
			lines[#lines + 1] = ("%s · %d · %.1f ms each, %.1f of it BeebMod · longest %.1f"):format(
				e[2], s.n, s.ms / s.n, s.ours / s.n, s.top)
		end
	end
	local read = P.frames.read or 0
	if read > 0 then
		local list, all = {}, 0
		for name, ms in pairs(P.frames.shares) do
			list[#list + 1] = { name = name, ms = ms / read }
			all = all + ms / read
		end
		table.sort(list, function(a, b) return a.ms > b.ms end)
		lines[#lines + 1] = ("In those, by the game's count · %.2f ms all addons"):format(all)
		for i = 1, math.min(10, #list) do
			lines[#lines + 1] = ("  %.2f ms  %s"):format(list[i].ms, list[i].name)
		end
	end
	return lines
end
local function watchFrames(on)
	P.frames = on and { busy = { n = 0, ms = 0, ours = 0, top = 0 }, rest = { n = 0, ms = 0, ours = 0, top = 0 } } or P.frames
	P.workAt, P.workMs, P.pastAt, P.pastMs = nil, 0, nil, 0
	if on and not clock then
		clock = _G.CreateFrame("Frame")
	end
	if not clock then
		return
	end
	local last, first = nil, nil
	local top = BT.Stutter and BT.Stutter.Top
	clock:SetScript("OnUpdate", on and function()
		local t = GetTime()
		if last and t > last then
			local busy = P.Frame(last, t)
			local now = top and (busy or first) and top("LastTime") or nil
			if first and now then
				P.Shares(first, now)
			end
			first = busy and now or nil
		end
		last = t
	end or nil)
end

function P.Start(seconds)
	watchFrames(true)
	P.stats, P.parts = {}, {}
	P.frameMs, P.frameTopMs, P.frameTop = 0, 0, nil
	P.startedAt = now()
	P.on = true
	swap(true)
	P.seconds = seconds
end

-- the costliest first: { key, ms, calls, peak }, and the seconds measured
function P.Stop()
	P.on = false
	swap(false)
	watchFrames(false)
	local secs = math.max(0.001, (now() - (P.startedAt or now())) / 1000)
	local list = {}
	for key, s in pairs(P.stats) do
		list[#list + 1] = { key = key, ms = s.ms, calls = s.calls, peak = s.peak, slow = s.slow }
	end
	table.sort(list, function(a, b) return a.ms > b.ms end)
	return list, secs
end

function P.Report(list, secs)
	local U = BT.Util
	local total = 0
	for _, e in ipairs(list) do
		total = total + e.ms
	end
	local lines = {}
	lines[#lines + 1] = ("Time measured · %.1f s · %.2f ms a second · %d things"):format(secs, total / secs, #list)
	local game = P.GameFigure()
	if game then
		lines[#lines + 1] = ("The game's own number for BeebMod · %.3f ms a frame"):format(game)
	end
	for _, line in ipairs(P.frames and P.FrameLines() or {}) do
		lines[#lines + 1] = line
	end
	for i = 1, math.min(12, #list) do
		local e = list[i]
		lines[#lines + 1] = ("%5.2f ms/s  %5d calls  peak %5.2f  %s"):format(e.ms / secs, e.calls, e.peak, e.key)
	end
	local parts = {}
	for label, s in pairs(P.parts) do
		parts[#parts + 1] = { label = label, ms = s.ms, calls = s.calls }
	end
	table.sort(parts, function(a, b) return a.ms > b.ms end)
	for _, e in ipairs(parts) do
		lines[#lines + 1] = ("of that %5.2f ms/s  %5d calls  %s"):format(e.ms / secs, e.calls, e.label)
	end
	-- EVERY ADDON'S SHARE, BY THE GAME'S OWN COUNT (Josh 2027-01-01: "The game
	-- is very laggy when I have an item comparison tooltip open"). Nine addons
	-- write on an item's tooltip, and this could only see BeebMod. It is the
	-- last second or so, so what is slow has to be on the screen as it ends.
	local others = {}
	for name, ms in pairs(BT.Stutter and BT.Stutter.Top("RecentAverageTime") or {}) do
		others[#others + 1] = { name = name, ms = ms }
	end
	table.sort(others, function(a, b) return a.ms > b.ms end)
	for i = 1, math.min(8, #others) do
		lines[#lines + 1] = ("%.2f ms a frame just now  %s"):format(others[i].ms, others[i].name)
	end
	for _, line in ipairs(lines) do
		U.Print(line)
	end
	BT.EnsureBound()
	if BeebModDB then
		BeebModDB.cpuDump = { at = U.Now(), lines = lines }
	end
	return lines
end

-- MEASURED FROM A BUTTON (Josh 2026-09-28: "I'd actually prefer to use the
-- 'Testing' module with buttons/toggles going forward"). The CPU row on the
-- Testing page starts this; the list goes to chat and into the saved file.
-- False when a measurement is already running.
P.SECONDS = 10

function P.Measure(seconds)
	seconds = math.max(2, math.min(120, seconds or P.SECONDS))
	if P.on then
		BT.Util.Print("CPU: already measuring.")
		return false
	end
	P.Start(seconds)
	BT.Util.Print(("CPU: measuring for %d seconds. Play as you normally would."):format(seconds))
	local after = _G.C_Timer and _G.C_Timer.After
	if after then
		after(seconds, function()
			P.Report(P.Stop())
		end)
	end
	return true
end

-- the list is a record too, so Clear on the Testing page takes it out
BT.Record("cpuDump")

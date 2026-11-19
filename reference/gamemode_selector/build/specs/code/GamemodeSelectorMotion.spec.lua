--!strict
--[[
	GamemodeSelectorMotion.spec (Gamemode Selector build, gs-specs, 2026-11-13; plan reference/gamemode_selector/PLAN.md
	§5 / §5a / §5b, contract reference/gamemode_selector/build/CONTRACT.md §5, record build/specs/CHANGES.md):
	GamemodesController.GamemodesMotion, the selector's motion as data plus its Step-driven value clock.
	Checks: Motion.T against every row of PLAN §5 (M1a-M11), §5a (E1-E9) and §5b (the Selected pop); where the plan's
	prose and the approved preview differ, the preview wins (the videos are the spec: Close.FlyFade starts at 0.25 s,
	Close.Total is 0.32 s); the pace rule (controls <= 0.30 s); the open ends at 0.62 s, a close by its Total; ease
	endpoints and shapes against TweenService's own curves; "Back" = the videos' Back Out (overshoot 1.2, the preview
	kit's outBack), "RobloxBack" = Roblox's Back Out (1.70158: the Selected pop); Motion.info; the value clock (delays,
	the preview kit's queue rules, timers, cancel / clear, the press sequence, the Selected pop's overshoot).
	Skips while the module is not in this place.
]]

local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers:FindFirstChild("GamemodesController")
local MotionModule = if Folder ~= nil then Folder:FindFirstChild("GamemodesMotion") else nil

local EPS = 1e-9

-- PLAN §5 / §5a / §5b, row by row: { plan row, path in Motion.T, expected }. A table = a spec (T, S, D, Delay, From,
-- To, Stagger ...; a missing Delay counts as 0; D is not checked for Linear); a number / string / Color3 = that value.
local ROWS: { { any } } = {
	-- M1 open (from the SPAWN wipe's reveal)
	{ "M1a backdrop glow fades up (E2)", "Open.Glow", { T = 0.30, S = "Quad", D = "Out", Delay = 0 } },
	{ "M1b corner splats fade in (E1)", "Open.SplatFade", { T = 0.09, S = "Linear", Delay = 0 } },
	{ "M1b corner splats land 0.82 -> 1, 70 ms apart (E1)", "Open.SplatPop", { T = 0.30, S = "Back", D = "Out", Delay = 0, From = 0.82, Stagger = 0.07 } },
	{ "M1c header label drops -10 -> 0", "Open.LabelDrop", { T = 0.18, S = "Cubic", D = "Out", Delay = 0, From = -10 } },
	{ "M1c header label fades in", "Open.LabelFade", { T = 0.15, S = "Quad", D = "Out", Delay = 0 } },
	{ "M1d stars pop 0 -> 1 (+0.04)", "Open.StarPop", { T = 0.26, S = "Back", D = "Out", Delay = 0.04, From = 0 } },
	{ "M1d stars turn -120 -> 0 (+0.04)", "Open.StarSpin", { T = 0.26, S = "Cubic", D = "Out", Delay = 0.04, From = -120 } },
	{ "M1e header lines draw outwards (+0.06)", "Open.Lines", { T = 0.28, S = "Cubic", D = "Out", Delay = 0.06, From = 0 } },
	{ "M1f cards start at +0.10", "Open.CardDelay", 0.10 },
	{ "M1f cards 60 ms apart (CTF +0.10, TDM +0.16, FFA +0.22)", "Open.CardStagger", 0.06 },
	{ "M1f cards fade in 0.16 s", "Open.CardFade", { T = 0.16, S = "Quad", D = "Out" } },
	{ "M1f cards rise +40 -> 0", "Open.CardRise", { T = 0.26, S = "Cubic", D = "Out", Delay = 0, From = 40 } },
	{ "M1f cards grow 0.94 -> 1", "Open.CardScale", { T = 0.26, S = "Cubic", D = "Out", Delay = 0, From = 0.94 } },
	{ "M1g rays settle -15 -> 0", "Open.Rays", { T = 0.42, S = "Cubic", D = "Out", Delay = 0, From = -15 } },
	{ "M1g CTF long gun X -34 -> 0 (+0.04)", "Open.LongGun", { T = 0.30, S = "Cubic", D = "Out", Delay = 0.04, From = -34 } },
	{ "M1g CTF pistol Y +14 -> 0 (+0.08)", "Open.Pistol", { T = 0.26, S = "Cubic", D = "Out", Delay = 0.08, From = 14 } },
	{ "M1g CTF pistol 2 Y +14 -> 0 (+0.10)", "Open.Pistol2", { T = 0.26, S = "Cubic", D = "Out", Delay = 0.10, From = 14 } },
	{ "M1g TDM / FFA splats 0.5 -> 1 (+0.04, 30 ms apart)", "Open.ArtSplats", { T = 0.26, S = "Back", D = "Out", Delay = 0.04, Stagger = 0.03, From = 0.5 } },
	{ "M1g players Y +22 -> 0 (+0.08, 40 ms apart)", "Open.Players", { T = 0.22, S = "Cubic", D = "Out", Delay = 0.08, Stagger = 0.04, From = 22 } },
	{ "M1h titles stamp 1.18 -> 1 (+0.12)", "Open.TitleStamp", { T = 0.18, S = "Quad", D = "Out", Delay = 0.12, From = 1.18 } },
	{ "M1h titles fade in 0.12 s (+0.12)", "Open.TitleFade", { T = 0.12, S = "Quad", D = "Out", Delay = 0.12 } },
	{ "M1i subtitles fade in (+0.17)", "Open.Subtitle", { T = 0.15, S = "Quad", D = "Out", Delay = 0.17 } },
	{ "M1j chips pop 0 -> 1 (+0.20)", "Open.Chip", { T = 0.20, S = "Back", D = "Out", Delay = 0.20, From = 0 } },
	{ "M1k party squares start at +0.34", "Open.SquareDelay", 0.34 },
	{ "M1k party squares 50 ms apart", "Open.SquareStagger", 0.05 },
	{ "M1k party squares rise +24 -> 0", "Open.SquareRise", { T = 0.22, S = "Cubic", D = "Out", Delay = 0, From = 24 } },
	{ "M1k party squares fade in 0.15 s", "Open.SquareFade", { T = 0.15, S = "Quad", D = "Out" } },
	{ "M1l touch X slides in +30 -> 0 (+0.30)", "Open.CloseXSlide", { T = 0.20, S = "Cubic", D = "Out", Delay = 0.30, From = 30 } },
	{ "M1l touch X fades in (+0.30)", "Open.CloseXFade", { T = 0.15, S = "Quad", D = "Out", Delay = 0.30 } },
	{ "E4 open shine at +0.56", "Open.ShineDelay", 0.56 },
	{ "E4 open shine 80 ms apart", "Open.ShineStagger", 0.08 },
	{ "E4 open shine 0.48 s Quad Out", "Open.Shine", { T = 0.48, S = "Quad", D = "Out" } },
	{ "M1 the whole open takes 0.62 s", "Open.Total", 0.62 },
	-- M2 / M9 / §5b hover and pad focus: the white-outline Selected look (D23)
	{ "M2 the Selected look rests at UIScale 0.85", "Hover.SelectedFrom", 0.85 },
	{ "M2 the Selected look pops 0.85 -> 1 in 0.22 s Roblox Back Out", "Hover.SelectedPop", { T = 0.22, S = "RobloxBack", D = "Out", Delay = 0 } },
	{ "M2 the Selected look fades in 0.08 s Quad Out", "Hover.SelectedFade", { T = 0.08, S = "Quad", D = "Out", Delay = 0 } },
	{ "M2 the flat card fades under it 0.08 s (+0.04)", "Hover.BodyFade", { T = 0.08, S = "Quad", D = "Out", Delay = 0.04 } },
	{ "M2 the card grows 4 % in 0.10 s Quad Out", "Hover.Grow", { T = 0.10, S = "Quad", D = "Out", To = 1.04 } },
	{ "M2 SearchGlow steps aside while the look shows", "Hover.RingAside", { T = 0.08, S = "Linear" } },
	{ "M2 leave: the look fades 0.10 s Quad Out", "Leave.SelectedFade", { T = 0.10, S = "Quad", D = "Out", Delay = 0 } },
	{ "M2 leave: the look shrinks to 0.95, 0.10 s Quad In", "Leave.SelectedShrink", { T = 0.10, S = "Quad", D = "In", To = 0.95 } },
	{ "M2 leave: the flat card comes back in 0.08 s", "Leave.BodyBack", { T = 0.08, S = "Quad", D = "Out", Delay = 0 } },
	{ "M2 leave: the card back to 1 in 0.10 s Quad Out", "Leave.Grow", { T = 0.10, S = "Quad", D = "Out", To = 1 } },
	{ "M2 leave: SearchGlow comes back (+0.06)", "Leave.RingBack", { T = 0.12, S = "Quad", D = "Out", Delay = 0.06 } },
	-- M2 (first round, HoverStyle "Lift": the rollback; preview/gamemode_v1_lift_hover.js)
	{ "Lift rollback: Y -8 in 0.14 s", "Lift.Rise", { T = 0.14, S = "Quad", D = "Out", To = -8 } },
	{ "Lift rollback: x1.035 in 0.14 s", "Lift.Grow", { T = 0.14, S = "Quad", D = "Out", To = 1.035 } },
	{ "Lift rollback: a deeper shadow in 0.14 s", "Lift.Shadow", { T = 0.14, S = "Quad", D = "Out" } },
	{ "Lift rollback: E3 hover shine 0.48 s", "Lift.Shine", { T = 0.48, S = "Quad", D = "Out" } },
	{ "Lift rollback: E5 rays turn 10 deg/s", "Lift.RaysDegPerSec", 10 },
	-- M3 / M4 press and pick
	{ "M3 press x0.96 -> x1.05 -> x1 (0.06 / 0.10 / 0.10 Quad Out)", "Press.Steps", {
		{ To = 0.96, T = 0.06, S = "Quad", D = "Out", Delay = 0 },
		{ To = 1.05, T = 0.10, S = "Quad", D = "Out", Delay = 0.06 },
		{ To = 1.00, T = 0.10, S = "Quad", D = "Out", Delay = 0.16 },
	} },
	{ "M4 the pick 0.12 s after the press", "Press.PickAfter", 0.12 },
	-- E6 the click splat (the user's 11-04 rule)
	{ "E6 splat 1.45 x the card height", "Ink.SizeOfHeight", 1.45 },
	{ "E6 splat 10 % of the height in from the left edge", "Ink.InOfHeight", 0.10 },
	{ "E6 splat lands 0.12 s Back Out from 0.35", "Ink.Land", { T = 0.12, S = "Back", D = "Out", From = 0.35 } },
	{ "E6 splat fades in 0.05 s", "Ink.FadeIn", { T = 0.05, S = "Linear" } },
	{ "E6 splat holds 0.35 s", "Ink.Hold", 0.35 },
	{ "E6 splat dries 0.42 s to 0.9", "Ink.Dry", { T = 0.42, S = "Quad", D = "In", To = 0.9 } },
	{ "E6 a close takes a splat away in 0.16 s", "Ink.CloseOut", { T = 0.16, S = "Quad", D = "In" } },
	{ "M5 the squares' splat 1.5 x their size", "Ink.SquareSizeOfSize", 1.5 },
	{ "M5 the squares' splat in their colour #262626", "Ink.SquareColor", Color3.fromRGB(38, 38, 38) },
	-- M6 the search on the card (D13), E9 the lime ring
	{ "M6a ARCADE leaves: UIScale -> 0, 0.12 s Quad In", "Search.ChipOut", { T = 0.12, S = "Quad", D = "In", Delay = 0 } },
	{ "M6a ARCADE leaves: fade 0.12 s", "Search.ChipOutFade", { T = 0.12, S = "Linear", Delay = 0 } },
	{ "M6a SEARCHING pops in 0.20 s Back Out (+0.12)", "Search.ChipIn", { T = 0.20, S = "Back", D = "Out", Delay = 0.12, From = 0 } },
	{ "M6a SEARCHING appears (+0.12)", "Search.ChipInFade", { T = 0.08, S = "Linear", Delay = 0.12 } },
	{ "M4 / E9 the lime ring comes up 0.16 s Quad Out", "Search.RingIn", { T = 0.16, S = "Quad", D = "Out", Delay = 0.12 } },
	{ "M6c the ring fades 0.12 s on stop / switch", "Search.RingOut", { T = 0.12, S = "Linear", Delay = 0 } },
	{ "M6 the clock refreshes every 0.25 s", "Search.ClockTick", 0.25 },
	{ "M6b MATCH FOUND! pops 0.22 s Back Out (+0.12)", "Found.ChipIn", { T = 0.22, S = "Back", D = "Out", Delay = 0.12, From = 0 } },
	{ "M6b the card bumps to 1.06 (0.10 s, +0.12)", "Found.BumpUp", { T = 0.10, S = "Quad", D = "Out", Delay = 0.12, To = 1.06 } },
	{ "M6b ... and back to 1 (0.16 s, +0.22)", "Found.BumpDown", { T = 0.16, S = "Quad", D = "Out", Delay = 0.22, To = 1 } },
	{ "G5 Match found closes it 1.2 s later", "Found.CloseAfter", 1.2 },
	-- M7 / M8 close, E7 the fly-in
	{ "M7 cards drop 24 px and fade, 30 ms apart", "Close.CardDrop", { T = 0.14, S = "Quad", D = "In", To = 24, Stagger = 0.03, Delay = 0 } },
	{ "M7 header fades 0.14 s (+0.04)", "Close.Header", { T = 0.14, S = "Quad", D = "In", Delay = 0.04 } },
	{ "M7 squares fade 0.14 s (+0.04)", "Close.Squares", { T = 0.14, S = "Quad", D = "In", Delay = 0.04 } },
	{ "M7 the X fades 0.12 s (+0.04)", "Close.CloseX", { T = 0.12, S = "Linear", Delay = 0.04 } },
	{ "M7 / E6 splats go 0.16 s (+0.04)", "Close.Inks", { T = 0.16, S = "Quad", D = "In", Delay = 0.04 } },
	{ "M7 backdrop fades 0.18 s Quad In (+0.10)", "Close.Backdrop", { T = 0.18, S = "Quad", D = "In", Delay = 0.10 } },
	{ "M7 the lobby HUD comes back at +0.18", "Close.LobbyBackAt", 0.18 },
	{ "M7 a close is over by 0.32 s (the preview's reset)", "Close.Total", 0.32 },
	{ "E7 the searched card flies 0.30 s Cubic In", "Close.Fly", { T = 0.30, S = "Cubic", D = "In", Delay = 0 } },
	{ "E7 it fades over 0.08 s from +0.25 (the preview)", "Close.FlyFade", { T = 0.08, S = "Linear", Delay = 0.25 } },
	{ "E7 its ring goes 0.12 s", "Close.FlyRingOut", { T = 0.12, S = "Linear", Delay = 0 } },
	{ "E7 the other cards drop 30 px, 0.16 s Quad In, 30 ms apart", "Close.OthersDrop", { T = 0.16, S = "Quad", D = "In", To = 30, Stagger = 0.03 } },
	{ "E7 the Matching Bar lands at +0.04", "Close.BarLandAt", 0.04 },
	{ "E7 a found bar shows Match found at +0.06", "Close.BarFoundAt", 0.06 },
	{ "E7 the lobby HUD comes back at +0.12", "Close.FlyLobbyBackAt", 0.12 },
	{ "E7 a close with the fly-in takes 0.42 s", "Close.FlyTotal", 0.42 },
	{ "M8 the X press 0.9 -> 1 (0.06 / 0.12 Quad Out)", "CloseXPress.Steps", {
		{ To = 0.90, T = 0.06, S = "Quad", D = "Out", Delay = 0 },
		{ To = 1.00, T = 0.12, S = "Quad", D = "Out", Delay = 0.06 },
	} },
	-- M5 / E8 / M10 / M11 the party squares
	{ "M5 a hovered square grows 4 %", "Squares.Grow", { T = 0.10, S = "Quad", D = "Out", To = 1.04 } },
	{ "E8 '+' turns a quarter 0.20 s Back Out", "Squares.PlusTurn", { T = 0.20, S = "Back", D = "Out", To = 90 } },
	{ "E8 '+' turns back 0.20 s Quad Out", "Squares.PlusBack", { T = 0.20, S = "Quad", D = "Out", To = 0 } },
	{ "M5 square press 0.92 -> 1.05 -> 1 (0.06 / 0.10 / 0.10)", "Squares.Press", {
		{ To = 0.92, T = 0.06, S = "Quad", D = "Out", Delay = 0 },
		{ To = 1.05, T = 0.10, S = "Quad", D = "Out", Delay = 0.06 },
		{ To = 1.00, T = 0.10, S = "Quad", D = "Out", Delay = 0.16 },
	} },
	{ "M10 a member's square pops 0 -> 1, 0.28 s Back Out", "Party.HeadPop", { T = 0.28, S = "Back", D = "Out", From = 0 } },
	{ "M10 the row re-centres 0.20 s Cubic Out", "Party.Recentre", { T = 0.20, S = "Cubic", D = "Out" } },
	{ "M10 '+' hides at 4 / 4 in 0.16 s Cubic In", "Party.PlusHide", { T = 0.16, S = "Cubic", D = "In" } },
	{ "M10 the crown pops 0.25 s Back Out", "Party.CrownIn", { T = 0.25, S = "Back", D = "Out" } },
	{ "M11 the leader-only bubble's text", "LeaderBubble.Text", "Your party leader starts the match" },
	{ "M11 the bubble lands in 0.18 s", "LeaderBubble.In", 0.18 },
	{ "M11 the bubble holds 1.9 s", "LeaderBubble.Hold", 1.9 },
	{ "M11 the bubble leaves in 0.15 s", "LeaderBubble.Out", 0.15 },
}

-- the effects the pace rule lets run longer than 0.30 s (PLAN §5: "the shine 0.48 s and the rays turn are effects")
local LONG_EFFECTS = {
	["Open.Rays"] = true, -- the rays settle under a landing card (0.42)
	["Open.Shine"] = true, -- E4 (0.48)
	["Lift.Shine"] = true, -- E3, the Lift rollback (0.48)
	["Lift.RaysSettle"] = true, -- E5's settle, the Lift rollback (0.40)
	["Ink.Dry"] = true, -- E6, the splat drying (0.42)
}

local Motion: any = nil

local function get(path: string): any
	local node: any = Motion.T
	for part in string.gmatch(path, "[^%.]+") do
		if type(node) ~= "table" then
			return nil
		end
		node = node[tonumber(part) or part]
	end
	return node
end

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 1.5 / 255 and math.abs(a.G - b.G) < 1.5 / 255 and math.abs(a.B - b.B) < 1.5 / 255
end

-- compares one value (a spec table, a list of specs, a number, a string, a Color3); returns the first mismatch
local function mismatch(actual: any, expected: any, where: string): string?
	if type(expected) == "number" then
		if type(actual) ~= "number" or math.abs(actual - expected) > EPS then
			return string.format("%s = %s, expected %s", where, tostring(actual), tostring(expected))
		end
		return nil
	elseif type(expected) == "string" then
		if actual ~= expected then
			return string.format("%s = %s, expected %q", where, tostring(actual), expected)
		end
		return nil
	elseif typeof(expected) == "Color3" then
		if typeof(actual) ~= "Color3" or not near(actual, expected) then
			return string.format("%s = %s, expected %s", where, tostring(actual), tostring(expected))
		end
		return nil
	elseif type(expected) == "table" then
		if type(actual) ~= "table" then
			return string.format("%s is %s, expected a table", where, typeof(actual))
		end
		if expected[1] ~= nil then -- a list of specs (Press.Steps ...)
			if #actual ~= #expected then
				return string.format("%s has %d steps, expected %d", where, #actual, #expected)
			end
			for i, item in expected do
				local why = mismatch(actual[i], item, where .. "[" .. i .. "]")
				if why ~= nil then
					return why
				end
			end
			return nil
		end
		for key, value in expected do
			if key == "D" and expected.S == "Linear" then
				continue -- the direction of a linear move means nothing
			end
			local got = actual[key]
			if key == "Delay" and got == nil then
				got = 0
			end
			local why = mismatch(got, value, where .. "." .. key)
			if why ~= nil then
				return why
			end
		end
		return nil
	end
	return where .. ": unexpected expectation"
end

-- every spec table (one with a numeric T) under Motion.T, with its path
local function allSpecs(): { { Path: string, Spec: any } }
	local list = {}
	local function walk(node: any, path: string)
		if type(node) ~= "table" then
			return
		end
		if type(node.T) == "number" then
			table.insert(list, { Path = path, Spec = node })
		end
		for key, value in node do
			if type(value) == "table" then
				walk(value, if path == "" then tostring(key) else path .. "." .. tostring(key))
			end
		end
	end
	walk(Motion.T, "")
	return list
end

local function ends(spec: any, start: number?): number
	return (start or 0) + (spec.Delay or 0) + spec.T
end

-- the kit's outBack (overshoot 1.2: kit.js K.ease.outBack) and Roblox's (1.70158)
local function backOut(s: number, u: number): number
	local x = u - 1
	return 1 + (s + 1) * x * x * x + s * x * x
end

return function(t: TestKit.Context)
	if MotionModule == nil or not MotionModule:IsA("ModuleScript") then
		t.skip("GamemodeSelectorMotion (GamemodesController.GamemodesMotion is not in this place yet)", function() end)
		return
	end
	Motion = require(MotionModule :: ModuleScript) :: any

	t.describe("Motion.T = PLAN §5 / §5a / §5b", function()
		for _, row in ROWS do
			local label, path, expected = row[1], row[2], row[3]
			t.it(label .. " (" .. path .. ")", function()
				local why = mismatch(get(path), expected, path)
				if why ~= nil then
					t.fail(why)
				end
			end)
		end

		t.it("names every style and direction it uses (Linear / Quad / Cubic / Sine / Back / RobloxBack; In / Out / InOut)", function()
			local styles = { Linear = true, Quad = true, Cubic = true, Sine = true, Back = true, RobloxBack = true }
			local dirs = { In = true, Out = true, InOut = true }
			for _, item in allSpecs() do
				local spec = item.Spec
				if spec.S ~= nil and not styles[spec.S] then
					t.fail(item.Path .. ".S = " .. tostring(spec.S))
				end
				if spec.D ~= nil and not dirs[spec.D] then
					t.fail(item.Path .. ".D = " .. tostring(spec.D))
				end
			end
			t.expect(#allSpecs()).toBeGreaterThan(60)
		end)

		t.it("keeps the pace rule: every control tween <= 0.30 s (only the shine, the rays and the ink's dry run longer)", function()
			for _, item in allSpecs() do
				if not LONG_EFFECTS[item.Path] and item.Spec.T > 0.30 + EPS then
					t.fail(string.format("%s takes %.2f s (> 0.30 s)", item.Path, item.Spec.T))
				end
			end
		end)

		t.it("uses Roblox's Back only for the Selected pop; every other pop is the videos' Back", function()
			for _, item in allSpecs() do
				if item.Spec.S == "RobloxBack" then
					t.expect(item.Path).toBe("Hover.SelectedPop")
				end
			end
		end)

		t.it("ends the open at 0.62 s: Free For All's chip is the last control part to land (the shine comes after)", function()
			local O = Motion.T.Open
			local last = 0
			for j = 0, 2 do
				local start = O.CardDelay + j * O.CardStagger
				for _, part in { O.CardFade, O.CardRise, O.CardScale, O.TitleFade, O.TitleStamp, O.Subtitle, O.Chip } do
					last = math.max(last, ends(part, start))
				end
			end
			t.expect(last).toBeCloseTo(O.Total, 1e-6)
			t.expect(last).toBeCloseTo(0.62, 1e-6)
			-- everything else lands by then too: the header, the backdrop, the touch X, both squares of a solo player
			for _, part in { O.Glow, O.LabelFade, O.LabelDrop, O.StarPop, O.StarSpin, O.Lines, O.CloseXFade, O.CloseXSlide } do
				t.expect(ends(part)).toBeLessThanOrEqual(O.Total + 1e-6)
			end
			t.expect(ends(O.SplatPop, O.SplatPop.Stagger)).toBeLessThanOrEqual(O.Total + 1e-6)
			t.expect(ends(O.SquareRise, O.SquareDelay + O.SquareStagger)).toBeLessThanOrEqual(O.Total + 1e-6)
			-- E4 starts once the row has landed
			t.expect(O.ShineDelay).toBeGreaterThan(ends(O.CardRise, O.CardDelay + 2 * O.CardStagger))
		end)

		t.it("ends a close by its Total (0.28 s of motion, 0.32 s reset) and a fly-in close by FlyTotal (0.42 s)", function()
			local C = Motion.T.Close
			local plain = math.max(ends(C.CardDrop, 2 * C.CardDrop.Stagger), ends(C.Header), ends(C.Squares), ends(C.CloseX), ends(C.Inks), ends(C.Backdrop))
			t.expect(plain).toBeCloseTo(0.28, 1e-6) -- PLAN §5 "a close takes 0.30 s"
			t.expect(plain).toBeLessThanOrEqual(C.Total + 1e-6)
			local fly = math.max(ends(C.Fly), ends(C.FlyFade), ends(C.OthersDrop, C.OthersDrop.Stagger), ends(C.Backdrop))
			t.expect(fly).toBeCloseTo(0.33, 1e-6)
			t.expect(fly).toBeLessThanOrEqual(C.FlyTotal + 1e-6)
			t.expect(C.BarLandAt).toBeLessThan(C.Fly.T) -- the bar lands under the flying card (not 0.17 s after the menu)
			t.expect(C.LobbyBackAt).toBeLessThan(ends(C.Backdrop))
		end)
	end)

	t.describe("Motion.ease", function()
		local STYLES = { "Linear", "Quad", "Cubic", "Sine", "Back", "RobloxBack" }
		local DIRS = { "In", "Out", "InOut" }

		t.it("starts at 0 and ends at 1 for every style and direction, and clamps outside 0..1", function()
			for _, style in STYLES do
				for _, dir in DIRS do
					t.expect(Motion.ease(style, dir, 0)).toBeCloseTo(0, 1e-9)
					t.expect(Motion.ease(style, dir, 1)).toBeCloseTo(1, 1e-9)
					t.expect(Motion.ease(style, dir, -0.5)).toBeCloseTo(0, 1e-9)
					t.expect(Motion.ease(style, dir, 1.5)).toBeCloseTo(1, 1e-9)
				end
			end
		end)

		t.it("matches TweenService's curves for Linear / Quad / Cubic / Sine (In, Out, InOut)", function()
			for _, style in { "Linear", "Quad", "Cubic", "Sine" } do
				for _, dir in DIRS do
					for i = 0, 20 do
						local u = i / 20
						local roblox = TweenService:GetValue(u, (Enum.EasingStyle :: any)[style], (Enum.EasingDirection :: any)[dir])
						t.expect(Motion.ease(style, dir, u)).toBeCloseTo(roblox, 1e-5)
					end
				end
			end
			t.expect(Motion.ease("Quad", "Out", 0.5)).toBeCloseTo(0.75, 1e-9)
			t.expect(Motion.ease("Cubic", "Out", 0.5)).toBeCloseTo(0.875, 1e-9)
		end)

		t.it("RobloxBack is Roblox's Back (overshoot 1.70158): TweenService's In and Out, peak ~1.0998 at ~0.58", function()
			for i = 0, 40 do
				local u = i / 40
				t.expect(Motion.ease("RobloxBack", "Out", u)).toBeCloseTo(TweenService:GetValue(u, Enum.EasingStyle.Back, Enum.EasingDirection.Out), 1e-5)
				t.expect(Motion.ease("RobloxBack", "In", u)).toBeCloseTo(TweenService:GetValue(u, Enum.EasingStyle.Back, Enum.EasingDirection.In), 1e-5)
				t.expect(Motion.ease("RobloxBack", "Out", u)).toBeCloseTo(backOut(1.70158, u), 1e-9)
			end
			local peak, at = 0, 0
			for i = 0, 1000 do
				local v = Motion.ease("RobloxBack", "Out", i / 1000)
				if v > peak then
					peak, at = v, i / 1000
				end
			end
			t.expect(peak).toBeCloseTo(1.0998, 5e-4)
			t.expect(at).toBeCloseTo(0.580, 0.005)
			t.expect(Motion.robloxBackOut(0.5)).toBeCloseTo(backOut(1.70158, 0.5), 1e-9)
		end)

		t.it("Back is the videos' Back Out (the preview kit's outBack, overshoot 1.2: peak ~1.0529), milder than Roblox's", function()
			local peak = 0
			for i = 0, 1000 do
				local u = i / 1000
				local v = Motion.ease("Back", "Out", u)
				t.expect(v).toBeCloseTo(backOut(1.2, u), 1e-9)
				peak = math.max(peak, v)
			end
			t.expect(peak).toBeCloseTo(1.0529, 5e-4)
			t.expect(Motion.ease("Back", "Out", 0.6)).toBeLessThan(Motion.ease("RobloxBack", "Out", 0.6))
		end)

		t.it("InOut is symmetric about the middle and every non-Back curve only rises", function()
			for _, style in STYLES do
				t.expect(Motion.ease(style, "InOut", 0.5)).toBeCloseTo(0.5, 1e-9)
				for i = 0, 10 do
					local u = i / 10
					t.expect(Motion.ease(style, "InOut", u) + Motion.ease(style, "InOut", 1 - u)).toBeCloseTo(1, 1e-9)
				end
			end
			for _, style in { "Linear", "Quad", "Cubic", "Sine" } do
				for _, dir in DIRS do
					local prev = -1
					for i = 0, 50 do
						local v = Motion.ease(style, dir, i / 50)
						t.expect(v).toBeGreaterThanOrEqual(prev - 1e-12)
						prev = v
					end
				end
			end
		end)

		t.it("Motion.info gives the matching TweenInfo (time, style, direction, delay + extra)", function()
			local lines = Motion.info(Motion.T.Open.Lines)
			t.expect(lines.Time).toBeCloseTo(0.28, 1e-6)
			t.expect(lines.EasingStyle).toBe(Enum.EasingStyle.Cubic)
			t.expect(lines.EasingDirection).toBe(Enum.EasingDirection.Out)
			t.expect(lines.DelayTime).toBeCloseTo(0.06, 1e-6)
			t.expect(lines.RepeatCount).toBe(0)
			t.expect(lines.Reverses).toBe(false)
			t.expect(Motion.info(Motion.T.Open.Lines, 0.1).DelayTime).toBeCloseTo(0.16, 1e-6)
			local pop = Motion.info(Motion.T.Hover.SelectedPop)
			t.expect(pop.EasingStyle).toBe(Enum.EasingStyle.Back)
			t.expect(pop.EasingDirection).toBe(Enum.EasingDirection.Out)
			t.expect(Motion.info(Motion.T.Close.Backdrop).EasingDirection).toBe(Enum.EasingDirection.In)
		end)
	end)

	t.describe("the value clock", function()
		local LIN = { T = 0.2, S = "Linear", D = "In" }

		t.it("moves a value only when its clock steps", function()
			local clock = Motion.clock()
			local a = clock:val(1)
			a:to(0, LIN)
			t.expect(a.v).toBe(1)
			t.expect(a:busy()).toBe(true)
			t.expect(clock:busy()).toBe(true)
			clock:step(0.1)
			t.expect(a.v).toBeCloseTo(0.5, 1e-9)
			clock:step(0.1)
			t.expect(a.v).toBeCloseTo(0, 1e-9)
			t.expect(a:busy()).toBe(false)
			t.expect(clock:busy()).toBe(false)
			clock:step(1)
			t.expect(a.v).toBeCloseTo(0, 1e-9)
		end)

		t.it("waits out a delay (spec Delay + extra), then starts from wherever the value is", function()
			local clock = Motion.clock()
			local a = clock:val(0)
			a:to(1, { T = 0.1, S = "Linear", D = "In", Delay = 0.05 })
			clock:step(0.05)
			t.expect(a.v).toBeCloseTo(0, 1e-9)
			clock:step(0.05)
			t.expect(a.v).toBeCloseTo(0.5, 1e-9)
			clock:step(0.05)
			t.expect(a.v).toBeCloseTo(1, 1e-9)
			local b = clock:val(0)
			b:to(1, { T = 0.1, S = "Linear", D = "In", Delay = 0.05 }, 0.05)
			clock:step(0.1)
			t.expect(b.v).toBeCloseTo(0, 1e-9)
			clock:step(0.05)
			t.expect(b.v).toBeCloseTo(0.5, 1e-9)
			local c = clock:val(0)
			c:to(1, { T = 0.2, S = "Linear", D = "In" })
			clock:step(0.1)
			c:to(0, { T = 0.1, S = "Linear", D = "In" }) -- from 0.5, not from 1
			clock:step(0.05)
			t.expect(c.v).toBeCloseTo(0.25, 1e-9)
		end)

		t.it("follows the preview kit's queue rules: no delay replaces queued moves, a delayed move keeps the earlier ones", function()
			local clock = Motion.clock()
			local a = clock:val(0)
			a:to(1, { T = 1, S = "Linear", D = "In", Delay = 0.5 })
			a:to(0.3, { T = 0.1, S = "Linear", D = "In" })
			clock:step(2)
			t.expect(a.v).toBeCloseTo(0.3, 1e-9)
			-- the press: x0.96 -> x1.05 -> x1, each step queued with its delay (M3)
			local s = clock:val(1)
			for _, step in Motion.T.Press.Steps do
				s:to(step.To, step)
			end
			t.expect(s:target()).toBeCloseTo(1, 1e-9)
			clock:step(0.03)
			t.expect(s.v).toBeCloseTo(1 + (0.96 - 1) * 0.75, 1e-9) -- Quad Out at half way
			clock:step(0.03)
			t.expect(s.v).toBeCloseTo(0.96, 1e-9)
			clock:step(0.10)
			t.expect(s.v).toBeCloseTo(1.05, 1e-9)
			clock:step(0.10)
			t.expect(s.v).toBeCloseTo(1, 1e-9)
			clock:step(0.01) -- (past the last boundary: float steps can land a hair short of it)
			t.expect(s.v).toBeCloseTo(1, 1e-9)
			t.expect(s:busy()).toBe(false)
		end)

		t.it("set stops a value at once; target says where it will rest; tween takes inline numbers", function()
			local clock = Motion.clock()
			local a = clock:val(0)
			a:tween(5, 0.2, "Quad", "Out", 0.1)
			t.expect(a:target()).toBe(5)
			clock:step(0.15)
			a:set(2)
			t.expect(a.v).toBe(2)
			t.expect(a:busy()).toBe(false)
			t.expect(a:target()).toBe(2)
			clock:step(1)
			t.expect(a.v).toBe(2)
			a:tween(3, 0.1, "Linear", "In", 0.1)
			clock:step(0.15)
			t.expect(a.v).toBeCloseTo(2.5, 1e-9)
		end)

		t.it("fires timers once, in time order (ties in the order set), and cancel / clear stop timers and moves", function()
			local clock = Motion.clock()
			local fired: { string } = {}
			clock:after(0.12, function()
				table.insert(fired, "a")
			end)
			clock:after(0.05, function()
				table.insert(fired, "b")
			end)
			clock:after(0.12, function()
				table.insert(fired, "c")
			end)
			local gone = clock:after(0.08, function()
				table.insert(fired, "gone")
			end)
			clock:cancel(gone)
			clock:step(0.06)
			t.expect(fired).toEqual({ "b" })
			clock:step(0.06)
			t.expect(fired).toEqual({ "b", "a", "c" })
			clock:step(1)
			t.expect(fired).toEqual({ "b", "a", "c" })
			local v = clock:val(0)
			v:to(1, LIN)
			clock:after(0.1, function()
				table.insert(fired, "late")
			end)
			clock:clear()
			clock:step(1)
			t.expect(v.v).toBe(0)
			t.expect(clock:busy()).toBe(false)
			t.expect(#fired).toBe(3)
		end)

		t.it("a timer starts the pick 0.12 s after a press, within one 60 Hz frame (M4)", function()
			local clock = Motion.clock()
			local pickedAt: number? = nil
			clock:after(Motion.T.Press.PickAfter, function()
				pickedAt = clock.now
			end)
			for _ = 1, 30 do
				clock:step(1 / 60)
			end
			t.expect(pickedAt ~= nil).toBe(true)
			t.expect(pickedAt :: number).toBeGreaterThanOrEqual(0.12 - 1e-9)
			t.expect(pickedAt :: number).toBeLessThan(0.12 + 1 / 60 + 1e-9)
		end)

		t.it("the Selected pop overshoots past 1 (Roblox's Back Out) and lands on exactly 1 at 0.22 s", function()
			local clock = Motion.clock()
			local s = clock:val(Motion.T.Hover.SelectedFrom)
			s:to(1, Motion.T.Hover.SelectedPop)
			local peak = 0
			for _ = 1, 66 do -- 0.275 s at 240 Hz
				clock:step(1 / 240)
				peak = math.max(peak, s.v)
			end
			t.expect(peak).toBeCloseTo(0.85 + 0.15 * 1.0998, 2e-3)
			t.expect(s.v).toBeCloseTo(1, 1e-9)
			t.expect(s:busy()).toBe(false)
		end)

		t.it("Motion.val is a standalone value on its own clock", function()
			local v = Motion.val(0)
			v:tween(1, 0.1, "Linear", "In")
			v:step(0.05)
			t.expect(v.v).toBeCloseTo(0.5, 1e-9)
			v:step(0.05)
			t.expect(v.v).toBeCloseTo(1, 1e-9)
		end)
	end)
end

-- audit-gameplay batch 4: the 5 new Audit/Gameplay specs (Archivable). All checked first; none may exist yet.
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local gameplay = game.ServerStorage.Tests.Audit.Gameplay
local SPECS = {
	{ Name = "LoaderStartErrors.spec", Sum = 1405256948, Source = [==[
--!strict
--[[
	Audit/Gameplay/LoaderStartErrors (audit 2026-11-12, client_gameplay#11; reference/audit_cleanup/audit-gameplay/
	CHANGES.md) One unit whose Start threw (or yielded) stopped every later unit of the client's boot. Pins:
	  * ContinueOnStartError: the failing unit is listed in report.StartErrors and logged (Warn); later units still start
	  * without it (the server's boot) a failing Start still raises and nothing after it starts
	  * require / Init failures stay fail fast with the option on
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Loader = require(ReplicatedStorage.Shared.Core.Loader) :: any

-- Three units A -> B -> C (B depends on A, C on B); `broken` names the unit whose `phase` throws ("yield": it yields).
local function units(broken: string?, phase: string?, how: string?): ({ any }, { string })
	local started: { string } = {}
	local list = {}
	for index, name in { "AuditA", "AuditB", "AuditC" } do
		local unit: { [string]: any } = { Name = name, Dependencies = if index > 1 then { "Audit" .. string.char(64 + index - 1) } else {} }
		unit.Init = function()
			if name == broken and phase == "Init" then
				error(name .. " Init broke")
			end
		end
		unit.Start = function()
			if name == broken and phase == "Start" then
				if how == "yield" then
					task.wait()
				else
					error(name .. " Start broke")
				end
			end
			table.insert(started, name)
		end
		table.insert(list, unit)
	end
	return list, started
end

return function(t: TestKit.Context)
	t.describe("Audit: the client's boot goes on past a failing Start (client_gameplay#11)", function()
		t.it("ContinueOnStartError lists and logs the failing unit; the later units still start", function()
			for _, how in { "throw", "yield" } do
				local list, started = units("AuditB", "Start", how)
				local warnings: { string } = {}
				local report = Loader.Load({
					Context = "AuditSpec",
					Units = list,
					Quiet = true,
					ContinueOnStartError = true,
					Logger = function(level: string, message: string)
						if level == "Warn" then
							table.insert(warnings, message)
						end
					end,
				})
				t.expect(table.concat(started, ",")).toBe("AuditA,AuditC")
				t.expect(#report.StartErrors).toBe(1)
				t.expect(report.StartErrors[1]).toBe("AuditB")
				t.expect(#warnings).toBe(1)
				t.expect(string.find(warnings[1], "AuditB:Start()", 1, true) ~= nil).toBe(true)
			end
		end)

		t.it("without the option a failing Start still raises and nothing after it starts", function()
			local list, started = units("AuditB", "Start", "throw")
			local ok, problem = pcall(Loader.Load, { Context = "AuditSpec", Units = list, Quiet = true })
			t.expect(ok).toBe(false)
			t.expect(string.find(tostring(problem), "AuditB:Start()", 1, true) ~= nil).toBe(true)
			t.expect(table.concat(started, ",")).toBe("AuditA")
		end)

		t.it("an Init failure stays fail fast with the option on; a clean boot has no StartErrors", function()
			local list, started = units("AuditB", "Init", nil)
			local ok = pcall(Loader.Load, { Context = "AuditSpec", Units = list, Quiet = true, ContinueOnStartError = true })
			t.expect(ok).toBe(false)
			t.expect(#started).toBe(0)
			local clean, cleanStarted = units(nil, nil, nil)
			local report = Loader.Load({ Context = "AuditSpec", Units = clean, Quiet = true, ContinueOnStartError = true })
			t.expect(#report.StartErrors).toBe(0)
			t.expect(table.concat(cleanStarted, ",")).toBe("AuditA,AuditB,AuditC")
		end)
	end)
end
]==] },
	{ Name = "MapPaintFaces.spec", Sum = 2306663682, Source = [==[
--!strict
--[[
	Audit/Gameplay/MapPaintFaces (audit 2026-11-12, shared#15; reference/audit_cleanup/audit-gameplay/CHANGES.md)
	MapPaint read PaintFaces case-sensitively and dropped the whole part on one unknown name, while the runtime
	(Paint.SurfaceMapping) takes any case and skips only the unknown name: a "top,front" wall was paintable in the match
	but had no faces for the bots' navigation (Bots.NavBuilder reads MapPaint). Pins:
	  * parseFaceList: any case, canonical names out, an unknown name skipped and returned as the bad token
	  * getPaintFaces: "top" registers the Top face like the runtime; "Top,Bogus" keeps Top and reports "Bogus";
	  a non-string PaintFaces is ignored (every face) and reported
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint) :: any

local function block(faces: any): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = Vector3.new(8, 4, 8)
	part.CFrame = CFrame.new(0, 2, 0)
	part:AddTag(Keys.Tags.PaintSurface)
	if faces ~= nil then
		part:SetAttribute(Keys.PaintAttributes.PaintFaces, faces)
	end
	return part
end

local function names(faces: { any }): string
	local list = {}
	for _, face in faces do
		table.insert(list, face.Face.Name)
	end
	table.sort(list)
	return table.concat(list, ",")
end

return function(t: TestKit.Context)
	t.describe("Audit: MapPaint reads PaintFaces like the runtime (shared#15)", function()
		t.it("parseFaceList takes any case and skips an unknown name", function()
			local set, bad = MapPaint.parseFaceList(" top, FRONT ,Back")
			t.expect(bad).toBe(nil)
			t.expect(set.Top == true and set.Front == true and set.Back == true).toBe(true)
			t.expect(set.top).toBe(nil)
			local set2, bad2 = MapPaint.parseFaceList("Top,Bogus,left")
			t.expect(bad2).toBe("Bogus")
			t.expect(set2.Top == true and set2.Left == true).toBe(true)
			local empty, none = MapPaint.parseFaceList("")
			t.expect(next(empty)).toBe(nil)
			t.expect(none).toBe(nil)
		end)

		t.it("getPaintFaces registers what the runtime registers", function()
			local lower = block("top")
			local faces, bad = MapPaint.getPaintFaces(lower)
			t.expect(bad).toBe(nil)
			t.expect(names(faces)).toBe("Top")

			local mixed = block("Top,Bogus")
			local faces2, bad2 = MapPaint.getPaintFaces(mixed)
			t.expect(bad2).toBe("Bogus")
			t.expect(names(faces2)).toBe("Top")

			local wrongType = block(5)
			local faces3, bad3 = MapPaint.getPaintFaces(wrongType)
			t.expect(bad3).toBe("5")
			t.expect(#faces3 > 1).toBe(true) -- every face (ceilings never)

			local untouched = block(nil)
			local faces4, bad4 = MapPaint.getPaintFaces(untouched)
			t.expect(bad4).toBe(nil)
			t.expect(#faces4).toBe(#faces3)
			for _, part in { lower, mixed, wrongType, untouched } do
				part:Destroy()
			end
		end)
	end)
end
]==] },
	{ Name = "LostEndEvents.spec", Sum = 3121144299, Source = [==[
--!strict
--[[
	Audit/Gameplay/LostEndEvents (audit 2026-11-12, client_gameplay#20; reference/audit_cleanup/audit-gameplay/CHANGES.md)
	Effects that ended only on a server event stayed for the session when that event was lost. Pins:
	  * SpecialVisuals: an Ink Tempest canister goes CANISTER_MAX_AGE (10) s after its throw without a Cloud; a cloud goes
	  CLOUD_LINGER (2) s after its storm's Duration without a CloudEnd (and not before its Duration)
	  * JumpMarkers: a Super Jump Charge mark goes 5 s after its charge time without a Launch / Cancel (and not before)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local SpecialVisuals = require(Controllers.SubSpecialController.SpecialVisuals) :: any
local JumpMarkers = require(Controllers.MapController.JumpMarkers) :: any

local STORM = (SpecialConfig.Specials :: any).InkTempest
local RED = Color3.fromRGB(230, 40, 60)

local function noWorld(): any
	return {
		Raycast = function(_origin: Vector3, _displacement: Vector3): any
			return nil
		end,
	}
end

return function(t: TestKit.Context)
	t.describe("Audit: effects whose ending event was lost end by themselves (client_gameplay#20)", function()
		t.it("an Ink Tempest canister goes 10 s after its throw, a cloud 2 s after its storm's end", function()
			local folder = Instance.new("Folder")
			local visuals = SpecialVisuals.new(folder, noWorld(), nil)
			local ok, problem = pcall(function()
				local now = 5000
				visuals:OnEvent({
					CombatantId = 1,
					SpecialId = "InkTempest",
					Phase = "Throw",
					Position = Vector3.new(0, 500, 0),
					Data = { StormId = 1, Velocity = Vector3.new(0, 0, 10) },
					ServerTime = now,
				}, RED, now)
				t.expect(visuals:GetStats().Canisters).toBe(1)
				visuals:Step(now + 5, 1 / 60)
				t.expect(visuals:GetStats().Canisters).toBe(1)
				visuals:Step(now + 10.5, 1 / 60)
				t.expect(visuals:GetStats().Canisters).toBe(0)

				visuals:OnEvent({
					CombatantId = 1,
					SpecialId = "InkTempest",
					Phase = "Cloud",
					Position = Vector3.new(0, 500, 0),
					Data = { StormId = 2, Direction = Vector3.zero, Elapsed = 0 },
					ServerTime = now,
				}, RED, now)
				t.expect(visuals:GetStats().Clouds).toBe(1)
				visuals:Step(now + STORM.Cloud.Duration + 1, 1 / 60)
				t.expect(visuals:GetStats().Clouds).toBe(1)
				visuals:Step(now + STORM.Cloud.Duration + 2.5, 1 / 60)
				t.expect(visuals:GetStats().Clouds).toBe(0)
			end)
			visuals:Destroy()
			folder:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("a Super Jump Charge mark goes 5 s after its charge time without a Launch / Cancel", function()
			local markers = JumpMarkers.new(nil, nil, nil)
			local ok, problem = pcall(function()
				local now = 7000
				local charge = PlayerConfig.SuperJump.ChargeTime
				markers:OnEvent({
					CombatantId = 7,
					Phase = "Charge",
					From = Vector3.new(10, 0, 0),
					To = Vector3.new(0, 0, 0),
					StartTime = now,
				}, RED)
				markers:Step(now + charge + 4)
				t.expect(markers:GetMark(7) ~= nil and markers:GetMark(7).Phase == "Charge").toBe(true)
				markers:Step(now + charge + 5.5)
				markers:Step(now + charge + 5.6)
				t.expect(markers:GetMark(7)).toBe(nil)
			end)
			markers:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
]==] },
	{ Name = "MinimapCardDots.spec", Sum = 1748701562, Source = [==[
--!strict
--[[
	Audit/Gameplay/MinimapCardDots (audit 2026-11-12, client_gameplay#31; reference/audit_cleanup/audit-gameplay/
	CHANGES.md) The card-mode minimap had 12 dots for allies and enemies together: in 10 v 10 up to 7 players were
	missing. Pins: every ally and enemy gets a dot (19 for 10 v 10), allies take the first dots (white outline), and
	dots not needed any more hide.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MapController = StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
local MinimapView = require(MapController.MinimapView) :: any
local MapProjection = require(MapController.MapProjection) :: any

local RED = Color3.fromRGB(230, 40, 60)
local WHITE = Color3.new(1, 1, 1)

local function frameWith(dots: { any }): any
	return {
		Projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -100, MaxZ = 100 }, Vector3.zAxis, 1),
		SelfWorld = nil,
		SelfFacing = nil,
		TeamColor = RED,
		Dots = dots,
		Pads = {},
		Marks = {},
		ServerNow = 0,
		Now = 0,
	}
end

-- 10 v 10 from one player's view: 9 teammates and 10 enemies, enemies listed first
local function crowd(): { any }
	local dots = {}
	for i = 1, 19 do
		local ally = i > 10
		table.insert(dots, { Position = Vector3.new(-90 + i * 9, 0, (i % 3) * 10), Color = RED, Ally = ally, Id = i })
	end
	return dots
end

local function shownDots(root: Instance): { Frame }
	local list: { Frame } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Frame") and string.match(d.Name, "^Dot%d+$") ~= nil and d.Visible then
			table.insert(list, d)
		end
	end
	table.sort(list, function(a: Frame, b: Frame): boolean
		return (tonumber(string.match(a.Name, "%d+")) :: number) < (tonumber(string.match(b.Name, "%d+")) :: number)
	end)
	return list
end

return function(t: TestKit.Context)
	t.describe("Audit: the card minimap draws every ally and enemy (client_gameplay#31)", function()
		t.it("19 others in 10 v 10 get 19 dots, allies first; fewer later hide the rest", function()
			local view = MinimapView.new()
			local ok, problem = pcall(function()
				view:Update(frameWith(crowd()))
				local shown = shownDots(view.Root)
				t.expect(#shown).toBe(19)
				for index, dot in shown do
					local stroke = dot:FindFirstChildOfClass("UIStroke") :: UIStroke
					t.expect(stroke.Color == WHITE).toBe(index <= 9)
				end
				local few = { crowd()[1], crowd()[15] }
				view:Update(frameWith(few))
				t.expect(#shownDots(view.Root)).toBe(2)
			end)
			view:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
]==] },
	{ Name = "MatchTripLoadedIn.spec", Sum = 4066000821, Source = [==[
--!strict
--[[
	Audit/Gameplay/MatchTripLoadedIn (audit 2026-11-12, client_gameplay#12; reference/audit_cleanup/audit-gameplay/
	CHANGES.md) MatchLoadedIn (the round's countdown waits for it) went out only from the arrival screen's reveal, after a
	mode line that could throw. Pins: it goes once per arrival (sendLoadedIn, the one path the reveal and the fallbacks
	use), Inspect shows it, and a failing send is logged, not raised.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Net = require(ReplicatedStorage.Shared.Networking.Net) :: any
local MatchTripController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchTripController) :: any

-- Runs body(fired) with Net.Client.Fire recording (or throwing when `fail`), always restoring it and the state.
local function withFire(fail: boolean, body: (fired: { string }) -> ())
	local client = Net.Client
	local realFire = client.Fire
	local state = MatchTripController._state
	local saved = table.clone(state)
	saved.Log = table.clone(state.Log)
	local fired: { string } = {}
	client.Fire = function(name: string, _payload: any)
		if fail then
			error("no remote")
		end
		table.insert(fired, name)
	end
	local ok, problem = pcall(body, fired)
	client.Fire = realFire
	table.clear(state)
	for key, value in saved do
		state[key] = value
	end
	if not ok then
		error(problem, 0)
	end
end

return function(t: TestKit.Context)
	t.describe("Audit: MatchLoadedIn goes once per arrival (client_gameplay#12)", function()
		t.it("sends once, whatever asks first; Inspect shows it", function()
			withFire(false, function(fired)
				MatchTripController._state.LoadedInSent = false
				MatchTripController._sendLoadedIn("arrived")
				MatchTripController._sendLoadedIn("fallback")
				t.expect(#fired).toBe(1)
				t.expect(fired[1]).toBe("MatchLoadedIn")
				t.expect(MatchTripController:Inspect().LoadedInSent).toBe(true)
			end)
		end)

		t.it("a failing send is logged, not raised", function()
			withFire(true, function(fired)
				MatchTripController._state.LoadedInSent = false
				local ok = pcall(MatchTripController._sendLoadedIn, "arrived")
				t.expect(ok).toBe(true)
				t.expect(#fired).toBe(0)
			end)
		end)
	end)
end
]==] },
}
for _, s in SPECS do
	if sum(s.Source) ~= s.Sum then return "NOTHING CREATED: " .. s.Name .. " arrived as " .. sum(s.Source) end
	if loadstring(s.Source) == nil then return "NOTHING CREATED: " .. s.Name .. " does not compile" end
	if string.sub(s.Source, 1, 9) ~= "--!strict" then return "NOTHING CREATED: " .. s.Name .. " lost --!strict" end
	if gameplay:FindFirstChild(s.Name) ~= nil then return "NOTHING CREATED: " .. s.Name .. " exists already" end
end
local lines = {}
for _, s in SPECS do
	local m = Instance.new("ModuleScript")
	m.Name = s.Name
	m.Archivable = true
	m.Source = s.Source
	m.Parent = gameplay
	table.insert(lines, string.format("OK %s %d (%d B)", m:GetFullName(), sum(m.Source), #m.Source))
end
return table.concat(lines, "\n")

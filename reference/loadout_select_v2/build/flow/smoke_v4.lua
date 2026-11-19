-- ls2-flow smoke test (Edit mode, 2026-10-27): the EquipController served from build/flow/code/ (port 8963) with Net /
-- UiScreens / EquipView stubbed through FreshRequire's cache (as reference/loadout_select/build/flow/smoke.lua did).
--   1. a stub V4 view (Design "V4", AutoDeployDelay 0, :Picked returns now + 0.3 when Ready, as EquipViewV4): Q / E and
--      pad LB / RB step the slots, nothing at either end, categories do nothing, the join deploys 0.3 s after the last
--      pick, a slot step at Ready cancels it, SPAWN with an empty slot refuses, respawn / prematch never auto-deploy
--   2. a stub V3 view: Q / E still switch categories, the join still deploys 0.6 s after the last pick
--   3. a stub V2 view: Random tile, S bound, Q / E step slots (the unchanged v1 path)
--   4. the served dispatcher bound to a script-free, disabled, non-Archivable copy of Drafts.EquipScreen_V4 (the real
--      EquipViewV4, nothing edited): Q / E move the real stroke, the join deploys by itself 0.3 s after the last pick
-- No attribute of the live module is written. Cleans up (Stop, DevBridge, EquipBlur, the copy) even when a step errors.
local PORT = 8963

local Http = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local EC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()

local lines = {}
local passed, failed = 0, 0
local function check(name: string, ok: boolean, detail: any?)
	if ok then
		passed += 1
	else
		failed += 1
	end
	table.insert(lines, (if ok then "PASS " else "FAIL ") .. name .. (if detail ~= nil then (" [" .. tostring(detail) .. "]") else ""))
end

local function loadServed(file: string, scriptInstance: Instance): any
	local src = Http:GetAsync("http://127.0.0.1:" .. PORT .. "/" .. file .. "?t=" .. tostring(os.clock()), true)
	local chunk = assert(loadstring(src, "=" .. file .. "(served)"))
	local env = setmetatable({
		script = scriptInstance,
		require = function(target)
			if typeof(target) == "Instance" and target:IsA("ModuleScript") then
				return loader:Require(target)
			end
			return require(target)
		end,
	}, { __index = getfenv(1) })
	setfenv(chunk, env)
	return chunk()
end

-- stubs ------------------------------------------------------------------------------------------
local fired = {}
local handlers = {}
local fakeConn = { Disconnect = function() end }
loader._cache[game.ReplicatedStorage.Shared.Networking.Net] = { value = {
	Client = {
		Fire = function(name, payload)
			table.insert(fired, { Name = name, Payload = payload })
		end,
		On = function(name, fn)
			handlers[name] = fn
			return fakeConn
		end,
	},
} }
local fakeGui = Instance.new("ScreenGui")
fakeGui.Name = "EquipScreen"
local fakeRoot = Instance.new("Frame")
fakeRoot.Name = "Screen"
fakeRoot.Parent = fakeGui
local currentGui: ScreenGui = fakeGui
loader._cache[EC.Parent.UiScreens] = { value = {
	Get = function(_, _name) return currentGui end,
	Show = function() end,
	Hide = function() end,
	IsShown = function() return false end,
	Bound = { Connect = function() return fakeConn end },
	Ready = { Connect = function() return fakeConn end },
} }
local DESIGN = "V4"
local REAL = false
local Dispatcher: any = nil
local calls = {}
local options: any = nil
local view: any = nil
local function rec(name, ...)
	table.insert(calls, { name, ... })
end
local function makeView()
	local v = { Design = DESIGN, AutoDeployDelay = if DESIGN == "V4" then 0 else nil }
	function v:Open(state, info, _t) self.State = state; rec("Open", info.Mode, info.Header, state.Step, state.Phase) end
	function v:Close(_t) rec("Close") end
	function v:Refresh(state, _t) self.State = state; rec("Refresh") end
	function v:Picked(state, step, k, result, t)
		rec("Picked", step, k, result.Next, state.Phase)
		-- EquipViewV4: the screen is gone 0.3 s after a pick that leaves the state Ready; V2 / V3 stubs return nothing
		return if self.Design == "V4" and state.Phase == "Ready" then t + 0.3 else nil
	end
	function v:Went(state, from, _t) rec("Went", from, state.Step, state.Phase) end
	function v:Incomplete(_state, step, _t) rec("Incomplete", step) end
	function v:Category(state, cat, _t) rec("Category", cat, state.Phase, state.Step) end
	function v:Quick() rec("Quick") end
	function v:Save() rec("Save") end
	function v:Saved() end
	function v:Refused() rec("Refused") end
	function v:Step() end
	function v:Inspect() return { Stub = true, Design = self.Design } end
	function v:FirstSelectable() return nil end
	function v:Destroy() rec("Destroy") end
	return v
end
loader._cache[EC.EquipView] = { value = {
	new = function(gui, opts)
		options = opts
		view = if REAL then Dispatcher.new(gui, opts) else makeView()
		return view
	end,
} }

-- the controller ----------------------------------------------------------------------------------
local Controller: any = loadServed("code/EquipController.lua", EC)
local Model = loader:Require(EC.EquipModel)

local function profile(opts: any)
	local items = {}
	for i, id in opts.Items do
		table.insert(items, { Id = "i" .. i, ItemId = id })
	end
	return {
		Level = 10,
		Inventory = { Version = 12, Coins = 0, SelectedLoadout = opts.Selected or 2, Items = items, Loadouts = opts.Loadouts },
	}
end
local LOADOUTS = {
	{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
	{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
	{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
	{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = {} },
}
local RICH = { "InkAK", "InkBurstRifle", "InkShotgun", "InkPistol", "InkGrenade", "InkRPG" }
local KEYS = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero" }

local function bridge(command, argument)
	return EC.DevBridge:Invoke(command, argument)
end
local function count(kind)
	local n = 0
	for _, c in calls do
		if c[1] == kind then
			n += 1
		end
	end
	return n
end
local function last(kind)
	for i = #calls, 1, -1 do
		if calls[i][1] == kind then
			return calls[i]
		end
	end
	return nil
end
local function waitClosed()
	local t0 = os.clock()
	while Controller:Inspect().Session ~= nil and os.clock() - t0 < 2 do
		task.wait(0.05)
	end
end
local function step(): number?
	local info = Controller:Inspect()
	return if info.Model ~= nil then info.Model.Step else nil
end
local function deployIn(): number?
	local info = Controller:Inspect()
	return if info.Session ~= nil then info.Session.DeployIn else nil
end
local function near(value: number?, target: number, slack: number): boolean
	return type(value) == "number" and math.abs(value - target) <= slack
end
-- the first card / tile of the open slot that is owned (locked ones take no key)
local function firstOpen(state, s: number): number?
	for k, tile in Model.dChoices(state, s) do
		if not tile.Locked then
			return k
		end
	end
	return nil
end
-- number keys until the draft is Ready (the real handler, as a press)
local function pickToReady(): { number }
	local visited = {}
	for _ = 1, 8 do
		local info = Controller:Inspect()
		if info.Model == nil or info.Model.Phase ~= "Pick" then
			break
		end
		local s = info.Model.Step
		local k = firstOpen(view.State, s)
		if k == nil or k > 10 then
			break
		end
		table.insert(visited, s)
		bridge("Key", KEYS[k])
	end
	return visited
end
local function restart(design: string, real: boolean?)
	pcall(function() Controller:Stop() end)
	DESIGN = design
	REAL = real == true
	calls = {}
	Controller:Init()
	handlers.PlayerDataSync(profile({ Items = RICH, Loadouts = LOADOUTS, Selected = 2 }))
	Controller:Start()
end

local host: Folder? = nil
local function run()
	------------------------------------------------------------------ 0. the pure rules
	check("0 deployDelay: the view's own (V4 0)", Controller.deployDelay(nil, { AutoDeployDelay = 0 }) == 0)
	check("0 deployDelay: the attribute wins", Controller.deployDelay(0.25, { AutoDeployDelay = 0 }) == 0.25)
	check("0 deployDelay: a view without one (V3) -> 0.6", Controller.deployDelay(nil, { Design = "V3" }) == 0.6)
	check("0 deployDelay: bad values ignored", Controller.deployDelay(-1, nil) == 0.6 and Controller.deployDelay("x", { AutoDeployDelay = -2 }) == 0.6)

	------------------------------------------------------------------ 1. V4 (stub view)
	restart("V4")
	local info = Controller:Inspect()
	check("1 bound the stub V4 view", info.Bound == true and info.Broken == nil and info.Design == "V4", info.Broken or info.Design)
	local spawned, backed = 0, 0
	local opened = Controller:OpenJoin({ Spawn = function() spawned += 1 end, Back = function() backed += 1 end })
	info = Controller:Inspect()
	check("1A open join, NoRandom draft", opened == true and info.Session ~= nil and info.Session.Mode == "Join" and info.Model.NoRandom == true)
	check("1A blank join opens on step 1", info.Model.Step == 1 and #info.Model.Blank >= 3, #info.Model.Blank)
	local keys = info.BoundKeys
	check("1A binds Q / E / LB / RB, 1-9 and 0, not S / ButtonY",
		table.find(keys, "Q") ~= nil and table.find(keys, "E") ~= nil and table.find(keys, "ButtonL1") ~= nil
			and table.find(keys, "ButtonR1") ~= nil and table.find(keys, "Zero") ~= nil and table.find(keys, "S") == nil
			and table.find(keys, "ButtonY") == nil, table.concat(keys, ","))
	local owned = info.Model.Choices
	local shape = string.format("P%d S%d U%d A%d", #owned.Primary, #owned.Secondary, #owned.Utility, #owned.Special)
	check("1A owned: Primary 2+, Secondary 1, Utility 2+, Ability 2+", #owned.Primary >= 2 and #owned.Secondary == 1
		and #owned.Utility >= 2 and #owned.Special >= 2, shape)
	-- B. Q / E step the one row of slots (Secondary has one owned item: passed)
	bridge("Key", "E")
	local went = last("Went")
	check("1B E: step 1 -> 3 (Secondary passed)", step() == 3 and went ~= nil and went[2] == 1 and went[3] == 3, step())
	bridge("Key", "E")
	check("1B E: 3 -> 4", step() == 4, step())
	local wentCount = count("Went")
	bridge("Key", "E")
	check("1B E at the last slot: nothing", step() == 4 and count("Went") == wentCount, step())
	bridge("Key", "Q")
	check("1B Q: 4 -> 3", step() == 3, step())
	bridge("Key", "Q")
	check("1B Q: 3 -> 1", step() == 1, step())
	wentCount = count("Went")
	bridge("Key", "Q")
	check("1B Q at the first slot: nothing", step() == 1 and count("Went") == wentCount, step())
	bridge("Key", "ButtonR1")
	check("1B pad RB: 1 -> 3", step() == 3, step())
	bridge("Key", "ButtonL1")
	check("1B pad LB: 3 -> 1", step() == 1, step())
	wentCount = count("Went")
	options.OnCategory(2)
	bridge("Category", 2)
	check("1B OnCategory / DevBridge Category do nothing", step() == 1 and count("Went") == wentCount and count("Category") == 0
		and Controller:Inspect().Model.Phase == "Pick")
	check("1B no deploy while picking", deployIn() == nil)
	-- C. picks to Ready: the join deploys 0.3 s after the last pick (the view's time + 0)
	local visited = pickToReady()
	info = Controller:Inspect()
	check("1C number keys pick to Ready", info.Model.Phase == "Ready", table.concat(visited, ","))
	check("1C deploy in 0.3 s (the view's gone time + AutoDeployDelay 0)", near(deployIn(), 0.3, 0.08), deployIn())
	-- a slot step at Ready stops it: Q from after the last slot -> 4, E from before the first -> 1
	bridge("Key", "Q")
	info = Controller:Inspect()
	went = last("Went")
	check("1C Q at Ready: slot 4, deploy cancelled", info.Model.Step == 4 and info.Model.Phase == "Pick" and deployIn() == nil
		and went ~= nil and went[2] == nil, info.Model.Step)
	pickToReady()
	check("1C Ready again: deploy in 0.3 s", Controller:Inspect().Model.Phase == "Ready" and near(deployIn(), 0.3, 0.08), deployIn())
	bridge("Key", "E")
	check("1C E at Ready: slot 1, deploy cancelled", step() == 1 and deployIn() == nil, step())
	task.wait(0.45)
	check("1C nothing deployed after the cancel", spawned == 0 and Controller:Inspect().Session.Locked == false, spawned)
	local firedBefore = #fired
	pickToReady()
	check("1C Ready a third time: deploy in 0.3 s", near(deployIn(), 0.3, 0.08), deployIn())
	task.wait(0.15)
	check("1C not yet deployed at 0.15 s", spawned == 0, spawned)
	task.wait(0.35)
	info = Controller:Inspect()
	check("1C deployed by itself (lock Spawn -> Actions.Spawn)", spawned == 1 and (info.Session == nil or info.Session.Locked == true), spawned)
	local sent = {}
	for i = firedBefore + 1, #fired do
		table.insert(sent, fired[i].Name)
	end
	check("1C the lock sent the equip", table.find(sent, "RequestEquipLoadout") ~= nil, table.concat(sent, ","))
	check("1C view closed", count("Close") >= 1)
	waitClosed()
	-- D. SPAWN with an empty slot: refused, the slot named
	calls = {}
	spawned = 0
	Controller:OpenJoin({ Spawn = function() spawned += 1 end })
	local confirmed = Controller:Confirm()
	local incomplete = last("Incomplete")
	check("1D SPAWN with empty slots: no deploy, Incomplete(step 1)", confirmed == true and spawned == 0
		and Controller:Inspect().Session.Locked == false and incomplete ~= nil and incomplete[2] == 1, incomplete and incomplete[2])
	Controller:Close("Dev")
	waitClosed()
	-- E. respawn: slots full, Q / E step, Ready never deploys by itself
	calls = {}
	bridge("Preview", { Mode = "Respawn" })
	info = Controller:Inspect()
	check("1E respawn preview open (not blank)", info.Session ~= nil and info.Session.Mode == "Respawn" and #info.Model.Blank == 0, #info.Model.Blank)
	local from = step()
	bridge("Key", "E")
	check("1E E steps the slots on respawn too", step() ~= nil and from ~= nil and (step() :: number) > (from :: number), tostring(from) .. "->" .. tostring(step()))
	pickToReady()
	check("1E respawn Ready: no auto-deploy", Controller:Inspect().Model.Phase == "Ready" and deployIn() == nil)
	bridge("Lock")
	waitClosed()
	-- F. prematch: Q / E step, Ready never deploys by itself
	calls = {}
	bridge("Preview", { Mode = "Prematch" })
	check("1F prematch preview open", Controller:Inspect().Session ~= nil and Controller:Inspect().Session.Mode == "Prematch")
	bridge("Key", "E")
	check("1F E steps the slots in prematch", step() == 3, step())
	pickToReady()
	check("1F prematch Ready: no auto-deploy", Controller:Inspect().Model.Phase == "Ready" and deployIn() == nil)
	Controller:Close("Dev")
	waitClosed()

	------------------------------------------------------------------ 2. V3 regression (stub view)
	restart("V3")
	spawned = 0
	Controller:OpenJoin({ Spawn = function() spawned += 1 end })
	info = Controller:Inspect()
	check("2 V3 bound, opens on step 1 / category 1", info.Design == "V3" and info.Model.Step == 1 and info.Session.Category == 1)
	bridge("Key", "E")
	info = Controller:Inspect()
	check("2 V3 E switches to Abilities (step 4, category 2)", info.Model.Step == 4 and info.Session.Category == 2, info.Model.Step)
	bridge("Key", "Q")
	info = Controller:Inspect()
	check("2 V3 Q back to Weapons (step 1, category 1)", info.Model.Step == 1 and info.Session.Category == 1, info.Model.Step)
	options.OnCategory(2)
	check("2 V3 OnCategory(2) still switches", Controller:Inspect().Session.Category == 2 and step() == 4)
	bridge("Key", "Q")
	pickToReady()
	check("2 V3 join Ready: deploy in 0.6 s (no view delay)", Controller:Inspect().Model.Phase == "Ready" and near(deployIn(), 0.6, 0.08), deployIn())
	Controller:Close("Dev")
	waitClosed()
	check("2 V3 nothing deployed after Close", spawned == 0, spawned)

	------------------------------------------------------------------ 3. V2 regression (stub view)
	restart("V2")
	Controller:OpenJoin({})
	info = Controller:Inspect()
	check("3 V2 bound: Random kept, S bound, 5-9 / 0 not", info.Design == "V2" and info.Model.NoRandom == false
		and table.find(info.BoundKeys, "S") ~= nil and table.find(info.BoundKeys, "Five") == nil)
	check("3 V2 Random tile first", Model.dChoices(view.State, 1)[1].Item == "Random")
	local before = step()
	bridge("Key", "E")
	check("3 V2 E steps the slots (the v1 path), no category", step() ~= before and count("Category") == 0, tostring(before) .. "->" .. tostring(step()))
	Controller:Close("Dev")
	waitClosed()

	------------------------------------------------------------------ 4. V4 for real: served dispatcher + EquipViewV4
	local source = StarterGui.UI.Drafts:FindFirstChild("EquipScreen_V4")
	assert(source ~= nil and source:IsA("ScreenGui"), "no StarterGui.UI.Drafts.EquipScreen_V4")
	Dispatcher = loadServed("code/EquipView.lua", EC.EquipView)
	local ScreenCloner = loader:Require(EC.Parent.UiScreens.ScreenCloner)
	local folder = Instance.new("Folder")
	folder.Name = "EquipFlowSmoke"
	folder.Archivable = false
	host = folder
	local gui = ScreenCloner.CloneScreen(source :: ScreenGui, nil, 53)
	gui.Archivable = false
	gui.Enabled = false
	gui.Parent = folder
	folder.Parent = StarterGui
	check("4 served dispatcher: the copy is V4 -> EquipViewV4", Dispatcher.designOf(gui) == "V4" and Dispatcher.moduleFor(gui).Name == "EquipViewV4")
	currentGui = gui
	restart("V4", true)
	info = Controller:Inspect()
	check("4 controller bound the real EquipViewV4", info.Bound == true and info.Design == "V4" and view.Design == "V4"
		and view.AutoDeployDelay == 0, info.Design)
	spawned = 0
	Controller:OpenJoin({ Spawn = function() spawned += 1 end })
	local v = view:Inspect()
	local blankSlots = 0
	for _, item in v.Slots or {} do
		if item == "" then
			blankSlots += 1
		end
	end
	check("4 join open: real view Join, slots blank, stroke on 1", v.Open == true and v.Mode == "Join" and blankSlots >= 3
		and v.StrokeStep == 1, string.format("open %s mode %s blank %d stroke %s", tostring(v.Open), tostring(v.Mode), blankSlots, tostring(v.StrokeStep)))
	bridge("Key", "E")
	check("4 E: model step 3, real stroke on 3", step() == 3 and view:Inspect().StrokeStep == 3, view:Inspect().StrokeStep)
	bridge("Key", "Q")
	check("4 Q: model step 1, real stroke on 1", step() == 1 and view:Inspect().StrokeStep == 1, view:Inspect().StrokeStep)
	pickToReady()
	v = view:Inspect()
	check("4 picks to Ready: real view Ready, slots filled", Controller:Inspect().Model.Phase == "Ready" and v.Ready == true
		and table.find(v.Slots, "") == nil, table.concat(v.Slots or {}, ","))
	check("4 deploy in 0.3 s (EquipViewV4 :Picked + 0)", near(deployIn(), 0.3, 0.08), deployIn())
	task.wait(0.5)
	check("4 deployed by itself, real view closed", spawned == 1 and view:Inspect().Open == false, spawned)
	waitClosed()
	pcall(function() Controller:Stop() end)
	task.wait() -- Destroying handlers run deferred
	local runtime = 0
	for _, d in gui:GetDescendants() do
		if d:GetAttribute("EquipV4Runtime") ~= nil then
			runtime += 1
		end
	end
	check("4 Stop destroyed the view: no EquipV4Runtime left", runtime == 0, runtime)
end

local ok, err = pcall(run)
if not ok then
	check("run", false, err)
end
-- cleanup
pcall(function() Controller:Stop() end)
local camera = Workspace.CurrentCamera
if camera ~= nil then
	for _, child in camera:GetChildren() do
		if child.Name == "EquipBlur" then
			child:Destroy()
		end
	end
end
local leftover = EC:FindFirstChild("DevBridge")
if leftover then
	leftover:Destroy()
end
if host ~= nil then
	(host :: Folder):Destroy()
end
fakeGui:Destroy()
table.insert(lines, 1, string.format("SMOKE V4 (served): %d passed, %d failed", passed, failed))
return table.concat(lines, "\n")

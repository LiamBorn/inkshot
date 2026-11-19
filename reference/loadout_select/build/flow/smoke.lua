-- ls-flow smoke test (Edit mode): the REAL EquipController (served from code/ when FROM_SERVER, else the live module)
-- bound to a stub view (Design = DESIGN), with Net / UiScreens / EquipView stubbed through FreshRequire's cache.
-- Drives picks, keys (DevBridge "Key" = the bound key handler), categories and the D4 auto-deploy timer.
-- Cleans up (Stop, DevBridge, EquipBlur) even when a step errors. Returns PASS / FAIL lines.
local FROM_SERVER = __FROM_SERVER__
local PORT = 8954

local Http = game:GetService("HttpService")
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
local root = Instance.new("Frame")
root.Name = "Screen"
root.Parent = fakeGui
local shownCalls = 0
loader._cache[EC.Parent.UiScreens] = { value = {
	Get = function(_, _name) return fakeGui end,
	Show = function() shownCalls += 1 end,
	Hide = function() end,
	IsShown = function() return false end,
	Bound = { Connect = function() return fakeConn end },
	Ready = { Connect = function() return fakeConn end },
} }
local DESIGN = "V3"
local calls = {}
local options: any = nil
local view: any = nil
local function rec(name, ...)
	table.insert(calls, { name, ... })
end
local function makeView()
	local v = { Design = DESIGN, PickedReturn = nil }
	function v:Open(state, info, _t) self.State = state; rec("Open", info.Mode, info.Header, state.Step, state.Phase) end
	function v:Close(_t) rec("Close") end
	function v:Refresh(state, _t) self.State = state; rec("Refresh") end
	function v:Picked(state, step, k, result, _t) rec("Picked", step, k, result.Next, state.Phase); return self.PickedReturn end
	function v:Went(state, from, _t) rec("Went", from, state.Step, state.Phase) end
	function v:Category(state, cat, _t) rec("Category", cat, state.Phase, state.Step) end
	function v:Quick() rec("Quick") end
	function v:Save() rec("Save") end
	function v:Saved() end
	function v:Refused() rec("Refused") end
	function v:Step() end
	function v:Inspect() return { Stub = true } end
	function v:FirstSelectable() return nil end
	function v:Destroy() rec("Destroy") end
	return v
end
loader._cache[EC.EquipView] = { value = {
	new = function(_gui, opts)
		options = opts
		view = makeView()
		return view
	end,
} }

-- the controller ----------------------------------------------------------------------------------
local Controller: any
if FROM_SERVER then
	local src = Http:GetAsync("http://127.0.0.1:" .. PORT .. "/code/EquipController.lua?t=" .. tostring(os.clock()), true)
	local chunk = assert(loadstring(src, "=EquipController(served)"))
	local env = setmetatable({
		script = EC,
		require = function(target)
			if typeof(target) == "Instance" and target:IsA("ModuleScript") then
				return loader:Require(target)
			end
			return require(target)
		end,
	}, { __index = getfenv(1) })
	setfenv(chunk, env)
	Controller = chunk()
else
	Controller = loader:Require(EC)
end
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
	{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {}, Random = { Primary = true, Utility = true } },
	{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
	{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = {} },
}
local RICH = { "InkAK", "InkBurstRifle", "InkShotgun", "InkPistol", "InkGrenade", "InkRPG" }
local NEW_PLAYER = { "InkAK", "InkPistol", "InkGrenade" }

local function names(list)
	local out = {}
	for _, item in list do
		table.insert(out, item.Name)
	end
	return table.concat(out, ",")
end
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
	-- finishClose clears the session 0.32 s after the lock
	local t0 = os.clock()
	while Controller:Inspect().Session ~= nil and os.clock() - t0 < 2 do
		task.wait(0.05)
	end
end

local function run()
	Controller:Init()
	check("Init listens to PlayerDataSync and Notify", handlers.PlayerDataSync ~= nil and handlers.Notify ~= nil)
	handlers.PlayerDataSync(profile({ Items = RICH, Loadouts = LOADOUTS, Selected = 2 }))
	Controller:Start()
	local info = Controller:Inspect()
	check("bound the stub view", info.Bound == true and info.Broken == nil, info.Broken)
	check("OnCategory passed to EquipView.new", type(options) == "table" and type(options.OnCategory) == "function")

	------------------------------------------------------------------ A. join: picks, auto-save, auto-deploy
	local spawned, backed = 0, 0
	local ok = Controller:OpenJoin({ Spawn = function() spawned += 1 end, Back = function() backed += 1 end })
	info = Controller:Inspect()
	check("A open join", ok == true and info.Session ~= nil and info.Session.Mode == "Join", info.Broken)
	check("A Design V3", info.Design == "V3", info.Design)
	check("A NoRandom draft, slots without Random", info.Model.NoRandom == true and next(info.Model.Random) == nil)
	check("A card 2 still holds its Random flags at open", type(info.Model.Card.Random) == "table" and info.Model.Card.Random.Primary == true)
	check("A header Map: / choose", type(last("Open")[3]) == "string", last("Open")[3])
	check("A opens on step 1 = category 1", info.Model.Step == 1 and info.Session.Category == 1, tostring(info.Model.Step) .. "/" .. tostring(info.Session.Category))
	local keys = info.BoundKeys
	check("A binds 1-9, 0 and not S / ButtonY", table.find(keys, "Zero") ~= nil and table.find(keys, "Nine") ~= nil and table.find(keys, "S") == nil and table.find(keys, "ButtonY") == nil, table.concat(keys, ","))
	local tiles = Model.dChoices(view.State, 1)
	check("A primary tiles have no Random", tiles[1].Item ~= "Random" and #tiles == #view.State.All.Primary, #tiles)
	check("A dPick refuses Random", Model.dPick(view.State, 1, "Random").Ok == false)
	-- key 2 = tile 2 of Primary
	local tile2 = tiles[2].Item
	bridge("Key", "Two")
	info = Controller:Inspect()
	local p = last("Picked")
	check("A key Two picks tile 2 of step 1", p ~= nil and p[2] == 1 and p[3] == 2 and info.Model.Loadout.Primary == tile2, tile2)
	check("A auto-save queued (debounced), card updated, its Random gone", info.Sender.Pending == 1 and info.Model.Card.Primary == tile2 and info.Model.Card.Random == nil and info.Model.Edited == false, info.Sender.Pending)
	check("A no deploy while picking", info.Session.DeployIn == nil)
	check("A moved to Utility (2 owned), still Weapons", info.Model.Step == 3 and info.Session.Category == 1, info.Model.Step)
	-- key S does nothing (not bound)
	local before = #fired
	bridge("Key", "S")
	check("A key S is not bound in V3", #fired == before and count("Save") == 0)
	-- key 2 again: RPG (Utility tile 2) -> Abilities
	bridge("Key", "Two")
	info = Controller:Inspect()
	check("A Utility pick -> step 4, category 2", info.Model.Step == 4 and info.Session.Category == 2 and info.Model.Loadout.Utility == Model.dChoices(view.State, 3)[2].Item, info.Model.Loadout.Utility)
	-- a locked tile key (5 does not exist on Special: nothing)
	bridge("Key", "Five")
	check("A key past the last tile does nothing", Controller:Inspect().Model.Step == 4)
	-- key 1 on Special: the last pick -> Ready -> deploy scheduled
	local firedBefore = #fired
	bridge("Key", "One")
	info = Controller:Inspect()
	check("A last pick -> Ready, deploy in ~0.6 s", info.Model.Phase == "Ready" and info.Session.DeployIn ~= nil and math.abs(info.Session.DeployIn - 0.6) < 0.15, info.Session.DeployIn)
	task.wait(0.35)
	check("A not yet deployed at 0.35 s", spawned == 0 and Controller:Inspect().Session.Locked == false)
	task.wait(0.45)
	info = Controller:Inspect()
	check("A deployed by itself (lock Spawn -> Actions.Spawn)", spawned == 1 and (info.Session == nil or info.Session.Locked == true), spawned)
	local sent = {}
	for i = firedBefore + 1, #fired do
		table.insert(sent, fired[i].Name)
	end
	-- with Heartbeat running (Edit has a LocalPlayer here) the debounced save leaves 0.35 s after the pick, before the lock
	local joined = table.concat(sent, ",")
	check("A one save (debounced or flushed) + one equip at the lock", joined == "RequestEquipLoadout,RequestSaveLoadout" or joined == "RequestSaveLoadout,RequestEquipLoadout", joined)
	local equip, save = nil, nil
	for i = firedBefore + 1, #fired do
		if fired[i].Name == "RequestEquipLoadout" then equip = fired[i].Payload end
		if fired[i].Name == "RequestSaveLoadout" then save = fired[i].Payload end
	end
	check("A payloads carry no Random", equip ~= nil and save ~= nil and equip.Random == nil and save.Random == nil)
	check("A save is card 2 with the picks", save ~= nil and save.Index == 2 and save.Primary == tile2 and save.Special == equip.Special, save and save.Index)
	check("A view closed", count("Close") >= 1)
	waitClosed()

	------------------------------------------------------------------ B. cancel by a slot click, then Back
	calls = {}
	spawned, backed = 0, 0
	Controller:OpenJoin({ Spawn = function() spawned += 1 end, Back = function() backed += 1 end })
	info = Controller:Inspect()
	check("B reopened on step 1, nothing waiting", info.Model.Step == 1 and info.Session.DeployIn == nil, info.Model.Step)
	options.OnPick(1)
	options.OnPick(1)
	options.OnPick(2)
	info = Controller:Inspect()
	check("B Ready after 3 picks, deploy waiting", info.Model.Phase == "Ready" and info.Session.DeployIn ~= nil)
	task.wait(0.2)
	options.OnSlot(1)
	info = Controller:Inspect()
	check("B slot click cancels the deploy", info.Session.DeployIn == nil and info.Model.Phase == "Pick" and info.Model.Step == 1 and info.Session.Category == 1)
	task.wait(0.7)
	check("B no deploy after the cancel", spawned == 0 and Controller:Inspect().Session.Locked == false)
	-- a pick from step 1 goes on to Utility (not Ready): no deploy
	options.OnPick(3)
	check("B a pick that does not end Ready schedules nothing", Controller:Inspect().Session.DeployIn == nil)
	options.OnPick(1)
	options.OnPick(2)
	check("B Ready again: deploy waiting again", Controller:Inspect().Session.DeployIn ~= nil)
	local beforeBack = #fired
	bridge("Key", "Backspace")
	task.wait(0.8)
	info = Controller:Inspect()
	check("B Back closes, calls Back, no deploy", backed == 1 and spawned == 0, backed .. "/" .. spawned)
	local backSent = {}
	for i = beforeBack + 1, #fired do
		table.insert(backSent, fired[i].Name)
	end
	check("B Back flushes the pending auto-save, no equip", table.concat(backSent, ",") == "RequestSaveLoadout", table.concat(backSent, ","))
	waitClosed()

	------------------------------------------------------------------ C. Q / E at Ready cancel and switch
	calls = {}
	spawned = 0
	Controller:OpenJoin({ Spawn = function() spawned += 1 end })
	bridge("Key", "One")
	bridge("Key", "One")
	bridge("Key", "Two")
	check("C Ready + deploy waiting", Controller:Inspect().Session.DeployIn ~= nil)
	bridge("Key", "Q")
	info = Controller:Inspect()
	local went = last("Went")
	check("C Q cancels and opens Weapons' first choice (step 1)", info.Session.DeployIn == nil and info.Model.Step == 1 and info.Session.Category == 1 and went ~= nil and went[2] == nil, info.Model.Step)
	bridge("Key", "E")
	info = Controller:Inspect()
	went = last("Went")
	check("C E opens Abilities (step 4) from step 1", info.Model.Step == 4 and info.Session.Category == 2 and went[2] == 1, went and went[2])
	bridge("Key", "ButtonL1")
	check("C pad LB back to Weapons", Controller:Inspect().Session.Category == 1)
	bridge("Key", "ButtonR1")
	check("C pad RB to Abilities", Controller:Inspect().Session.Category == 2)
	local cats = count("Went")
	options.OnCategory(2)
	check("C OnCategory(current) does nothing", count("Went") == cats and Controller:Inspect().Session.Category == 2)
	options.OnCategory(1)
	check("C OnCategory(1) switches", Controller:Inspect().Session.Category == 1 and Controller:Inspect().Model.Step == 1)
	bridge("Category", 2)
	check("C DevBridge Category 2", Controller:Inspect().Session.Category == 2)
	local q0 = #fired
	options.OnQuick(3)
	bridge("Quick", 3)
	check("C no quick loadouts in V3", #fired == q0 and count("Quick") == 0)
	task.wait(0.8)
	check("C nothing deployed", spawned == 0)
	Controller:Close("Dev")
	waitClosed()

	------------------------------------------------------------------ D. a category with no choice (new player)
	calls = {}
	handlers.PlayerDataSync(profile({ Items = NEW_PLAYER, Loadouts = LOADOUTS, Selected = 1 }))
	spawned = 0
	Controller:OpenJoin({ Spawn = function() spawned += 1 end })
	info = Controller:Inspect()
	check("D new player opens on Abilities (step 4)", info.Model.Step == 4 and info.Session.Category == 2, info.Model.Step)
	bridge("Key", "E")
	info = Controller:Inspect()
	local cat = last("Category")
	check("D E -> Weapons without a choice: view:Category, idle", cat ~= nil and cat[2] == 1 and cat[3] == "Ready" and info.Model.Step == 0 and info.Session.Category == 1)
	local picks = count("Picked")
	bridge("Key", "One")
	check("D number key picks nothing while no slot is open", count("Picked") == picks and Controller:Inspect().Model.Phase == "Ready")
	check("D no deploy from a category switch", Controller:Inspect().Session.DeployIn == nil)
	options.OnSlot(1)
	info = Controller:Inspect()
	check("D slot 1 click opens Primary (1 owned + locked)", info.Model.Phase == "Pick" and info.Model.Step == 1 and #Model.dChoices(view.State, 1) >= 2)
	bridge("Key", "Two")
	check("D locked tile key does nothing", count("Picked") == picks and Controller:Inspect().Model.Step == 1)
	bridge("Key", "One")
	info = Controller:Inspect()
	check("D owned tile -> on to Ability (step 4), no deploy", info.Model.Step == 4 and info.Session.DeployIn == nil and info.Session.Category == 2)
	bridge("Key", "Q")
	bridge("Key", "Q")
	info = Controller:Inspect()
	check("D Q twice: Weapons (idle) then Abilities (step 4)", info.Model.Step == 4 and info.Model.Phase == "Pick" and info.Session.Category == 2)
	Controller:Close("Dev")
	waitClosed()

	------------------------------------------------------------------ E. respawn preview: no auto-deploy; the lock cleans Random
	calls = {}
	handlers.PlayerDataSync(profile({ Items = RICH, Loadouts = LOADOUTS, Selected = 2 }))
	bridge("Preview", { Mode = "Respawn" })
	info = Controller:Inspect()
	check("E respawn preview open, card with Random", info.Session ~= nil and info.Session.Mode == "Respawn" and info.Model.Card.Random ~= nil)
	local beforeLock = #fired
	bridge("Lock")
	local lockSent, lockSave = {}, nil
	for i = beforeLock + 1, #fired do
		table.insert(lockSent, fired[i].Name)
		if fired[i].Name == "RequestSaveLoadout" then lockSave = fired[i].Payload end
	end
	check("E lock with no pick sends equip + a save without Random", table.concat(lockSent, ",") == "RequestEquipLoadout,RequestSaveLoadout" and lockSave ~= nil and lockSave.Random == nil and lockSave.Index == 2, table.concat(lockSent, ","))
	waitClosed()
	calls = {}
	bridge("Preview", { Mode = "Respawn" })
	bridge("Key", "One")
	bridge("Key", "One")
	bridge("Key", "One")
	info = Controller:Inspect()
	check("E respawn: picks to Ready schedule nothing", info.Model.Phase == "Ready" and info.Session.DeployIn == nil and info.Session.Locked == false)
	local preLock = #fired
	bridge("Lock")
	local respSent = {}
	for i = preLock + 1, #fired do
		table.insert(respSent, fired[i].Name)
	end
	check("E respawn lock: equip + the pending auto-save only (card already clean)", table.concat(respSent, ",") == "RequestEquipLoadout,RequestSaveLoadout", table.concat(respSent, ","))
	waitClosed()

	------------------------------------------------------------------ G. the view's All-set time moves the deploy
	calls = {}
	handlers.PlayerDataSync(profile({ Items = RICH, Loadouts = LOADOUTS, Selected = 3 }))
	spawned = 0
	Controller:OpenJoin({ Spawn = function() spawned += 1 end })
	view.PickedReturn = os.clock() + 0.5
	bridge("Key", "One")
	bridge("Key", "One")
	view.PickedReturn = os.clock() + 0.5
	bridge("Key", "One")
	info = Controller:Inspect()
	check("G deploy at the view's beat + 0.6", info.Session.DeployIn ~= nil and math.abs(info.Session.DeployIn - 1.1) < 0.15, info.Session.DeployIn)
	EC:SetAttribute("AutoDeployDelay", 0.2)
	options.OnSlot(4)
	view.PickedReturn = nil
	bridge("Key", "Two")
	info = Controller:Inspect()
	check("G AutoDeployDelay attribute", info.Session.DeployIn ~= nil and math.abs(info.Session.DeployIn - 0.2) < 0.1, info.Session.DeployIn)
	EC:SetAttribute("AutoDeployDelay", nil)
	task.wait(0.4)
	check("G deployed", spawned == 1, spawned)
	waitClosed()

	------------------------------------------------------------------ F. V2 regression: quick loadouts, S, Random tile, no auto-deploy
	Controller:Stop()
	DESIGN = "V2"
	calls = {}
	Controller:Init()
	handlers.PlayerDataSync(profile({ Items = RICH, Loadouts = LOADOUTS, Selected = 2 }))
	Controller:Start()
	spawned = 0
	Controller:OpenJoin({ Spawn = function() spawned += 1 end })
	info = Controller:Inspect()
	check("F V2 bound, Random kept (no NoRandom)", info.Design == "V2" and info.Model.NoRandom == false and info.Model.Random.Primary == true)
	check("F V2 keys: S / ButtonY bound, 5-9 / 0 not", table.find(info.BoundKeys, "S") ~= nil and table.find(info.BoundKeys, "Five") == nil, table.concat(info.BoundKeys, ","))
	check("F V2 Random tile first", Model.dChoices(view.State, 1)[1].Item == "Random")
	local f0 = #fired
	bridge("Key", "Three")
	check("F V2 key Three = quick loadout 3 (RequestSelectLoadout)", fired[f0 + 1] ~= nil and fired[f0 + 1].Name == "RequestSelectLoadout" and fired[f0 + 1].Payload.Index == 3)
	options.OnSlot(1)
	options.OnPick(3)
	info = Controller:Inspect()
	check("F V2 pick: EDITED, no auto-save", info.Model.Edited == true and info.Sender.Pending == 0)
	bridge("Key", "S")
	check("F V2 key S saves", count("Save") == 1)
	options.OnSlot(4)
	options.OnPick(1)
	check("F V2 Ready: no deploy", Controller:Inspect().Model.Phase == "Ready" and Controller:Inspect().Session.DeployIn == nil)
	task.wait(0.7)
	check("F V2 nothing deployed", spawned == 0)
	Controller:Close("Dev")
	waitClosed()
end

local ok, err = pcall(run)
if not ok then
	check("run", false, err)
end
-- cleanup
pcall(function() Controller:Stop() end)
EC:SetAttribute("AutoDeployDelay", nil)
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
fakeGui:Destroy()
table.insert(lines, 1, string.format("SMOKE (%s): %d passed, %d failed", if FROM_SERVER then "served" else "live", passed, failed))
return table.concat(lines, "\n")

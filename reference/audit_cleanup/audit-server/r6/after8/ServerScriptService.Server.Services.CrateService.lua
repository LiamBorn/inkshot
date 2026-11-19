--!strict
--[[
	CrateService — skin crates on the server (skin crates build, helper B, 2026-10-12; reference/skin_crates/build/
	CONTRACT.md §0, §3, §4; PLAN.md §6.1). Crates open only in the lobby and every lobby player watches the show. Admin
	commands give (`crate`) and open (`opencrate`) them, and players open their own from the Inventory (RequestOpenCrate,
	since 2026-10-13, below) (audit 2026-11-13, round 5: server_meta#55): this said "no player request".

	Public API (CONTRACT §4):
	  :Give(player, crateId, count) -> (ok, newCount | err, added?)   adds to profile.Crates (clamped to MaxOwned), saves
	  :Count(player, crateId) -> number
	  :Open(player, crateId, count) -> (ok, data | err)   yields (the save); data = the CrateShow Data (§3)
	  :Rig(player, tier, count) -> (ok, err?)              session only, the player's own next rolls (admin craterig)
	Additive: :GetRig(player), :IsBusy(player), :State(), :GetCore() (specs).

	The rules live in CrateService/CrateCore (validation order, the one atomic save through
	InventoryService:GrantCopiesAsync, duplicates, the broadcast, late join), the rolls in CrateService/CrateRoll and
	the landing spots in CrateService/CratePlacement. This module wires them to the game:
	  * Notify: Net.Server.FireAll("Notify", { Kind = "CrateShow", Text = "", Data }) per opening, plus "CrateFeed" for
	    Legendary and up; late joiners get Net.Server.Fire("Notify", player, CrateShow) (CrateCore.Replay).
	  * Place: "Plate" while Workspace.<LobbyPlateConfig.FolderName>.<WalkersName>.<UserId> exists: Origin = that
	    walker's feet on the floor, Yaw = its facing, slots raycast onto the plate (walkers excluded) and pulled toward
	    the opener off ledges / stairs / pillars / the edge. Else "Pedestal" (no Origin, no Pos: each client uses its
	    own Workspace.InkLobbyStage.PedestalTop and plays it only for the opener).
	  * Late join: Player attribute Deployed turning false (client ready) or CharacterService.ClientReady in the lobby.
	  * Lobby only: Keys.PlayerAttributes.Deployed ~= true.
	Studio only: a DevBridge BindableFunction child: "State", "Give" { UserId?, CrateId, Count }, "Open" { UserId?,
	CrateId, Count, Lead? }, "Rig" { UserId?, Tier, Count }, "FakeShow" { UserId?, CrateId, Count, Rarities?, NoFeed? }
	(a CrateShow with no data change), (Inventory build) "Request" { UserId?, CrateId, Count } (a RequestOpenCrate:
	MenuLead + Notify CrateResult). UserId defaults to the first player.
	(InkShot Inventory build, helper S, 2026-10-13; reference/inventory/build/CONTRACT.md "Crates") players open their
	crates from the Inventory: RequestOpenCrate { CrateId, Count } (RequestSchemas validator; burst 2, 0.67/s) ->
	CrateCore:HandleOpenRequest = :Open(player, crateId, count, { Lead = CrateConfig.MenuLead }) and Notify
	{ Kind = "CrateResult", Text, Data = { Ok, Reason?, CrateId, Count, SessionId?, StartAt?, End?, Balance? } } to the opener
	(audit 2026-11-14, round 6: client_ui_meta#32) Balance: the opener's coins after a successful open (duplicate refunds included).
	(Reason Unknown | NotInLobby | BadCount | NotEnough | Busy | Error; StartAt / End in server time, End = the show's
	end). The handler is registered only while Networking/Remotes declares RequestOpenCrate (looked up at Init).
	:Open takes an optional 4th argument { Lead } and returns a 3rd value, the reason code, on a refusal.
	Owner: skin crates build, helper B, 2026-10-12.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService") -- (audit 2026-11-12, D5)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LobbyPlateConfig = require(ReplicatedStorage.Shared.Config.LobbyPlateConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) -- (audit 2026-11-12, D5) the crates sold for gems

local CharacterService = require(script.Parent.CharacterService)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local SecurityService = require(script.Parent.SecurityService)

local CrateCore = require(script.CrateCore)
local CratePlacement = require(script.CratePlacement)

local log = Log.new("CrateService")

local DEPLOYED = Keys.PlayerAttributes.Deployed
-- (Inventory build) the player's crate request, and its shape while RequestSchemas has no validator of its own for it
local OPEN_REQUEST = "RequestOpenCrate"
local OPEN_FALLBACK_VALIDATOR = Schema.table({
	CrateId = Schema.string({ minLength = 1, maxLength = 64 }),
	Count = Schema.number({ min = 1, max = CrateConfig.MaxOpen, integer = true }),
})
local PLATE = LobbyPlateConfig
local FEET_DROP = PLATE.Walker.RootSize.Y / 2 + PLATE.Walker.HipHeight

local CrateService = {
	Name = "CrateService",
	-- CharacterService: ClientReady (late join). DataService / InventoryService: the profile and the atomic grant.
	-- SecurityService (Inventory build): an unknown crate id in a RequestOpenCrate is reported.
	Dependencies = { "DataService", "InventoryService", "CharacterService", "SecurityService" },
}

local core: CrateCore.CrateCore? = nil
local connections: { any } = {}
local playerConnections: { [Player]: RBXScriptConnection } = {}

local function isDeployed(player: any): boolean
	return typeof(player) == "Instance" and player:GetAttribute(DEPLOYED) == true
end

-- The opener's walker root on the lobby plate, or nil (plate off / not built / no walker).
local function walkerRoot(player: Player): (BasePart?, Instance?)
	if not PLATE.Enabled then
		return nil, nil
	end
	local plate = Workspace:FindFirstChild(PLATE.FolderName)
	local walkers = if plate ~= nil then plate:FindFirstChild(PLATE.WalkersName) else nil
	local walker = if walkers ~= nil then walkers:FindFirstChild(tostring(player.UserId)) else nil
	if walker == nil or not walker:IsA("Model") then
		return nil, plate
	end
	local root = walker.PrimaryPart or walker:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil, plate
end

-- (Koi Crate, helper KA, 2026-10-12) crateId: the crate's own layout and spacing (CrateMath.layout / footprint).
local function place(player: any, count: number, crateId: string?): CrateCore.Placement
	local root, plate = walkerRoot(player)
	if root == nil or plate == nil then
		return { Place = "Pedestal", Yaw = 0 }
	end
	local world = CratePlacement.plateWorld(plate, {
		WalkersName = PLATE.WalkersName,
		Center = PLATE.Origin,
		Radius = PLATE.Radius,
	})
	local origin = CratePlacement.feet(root.Position, world, FEET_DROP)
	local yaw = CratePlacement.yawOf(root.CFrame.LookVector)
	local positions = CratePlacement.place(origin, yaw, count, world, crateId)
	return { Place = "Plate", Origin = origin, Yaw = yaw, Positions = positions }
end

local function fireAll(payload: any)
	Net.Server.FireAll("Notify", payload)
end

local function fire(player: any, payload: any)
	if typeof(player) == "Instance" and player.Parent ~= nil then
		Net.Server.Fire("Notify", player, payload)
	end
end

------------------------------------------------------------------------------------------------
-- DevBridge (Studio only)
------------------------------------------------------------------------------------------------

local function devPlayer(opts: { [string]: any }): Player?
	if type(opts.UserId) == "number" then
		return Players:GetPlayerByUserId(opts.UserId)
	end
	return Players:GetPlayers()[1]
end

local function devCommand(command: string, options: any): any
	local current = core
	if current == nil then
		return { Ok = false, Reason = "NotReady" }
	end
	local opts: { [string]: any } = if type(options) == "table" then options else {}
	if command == "State" then
		local state = current:State()
		local counts = {}
		for _, player in Players:GetPlayers() do
			local mine = {}
			for _, crate in CrateConfig.List do
				mine[crate.Id] = current:Count(player, crate.Id)
			end
			counts[tostring(player.UserId)] = mine
		end
		state.Counts = counts
		return state
	elseif command == "FakeShow" then
		local player = if opts.UserId == 0 then nil else devPlayer(opts)
		local ok, result = current:FakeShow(player, opts.CrateId, opts.Count or 1, opts.Rarities, { NoFeed = opts.NoFeed == true })
		return { Ok = ok, Data = if ok then result else nil, Reason = if ok then nil else result }
	end
	local player = devPlayer(opts)
	if player == nil then
		return { Ok = false, Reason = "NoPlayer" }
	end
	if command == "Give" then
		local ok, result, added = current:Give(player, opts.CrateId, opts.Count or 1)
		return { Ok = ok, Count = if ok then result else nil, Added = added, Reason = if ok then nil else result }
	elseif command == "Open" then
		local ok, result, code = current:Open(player, opts.CrateId, opts.Count or 1, { Lead = opts.Lead })
		return { Ok = ok, Data = if ok then result else nil, Reason = if ok then nil else result, Code = code }
	elseif command == "Request" then
		-- (Inventory build) exactly what a RequestOpenCrate does (MenuLead, Notify CrateResult to the player)
		return current:HandleOpenRequest(player, { CrateId = opts.CrateId, Count = opts.Count or 1 })
	elseif command == "Rig" then
		local ok, why = current:Rig(player, opts.Tier, opts.Count or 1)
		return { Ok = ok, Reason = why, Rig = current:GetRig(player) }
	end
	error("CrateService DevBridge: unknown command " .. tostring(command), 2)
end

local function createDevBridge()
	local old = script:FindFirstChild(Keys.Instances.DevBridge)
	if old ~= nil then
		old:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.Archivable = false
	bridge.OnInvoke = devCommand
	bridge.Parent = script
	table.insert(connections, bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

-- (audit 2026-11-12, D5 / server_meta#6) the crate types sold for gems (paid random items) and, per player, whether
-- PolicyService restricts paid random items (fetched once per session; absent = not known = restricted, fail closed)
local PAID_CRATES: { [string]: boolean } = {}
for _, offerId in ShopCatalog.OfferOrder do
	local offer = ShopCatalog.offer(offerId)
	if offer ~= nil and offer.Random == true and type(offer.CrateId) == "string" then
		PAID_CRATES[offer.CrateId] = true
	end
end
local paidRandomRestricted: { [Player]: boolean } = {}

local function fetchPolicy(player: Player)
	task.spawn(function()
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if ok and type(info) == "table" and player.Parent ~= nil then
			paidRandomRestricted[player] = info.ArePaidRandomItemsRestricted ~= false
		elseif not ok then
			log:Warn("PolicyService failed for %s: paid crates stay closed this session (%s)", player.Name, tostring(info))
		end
	end)
end

local function watch(player: Player)
	if paidRandomRestricted[player] == nil then
		fetchPolicy(player) -- (audit 2026-11-12, D5)
	end
	local current = core
	if current == nil or playerConnections[player] ~= nil then
		return
	end
	playerConnections[player] = player:GetAttributeChangedSignal(DEPLOYED):Connect(function()
		current:OnDeployed(player)
	end)
end

local function unwatch(player: Player)
	paidRandomRestricted[player] = nil -- (audit 2026-11-12, D5)
	local connection = playerConnections[player]
	if connection ~= nil then
		connection:Disconnect()
		playerConnections[player] = nil
	end
	local current = core
	if current ~= nil then
		current:Forget(player)
	end
end

function CrateService:Init()
	core = CrateCore.new({
		Data = {
			GetData = function(player: any): any
				return DataService:GetProfileData(player)
			end,
			Update = function(player: any, mutator: (profile: any) -> ()): (boolean, string?)
				return DataService:Update(player, mutator)
			end,
			RequestSave = function(player: any)
				DataService:RequestSave(player)
			end,
		},
		Inventory = {
			Owns = function(player: any, id: string): boolean
				return InventoryService:Owns(player, id)
			end,
			GrantCopiesAsync = function(player: any, grants: { any }, apply: (profile: any) -> boolean): (boolean, string?, any)
				return InventoryService:GrantCopiesAsync(player, grants, apply)
			end,
		},
		FireAll = fireAll,
		Fire = fire,
		QueueMax = CrateConfig.QueueMax, -- (Lobby Minimal C11) a new opening queues behind a running plate show
		Now = function(): number
			return Workspace:GetServerTimeNow()
		end,
		Clock = os.time,
		NewRandom = function(): Random
			return Random.new()
		end,
		NewId = function(): string
			return HttpService:GenerateGUID(false)
		end,
		Place = place,
		IsDeployed = isDeployed,
		Players = function(): { any }
			return Players:GetPlayers()
		end,
		CurrencyMax = ProgressionConfig.CurrencyMax,
		Log = log,
		Report = function(player: any, category: string, severity: any, detail: string?)
			SecurityService:ReportViolation(player, category, severity, detail)
		end,
		-- (audit 2026-11-12, D5 / server_meta#6) a crate type sold for gems opens only where paid random items are allowed
		PaidRandomRestricted = function(player: any, crateId: string): boolean
			if not PAID_CRATES[crateId] then
				return false
			end
			return paidRandomRestricted[player] ~= false
		end,
	})
	-- (Inventory build) OPEN ×N from the Inventory; the opening yields (the save), so never inside Net's dispatch
	local current = core :: CrateCore.CrateCore
	if (Remotes :: any)[OPEN_REQUEST] ~= nil then
		Net.Server.SetValidator(OPEN_REQUEST, (RequestSchemas.Validators :: any)[OPEN_REQUEST] or OPEN_FALLBACK_VALIDATOR)
		table.insert(
			connections,
			Net.Server.On(OPEN_REQUEST, function(player: Player, payload: any)
				task.spawn(function()
					current:HandleOpenRequest(player, payload)
				end)
			end)
		)
	else
		log:Info("%s is not declared in Networking/Remotes yet: crates open only through admin commands", OPEN_REQUEST)
	end
	if RunService:IsStudio() then
		createDevBridge()
	end
end

function CrateService:Start()
	local current = core :: CrateCore.CrateCore
	table.insert(connections, PlayerUtil.onPlayerAdded(watch))
	table.insert(connections, PlayerUtil.onPlayerRemoving(unwatch))
	local ready = (CharacterService :: any).ClientReady
	if type(ready) == "table" and type(ready.Connect) == "function" then
		table.insert(
			connections,
			ready:Connect(function(combatant: any)
				local player = if type(combatant) == "table" then combatant.Player else nil
				if typeof(player) == "Instance" and player:IsA("Player") then
					current:OnReady(player)
				end
			end)
		)
	else
		-- no ready signal: treat every player as ready when they join
		table.insert(connections, PlayerUtil.onPlayerAdded(function(player: Player)
			current:OnReady(player)
		end))
	end
end

function CrateService:Stop()
	for _, connection in connections do
		if typeof(connection) == "Instance" then
			connection:Destroy()
		else
			connection:Disconnect()
		end
	end
	table.clear(connections)
	for player in playerConnections do
		unwatch(player)
	end
end

------------------------------------------------------------------------------------------------
-- Public API (CONTRACT §4)
------------------------------------------------------------------------------------------------

function CrateService:Give(player: Player, crateId: string, count: number): (boolean, any, number?)
	local current = core
	if current == nil then
		return false, "Crates aren't ready yet"
	end
	return current:Give(player, crateId, count)
end

function CrateService:Count(player: Player, crateId: string): number
	local current = core
	return if current ~= nil then current:Count(player, crateId) else 0
end

-- (Inventory build) options.Lead: seconds from now to StartAt (default CrateConfig.Timing.StartDelay); a refusal also
-- returns its reason code (CrateCore.Reasons).
function CrateService:Open(player: Player, crateId: string, count: number, options: CrateCore.OpenOptions?): (boolean, any, string?)
	local current = core
	if current == nil then
		return false, "Crates aren't ready yet", "Error"
	end
	return current:Open(player, crateId, count, options)
end

function CrateService:Rig(player: Player, tier: string, count: number): (boolean, string?)
	if not RunService:IsStudio() then -- (audit 2026-11-12, D3 / server_meta#10) a live server never rigs a roll
		return false, "Crate rigging is Studio only"
	end
	local current = core
	if current == nil then
		return false, "Crates aren't ready yet"
	end
	return current:Rig(player, tier, count)
end

function CrateService:GetRig(player: Player): { Tier: string, Left: number }?
	local current = core
	return if current ~= nil then current:GetRig(player) else nil
end

function CrateService:IsBusy(player: Player): boolean
	local current = core
	return current ~= nil and current:IsBusy(player)
end

function CrateService:State(): { [string]: any }
	local current = core
	return if current ~= nil then current:State() else {}
end

function CrateService:GetCore(): CrateCore.CrateCore?
	return core
end

return CrateService

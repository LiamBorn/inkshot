--!strict
--[[
	TitleService — the titles on the server (titles build, helper A, 2026-10-12; reference/titles/build/CONTRACT.md §2,
	§6; reference/titles/PLAN.md §4.1, §5). The only writer of the TitleId attributes: Keys.PlayerAttributes.TitleId
	(from the profile's EquippedTitle, for the lobby) and Keys.CombatantAttributes.TitleId on the player's
	ReplicatedStorage.Combatants records (when a record appears and whenever the title changes). Bot records are set
	only by :SetBotTitle (the admin test, for that round: records are never reused). No remotes: clients read the
	attributes (TitleController), and only the admin `title` command changes titles for now (the shop comes later).

	Public API (CONTRACT.md §2):
	  Developers: { number }                        UserIds that own the Developer title (D5)
	  Changed: Signal<(Player, string)>             a player's worn title changed ("" = none)
	  :GetTitle(player) -> string                    the worn title, "" = none
	  :Equip(player, id) -> (ok, why?)               "" = take it off; must own it; Developer only for developers
	  :Grant(player, id, source) -> (ok, why?)       adds the title cosmetic (InventoryService:GrantItem), saves
	  :GiveAndEquip(player, id, source) -> (ok, why?, granted)   grant when missing, then wear it
	  :SetBotTitle(combatantId, id?) -> (ok, why?)   a bot record's title for this round (nil / "" clears)
	  :IsDeveloper(player) -> boolean
	Additive: :Owns(player, id) -> boolean (a title in OwnedCosmetics), :Refresh(player) -> string (re-reads the
	  profile, applies the developer rules and republishes, e.g. after an outside profile write), :GetCore() (specs).
	Reasons: NotLoaded | UnknownTitle | DevelopersOnly | NotOwned | NoRecord | NotABot | a DataService:Update reason.

	Developers (D5): on profile load a developer owns Developer and wears it while nothing else is worn (they can
	switch); anyone else loses it. The rules live in TitleService/TitleCore.
	(2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/CONTRACT.md §4.6) The first
	remote: RequestEquipTitle { TitleId } (the Inventory's EQUIP; "" takes the worn title off), validated by
	RequestSchemas.Validators.RequestEquipTitle and handled from Start: :HandleEquipRequest(player, payload) ->
	TitleCore:EquipRequest (= :Equip: must own it, Developer only for developers), answered on Notify "EquipTitleResult"
	{ TitleId, Ok, Reason? } with the line to show as its Text (TitleService.Notify, Net by default); a refusal re-sends
	the profile view. A success saves EquippedTitle (the PlayerDataSync follows) and republishes the TitleId attributes,
	as the admin `title` command does.
	Owner: titles build, helper A, 2026-10-12.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net) -- (2026-11-11, pages build) RequestEquipTitle
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas) -- (pages build)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)

local TitleCore = require(script.TitleCore)

local log = Log.new("TitleService")

local TitleService = {
	Name = "TitleService",
	-- CharacterService creates ReplicatedStorage.Combatants in its Init.
	Dependencies = { "DataService", "InventoryService", "CharacterService" },
	-- (D5) Developers own the Developer title; it is worn on load while nothing else is.
	Developers = { 2353469988, 68666864 },
	-- A player's worn title changed (the new id, "" = none).
	Changed = Signal.new() :: Signal.Signal<Player, string>,
}

-- (2026-11-11, FinalInventory pages build, inv2-data) RequestEquipTitle's answer: Notify Kind, and how it is sent (specs
-- replace Notify; a player who already left is skipped)
TitleService.EquipNotify = "EquipTitleResult"
function TitleService.Notify(player: Player, payload: { [string]: any })
	if (player :: any).Parent == nil then
		return
	end
	local ok, err = pcall(Net.Server.Fire, "Notify", player, payload)
	if not ok then
		log:Warn("Notify %s to %s failed: %s", tostring(payload.Kind), tostring(player.Name), tostring(err))
	end
end

local core: TitleCore.Core? = nil
local connections: { any } = {}
local recordsFolder: Instance? = nil

local function records(): Instance?
	local folder = recordsFolder
	if folder ~= nil and folder.Parent ~= nil then
		return folder
	end
	return ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
end

local function isDeveloper(userId: number): boolean
	return table.find(TitleService.Developers, userId) ~= nil
end

-- Watches the records folder: every record that appears gets its player's title.
local function watchRecords(folder: Instance)
	if recordsFolder == folder then
		return
	end
	recordsFolder = folder
	local current = core :: TitleCore.Core
	table.insert(
		connections,
		folder.ChildAdded:Connect(function(record: Instance)
			current:OnRecord(record)
		end)
	)
	for _, record in folder:GetChildren() do
		current:OnRecord(record)
	end
end

function TitleService:Init()
	local current = TitleCore.new({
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
		Grant = function(player: any, id: string, source: string): (boolean, string?)
			return InventoryService:GrantItem(player, id, source)
		end,
		IsDeveloper = isDeveloper,
		Records = records,
		OnChanged = function(player: any, id: string)
			TitleService.Changed:Fire(player, id)
		end,
		Log = log,
	})
	core = current
	table.insert(
		connections,
		DataService.ProfileLoaded:Connect(function(player: Player)
			current:Load(player)
		end)
	)
	table.insert(
		connections,
		PlayerUtil.onPlayerRemoving(function(player: Player)
			current:Forget(player)
		end)
	)
end

function TitleService:Start()
	local current = core :: TitleCore.Core
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if folder ~= nil then
		watchRecords(folder)
	else
		table.insert(
			connections,
			ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
				if child.Name == Keys.Instances.CombatantsFolder and child:IsA("Folder") then
					watchRecords(child)
				end
			end)
		)
	end
	-- Profiles that loaded before this service listened.
	for _, player in Players:GetPlayers() do
		if DataService:IsLoaded(player) and not current:IsPublished(player) then
			current:Load(player)
		end
	end
	-- (2026-11-11, FinalInventory pages build, inv2-data) the Inventory's EQUIP on a title (never yields)
	Net.Server.SetValidator("RequestEquipTitle", RequestSchemas.Validators.RequestEquipTitle)
	table.insert(
		connections,
		Net.Server.On("RequestEquipTitle", function(player: Player, payload: any)
			TitleService:HandleEquipRequest(player, payload)
		end)
	)
end

function TitleService:Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	recordsFolder = nil
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function TitleService:GetTitle(player: Player): string
	local current = core
	return if current ~= nil then current:Get(player) else ""
end

function TitleService:Equip(player: Player, id: string): (boolean, string?)
	local current = core
	if current == nil then
		return false, "NotLoaded"
	end
	return current:Equip(player, id)
end

function TitleService:Grant(player: Player, id: string, source: string): (boolean, string?)
	local current = core
	if current == nil then
		return false, "NotLoaded"
	end
	return current:Grant(player, id, source)
end

function TitleService:GiveAndEquip(player: Player, id: string, source: string): (boolean, string?, boolean)
	local current = core
	if current == nil then
		return false, "NotLoaded", false
	end
	return current:GiveAndEquip(player, id, source)
end

function TitleService:SetBotTitle(combatantId: number, id: string?): (boolean, string?)
	local current = core
	if current == nil then
		return false, "NoRecord"
	end
	return current:SetBotTitle(combatantId, id)
end

function TitleService:IsDeveloper(player: Player): boolean
	local userId = if typeof(player) == "Instance" or type(player) == "table" then (player :: any).UserId else nil
	return type(userId) == "number" and isDeveloper(userId)
end

function TitleService:Owns(player: Player, id: string): boolean
	local current = core
	return current ~= nil and current:Owns(player, id)
end

function TitleService:Refresh(player: Player): string
	local current = core
	return if current ~= nil then current:Load(player) else ""
end

function TitleService:GetCore(): TitleCore.Core?
	return core
end

-- (2026-11-11, FinalInventory pages build, inv2-data; CONTRACT §4.6) RequestEquipTitle's rules over its parts (specs pass
-- fakes, never this module's core): current:EquipRequest (NotLoaded without a core), then notify(player, Notify
-- EquipTitleResult { TitleId, Ok, Reason? } + Text = the line to show) and, on a refusal, resync(player) so the client's
-- optimistic EQUIPPED rolls back to the profile's truth. Never yields.
function TitleService.handleEquip(
	current: TitleCore.Core?,
	player: Player,
	payload: any,
	notify: (Player, { [string]: any }) -> (),
	resync: (Player) -> ()
): (boolean, string?)
	local ok: boolean, why: string?, data: { [string]: any }
	if current ~= nil then
		ok, why, data = current:EquipRequest(player, payload)
	else
		local id = if type(payload) == "table" and type(payload.TitleId) == "string" then payload.TitleId else nil
		ok, why, data = false, "NotLoaded", { TitleId = id, Ok = false, Reason = "NotLoaded" }
	end
	if not ok then
		resync(player)
	end
	notify(player, { Kind = TitleService.EquipNotify, Text = TitleCore.equipText(why), Data = data })
	return ok, why
end

-- RequestEquipTitle { TitleId } (Net validated the shape; registered in Start).
function TitleService:HandleEquipRequest(player: Player, payload: any): (boolean, string?)
	return TitleService.handleEquip(core, player, payload, TitleService.Notify, function(target: Player)
		DataService:RequestSync(target)
	end)
end

return TitleService

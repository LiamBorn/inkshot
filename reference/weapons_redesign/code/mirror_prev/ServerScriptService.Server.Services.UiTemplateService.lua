--!strict
--[[
	UiTemplateService — moves the designer's screens out of StarterGui at server boot (wave H,
	Documentation/WAVE_H.md §4.7). RUNTIME ONLY: the place file keeps StarterGui.UI as authored.

	Why: StarterGui.UI (Folder, 12 ScreenGuis authored in Studio, never synced) would be copied into every
	player's PlayerGui on every character spawn (players load through LoadCharacterWithHumanoidDescription,
	which re-copies StarterGui), and each copy would run its `Scaler` LocalScripts (and JudgingScreen's
	BigTextBinder). In Init — before any player has a character — the folder is moved to
	ReplicatedStorage.UITemplates (Keys.Instances) with every runnable script (Script / LocalScript)
	removed, so no copy is ever made and no script of it can ever run. ModuleScripts stay (the legacy
	JudgeScreen widget requires JudgingScreen.BigText from its clone). The client controller UiScreens
	clones each screen once from there; the legacy DeathScreen / JudgeScreen widgets read their templates
	there too.

	Why a service and not the Bootstrap: the Bootstrap holds no game logic (its header). Init runs in the
	same synchronous boot as Net.Server.Init, before any player is handled.

	API: UiTemplateService.Relocate(sourceParent, destinationParent) -> RelocateReport (pure, also used by
	specs with detached folders), UiTemplateService.RemoveCopies(playerGui) -> number,
	UiTemplateService:GetReport() -> RelocateReport?.
	Owner: Chat 30.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local INSTANCES = Keys.Instances

export type RelocateReport = {
	Folder: Instance?, -- the templates folder after the call (nil: there is nothing to relocate)
	Moved: boolean, -- this call moved StarterGui.UI
	Screens: number, -- ScreenGui children of Folder
	ScriptsRemoved: number, -- Scripts / LocalScripts removed by this call
}

local log = Log.new("UiTemplateService")

local UiTemplateService = {
	Name = "UiTemplateService",
	Dependencies = {},
}

local report: RelocateReport? = nil

local function countScreens(folder: Instance?): number
	if folder == nil then
		return 0
	end
	local count = 0
	for _, child in folder:GetChildren() do
		if child:IsA("ScreenGui") then
			count += 1
		end
	end
	return count
end

-- Destroys every runnable script (Script / LocalScript, any RunContext) below `root`.
local function removeRunnable(root: Instance): number
	local doomed: { Instance } = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BaseScript") then
			table.insert(doomed, descendant)
		end
	end
	for _, item in doomed do
		item:Destroy()
	end
	return #doomed
end

--[[
	Moves `sourceParent.UI` to `destinationParent.UITemplates` after removing its runnable scripts. An
	existing UITemplates folder is replaced (a second boot in the same DataModel); without a source it
	only reports what is there.
]]
function UiTemplateService.Relocate(sourceParent: Instance, destinationParent: Instance): RelocateReport
	if typeof(sourceParent) ~= "Instance" or typeof(destinationParent) ~= "Instance" then
		error("UiTemplateService.Relocate: sourceParent and destinationParent must be Instances", 2)
	end
	local existing = destinationParent:FindFirstChild(INSTANCES.UiTemplates)
	local source = sourceParent:FindFirstChild(INSTANCES.StarterUi)
	if source == nil then
		return { Folder = existing, Moved = false, Screens = countScreens(existing), ScriptsRemoved = 0 }
	end
	local removed = removeRunnable(source)
	if existing ~= nil and existing ~= source then
		existing:Destroy()
	end
	source.Parent = destinationParent
	source.Name = INSTANCES.UiTemplates
	return { Folder = source, Moved = true, Screens = countScreens(source), ScriptsRemoved = removed }
end

-- Destroys StarterGui copies of the folder in a PlayerGui (a character spawned before the boot moved it).
function UiTemplateService.RemoveCopies(playerGui: Instance): number
	local removed = 0
	for _, child in playerGui:GetChildren() do
		if child.Name == INSTANCES.StarterUi and child:IsA("Folder") then
			child:Destroy()
			removed += 1
		end
	end
	return removed
end

function UiTemplateService:GetReport(): RelocateReport?
	return report
end

function UiTemplateService:Init()
	local result = UiTemplateService.Relocate(StarterGui, ReplicatedStorage)
	report = result
	if result.Moved then
		log:Info(
			"moved StarterGui.%s to ReplicatedStorage.%s (%d screens, %d scripts removed)",
			INSTANCES.StarterUi,
			INSTANCES.UiTemplates,
			result.Screens,
			result.ScriptsRemoved
		)
	elseif result.Folder == nil then
		log:Warn("no StarterGui.%s: the designer screens are unavailable", INSTANCES.StarterUi)
	end
end

function UiTemplateService:Start()
	-- Players whose character loaded before the boot (never in a normal server) lose the stale copy.
	for _, player in Players:GetPlayers() do
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		if playerGui ~= nil then
			UiTemplateService.RemoveCopies(playerGui)
		end
	end
end

return UiTemplateService

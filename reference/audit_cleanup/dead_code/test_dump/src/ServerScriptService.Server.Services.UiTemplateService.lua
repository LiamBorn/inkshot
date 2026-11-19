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

	API: UiTemplateService.Relocate(sourceParent, destinationParent, draftsParent?) -> RelocateReport (pure, also
	used by specs with detached folders), UiTemplateService.RemoveCopies(playerGui) -> number,
	UiTemplateService:GetReport() -> RelocateReport?.
	(2026-11-06, live audit #4: reference/live_audit_2026-11-06/fixes/ui_join) The parked designer copies,
	StarterGui.UI.Drafts (~15,400 instances, 68 % of the UI), no longer go to ReplicatedStorage with the rest: Init
	parks them in ServerStorage.UITemplateDrafts (DraftsHome), so clients stop downloading them on every join and
	teleport. Nothing reads Drafts at run time (the Studio DevBridge "Mount"s fall back to the live screen); Edit-mode
	specs, swaps and rollbacks still read StarterGui.UI.Drafts, which the place file keeps.
	Owner: Chat 30.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local INSTANCES = Keys.Instances

export type RelocateReport = {
	Folder: Instance?, -- the templates folder after the call (nil: there is nothing to relocate)
	Moved: boolean, -- this call moved StarterGui.UI
	Screens: number, -- ScreenGui children of Folder
	ScriptsRemoved: number, -- Scripts / LocalScripts removed by this call
	-- (2026-11-06) the parked copies: draftsParent's DraftsHome folder after the call (nil: none, or no draftsParent),
	-- and how many instances this call moved there (the folder and its descendants; 0: nothing moved)
	Drafts: Instance?,
	DraftsMoved: number,
}

local log = Log.new("UiTemplateService")

local UiTemplateService = {
	Name = "UiTemplateService",
	Dependencies = {},
	DraftsName = "Drafts", -- (2026-11-06) StarterGui.UI.Drafts: the parked designer copies (never read at run time)
	DraftsHome = "UITemplateDrafts", -- (2026-11-06) where Init parks them: ServerStorage.UITemplateDrafts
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

-- (2026-11-06) Moves `source.Drafts` to `draftsParent` as DraftsHome (replacing `parked`, an older one). Returns the
-- parked folder and how many instances moved (0 without Drafts or draftsParent: Drafts then stays where it is).
local function parkDrafts(source: Instance, draftsParent: Instance?, parked: Instance?): (Instance?, number)
	local drafts = source:FindFirstChild(UiTemplateService.DraftsName)
	if drafts == nil or draftsParent == nil then
		return parked, 0
	end
	local moved = #drafts:GetDescendants() + 1
	if parked ~= nil and parked ~= drafts then
		parked:Destroy()
	end
	drafts.Parent = draftsParent
	drafts.Name = UiTemplateService.DraftsHome
	return drafts, moved
end

--[[
	Moves `sourceParent.UI` to `destinationParent.UITemplates` after removing its runnable scripts. An
	existing UITemplates folder is replaced (a second boot in the same DataModel); without a source it
	only reports what is there.
	(2026-11-06, live audit #4) With `draftsParent`, the source's Drafts folder (the parked designer copies) goes to
	`draftsParent.UITemplateDrafts` instead (an existing one is replaced), so it never replicates; without it, Drafts
	stays in the folder as before.
]]
function UiTemplateService.Relocate(sourceParent: Instance, destinationParent: Instance, draftsParent: Instance?): RelocateReport
	if typeof(sourceParent) ~= "Instance" or typeof(destinationParent) ~= "Instance" then
		error("UiTemplateService.Relocate: sourceParent and destinationParent must be Instances", 2)
	end
	if draftsParent ~= nil and typeof(draftsParent) ~= "Instance" then
		error("UiTemplateService.Relocate: draftsParent must be an Instance or nil", 2)
	end
	local existing = destinationParent:FindFirstChild(INSTANCES.UiTemplates)
	local parked = if draftsParent ~= nil then draftsParent:FindFirstChild(UiTemplateService.DraftsHome) else nil
	local source = sourceParent:FindFirstChild(INSTANCES.StarterUi)
	if source == nil then
		return {
			Folder = existing,
			Moved = false,
			Screens = countScreens(existing),
			ScriptsRemoved = 0,
			Drafts = parked,
			DraftsMoved = 0,
		}
	end
	local removed = removeRunnable(source)
	local drafts, draftsMoved = parkDrafts(source, draftsParent, parked)
	if existing ~= nil and existing ~= source then
		existing:Destroy()
	end
	source.Parent = destinationParent
	source.Name = INSTANCES.UiTemplates
	return {
		Folder = source,
		Moved = true,
		Screens = countScreens(source),
		ScriptsRemoved = removed,
		Drafts = drafts,
		DraftsMoved = draftsMoved,
	}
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
	-- (2026-11-06, live audit #4) the parked copies (Drafts) stay on the server: ServerStorage.UITemplateDrafts
	local result = UiTemplateService.Relocate(StarterGui, ReplicatedStorage, ServerStorage)
	report = result
	if result.Moved then
		log:Info(
			"moved StarterGui.%s to ReplicatedStorage.%s (%d screens, %d scripts removed; %d parked instance(s) kept in ServerStorage.%s)",
			INSTANCES.StarterUi,
			INSTANCES.UiTemplates,
			result.Screens,
			result.ScriptsRemoved,
			result.DraftsMoved,
			UiTemplateService.DraftsHome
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

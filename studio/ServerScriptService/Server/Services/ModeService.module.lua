--!strict
--[[
	ModeService — registry of ModeDefinitions (Server/Modes). Validates every definition against the
	Mode contract and resolves MatchSettings for a match (Documentation/MODE_API.md §4–§5).

	Init registers every ModuleScript in ServerScriptService.Server.Modes; a module that fails to
	load or validate is logged and skipped (one broken mode never aborts the boot).
	Public API: Documentation/CONTRACTS.md §ModeService, plus the additive Validate/ResolveSettings.
	Owner: Chat 09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Match = require(ReplicatedStorage.Shared.Types.Match)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local ModeRegistry = require(script.ModeRegistry)
local ModeValidator = require(script.ModeValidator)

type ModeDefinition = Match.ModeDefinition
type MatchSettings = Match.MatchSettings

local log = Log.new("ModeService")

local ModeService = {
	Name = "ModeService",
	Dependencies = {},
}

local registry = ModeRegistry.new()

function ModeService:Init()
	local server = script.Parent and script.Parent.Parent
	local modes = if server then server:FindFirstChild("Modes") else nil
	if modes == nil then
		log:Warn("no Server/Modes folder; no modes registered")
		return
	end
	local count = registry:LoadFolder(modes, log)
	-- (audit 2026-11-12, server_match#26) the 30-second framework test mode (Dummy) is for Studio and the specs only:
	-- live servers never register it (MatchConfig.AutoRotationFallback is Turf War; its Dev queue is StudioOnly)
	if not RunService:IsStudio() and registry:Unregister("Dummy") then
		count -= 1
	end
	local ids = {}
	for _, definition in registry:GetAll() do
		table.insert(ids, definition.Id)
	end
	log:Info("registered %d mode(s): %s", count, table.concat(ids, ", "))
end

function ModeService:Start() end

-- Validates `definition` against the Mode contract and registers it; raises on any problem.
function ModeService:Register(definition: ModeDefinition)
	registry:Register(definition)
end

function ModeService:Get(modeId: string): ModeDefinition?
	return registry:Get(modeId)
end

-- Every registered mode, sorted by Id.
function ModeService:GetAll(): { ModeDefinition }
	return registry:GetAll()
end

-- Additive: contract check without registering. (true, nil) or (false, "every problem").
function ModeService.Validate(definition: any): (boolean, string?)
	return ModeValidator.Validate(definition)
end

--[[
	Additive: validates untrusted MatchSettings and returns (definition, resolved frozen settings)
	with every override filled from the settings, the definition or MatchConfig.Defaults. Raises
	with a clear message on invalid settings or an unknown mode.
]]
function ModeService:ResolveSettings(settings: MatchSettings): (ModeDefinition, MatchSettings)
	return registry:ResolveSettings(settings)
end

return ModeService

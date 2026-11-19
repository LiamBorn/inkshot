-- path: ServerScriptService.Server.Services.ModeService
-- server_match#26: the Dummy framework test mode is registered in Studio only (specs, Dev queues); live servers never run it.
return {
	{ [==[local ReplicatedStorage = game:GetService("ReplicatedStorage")
]==], [==[local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
]==] },
	{ [==[⇥local count = registry:LoadFolder(modes, log)
]==], [==[⇥local count = registry:LoadFolder(modes, log)
⇥-- (audit 2026-11-12, server_match#26) the 30-second framework test mode (Dummy) is for Studio and the specs only:
⇥-- live servers never register it (MatchConfig.AutoRotationFallback is Turf War; its Dev queue is StudioOnly)
⇥if not RunService:IsStudio() and registry:Unregister("Dummy") then
⇥⇥count -= 1
⇥end
]==] },
}

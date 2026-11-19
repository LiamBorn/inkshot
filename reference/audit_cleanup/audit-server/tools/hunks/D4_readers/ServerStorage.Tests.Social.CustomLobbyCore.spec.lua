-- path: ServerStorage.Tests.Social.CustomLobbyCore.spec
-- D4 (shared#2): SecurityConfig is server-only now (SecurityService.SecurityConfig).
return {
	{ [==[local SecurityConfig = require(game:GetService("ReplicatedStorage").Shared.Config.SecurityConfig)]==], [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==] },
}

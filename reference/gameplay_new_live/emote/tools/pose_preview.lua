-- Edit-mode look at the six match emotes on real puppets (DevTools PoseSheet + six extra scenarios).
-- Run with execute_luau (Edit). Builds Workspace.Chat18_PoseSheet at y = 400; clear it with PoseSheet.Clear() after.
-- Args: TIME (seconds into each emote), FACE (true = the row faces the camera at -Z).
local TIME = ...
local DevTools = game:GetService("ServerStorage").DevTools
local FreshRequire = loadstring(DevTools.FreshRequire.Source, "=FreshRequire")()
local F = FreshRequire.new()
local PoseSheet = F:Require(DevTools.CharacterBuilders.PoseSheet)
local CharacterRig = F:Require(game.ReplicatedStorage.Shared.Movement.CharacterRig)
local ROOT_Y = CharacterRig.GetFeetOffset()
local at = tonumber(TIME) or 1.0
for _, name in { "Wave", "Cheer", "Dance", "Point", "Laugh", "Salute" } do
	table.insert(PoseSheet.Scenarios, {
		Name = name,
		Duration = at,
		Setup = function(p)
			p.Animator:SetEmote(name)
		end,
		Frame = function(t)
			return { Time = t, Root = CFrame.new(0, ROOT_Y, 0), State = 1 }
		end,
	})
end
return PoseSheet.Build({
	Origin = CFrame.new(0, 400, 0),
	Spacing = 7,
	Only = { "Idle", "Wave", "Cheer", "Dance", "Point", "Laugh", "Salute" },
	Colors = { Color3.fromRGB(200, 250, 74) },
})

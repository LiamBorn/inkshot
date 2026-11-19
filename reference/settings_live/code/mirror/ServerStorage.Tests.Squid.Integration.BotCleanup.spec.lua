--!strict
--[[
	Integration (playtest, Server VM): a bot whose root leaves the world (FallenPartsDestroyHeight
	destroys the fallen root) leaves no rootless model in Workspace.BotCharacters and is detached
	from its combatant (Chat 08 request to the CharacterService owner). Players are not affected:
	RespawnService's LoadCharacter replaces their model.

	Run through the Studio DevBridge: Server.DevBridge:Invoke("RunTests", { Filter = "Squid/Integration" }).
]]

local ServerScriptService = game:GetService("ServerScriptService")

local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local RespawnService = require(ServerScriptService.Server.Services.RespawnService)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	if not CharacterService:IsStarted() then
		t.skip("requires the running services (run inside the game server VM)", function() end)
		return
	end

	t.it("removes a bot rig whose root fell out of the world", function()
		local respawnsWereEnabled = RespawnService:IsEnabled()
		RespawnService:SetEnabled(false) -- the bot is placed by hand
		local bot = CharacterService:RegisterBot("FallenBot")
		local ok, err = pcall(function()
			CharacterService:SpawnCharacter(bot.Id, CFrame.new(-5000, 400, -5000))
			local model = CharacterService:GetCharacter(bot.Id)
			local root = CharacterService:GetRootPart(bot.Id)
			assert(model ~= nil and root ~= nil, "the bot has no character")
			root:Destroy() -- what FallenPartsDestroyHeight does to a fallen root
			local deadline = os.clock() + 1
			while model.Parent ~= nil and os.clock() < deadline do
				task.wait()
			end
			t.expect(model.Parent).toBeNil()
			t.expect(CharacterService:GetCharacter(bot.Id)).toBeNil()
			t.expect(CharacterService:GetRootPart(bot.Id)).toBeNil()
		end)
		CharacterService:UnregisterBot(bot.Id)
		if respawnsWereEnabled then
			RespawnService:SetEnabled(true)
		end
		if not ok then
			error(err, 0)
		end
	end)
end

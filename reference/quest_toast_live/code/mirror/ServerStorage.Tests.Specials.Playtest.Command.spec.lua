--!strict
--[[
	Playtest command runner for manual bomb/special checks and screenshots (Chat 11). It does NOTHING
	unless its own ModuleScript carries a `Command` attribute (set from execute_luau on the Server
	datamodel during a playtest; the play datamodel is discarded when the playtest stops):

		local spec = game.ServerStorage.Tests.Specials.Playtest["Command.spec"]
		spec:SetAttribute("Command", "Charge")          -- + optional "Args" (JSON)
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Specials/Playtest" })
		return spec:GetAttribute("Result")              -- JSON

	Commands (the first player's combatant): Status, Charge {Fraction = 1}, Ink {Value = 100},
	Special {SpecialId} (re-equips the current weapon/sub with that special; playtest only).
	The special itself is then used from the Client datamodel through
	PlayerScripts.Client.Controllers.SubSpecialController.DevBridge ("UseSpecial", "Aim", "Throw"),
	i.e. through the real remotes and server validation.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bombs.Support.Live)

return function(t: TestKit.Context)
	local command = script:GetAttribute("Command")
	if type(command) ~= "string" or command == "" then
		t.skip("playtest command (no Command attribute)", function() end)
		return
	end
	local S, why = Live.services()
	if S == nil then
		t.skip("playtest command (" .. tostring(why) .. ")", function() end)
		return
	end
	t.it("runs " .. command, function()
		script:SetAttribute("Command", nil)
		local argsJson = script:GetAttribute("Args")
		script:SetAttribute("Args", nil)
		local args: { [string]: any } = if type(argsJson) == "string" then HttpService:JSONDecode(argsJson) else {}
		local player = Players:GetPlayers()[1]
		local combatant = if player ~= nil then S.CharacterService:GetCombatantByPlayer(player) else nil
		t.expect(combatant).never.toBeNil()
		local id = combatant.Id
		if command == "Charge" then
			S.SpecialService:SetCharge(id, if type(args.Fraction) == "number" then args.Fraction else 1)
		elseif command == "Ink" then
			S.CharacterService:AddInk(id, if type(args.Value) == "number" then args.Value else 100)
		elseif command == "Special" then
			local loadout = S.WeaponService:GetLoadout(id)
			t.expect(loadout).never.toBeNil()
			loadout.SpecialId = if type(args.SpecialId) == "string" then args.SpecialId else "TidalSlam"
			t.expect(S.WeaponService:Equip(id, loadout)).toBe(true)
		elseif command ~= "Status" then
			error("unknown command " .. command)
		end
		local root = S.CharacterService:GetRootPart(id)
		local result = {
			Command = command,
			CombatantId = id,
			State = CharacterState.GetName(S.CharacterService:GetState(id)),
			Charge = S.SpecialService:GetCharge(id),
			Ready = S.SpecialService:IsReady(id),
			Active = S.SpecialService:GetActive(id),
			Cost = S.SpecialService:GetCost(id),
			Ink = S.CharacterService:GetInk(id),
			Position = if root ~= nil then tostring(root.Position) else nil,
			Bombs = #S.BombService:GetActiveBombs(),
			Storms = #S.SpecialService:GetStorms(),
			BombStats = S.BombService:GetStats(),
			SpecialStats = S.SpecialService:GetStats(),
		}
		script:SetAttribute("Result", HttpService:JSONEncode(result))
	end)
end

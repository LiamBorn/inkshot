--!strict
--[[
	Audit/Lobby/BootOrder (audit 2026-11-14, round 6, client_ui_lobby#26; ROUND6.md "audit-lobby-ui" 4): the lobby's
	early start is a switch that ships OFF. LobbyController starts once LobbyScreen is bound only while its ModuleScript
	carries the attribute StartEarly = true (the slow-boot playtest: reference/audit_cleanup/audit-lobby-ui/r6); unset =
	the five screen waits in a row, as before. The early path binds the rest through catchUp (the late-screen path).
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers

return function(t: TestKit.Context)
	t.describe("Audit/Lobby: the lobby's early start (client_ui_lobby#26)", function()
		t.it("ships off: the LobbyController ModuleScript has no StartEarly = true", function()
			local module = Controllers:FindFirstChild("LobbyController")
			t.expect(module ~= nil and module:IsA("ModuleScript")).toBe(true)
			t.expect((module :: Instance):GetAttribute("StartEarly") == true).toBe(false)
		end)

		t.it("the early path waits for LobbyScreen only, then binds the rest behind the start through catchUp", function()
			local module = Controllers:FindFirstChild("LobbyController") :: ModuleScript
			local source = module.Source
			local at = string.find(source, "script:GetAttribute(\"StartEarly\") == true", 1, true)
			t.expect(at ~= nil).toBe(true)
			local branch = string.sub(source, at :: number, (at :: number) + 900)
			t.expect(string.find(branch, "i == 2", 1, true) == nil).toBe(true) -- the condition comes before the read
			t.expect(string.find(branch, "task.spawn(function()", 1, true) ~= nil).toBe(true)
			t.expect(string.find(branch, "catchUp(rest, restGui)", 1, true) ~= nil).toBe(true)
			t.expect(string.find(branch, "bindShowroomScreens(tracker, lobbyGui, binders)", 1, true) ~= nil).toBe(true)
			t.expect(string.find(branch, "tracker:Watch()", 1, true) ~= nil).toBe(true)
			local head = string.sub(source, math.max(1, (at :: number) - 120), at :: number)
			t.expect(string.find(head, "if i == 2 and guis[order[1]] ~= nil and ", 1, true) ~= nil).toBe(true)
		end)
	end)
end

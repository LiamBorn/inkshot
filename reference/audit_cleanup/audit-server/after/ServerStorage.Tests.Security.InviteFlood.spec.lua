--!strict
--[[
	Invite harassment (Chat 24B, Documentation/SECURITY.md §4 P1), unit level: many inviters cannot
	flood one player — a target holds at most MaxInvitesPerTarget live invites from other parties; a
	party re-inviting the same target replaces its own invite; expired invites free the slots.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local PartyCore = require(ServerScriptService.Server.Services.PartyService.PartyCore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Social.Fakes.SocialFakes)

local CAP = SecurityConfig.Validation.Social.MaxInvitesPerTarget
local TARGET = 1

return function(t: TestKit.Context)
	t.it("caps the live invites one player holds, whoever sends them", function()
		local players = SocialFakes.players()
		local clock = SocialFakes.clock()
		local recorder = SocialFakes.recorder()
		local core = PartyCore.new({
			Config = table.clone(QueueConfig.Party) :: any,
			Now = clock.Now,
			FindPlayer = players.Find,
			Publish = recorder.Publish,
			Report = recorder.Report,
		})
		for userId = 1, CAP + 3 do
			players.Add(userId)
		end
		-- CAP different inviters (each a solo player: inviting creates their party) reach the target.
		for inviter = 2, CAP + 1 do
			t.expect((core:Invite(players.Find(inviter) :: Player, TARGET))).toBe(true)
			clock.Advance(0.01)
		end
		t.expect(#core:GetPendingInvites(TARGET)).toBe(CAP)
		-- the next inviter is refused (Info: a busy target, not a forged request)
		local ok, reason = core:Invite(players.Find(CAP + 2) :: Player, TARGET)
		t.expect(ok).toBe(false)
		t.expect(reason).toBe("TargetBusy")
		-- an inviter that already holds a slot may re-send after its cooldown (it replaces its own invite)
		clock.Advance(QueueConfig.Party.InviteCooldown + 0.1)
		t.expect((core:Invite(players.Find(2) :: Player, TARGET))).toBe(true)
		t.expect(#core:GetPendingInvites(TARGET)).toBe(CAP)
		-- expired invites free the slots
		clock.Advance(QueueConfig.Party.InviteTtl + 1)
		t.expect((core:Invite(players.Find(CAP + 2) :: Player, TARGET))).toBe(true)
	end)
end

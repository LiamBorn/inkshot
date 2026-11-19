--!strict
--[[
	Bots/BotFreeze (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14, the `freezebots`
	command): BotService:SetFrozen(on) / IsFrozen() and the ReplicatedStorage attribute BotsFrozen. Not frozen by
	default; the switch is kept until it is turned off. The tick's effect (each bot ticks as not active: no move, no
	fire) needs live bots: Integration / the live check. Edit mode on a fresh module copy; the attribute is put back.
	Skipped in a running game (the live bots must never be frozen by a spec).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ATTRIBUTE = (Keys.MatchAttributes :: any).BotsFrozen or "BotsFrozen"

return function(t: TestKit.Context)
	if RunService:IsRunning() then
		t.skip("BotService:SetFrozen (Edit mode only: the live bots are never frozen by a spec)", function() end)
		return
	end
	local BotService = (require :: any)(ServerScriptService.Server.Services.BotService)
	local saved: any = nil

	t.beforeEach(function()
		saved = ReplicatedStorage:GetAttribute(ATTRIBUTE)
	end)

	t.afterEach(function()
		BotService:SetFrozen(false)
		ReplicatedStorage:SetAttribute(ATTRIBUTE, saved)
	end)

	t.it("is off by default", function()
		t.expect(BotService:IsFrozen()).toBe(false)
	end)

	t.it("SetFrozen(true / false) switches it and writes BotsFrozen", function()
		BotService:SetFrozen(true)
		t.expect(BotService:IsFrozen()).toBe(true)
		t.expect(ReplicatedStorage:GetAttribute(ATTRIBUTE)).toBe(true)
		BotService:SetFrozen(true) -- again: stays
		t.expect(BotService:IsFrozen()).toBe(true)
		BotService:SetFrozen(false)
		t.expect(BotService:IsFrozen()).toBe(false)
		t.expect(ReplicatedStorage:GetAttribute(ATTRIBUTE)).toBe(false)
	end)

	t.it("raises for a non-boolean", function()
		t.expect(function()
			BotService:SetFrozen(nil :: any)
		end).toThrow("SetFrozen")
		t.expect(BotService:IsFrozen()).toBe(false)
	end)
end

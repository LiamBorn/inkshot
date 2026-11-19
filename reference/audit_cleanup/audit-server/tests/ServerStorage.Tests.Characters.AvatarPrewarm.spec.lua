--!strict
--[[
	Tests for CharacterVisualController/AvatarPrewarm (Chat 48): which templates the client clones ahead and
	when — only the prebuilt bot looks ("Staged<n>", AvatarService), oldest first, at most one per Interval,
	skipped once they are no longer wanted (gone, cached, shown), withdrawn when they leave the folder.
	Fake templates (plain Models), a fake clock, Edit mode.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AvatarPrewarm = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.AvatarPrewarm)

local PREWARM = CharacterVisualConfig.Avatar.Prewarm

type Rig = {
	Prewarm: AvatarPrewarm.Prewarm,
	Unwanted: { [Model]: boolean },
	Advance: (seconds: number) -> (),
}

local function newRig(interval: number): Rig
	local now = 0
	local unwanted: { [Model]: boolean } = {}
	local prewarm = AvatarPrewarm.new({
		Prefix = "Staged",
		Interval = interval,
		Clock = function(): number
			return now
		end,
		IsWanted = function(template: Model): boolean
			return not unwanted[template]
		end,
	})
	return {
		Prewarm = prewarm,
		Unwanted = unwanted,
		Advance = function(seconds: number)
			now += seconds
		end,
	}
end

local function model(name: string): Model
	local template = Instance.new("Model")
	template.Name = name
	return template
end

-- AvatarService's own prefix (Edit mode can read the server module's source; a live VM cannot).
local function serverPrefixLine(): string?
	local server = ServerScriptService:FindFirstChild("Server")
	local services = if server ~= nil then server:FindFirstChild("Services") else nil
	local avatarService = if services ~= nil then services:FindFirstChild("AvatarService") else nil
	if avatarService == nil then
		return nil
	end
	local ok, source = pcall(function(): any
		return (avatarService :: any).Source
	end)
	if not ok or type(source) ~= "string" then
		return nil
	end
	return string.match(source, "local STAGED_PREFIX = \"[^\"]*\"")
end

return function(t: TestKit.Context)
	t.describe("AvatarPrewarm (Chat 48)", function()
		t.it("queues only prebuilt looks: Prefix followed by digits", function()
			local rig = newRig(0.1)
			local prewarm = rig.Prewarm
			t.expect(prewarm:IsPrebuilt("Staged1")).toBe(true)
			t.expect(prewarm:IsPrebuilt("Staged128")).toBe(true)
			t.expect(prewarm:IsPrebuilt("Staged")).toBe(false)
			t.expect(prewarm:IsPrebuilt("Staged1x")).toBe(false)
			t.expect(prewarm:IsPrebuilt("12")).toBe(false) -- a bot's own template (built on demand)
			t.expect(prewarm:IsPrebuilt("Default")).toBe(false)
			t.expect(prewarm:Offer(model("12"))).toBe(false)
			t.expect(prewarm:Offer(model("Default"))).toBe(false)
			t.expect(prewarm:Offer(Instance.new("Folder"))).toBe(false)
			local staged = model("Staged7")
			t.expect(prewarm:Offer(staged)).toBe(true)
			t.expect(prewarm:Offer(staged)).toBe(false) -- once
			t.expect(prewarm:Size()).toBe(1)
		end)

		t.it("hands templates out oldest first, at most one per Interval", function()
			local rig = newRig(0.1)
			local a, b, c = model("Staged1"), model("Staged2"), model("Staged3")
			rig.Prewarm:Offer(a)
			rig.Prewarm:Offer(b)
			rig.Prewarm:Offer(c)
			t.expect(rig.Prewarm:Next()).toBe(a)
			t.expect(rig.Prewarm:Next()).toBeNil() -- same instant
			rig.Advance(0.05)
			t.expect(rig.Prewarm:Next()).toBeNil()
			rig.Advance(0.05)
			t.expect(rig.Prewarm:Next()).toBe(b)
			rig.Advance(0.1)
			t.expect(rig.Prewarm:Next()).toBe(c)
			rig.Advance(0.1)
			t.expect(rig.Prewarm:Next()).toBeNil()
			t.expect(rig.Prewarm:Size()).toBe(0)
		end)

		t.it("skips templates no longer wanted without spending the interval", function()
			local rig = newRig(0.1)
			local a, b = model("Staged1"), model("Staged2")
			rig.Prewarm:Offer(a)
			rig.Prewarm:Offer(b)
			rig.Unwanted[a] = true -- e.g. a bot's puppet already shows it, or a clone is cached
			t.expect(rig.Prewarm:Next()).toBe(b)
			t.expect(rig.Prewarm:Size()).toBe(0)
		end)

		t.it("forgets a template that left the folder", function()
			local rig = newRig(0)
			local a, b = model("Staged1"), model("Staged2")
			rig.Prewarm:Offer(a)
			rig.Prewarm:Offer(b)
			rig.Prewarm:Withdraw(a)
			rig.Prewarm:Withdraw(model("Staged9")) -- never queued: nothing happens
			t.expect(rig.Prewarm:Size()).toBe(1)
			t.expect(rig.Prewarm:Next()).toBe(b)
			-- a withdrawn template can come back (offered again)
			t.expect(rig.Prewarm:Offer(a)).toBe(true)
		end)

		t.it("hands nothing out while disabled (Studio A/B), keeps the queue", function()
			local rig = newRig(0)
			local a = model("Staged1")
			rig.Prewarm:SetEnabled(false)
			t.expect(rig.Prewarm:IsEnabled()).toBe(false)
			rig.Prewarm:Offer(a)
			t.expect(rig.Prewarm:Next()).toBeNil()
			rig.Prewarm:SetEnabled(true)
			t.expect(rig.Prewarm:Next()).toBe(a)
			rig.Prewarm:Offer(model("Staged2"))
			rig.Prewarm:Clear()
			t.expect(rig.Prewarm:Size()).toBe(0)
		end)

		t.it("validates its options", function()
			t.expect(function()
				AvatarPrewarm.new({ Prefix = "", Interval = 0.1, IsWanted = function(_: Model): boolean
					return true
				end })
			end).toThrow("Prefix")
			t.expect(function()
				AvatarPrewarm.new({ Prefix = "Staged", Interval = -1, IsWanted = function(_: Model): boolean
					return true
				end })
			end).toThrow("Interval")
		end)
	end)

	t.describe("AvatarPrewarm prefix contract (Chat 48)", function()
		local line = serverPrefixLine()
		if line == nil then
			t.skip("matches AvatarService's STAGED_PREFIX (server source not readable here)", function() end)
			return
		end
		t.it("matches AvatarService's STAGED_PREFIX", function()
			t.expect(line).toBe(string.format("local STAGED_PREFIX = %q", PREWARM.Prefix))
		end)
	end)
end

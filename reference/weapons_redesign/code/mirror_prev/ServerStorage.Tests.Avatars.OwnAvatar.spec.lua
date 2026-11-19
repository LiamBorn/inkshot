--!strict
-- Avatars/OwnAvatar (Chat 38, user report 2026-10-04: "when I join the game it makes me a bacon / default
-- avatar"): a player's own avatar never waits behind the bots' template builds (AvatarService/BuildLanes),
-- a failed fetch is retried in the background, a template that arrives late (or is replaced) switches the
-- puppet's selection to it without a Default in between (AvatarSource), the bots' look pools never take a
-- present player's look, and the lobby shows the squid loading pose instead of the Default avatar
-- (LobbyView.showKid). Pure / plain instances, Edit mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AvatarPool = require(ServerScriptService.Server.Services.AvatarService.AvatarPool)
local BuildLanes = require(ServerScriptService.Server.Services.AvatarService.BuildLanes)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local AvatarSource = require(Controllers.CharacterVisualController.AvatarSource)
local LobbyView = require(Controllers.LobbyController.LobbyView)

local ATTR = RigContract.TemplateAttributes

local function flush()
	task.wait()
end

local function template(name: string, parts: number, userId: number?, source: string?): Model
	local model = Instance.new("Model")
	model.Name = name
	for index = 1, parts do
		local part = Instance.new("Part")
		part.Name = "P" .. index
		part.Parent = model
	end
	model:SetAttribute(ATTR.PartCount, parts)
	model:SetAttribute(ATTR.UserId, userId or 0)
	model:SetAttribute(ATTR.Source, source or "Description")
	model:SetAttribute(ATTR.Ready, true)
	return model
end

local function job(kind: string, cancelled: boolean?): { Kind: string, Cancelled: boolean }
	return { Kind = kind, Cancelled = cancelled == true }
end

local LIMITS: BuildLanes.Counts = { Priority = 3, Bot = 2 }

return function(t: TestKit.Context)
	t.describe("BuildLanes (AvatarService queue)", function()
		t.it("starts a joining player's template at once, even behind a whole bot team with both bot builds busy", function()
			local queue = {}
			for _ = 1, 16 do
				table.insert(queue, job("Bot"))
			end
			table.insert(queue, job("Player")) -- the human who joined a fresh server, queued last
			local index = BuildLanes.pick(queue, { Priority = 0, Bot = 2 }, LIMITS)
			t.expect(index).toBe(17)
			-- the Default template is on the same lane
			t.expect(BuildLanes.lane("Default")).toBe("Priority")
			t.expect(BuildLanes.lane("Player")).toBe("Priority")
			t.expect(BuildLanes.lane("Bot")).toBe("Bot")
		end)

		t.it("keeps the bots at MaxConcurrentBuilds and the queue order within a lane", function()
			local queue = { job("Bot"), job("Bot"), job("Player"), job("Player") }
			t.expect(BuildLanes.pick(queue, { Priority = 0, Bot = 0 }, LIMITS)).toBe(1)
			t.expect(BuildLanes.pick(queue, { Priority = 0, Bot = 2 }, LIMITS)).toBe(3)
			t.expect(BuildLanes.pick(queue, { Priority = 3, Bot = 2 }, LIMITS)).toBeNil()
			t.expect(BuildLanes.pick({ job("Bot") }, { Priority = 0, Bot = 2 }, LIMITS)).toBeNil()
			-- a cancelled job is handed out first (dropped by the caller): it never clogs a full lane
			t.expect(BuildLanes.pick({ job("Bot"), job("Bot", true) }, { Priority = 3, Bot = 2 }, LIMITS)).toBe(2)
		end)

		t.it("retries a failed player fetch after the configured waits, then a few more times, then stops", function()
			local waits = { 6, 15, 30, 60 }
			t.expect(BuildLanes.retryDelay(1, waits, 2)).toBe(6)
			t.expect(BuildLanes.retryDelay(4, waits, 2)).toBe(60)
			t.expect(BuildLanes.retryDelay(5, waits, 2)).toBe(60)
			t.expect(BuildLanes.retryDelay(6, waits, 2)).toBe(60)
			t.expect(BuildLanes.retryDelay(7, waits, 2)).toBeNil()
			t.expect(BuildLanes.retryDelay(0, waits, 2)).toBeNil()
			t.expect(BuildLanes.retryDelay(1, {}, 2)).toBeNil()
			-- the shipped config retries for minutes, players build on their own lane
			local fetch = AvatarConfig.Fetch
			t.expect(#fetch.RetryAfter >= 3).toBe(true)
			t.expect(AvatarConfig.MaxConcurrentPlayerBuilds >= 1).toBe(true)
		end)
	end)

	t.describe("AvatarSource: own templates arriving late or replaced", function()
		local root: Folder
		local folder: Folder
		local source: AvatarSource.AvatarSource
		local changes: { string }
		t.beforeEach(function()
			root = Instance.new("Folder")
			folder = Instance.new("Folder")
			folder.Name = RigContract.AvatarsFolderName
			folder.Parent = root
			template(RigContract.DefaultTemplateName, 2, 0, "Generated").Parent = folder
			source = AvatarSource.new(root)
			changes = {}
			source.Changed:Connect(function(name: string)
				table.insert(changes, name)
			end)
		end)
		t.afterEach(function()
			source:Destroy()
			root:Destroy()
		end)

		t.it("a late own template is announced and wins over the Default (by combatant id and by user id)", function()
			local _, before = source:Get(17)
			t.expect(before).toBe("Default")
			t.expect(source:FindByUserId(4242)).toBeNil()
			local own = template("17", 3, 4242)
			own.Parent = folder
			flush()
			t.expect(changes).toContain("17")
			local found, after = source:Get(17)
			t.expect(found).toBe(own)
			t.expect(after).toBe("Own")
			t.expect(source:FindByUserId(4242)).toBe(own)
		end)

		t.it("a replaced template (new one parented before the old one goes) is never a Default in between", function()
			local old = template("17", 3, 4242, "Generated")
			old.Parent = folder
			flush()
			table.clear(changes)
			-- AvatarService.publish (Chat 38 order): the real look in, then the fallback out
			local real = template("17", 4, 4242, "Description")
			real.Parent = folder
			local seen: { string } = {}
			local _, selection = source:Get(17)
			table.insert(seen, selection)
			old:Destroy()
			flush()
			local found, final = source:Get(17)
			table.insert(seen, final)
			t.expect(seen).toEqual({ "Own", "Own" })
			t.expect(found).toBe(real)
			t.expect(changes).toContain("17")
		end)
	end)

	t.describe("look pools never take a present player's look", function()
		t.it("a player in the server is never fetched for a bot, and a pooled look of a joiner is dropped at hand-out", function()
			local present: { [number]: boolean } = { [5000007] = true }
			local requested: { number } = {}
			local ids = { 5000007, 5000014, 5000021 }
			local next = 0
			local pool = AvatarPool.new({
				Fetch = function(userId: number): HumanoidDescription?
					table.insert(requested, userId)
					local description = Instance.new("HumanoidDescription")
					description.HatAccessory = tostring(userId)
					description.Shirt = userId
					return description
				end,
				Random = Random.new(38),
				Wait = function() end,
				MinUserId = 1000000,
				MaxUserId = 4000000000,
				Target = 4,
				Interval = 0.75,
				OfflineAfter = 5,
				OfflineInterval = 10,
				NextId = function(): number?
					next += 1
					return ids[next]
				end,
				Accept = function(userId: number): boolean
					return not present[userId]
				end,
			})
			for _ = 1, 3 do
				pool:Step()
			end
			t.expect(table.find(requested, 5000007)).toBeNil()
			-- 5000014 was pooled; its user joins the server: never handed out to a bot
			present[5000014] = true
			local handed: { number } = {}
			while true do
				local description, userId = pool:Take()
				if description == nil then
					break
				end
				table.insert(handed, userId :: number)
				description:Destroy()
			end
			t.expect(table.find(handed, 5000014)).toBeNil()
			t.expect(table.find(handed, 5000007)).toBeNil()
			t.expect(handed).toEqual({ 5000021 })
		end)
	end)

	t.describe("LobbyView loading pose", function()
		t.it("shows the kid only with the player's own avatar, else the squid until the wait is over", function()
			t.expect(LobbyView.showKid("Own", 0)).toBe(true)
			t.expect(LobbyView.showKid("Default", 0)).toBe(false)
			t.expect(LobbyView.showKid("Mannequin", 1)).toBe(false)
			t.expect(LobbyView.showKid(nil, 2)).toBe(false)
			t.expect(LobbyView.showKid("Default", LobbyView.Tuning.AvatarWait)).toBe(true)
			t.expect(LobbyView.Tuning.AvatarWait > 2).toBe(true)
		end)
	end)
end

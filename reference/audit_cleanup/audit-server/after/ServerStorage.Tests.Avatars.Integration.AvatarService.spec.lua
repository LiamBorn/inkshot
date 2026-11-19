--!strict
--[[
	Integration (playtest, Server): the live AvatarService builds every combatant's avatar template —
	players from their own HumanoidDescription, bots as generated avatars, plus the Default — and
	every template is sanitised (nothing runs, sounds, collides, queries or touches; no name/health
	display) and normalised to one body height.

	Needs the RUNNING services, so it must execute inside the game server VM through the Studio
	DevBridge (DEV_WORKFLOW §2), during a playtest on the Server datamodel:
		game:GetService("ServerScriptService").Server.DevBridge:Invoke("RunTests", { Filter = "Avatars" })
	Anywhere else it is reported as skipped. The client half (the local kid puppet IS the avatar) is
	checked with Workspace.CharacterVisuals.DevCommand "Avatar" on the Client datamodel.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local AvatarService = require(Services.AvatarService)
local CharacterService = require(Services.CharacterService)
local AvatarPool = require(Services.AvatarService.AvatarPool)
local TemplateBuilder = require(Services.AvatarService.TemplateBuilder)

local ATTR = RigContract.TemplateAttributes
local BODY_PART_IDS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Face", "Shirt", "Pants", "GraphicTShirt" }

-- Every rule a template must satisfy; returns the violations.
local function violations(template: Model): { string }
	local problems: { string } = {}
	for _, descendant in template:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") or descendant:IsA("Sound") or descendant:IsA("ForceField") or descendant:IsA("ParticleEmitter") or descendant:IsA("Light") then
			table.insert(problems, "forbidden " .. descendant.ClassName .. " " .. descendant:GetFullName())
		elseif descendant:IsA("BasePart") then
			if descendant.CanCollide or descendant.CanQuery or descendant.CanTouch then
				table.insert(problems, "interactive part " .. descendant:GetFullName())
			end
		elseif descendant:IsA("Motor6D") and descendant.Enabled then
			table.insert(problems, "enabled joint " .. descendant.Name)
		elseif descendant:IsA("Humanoid") then
			if descendant.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
				table.insert(problems, "humanoid name display")
			end
			if descendant.HealthDisplayType ~= Enum.HumanoidHealthDisplayType.AlwaysOff then
				table.insert(problems, "humanoid health display")
			end
			if descendant.EvaluateStateMachine then
				table.insert(problems, "humanoid state machine")
			end
		end
	end
	if template:GetAttribute(ATTR.Ready) ~= true then
		table.insert(problems, "not Ready")
	end
	local height = template:GetAttribute(ATTR.BodyHeight)
	if type(height) ~= "number" or math.abs(height - AvatarConfig.BodyHeight) > 0.02 then
		table.insert(problems, "body height " .. tostring(height))
	end
	return problems
end

return function(t: TestKit.Context)
	if not CharacterService:IsStarted() then
		t.skip("requires the running AvatarService (run inside the game server VM)", function() end)
		return
	end

	t.it("builds the Default template at boot", function()
		local default = AvatarService:WaitForTemplate(0, 45)
		t.expect(default).never.toBeNil()
		local template = default :: Model
		t.expect(template.Name).toBe(RigContract.DefaultTemplateName)
		t.expect(template:GetAttribute(ATTR.Kind)).toBe("Default")
		t.expect(template.Parent).toBe(ReplicatedStorage:FindFirstChild(RigContract.AvatarsFolderName))
		t.expect(violations(template)).toEqual({})
	end)

	t.it("builds every player's template from their own HumanoidDescription (same asset ids)", function()
		local players = Players:GetPlayers()
		t.expect(#players).toBeGreaterThan(0)
		for _, player in players do
			local combatant = CharacterService:GetCombatantByPlayer(player)
			t.expect(combatant).never.toBeNil()
			if combatant == nil then
				continue
			end
			local found = AvatarService:WaitForTemplate(combatant.Id, 60)
			t.expect(found).never.toBeNil()
			if found == nil then
				continue
			end
			local template = found :: Model
			t.expect(template.Name).toBe(tostring(combatant.Id))
			t.expect(template:GetAttribute(ATTR.Kind)).toBe("Player")
			t.expect(template:GetAttribute(ATTR.UserId)).toBe(player.UserId)
			t.expect(violations(template)).toEqual({})
			if player.UserId <= 0 then
				continue -- local test servers: negative ids get generated avatars
			end
			-- (Chat 36) a player wears their own avatar: AvatarUserId = UserId (headshot thumbnails)
			t.expect(combatant.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)).toBe(player.UserId)
			t.expect(template:GetAttribute(ATTR.Source)).toBe("Description")
			local ok, fresh = pcall(Players.GetHumanoidDescriptionFromUserId, Players, player.UserId)
			t.expect(ok).toBe(true)
			if not ok then
				continue
			end
			local description = fresh :: HumanoidDescription
			-- accessories: the ids the template was built from are exactly the player's
			local ids = TemplateBuilder.accessoryIds(description)
			local joined: { string } = {}
			for _, id in ids do
				table.insert(joined, tostring(id))
			end
			t.expect(template:GetAttribute(ATTR.AccessoryIds)).toBe(table.concat(joined, ","))
			local kept = 0
			for _, child in template:GetChildren() do
				if child:IsA("Accessory") then
					kept += 1
				end
			end
			t.expect(kept).toBe(template:GetAttribute(ATTR.AccessoryCount))
			t.expect(kept + (template:GetAttribute(ATTR.DroppedAccessories) :: number)).toBe(#ids)
			-- body parts, face and clothing: the description the template was built with
			local humanoid = template:FindFirstChildOfClass("Humanoid")
			local applied = if humanoid then humanoid:FindFirstChildOfClass("HumanoidDescription") else nil
			t.expect(applied).never.toBeNil()
			if applied then
				for _, property in BODY_PART_IDS do
					t.expect((applied :: any)[property]).toBe((description :: any)[property])
				end
			end
		end
	end)

	t.it("dresses every bot in a different random real Roblox avatar and removes it with the bot", function()
		local stats = AvatarService:GetRandomPoolStats()
		t.expect(stats).never.toBeNil()
		local bots = { CharacterService:RegisterBot("AvatarSpecBotA"), CharacterService:RegisterBot("AvatarSpecBotB") }
		local found: { Model } = {}
		for _, bot in bots do
			local template = AvatarService:WaitForTemplate(bot.Id, 60)
			t.expect(template).never.toBeNil()
			if template ~= nil then
				table.insert(found, template)
				t.expect(template:GetAttribute(ATTR.Kind)).toBe("Bot")
				t.expect(template:GetAttribute(ATTR.UserId)).toBe(0) -- the template never names the source user
				t.expect(violations(template)).toEqual({})
				local source = template:GetAttribute(ATTR.Source)
				if stats ~= nil and not stats.Offline then
					-- (Chat 36) a random real avatar, or a present human's friend's
					t.expect(source == "Random" or source == "Friend").toBe(true)
				end
				-- (Chat 36) AvatarUserId: the user whose avatar the bot wears (thumbnails), none when made up
				local avatarUserId = bot.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)
				-- (audit 2026-11-13, decision 3) a friend's look keeps its UserId server-side only (AvatarConfig.HideFriendIds)
				if source == "Friend" and AvatarConfig.HideFriendIds == true then
					t.expect(avatarUserId).toBeNil()
					avatarUserId = (AvatarService:GetLook(bot.Id) :: any).UserId
				end
				if source == "Random" or source == "Friend" then
					t.expect(type(avatarUserId)).toBe("number")
					t.expect((avatarUserId :: number) > 0).toBe(true)
					for _, player in Players:GetPlayers() do
						t.expect(avatarUserId).never.toBe(player.UserId) -- never a player in the server
					end
				else
					t.expect(avatarUserId).toBeNil()
				end
				t.expect(bot.Record:GetAttribute("DisplayName")).toContain("AvatarSpecBot") -- bots keep their names
			end
		end
		local function real(template: Model): boolean
			local source = template:GetAttribute(ATTR.Source)
			return source == "Random" or source == "Friend"
		end
		if #found == 2 and real(found[1]) and real(found[2]) then
			-- different looks, compared exactly the way the pool dedupes them (appearance signature
			-- and outfit of the descriptions the templates were built from)
			local function applied(template: Model): HumanoidDescription?
				local humanoid = template:FindFirstChildOfClass("Humanoid")
				return if humanoid then humanoid:FindFirstChildOfClass("HumanoidDescription") else nil
			end
			local a, b = applied(found[1]), applied(found[2])
			t.expect(a).never.toBeNil()
			t.expect(b).never.toBeNil()
			if a ~= nil and b ~= nil then
				t.expect(AvatarPool.signature(a)).never.toBe(AvatarPool.signature(b))
				t.expect(AvatarPool.outfit(a)).never.toBe(AvatarPool.outfit(b))
				t.expect(AvatarPool.isBlank(a) or AvatarPool.isBlank(b)).toBe(false)
			end
		end
		for _, bot in bots do
			CharacterService:UnregisterBot(bot.Id)
			t.expect(AvatarService:GetTemplate(bot.Id)).toBeNil()
		end
		for _, template in found do
			t.expect(template.Parent).toBeNil()
		end
	end)

	t.it("every replicated template obeys the sanitiser rules", function()
		local folder = ReplicatedStorage:FindFirstChild(RigContract.AvatarsFolderName)
		t.expect(folder).never.toBeNil()
		if folder == nil then
			return
		end
		local count = 0
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and child:GetAttribute(ATTR.Ready) == true then
				count += 1
				t.expect(violations(child)).toEqual({})
			end
		end
		t.expect(count).toBeGreaterThan(0)
	end)
end

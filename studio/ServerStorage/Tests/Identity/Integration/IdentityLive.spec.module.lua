--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge; 1-3 minutes: start it in a
	task.spawn and poll ServerScriptService.Server attribute "IdentityLiveProgress", DEV_WORKFLOW §2):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Identity/Integration" })

	Chat 36 (WAVE_H §4.6), 16 combatants: the Studio player + 15 BotService bots on teams 1 / 2, no
	match (nothing fights, no rewards):
	  * names: every bot's record DisplayName is a valid, clean Roblox-style username, unique in the
	    server (case-insensitive), never a present player's Name / DisplayName, never the name of one
	    of the Studio user's friends;
	  * avatars: every bot gets a template; a real avatar (Random / Friend) sets AvatarUserId (> 0,
	    never a player in the server, one bot per user, = AvatarService:GetLook), a made-up look none;
	    the player's AvatarUserId is its own UserId;
	  * friends (when the Studio user has friends with usable avatars): bots wear friends' avatars,
	    never more than the share; with the share raised by two bots, killed bots change into
	    friends' looks while dead (redress), and their AvatarUserId follows.
	Starts from a clean state (Bots/Support/Live) and removes its bots. Skipped in Edit mode.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig) -- (audit 2026-11-13, decision 3)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bots.Support.Live)

local BOTS = 15
local PROGRESS = "IdentityLiveProgress"
local ATTR = Keys.CombatantAttributes

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.25)
	end
	return true
end

local function progress(text: string)
	ServerScriptService.Server:SetAttribute(PROGRESS, text)
end

-- Lowercase names of the Studio user's friends (first page; nil when the request fails).
local function friendNames(userId: number): { [string]: boolean }?
	local ok, pages = pcall(Players.GetFriendsAsync, Players, userId)
	if not ok or typeof(pages) ~= "Instance" then
		return nil
	end
	local okPage, items = pcall(function(): any
		return (pages :: FriendPages):GetCurrentPage()
	end)
	if not okPage or type(items) ~= "table" then
		return nil
	end
	local names: { [string]: boolean } = {}
	for _, item in items do
		if type(item) == "table" then
			if type(item.Username) == "string" then
				names[string.lower(item.Username)] = true
			end
			if type(item.DisplayName) == "string" then
				names[string.lower(item.DisplayName)] = true
			end
		end
	end
	return names
end

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
	then
		t.skip("bot identity integration (needs a playtest: Server datamodel)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local AvatarService = require(Services.AvatarService) :: any
	local BotService = require(Services.BotService) :: any
	local CharacterService = require(Services.CharacterService) :: any
	local DamageService = require(Services.DamageService) :: any
	local BotIdentity = require(ServerScriptService.Server.Bots.BotIdentity)

	t.it("16 combatants: realistic unique bot names, real avatars with AvatarUserId, friends' avatars and redress", function()
		local scale = Live.LoadScale()
		local unclean = Live.Clean(Live.Services(), scale)
		if unclean ~= nil then
			t.fail("clean start: " .. unclean)
		end
		local players = Players:GetPlayers()
		t.expect(#players).toBeGreaterThan(0)
		local created: { number } = {}
		local ok, problem = pcall(function(): string?
			progress("spawning bots")
			for index = 1, BOTS do
				table.insert(created, BotService:SpawnBot(if index % 2 == 0 then 1 else 2, "Fresh"))
			end
			t.expect(#CharacterService:GetCombatants()).toBe(#players + BOTS)

			-- Names: valid, clean, unique, never a player's (any case), never a friend's.
			local playerNames: { [string]: boolean } = {}
			for _, player in players do
				playerNames[BotIdentity.Key(player.Name)] = true
				playerNames[BotIdentity.Key(player.DisplayName)] = true
			end
			local friends = if players[1].UserId > 0 then friendNames(players[1].UserId) else nil
			local seen: { [string]: boolean } = {}
			local names: { string } = {}
			for _, id in created do
				local name = CharacterService:GetCombatant(id).Record:GetAttribute(ATTR.DisplayName)
				t.expect(type(name)).toBe("string")
				table.insert(names, name)
				local valid, why = BotIdentity.IsValidUsername(name)
				if not valid then
					t.fail(string.format("bot %d name %q breaks the username rules (%s)", id, name, tostring(why)))
				end
				t.expect(BotIdentity.IsClean(name)).toBe(true)
				local key = BotIdentity.Key(name)
				t.expect(seen[key]).toBeNil()
				seen[key] = true
				t.expect(playerNames[key]).toBeNil()
				if friends ~= nil then
					t.expect((friends :: { [string]: boolean })[key]).toBeNil()
				end
			end
			for _, combatant in CharacterService:GetCombatants() do
				if combatant.Kind == "Player" then
					t.expect(seen[BotIdentity.Key(combatant.Record:GetAttribute(ATTR.DisplayName))]).toBeNil()
				end
			end
			progress("names ok: " .. table.concat(names, ", "))

			-- Avatars and AvatarUserId.
			for index, id in created do
				progress(string.format("waiting for avatar %d/%d", index, BOTS))
				t.expect(AvatarService:WaitForTemplate(id, 90 * scale)).never.toBeNil()
			end
			local presentIds: { [number]: boolean } = {}
			for _, player in players do
				presentIds[player.UserId] = true
				local combatant = CharacterService:GetCombatantByPlayer(player)
				if combatant ~= nil and player.UserId > 0 then
					t.expect(combatant.Record:GetAttribute(ATTR.AvatarUserId)).toBe(player.UserId)
				end
			end
			local wearers: { [number]: number } = {}
			local sources: { [string]: number } = {}
			local function checkLooks(): { [string]: number }
				table.clear(wearers)
				local counts: { [string]: number } = {}
				for _, id in created do
					local template = AvatarService:GetTemplate(id) :: Model
					local source = tostring(template:GetAttribute(RigContract.TemplateAttributes.Source))
					counts[source] = (counts[source] or 0) + 1
					t.expect(template:GetAttribute(RigContract.TemplateAttributes.UserId)).toBe(0)
					local avatarUserId = CharacterService:GetCombatant(id).Record:GetAttribute(ATTR.AvatarUserId)
					local look = AvatarService:GetLook(id)
					t.expect(look).never.toBeNil()
					t.expect(look.Source).toBe(source)
					-- (audit 2026-11-13, decision 3) a friend's look keeps its UserId server-side only (AvatarConfig.HideFriendIds)
					if source == "Friend" and AvatarConfig.HideFriendIds == true then
						t.expect(avatarUserId).toBeNil()
						avatarUserId = look.UserId
					end
					if source == "Random" or source == "Friend" then
						t.expect(type(avatarUserId)).toBe("number")
						t.expect(avatarUserId > 0).toBe(true)
						t.expect(presentIds[avatarUserId]).toBeNil()
						t.expect(look.UserId).toBe(avatarUserId)
						if wearers[avatarUserId] ~= nil then
							t.fail(string.format("bots %d and %d both wear user %d", wearers[avatarUserId], id, avatarUserId))
						end
						wearers[avatarUserId] = id
					else
						t.expect(avatarUserId).toBeNil()
					end
				end
				return counts
			end
			sources = checkLooks()
			local stats = AvatarService:GetFriendStats()
			t.expect(stats).never.toBeNil()
			t.expect(stats.Wearing <= stats.Target).toBe(true) -- never more than the share
			progress(string.format(
				"looks: Random %d Friend %d Generated %d; friends: humans %d lists %d friends %d pool fetched %d ready %d; target %d wearing %d",
				sources.Random or 0,
				sources.Friend or 0,
				sources.Generated or 0,
				stats.Source.Humans,
				stats.Source.Lists,
				stats.Source.Friends,
				stats.Pool.Fetched,
				stats.Pool.Ready,
				stats.Target,
				stats.Wearing
			))
			if stats.Source.Friends == 0 or stats.Pool.Fetched + stats.Pool.Ready == 0 then
				return nil -- the Studio user has no friends with usable avatars: random looks only (checked above)
			end
			t.expect(stats.Target).toBe(math.floor(BOTS * stats.Share + 0.5))
			-- (friends' looks dressed at creation depend on how many were pooled by then; the redress
			-- below makes sure at least one more bot changes into one)

			-- Redress: two more bots should wear friends' looks (share raised); killed bots change into
			-- them while they are dead.
			local before = sources.Friend or 0
			local wanted = math.min(before + 2, BOTS)
			AvatarService:SetFriendShare(wanted / BOTS)
			stats = AvatarService:GetFriendStats()
			t.expect(stats.Target).toBe(wanted)
			if before < stats.Target then
				local killed = 0
				for _, id in created do
					if killed >= 3 then
						break
					end
					local look = AvatarService:GetLook(id)
					if look ~= nil and look.Source ~= "Friend" then
						DamageService:Kill(id, "System", nil)
						killed += 1
					end
				end
				progress(string.format("redress: killed %d, waiting for friends' looks (before %d, target %d)", killed, before, stats.Target))
				local changed = waitFor(function(): boolean
					local count = 0
					for _, id in created do
						local template = AvatarService:GetTemplate(id)
						if template ~= nil and template:GetAttribute(RigContract.TemplateAttributes.Source) == "Friend" then
							count += 1
						end
					end
					return count > before
				end, 30 * scale)
				if not changed then
					local now = AvatarService:GetFriendStats()
					t.fail(string.format("no bot changed into a friend's look within %.0f s (wearing %d, swaps %d, pool ready %d)", 30 * scale, now.Wearing, now.Swaps, now.Pool.Ready))
				end
				local after = checkLooks() -- AvatarUserId followed the new looks, still one bot per user
				t.expect((after.Friend or 0) <= stats.Target).toBe(true)
				progress(string.format(
					"redress ok: Friend %d -> %d (target %d, swaps %d); names: %s",
					before,
					after.Friend or 0,
					stats.Target,
					AvatarService:GetFriendStats().Swaps,
					table.concat(names, ", ")
				))
			end
			return nil
		end)
		for _, id in created do
			pcall(function()
				BotService:RemoveBot(id)
			end)
		end
		AvatarService:SetFriendShare(nil)
		if not ok then
			error(problem, 0)
		end
	end)
end

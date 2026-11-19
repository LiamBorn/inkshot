--!strict
--[[
	AvatarService — every combatant's own Roblox avatar as its kid form (Chat 18B, user request), and
	the real avatars bots wear (Chat 36, wave H §4.6).

	For every combatant (CharacterService.CombatantAdded) the server builds one avatar TEMPLATE and
	replicates it in ReplicatedStorage.Avatars (RigContract.AvatarsFolderName), named by CombatantId;
	every client clones it as the kid form of that combatant's visual puppet
	(CharacterVisualController). A `Default` template, built at boot, is shown while a combatant's
	own template loads.
	  * Players: Players:GetHumanoidDescriptionFromUserIdAsync (retried with backoff, cached per UserId; audit 2026-11-13, round 5: server_meta#53:
	    the current name).
	    (Chat 38) Players and the Default build on their own lane (BuildLanes), never queued behind the
	    bots' builds (a fresh server dresses a whole bot team first); a player whose fetch failed wears
	    the generated look meanwhile and the fetch is retried in the background (Fetch.RetryAfter) until
	    the real avatar replaces it.
	  * Bots (Wardrobe): while humans are in the server about AvatarConfig.Friends.Share of the bots
	    wear the avatars of those humans' FRIENDS (FriendSource: Players:GetFriendsAsync ids, paced and
	    cached), the others random REAL Roblox avatars (AvatarPool: random existing users). Both pools
	    share one look registry (no two bots alike) and never use a player who is in the server. Bots
	    dressed before the humans arrived change into friends' looks when they die (unseen), one at a
	    time, until the share is reached; a bot dressed as a player who joins changes at its next death
	    (or after Friends.PresentWearerMaxWait). A bot never takes a name from its avatar (BotIdentity
	    makes names up); the template's UserId stays 0.
	  * (Chat 44) Prebuilt bot looks (LookStage): every rotation round starts with new bots, so the
	    rotation asks for the next round's looks while a round shows its results and the vote
	    (StageBotLooks). They are built in the background (paced, never ahead of a registered bot's own
	    build), wait in the Avatars folder as "Staged<n>" templates (clients ignore names that are not a
	    CombatantId) and a registering bot takes the oldest at once: renamed to its CombatantId before its
	    character can exist, so it shows its real avatar from the round's Intro. A prebuilt look that
	    finishes late goes to a bot still waiting for its own. Friends' looks prefer friends no earlier bot
	    wore (FriendSource), random users are never fetched twice: a new round's bots avoid the previous
	    rounds' looks while the pools allow.
	  * UserId <= 0 (local test servers), offline pools and failures: a generated plain R15 avatar.
	  * If Roblox cannot build any avatar: the code-built Mannequin (never fails, never yields).
	AvatarUserId (record attribute, Keys.CombatantAttributes; for HUD headshots
	rbxthumb://type=AvatarHeadShot&id=<id>&w=150&h=150): players get their own UserId when their record
	is created (CharacterService); a bot gets the user whose avatar it wears when its template is
	published (cleared for generated / mannequin looks).
	Templates are sanitised and normalised by TemplateBuilder (no scripts, sounds or effects, nothing
	collides/queries/touches, no name/health display, one body height, no giant accessories).
	Gameplay never reads them: hurtboxes stay logical (ARCHITECTURE §9).

	Public API (additive):
	  TemplateReady: Signal<(combatantId: number, template: Model)>   -- combatantId 0 = Default
	  :GetTemplate(combatantId): Model?        :GetDefaultTemplate(): Model?
	  :IsPending(combatantId): boolean         :WaitForTemplate(combatantId, timeout?): Model?  (yields)
	  :GetRandomPoolStats(): AvatarPool.Stats?
	  (Chat 36) :GetLook(combatantId): Wardrobe.Wear?     -- what a bot wears: Source, UserId
	            :GetFriendStats(): FriendStats?            :SetFriendShare(share: number?)  (tests; nil = config)
	  (Chat 44) :StageBotLooks(count)                      -- keep `count` bot looks prebuilt (RotationService)
	            :GetStagedLooks(): StagedStats             -- diagnostics of the prebuilt looks
	(2026-11-06) :GetVettingStats(): AssetVetting.Stats?  -- broken items kept off bot looks (nil = switched off)
	(2026-11-06, live audit) Bots never wear items whose assets fail to load for everyone (AssetVetting,
	AvatarConfig.AssetVetting). The pools drop broken catalog items in their background loop; the build
	jobs drop accessories whose mesh / texture is broken. Neither runs on a bot's spawn path. Players' own
	avatars are untouched.
	(2026-11-08, user request; reference/avatar_r6) Templates are R6 by default (RigChoice). A player's Settings AVATAR TYPE can
	pick R15: a changed setting or a late profile rebuilds their template and clients swap straight to it (DataService
	SettingsChanged / ProfileLoaded -> scheduleRigRefresh). AvatarConfig.Rig.Enabled = false is the rollback (R15 for everyone).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local RigChoice = require(ReplicatedStorage.Shared.Characters.RigChoice)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Types = require(ReplicatedStorage.Shared.Types.Core)

local CharacterService = require(script.Parent.CharacterService)
local AssetVetting = require(script.AssetVetting) -- (2026-11-06, live audit) broken items off bot looks
local AvatarPool = require(script.AvatarPool)
local BuildLanes = require(script.BuildLanes)
local FriendSource = require(script.FriendSource)
local LookStage = require(script.LookStage)
local TemplateBuilder = require(script.TemplateBuilder)
local Wardrobe = require(script.Wardrobe)
local RigAccess = require(script.RigAccess) -- (audit 2026-11-12, shared#47) who may pick R15: a server-only list

type Combatant = Types.Combatant
type Info = TemplateBuilder.Info

type Job = {
	Id: number, -- 0 = the Default template
	UserId: number,
	Kind: TemplateBuilder.Kind,
	Cancelled: boolean,
	Pick: Wardrobe.Pick?, -- (Chat 36) bots: the real avatar the template was built from
	Source: TemplateBuilder.Source?, -- what the built template shows
	RetryOnly: boolean?, -- (Chat 38) a player's background re-fetch: publishes only a real description
}

-- (Chat 36) A bot changing look: built in the background, published while the bot is unseen.
type Swap = {
	Id: number,
	Kind: "Friend" | "Random",
	Job: Job,
	Template: Model?,
	Deadline: number?, -- os.clock() after which it is published even while the bot is alive
}

export type FriendStats = {
	Enabled: boolean,
	Share: number,
	Bots: number,
	Target: number, -- bots that should wear friends' avatars now
	Wearing: number, -- bots wearing (or about to wear) a friend's avatar
	Swaps: number, -- look changes waiting for their bot to be unseen
	Source: FriendSource.Stats?,
	Pool: AvatarPool.Stats?,
}

-- (Chat 44) A prebuilt bot look: its template and the real avatar it was built from.
type Staged = { Template: Model, Pick: Wardrobe.Pick }

-- (Chat 44) Diagnostics of the prebuilt bot looks (GetStagedLooks): the stock now and totals since boot.
export type StagedStats = {
	Target: number, -- looks to keep prebuilt (StageBotLooks)
	Ready: number, -- waiting in the Avatars folder for a bot
	Building: number,
	Friends: number, -- friends' looks ready or being built
	Built: number, -- prebuilt looks finished
	Handed: number, -- taken by a registering bot from the stock
	Adopted: number, -- finished late and given to a bot that was still waiting for its own look
	Discarded: number, -- dropped (target lowered, a present player's avatar, cancelled)
	Failed: number, -- no look could be drawn or built
}

local log = Log.new("AvatarService")

local DEFAULT_ID = 0
local TEMPLATE_ATTR = RigContract.TemplateAttributes
-- (Chat 44) Prebuilt bot looks: builds in flight at once, seconds between two build starts (the template
-- builder's CPU work stays spread out), the name prefix of a ready look in the Avatars folder (clients only
-- use templates named by a CombatantId or Default) and the largest stock StageBotLooks accepts.
local STAGE_MAX_BUILDING = 2
local STAGE_START_GAP = 0.3
local STAGED_PREFIX = "Staged"
local MAX_STAGED = 64

local AvatarService = {
	Name = "AvatarService",
	Dependencies = { "CharacterService" },

	TemplateReady = Signal.new() :: Types.Signal<number, Model>,
}

local folder: Folder? = nil
local templates: { [number]: Model? } = {}
local jobs: { [number]: Job } = {}
local queue: { Job } = {}
local running: BuildLanes.Counts = { Priority = 0, Bot = 0 } -- (Chat 38) builds per lane
local LANE_LIMITS: BuildLanes.Counts = {
	Priority = AvatarConfig.MaxConcurrentPlayerBuilds,
	Bot = AvatarConfig.MaxConcurrentBuilds,
}
local retryRounds: { [number]: number } = {} -- (Chat 38) combatant id -> background re-fetches so far
local started = false
local stopping = false
local descriptions: { [number]: HumanoidDescription } = {}
local RANDOM = AvatarConfig.RandomAvatars
local FRIENDS = AvatarConfig.Friends
local VETTING = AvatarConfig.AssetVetting
local randomPool: AvatarPool.Pool? = nil -- created in Init, started in Start
local friendPool: AvatarPool.Pool? = nil
local friendSource: FriendSource.Source? = nil
local wardrobe: Wardrobe.Wardrobe? = nil
local vetter: AssetVetting.Vetter? = nil -- (2026-11-06) created in Init while AvatarConfig.AssetVetting.Enabled
local swaps: { [number]: Swap } = {}
local swapBuilding = false
local connections: { RBXScriptConnection } = {}
-- (Chat 44) prebuilt bot looks
local stage = LookStage.new()
local stageJobs: { [number]: Job } = {} -- build serial -> its job (cancelled at Stop)
local stagePumpQueued = false
local stageTimerArmed = false
local lastStageStart = -math.huge
local stageTotals = { Built = 0, Handed = 0, Adopted = 0, Discarded = 0, Failed = 0 }

--------------------------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------------------------

-- (yields) The player's HumanoidDescription, retried with backoff and cached per UserId.
local function fetchDescription(userId: number): HumanoidDescription?
	local cached: HumanoidDescription? = descriptions[userId]
	if cached ~= nil then
		return cached
	end
	local fetch = AvatarConfig.Fetch
	for attempt = 1, fetch.Attempts do
		local ok, result = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId) -- (audit 2026-11-13, round 5: server_meta#53)
		if ok and typeof(result) == "Instance" and (result :: Instance):IsA("HumanoidDescription") then
			local description = result :: HumanoidDescription
			-- (audit 2026-11-13, Lows: server_meta#51) cached only while the player is in the server: their entry goes when they leave
			-- (onPlayerRemoving), and a fetch that finishes after that must not bring the old look back for a rejoin
			if Players:GetPlayerByUserId(userId) ~= nil then
				descriptions[userId] = description
			end
			return description
		end
		log:Warn("GetHumanoidDescriptionFromUserId(%d) attempt %d/%d failed: %s", userId, attempt, fetch.Attempts, tostring(result))
		if attempt < fetch.Attempts and not stopping then
			task.wait(fetch.Backoff[math.min(attempt, #fetch.Backoff)])
		end
	end
	return nil
end

-- (2026-11-08) DataService, required late (specs run AvatarService without it); nil when it is not there.
local dataServiceModule: any = nil
local function dataService(): any
	if dataServiceModule == nil then
		local ok, loaded = pcall(function(): any
			return require(script.Parent.DataService) :: any
		end)
		dataServiceModule = if ok then loaded else false
	end
	return dataServiceModule or nil
end

-- (2026-11-08) The body this player wears: their AvatarRig setting through RigChoice (R6 while the profile is not loaded).
local function playerRig(userId: number): RigChoice.Rig
	local player = Players:GetPlayerByUserId(userId)
	local setting: any = nil
	local data = dataService()
	if player ~= nil and data ~= nil then
		local ok, view = pcall(data.GetView, data, player)
		if ok and type(view) == "table" and type(view.Settings) == "table" then
			setting = view.Settings.AvatarRig
		end
	end
	local isAdmin = player ~= nil and player:GetAttribute(Keys.PlayerAttributes.IsAdmin) == true
	return RigChoice.forPlayer(setting, userId, isAdmin, RigAccess.Config) -- (audit 2026-11-12, shared#47) the server-only list
end

-- (yields) Builds from a description, retrying transient asset failures.
local function buildWithAttempts(description: HumanoidDescription, info: Info, job: Job): Model?
	info.Rig = if job.Kind == "Player" and job.UserId > 0 then playerRig(job.UserId) else RigChoice.forBots() -- (2026-11-08)
	for attempt = 1, AvatarConfig.BuildAttempts do
		if job.Cancelled then
			return nil
		end
		local template, why = TemplateBuilder.build(description, info)
		if template ~= nil then
			return template
		end
		log:Warn("avatar template for combatant %d (%s) attempt %d failed: %s", job.Id, info.Source, attempt, tostring(why))
		-- (audit 2026-11-13, Lows: server_meta#52) a short backoff before the next attempt (transient asset failures)
		if attempt < AvatarConfig.BuildAttempts and not stopping then
			task.wait(AvatarConfig.BuildRetryWait)
		end
	end
	return nil
end

local function seedOf(job: Job): number
	if job.Id == DEFAULT_ID then
		return AvatarConfig.DefaultSeed
	elseif job.UserId > 0 then
		return job.UserId
	end
	return job.Id * 7919 + 17
end

local function botIds(): { number }
	local ids: { number } = {}
	for _, combatant in CharacterService:GetCombatants() do
		if combatant.Kind == "Bot" then
			table.insert(ids, combatant.Id)
		end
	end
	table.sort(ids)
	return ids
end

-- (2026-11-06, live audit) A bot template loses the accessories whose mesh / texture fails to load for
-- everyone (AssetVetting). It runs in the build job, never on a bot's spawn path, and yields only for
-- uncached legacy content ids (at most AvatarConfig.AssetVetting.Timeout).
local function vetTemplate(template: Model, job: Job)
	local checker = vetter
	if checker == nil then
		return
	end
	local ok, result = pcall(function(): number
		return checker:VetTemplate(template)
	end)
	if not ok then
		log:Warn("asset vetting of combatant %d's look failed: %s", job.Id, tostring(result))
		return
	end
	local dropped = result :: number
	if dropped > 0 then
		local count = template:GetAttribute(TEMPLATE_ATTR.AccessoryCount)
		local before = template:GetAttribute(TEMPLATE_ATTR.DroppedAccessories)
		template:SetAttribute(TEMPLATE_ATTR.AccessoryCount, math.max(0, (if type(count) == "number" then count else dropped) - dropped))
		template:SetAttribute(TEMPLATE_ATTR.DroppedAccessories, (if type(before) == "number" then before else 0) + dropped)
	end
end

-- (yields) A bot's template from a picked real avatar; the look is freed again when the build fails.
local function buildFrom(pick: Wardrobe.Pick, info: Info, job: Job): Model?
	info.Source = pick.Source
	local template = buildWithAttempts(pick.Description, info, job)
	pick.Description:Destroy()
	if template ~= nil and not job.Cancelled then
		vetTemplate(template, job) -- (2026-11-06) broken accessories off the look
	end
	local closet = wardrobe
	if template == nil then
		if closet ~= nil then
			closet:Abandon(job.Id, pick)
		end
		return nil
	end
	job.Pick = pick
	return template
end

-- (yields) A bot's real avatar: a friend's while the share wants one and one is ready, else random.
local function buildBot(info: Info, job: Job): Model?
	local closet = wardrobe
	if closet == nil then
		return nil
	end
	if FRIENDS.Enabled and closet:WantsFriend(#botIds()) then
		local pick = closet:TakeFriend(job.Id)
		if pick ~= nil then
			local template = buildFrom(pick, info, job)
			if template ~= nil then
				return template
			end
		end
	end
	for _ = 1, RANDOM.Attempts do
		if job.Cancelled then
			return nil
		end
		local pick = closet:TakeRandom(job.Id, RANDOM.TakeTimeout)
		if pick == nil then
			return nil -- offline or nothing fetched in time: generated fallback
		end
		local template = buildFrom(pick, info, job)
		if template ~= nil then
			return template
		end
	end
	return nil
end

-- (yields) player description / real avatar (bots) -> generated avatar -> mannequin.
local function runJob(job: Job): Model?
	local info: Info = { CombatantId = job.Id, UserId = math.max(job.UserId, 0), Kind = job.Kind, Source = "Description" }
	local template: Model? = nil
	if job.Kind == "Player" and job.UserId > 0 then
		local description = fetchDescription(job.UserId)
		if description ~= nil then
			template = buildWithAttempts(description, info, job)
		end
		if job.RetryOnly then
			job.Source = if template ~= nil then info.Source else nil
			return template -- a background re-fetch never republishes a fallback
		end
	elseif job.Kind == "Bot" then
		info.Source = "Random"
		info.UserId = 0 -- the template never names the source user (AvatarUserId on the record, for thumbnails)
		template = buildBot(info, job)
	end
	if template == nil and not job.Cancelled then
		info.Source = "Generated"
		local description = TemplateBuilder.generatedDescription(seedOf(job))
		template = buildWithAttempts(description, info, job)
		description:Destroy()
	end
	if template == nil and not job.Cancelled then
		info.Source = "Mannequin"
		template = TemplateBuilder.buildMannequin(info, seedOf(job))
		log:Warn("combatant %d gets the mannequin avatar (Roblox could not build one)", job.Id)
	end
	job.Source = info.Source
	return template
end

-- (Chat 36) The bot's AvatarUserId record attribute: whose avatar it wears (nil: a made-up look). (audit 2026-11-13,
-- decision 3 / server_meta#14) a friend's look (source "Friend") leaves it unset while AvatarConfig.HideFriendIds is on.
local function setAvatarUserId(id: number, userId: number?, source: string?)
	local combatant = CharacterService:GetCombatant(id)
	if combatant ~= nil and combatant.Kind == "Bot" then
		local shown = if source == "Friend" and AvatarConfig.HideFriendIds == true then nil else userId
		combatant.Record:SetAttribute(Keys.CombatantAttributes.AvatarUserId, shown)
	end
end

local function publish(job: Job, template: Model)
	local parent = folder
	if job.Cancelled or parent == nil then
		template:Destroy()
		local pick = job.Pick
		local closet = wardrobe
		if pick ~= nil and closet ~= nil then
			closet:Abandon(job.Id, pick)
		end
		return
	end
	local previous: Model? = templates[job.Id]
	templates[job.Id] = template
	template.Parent = parent
	-- (Chat 38) the old look goes only once the new one is in the folder: clients swap straight from one
	-- avatar to the other (no Default avatar in between)
	if previous ~= nil and previous ~= template then
		previous:Destroy()
	end
	if job.Kind == "Bot" then
		local closet = wardrobe
		if closet ~= nil then
			closet:Confirm(job.Id, job.Pick, job.Source)
		end
		setAvatarUserId(job.Id, if job.Pick then job.Pick.UserId else nil, if job.Pick then job.Pick.Source else nil)
	end
	AvatarService.TemplateReady:Fire(job.Id, template)
end

local pump: () -> ()
local enqueue: (job: Job, front: boolean?) -> ()
local scheduleStagePump: () -> ()

--[[
	(Chat 38) A player wearing a fallback look (their description could not be fetched): try the fetch again
	later (BuildLanes.retryDelay over Fetch.RetryAfter), while they are still here and nothing else builds
	their template. Only a real description is published (RetryOnly).
]]
local function scheduleRetry(job: Job)
	if job.Kind ~= "Player" or job.UserId <= 0 or stopping then
		return
	end
	local round = (retryRounds[job.Id] or 0) + 1
	local delay = BuildLanes.retryDelay(round, AvatarConfig.Fetch.RetryAfter, AvatarConfig.Fetch.RetryRepeats)
	if delay == nil then
		log:Warn("combatant %d keeps a fallback avatar: user %d could not be fetched", job.Id, job.UserId)
		return
	end
	retryRounds[job.Id] = round
	task.delay(delay, function()
		if stopping or retryRounds[job.Id] ~= round or jobs[job.Id] ~= nil then
			return
		end
		local combatant = CharacterService:GetCombatant(job.Id)
		if combatant == nil or combatant.Player == nil or combatant.Player.UserId ~= job.UserId then
			return
		end
		enqueue({ Id = job.Id, UserId = job.UserId, Kind = "Player", Cancelled = false, Pick = nil, Source = nil, RetryOnly = true }, true)
	end)
end

--[[
	(2026-11-08, R6 / R15 choice) Rebuilds a player's template when it is not the body they should wear: after a saved
	Settings change, a profile that loaded after the first build, or a build that finished meanwhile. Waits ChangeDelay and
	holds one refresh per player, so spamming the setting costs one rebuild per ChangeDelay. A Mannequin (Roblox could not
	build any avatar) is always R15 and never rebuilt for this.
]]
local rigRefreshing: { [Player]: boolean } = {}

local function refreshRig(player: Player)
	for _, combatant in CharacterService:GetCombatants() do
		if combatant.Player == player then
			local template = templates[combatant.Id]
			if
				template ~= nil
				and jobs[combatant.Id] == nil
				and template:GetAttribute(TEMPLATE_ATTR.Source) ~= "Mannequin"
				and template:GetAttribute(TEMPLATE_ATTR.RigType) ~= playerRig(player.UserId)
			then
				enqueue({ Id = combatant.Id, UserId = player.UserId, Kind = "Player", Cancelled = false, Pick = nil, Source = nil }, true)
			end
		end
	end
end

local function scheduleRigRefresh(player: Player)
	if rigRefreshing[player] or not RigChoice.isEnabled() then
		return
	end
	rigRefreshing[player] = true
	task.delay(AvatarConfig.Rig.ChangeDelay, function()
		rigRefreshing[player] = nil
		if not stopping and player.Parent == Players then
			refreshRig(player)
		end
	end)
end

local function work(job: Job)
	local ok, result = pcall(runJob, job)
	if not ok then
		log:Error("avatar template for combatant %d crashed: %s", job.Id, tostring(result))
	elseif result ~= nil then
		-- (audit 2026-11-13, Lows: server_meta#52) publish runs protected too: an error there must not skip the lane release below
		-- (a leaked build slot)
		local published, problem = pcall(publish, job, result :: Model)
		if not published then
			log:Error("avatar template for combatant %d could not be published: %s", job.Id, tostring(problem))
		end
	end
	if jobs[job.Id] == job then
		jobs[job.Id] = nil
	end
	-- (Chat 38) a player without their real avatar (fallback published, or a failed re-fetch): later again
	if job.Kind == "Player" and not job.Cancelled and job.Source ~= "Description" then
		scheduleRetry(job)
	elseif job.Kind == "Player" and job.Source == "Description" then
		retryRounds[job.Id] = nil
	end
	if job.Kind == "Player" and not job.Cancelled then
		local owner = Players:GetPlayerByUserId(job.UserId)
		if owner ~= nil then
			scheduleRigRefresh(owner) -- (2026-11-08) the setting may have changed while this one built
		end
	end
	local lane = BuildLanes.lane(job.Kind)
	running[lane] -= 1
	pump()
	scheduleStagePump() -- (Chat 44) prebuilt looks wait for an idle bot lane
end

pump = function()
	if not started or stopping then
		return
	end
	while #queue > 0 do
		local index = BuildLanes.pick(queue, running, LANE_LIMITS)
		if index == nil then
			return
		end
		local job = table.remove(queue, index) :: Job
		if job.Cancelled then
			continue
		end
		local lane = BuildLanes.lane(job.Kind)
		running[lane] += 1
		task.spawn(work, job)
	end
end

enqueue = function(job: Job, front: boolean?)
	local existing = jobs[job.Id]
	if existing ~= nil then
		existing.Cancelled = true
	end
	jobs[job.Id] = job
	if front then
		table.insert(queue, 1, job)
	else
		table.insert(queue, job)
	end
	pump()
end

--------------------------------------------------------------------------------------------------
-- Prebuilt bot looks (Chat 44): a new round's bots wear their real avatars from its Intro
--------------------------------------------------------------------------------------------------

local function isPresentUser(userId: number?): boolean
	local source = friendSource
	return userId ~= nil and source ~= nil and source:IsPresent(userId)
end

-- A prebuilt look no bot will wear: the template goes, the look is free again.
local function discardStaged(template: Model?, pick: Wardrobe.Pick)
	if template ~= nil then
		template:Destroy()
	end
	local closet = wardrobe
	if closet ~= nil then
		closet:Discard(pick)
	end
	stageTotals.Discarded += 1
end

--[[
	Bot `id` wears the prebuilt `template` at once (its own build, if any, is cancelled). The template gets
	the bot's CombatantId as its name before the bot's character can exist (a ready look is renamed where it
	is; a fresh one is parented under its final name), so clients bind the puppet to the real avatar.
]]
local function wearStaged(id: number, template: Model, pick: Wardrobe.Pick)
	local job = jobs[id]
	if job ~= nil then
		job.Cancelled = true
		jobs[id] = nil
	end
	template.Name = tostring(id)
	template:SetAttribute(TEMPLATE_ATTR.CombatantId, id)
	local previous = templates[id]
	templates[id] = template
	template.Parent = folder
	if previous ~= nil and previous ~= template then
		previous:Destroy()
	end
	local closet = wardrobe
	if closet ~= nil then
		closet:Adopt(id, pick)
	end
	setAvatarUserId(id, pick.UserId, pick.Source)
	AvatarService.TemplateReady:Fire(id, template)
end

-- The oldest ready prebuilt look for a registering bot (a look of a player who is in the server now is dropped).
local function takeStaged(): Staged?
	while true do
		local look = stage:Take()
		if look == nil then
			return nil
		end
		local item = look.Item :: Staged
		if item.Template.Parent ~= nil and not isPresentUser(item.Pick.UserId) then
			stageTotals.Handed += 1
			return item
		end
		discardStaged(item.Template, item.Pick)
	end
end

-- The oldest registered bot that still waits for its first look (its build queued or running, no template).
local function waitingBot(): number?
	local best: number? = nil
	for id, job in jobs do
		if job.Kind == "Bot" and not job.Cancelled and templates[id] == nil and (best == nil or id < (best :: number)) then
			best = id
		end
	end
	return best
end

-- A finished prebuilt look: to a bot still waiting for its own, else into the stock while it has room.
local function placeStaged(serial: number, template: Model, pick: Wardrobe.Pick)
	if stopping or folder == nil or isPresentUser(pick.UserId) then
		discardStaged(template, pick)
		return
	end
	local waiting = waitingBot()
	if waiting ~= nil then
		stageTotals.Adopted += 1
		wearStaged(waiting, template, pick)
		return
	end
	if not stage:HasRoom() then
		discardStaged(template, pick)
		return
	end
	-- on the clients early (assets and all): only a rename is left when a bot takes it
	template.Name = STAGED_PREFIX .. tostring(serial)
	template.Parent = folder
	stage:Add({ Serial = serial, Source = pick.Source, Item = { Template = template, Pick = pick } :: Staged })
end

--[[
	(yields) One prebuilt look: a friend's while `wanted` is Friend and one is ready, else a random real
	avatar (up to RandomAvatars.Attempts descriptions), built like a bot's template but worn by no bot yet.
]]
local function buildStaged(serial: number, wanted: LookStage.Source)
	local job: Job = { Id = 0, UserId = 0, Kind = "Bot", Cancelled = false, Pick = nil, Source = nil }
	stageJobs[serial] = job
	local closet = wardrobe
	local template: Model? = nil
	local chosen: Wardrobe.Pick? = nil
	local holding: Wardrobe.Pick? = nil -- drawn, not built yet (freed if the build crashes)
	local ok, problem = pcall(function(): boolean
		local source: LookStage.Source = wanted
		local tries = 0
		while closet ~= nil and not job.Cancelled and tries < RANDOM.Attempts do
			local pick = closet:Draw(source, RANDOM.TakeTimeout)
			if pick == nil then
				if source == "Friend" then
					source = "Random" -- no friend's look ready after all
					continue
				end
				return false -- offline, or nothing fetched in time
			end
			tries += 1
			holding = pick
			local info: Info = { CombatantId = 0, UserId = 0, Kind = "Bot", Source = pick.Source }
			local built = buildWithAttempts(pick.Description, info, job)
			pick.Description:Destroy()
			holding = nil
			if built ~= nil then
				vetTemplate(built, job) -- (2026-11-06) broken accessories off the prebuilt look
			end
			if built ~= nil then
				template, chosen = built, pick
				return true
			end
			closet:Discard(pick)
			source = "Random"
		end
		return false
	end)
	stageJobs[serial] = nil
	stage:Finish(serial)
	if not ok then
		log:Warn("prebuilt bot look %d crashed: %s", serial, tostring(problem))
		local drawn = holding
		if drawn ~= nil and closet ~= nil then
			closet:Discard(drawn)
		end
	end
	local built, pick = template, chosen
	if built ~= nil and pick ~= nil then
		if job.Cancelled then
			discardStaged(built, pick)
		else
			stageTotals.Built += 1
			placeStaged(serial, built, pick)
		end
	else
		stageTotals.Failed += 1
	end
	scheduleStagePump()
end

-- Registered bots' own builds come first: a prebuilt look starts only while the bot lane is idle.
local function botLaneIdle(): boolean
	if running.Bot > 0 then
		return false
	end
	for _, job in queue do
		if job.Kind == "Bot" and not job.Cancelled then
			return false
		end
	end
	return true
end

-- Starts prebuilt looks up to the target: paced (STAGE_START_GAP), at most STAGE_MAX_BUILDING at once.
local function stagePump()
	if not started or stopping then
		return
	end
	local closet = wardrobe
	if closet == nil then
		return
	end
	while stage:CanStart(STAGE_MAX_BUILDING) and botLaneIdle() do
		local gap = lastStageStart + STAGE_START_GAP - os.clock()
		if gap > 0 then
			if not stageTimerArmed then
				stageTimerArmed = true
				task.delay(gap, function()
					stageTimerArmed = false
					stagePump()
				end)
			end
			return
		end
		lastStageStart = os.clock()
		local source = friendSource
		local friendReady = FRIENDS.Enabled and closet:HasFriendLook() and source ~= nil and source:HasHumans()
		local wanted: LookStage.Source = stage:NextSource(closet:GetShare(), friendReady)
		local serial = stage:Begin(wanted)
		task.spawn(function()
			buildStaged(serial, wanted)
		end)
	end
end

scheduleStagePump = function()
	if stagePumpQueued or stopping then
		return
	end
	stagePumpQueued = true
	task.defer(function()
		stagePumpQueued = false
		stagePump()
	end)
end

-- Ready prebuilt looks of players who joined the server meanwhile go (a bot never looks like a present player).
local function purgeStaged()
	for _, look in stage:Remove(function(look: LookStage.Look): boolean
		return isPresentUser((look.Item :: Staged).Pick.UserId)
	end) do
		local item = look.Item :: Staged
		discardStaged(item.Template, item.Pick)
	end
end

--------------------------------------------------------------------------------------------------
-- Look changes (Chat 36): friends' share and bots dressed as players who joined
--------------------------------------------------------------------------------------------------

local function isAlive(id: number): boolean
	local ok, state = pcall(CharacterService.GetState, CharacterService, id)
	return ok and CharacterState.GetInfo(state).Alive == true
end

local function dropSwap(swap: Swap)
	if swaps[swap.Id] == swap then
		swaps[swap.Id] = nil
	end
	swap.Job.Cancelled = true
	local template = swap.Template
	swap.Template = nil
	if template ~= nil then
		template:Destroy()
	end
	local pick = swap.Job.Pick
	local closet = wardrobe
	if pick ~= nil and closet ~= nil then
		closet:Abandon(swap.Id, pick)
	end
end

local function commitSwap(swap: Swap)
	if swaps[swap.Id] ~= swap or swap.Template == nil then
		return
	end
	if CharacterService:GetCombatant(swap.Id) == nil or templates[swap.Id] == nil then
		dropSwap(swap)
		return
	end
	swaps[swap.Id] = nil
	local template = swap.Template :: Model
	swap.Template = nil
	publish(swap.Job, template)
end

-- Publishes a built look change while its bot is unseen (dead, respawning, not spawned) or late.
local function tryCommit(id: number)
	local swap = swaps[id]
	if swap ~= nil and swap.Template ~= nil and (not isAlive(id) or (swap.Deadline ~= nil and os.clock() >= swap.Deadline)) then
		commitSwap(swap)
	end
end

-- (yields) The new look of a changing bot.
local function buildSwap(swap: Swap): Model?
	local closet = wardrobe
	if closet == nil then
		return nil
	end
	local job = swap.Job
	local info: Info = { CombatantId = swap.Id, UserId = 0, Kind = "Bot", Source = "Random" }
	local pick = if swap.Kind == "Friend" then closet:TakeFriend(swap.Id) else closet:TakeRandom(swap.Id, RANDOM.TakeTimeout)
	if pick ~= nil then
		local template = buildFrom(pick, info, job)
		job.Source = info.Source
		return template
	end
	if swap.Kind ~= "Random" or job.Cancelled then
		return nil
	end
	-- the bot must stop looking like a player in the server and no random look is ready: generated
	info.Source = "Generated"
	local description = TemplateBuilder.generatedDescription(seedOf(job) + 1)
	local template = buildWithAttempts(description, info, job)
	description:Destroy()
	job.Source = "Generated"
	return template
end

local function startSwap(id: number, kind: "Friend" | "Random", deadline: number?)
	local job: Job = { Id = id, UserId = 0, Kind = "Bot", Cancelled = false, Pick = nil, Source = nil }
	local swap: Swap = { Id = id, Kind = kind, Job = job, Template = nil, Deadline = deadline }
	swaps[id] = swap
	swapBuilding = true
	task.spawn(function()
		local ok, result = pcall(buildSwap, swap)
		swapBuilding = false
		if not ok then
			log:Warn("look change of bot %d crashed: %s", id, tostring(result))
		end
		if swaps[id] ~= swap then
			if ok and result ~= nil then
				(result :: Model):Destroy()
			end
			return -- dropped meanwhile (the bot left)
		end
		if not ok or result == nil or job.Cancelled then
			if ok and result ~= nil then
				(result :: Model):Destroy()
			end
			dropSwap(swap)
			return
		end
		swap.Template = result :: Model
		tryCommit(id) -- a bot that is dead right now changes at once
	end)
end

-- One redress round (every Friends.RedressInterval): publish ready changes of unseen bots, then
-- start at most one new change (bots dressed as a present player first, then the friends' share).
local function redressStep()
	local closet = wardrobe
	if closet == nil or stopping then
		return
	end
	-- (Chat 44) prebuilt looks: none of a player who joined meanwhile; top the stock up (backstop)
	purgeStaged()
	scheduleStagePump()
	local waiting: { number } = {}
	for id in swaps do
		table.insert(waiting, id)
	end
	for _, id in waiting do
		tryCommit(id)
	end
	if swapBuilding then
		return
	end
	local bots = botIds()
	for _, player in Players:GetPlayers() do
		for _, botId in closet:WearersOf(player.UserId) do
			if swaps[botId] == nil and templates[botId] ~= nil then
				startSwap(botId, "Random", os.clock() + FRIENDS.PresentWearerMaxWait)
				return
			end
		end
	end
	if not FRIENDS.Enabled or not closet:HasFriendLook() or not closet:WantsFriend(#bots) then
		return
	end
	local candidates: { Wardrobe.Candidate } = {}
	for _, id in bots do
		local worn = closet:GetWear(id)
		if worn ~= nil and swaps[id] == nil and templates[id] ~= nil then
			table.insert(candidates, { Id = id, Source = worn.Source, Alive = isAlive(id) })
		end
	end
	local chosen = Wardrobe.pickRedress(candidates)
	if chosen ~= nil then
		startSwap(chosen, "Friend", nil)
	end
end

--------------------------------------------------------------------------------------------------
-- Combatants and humans
--------------------------------------------------------------------------------------------------

local function userIdOf(combatant: Combatant): number
	local player = combatant.Player
	if player ~= nil then
		return player.UserId
	end
	local value = combatant.Record:GetAttribute(Keys.CombatantAttributes.UserId)
	return if type(value) == "number" then value else 0
end

local function templateOf(id: number): Model?
	return templates[id]
end

local function jobOf(id: number): Job?
	return jobs[id]
end

local function onCombatantAdded(combatant: Combatant)
	if templateOf(combatant.Id) ~= nil or jobOf(combatant.Id) ~= nil then
		return
	end
	local kind: TemplateBuilder.Kind = if combatant.Kind == "Player" then "Player" else "Bot"
	if kind == "Bot" then
		-- (Chat 44) a prebuilt look: the bot wears its real avatar at once (the stock refills in the background)
		local staged = takeStaged()
		if staged ~= nil then
			wearStaged(combatant.Id, staged.Template, staged.Pick)
			scheduleStagePump()
			return
		end
	end
	-- (Chat 38) a player's own avatar first (its own lane too: BuildLanes)
	enqueue({ Id = combatant.Id, UserId = userIdOf(combatant), Kind = kind, Cancelled = false, Pick = nil, Source = nil }, kind == "Player")
end

local function onCombatantRemoving(combatant: Combatant)
	retryRounds[combatant.Id] = nil
	local job = jobOf(combatant.Id)
	if job ~= nil then
		job.Cancelled = true
		jobs[combatant.Id] = nil
	end
	local swap = swaps[combatant.Id]
	if swap ~= nil then
		dropSwap(swap)
	end
	local closet = wardrobe
	if closet ~= nil then
		closet:Remove(combatant.Id)
	end
	local template = templateOf(combatant.Id)
	if template ~= nil then
		templates[combatant.Id] = nil
		template:Destroy()
	end
end

-- A bot changing look is published once it dies (after RedressDelay, still unseen).
local function onStateChanged(combatant: Combatant, newState: number)
	local swap = swaps[combatant.Id]
	if swap ~= nil and swap.Template ~= nil and not CharacterState.GetInfo(newState).Alive then
		task.delay(FRIENDS.RedressDelay, tryCommit, combatant.Id)
	end
end

-- (audit 2026-11-12, shared#47) Clients get a yes / no, never the R15 list: the player attribute CanPickR15 (FinalLayout
-- shows the AVATAR TYPE row from it), set at join and again whenever the player's IsAdmin changes.
local CAN_PICK_R15 = Keys.PlayerAttributes.CanPickR15
local rigAccessWatch: { [Player]: RBXScriptConnection } = {}

local function publishRigAccess(player: Player)
	local isAdmin = player:GetAttribute(Keys.PlayerAttributes.IsAdmin) == true
	player:SetAttribute(CAN_PICK_R15, RigChoice.canPickR15(player.UserId, isAdmin, RigAccess.Config))
end

local function onPlayerAdded(player: Player)
	local source = friendSource
	if source ~= nil then
		source:AddHuman(player.UserId)
	end
	if rigAccessWatch[player] == nil then -- (audit 2026-11-12, shared#47)
		rigAccessWatch[player] = player:GetAttributeChangedSignal(Keys.PlayerAttributes.IsAdmin):Connect(function()
			publishRigAccess(player)
		end)
		publishRigAccess(player)
	end
end

local function onPlayerRemoving(player: Player)
	descriptions[player.UserId] = nil -- (audit 2026-11-13, Lows: server_meta#51) a rejoin fetches their current avatar; memory stays bounded
	local source = friendSource
	if source ~= nil then
		source:RemoveHuman(player.UserId)
	end
	local watch = rigAccessWatch[player] -- (audit 2026-11-12, shared#47)
	if watch ~= nil then
		watch:Disconnect()
		rigAccessWatch[player] = nil
	end
end

--------------------------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------------------------

function AvatarService:Init()
	local existing = ReplicatedStorage:FindFirstChild(RigContract.AvatarsFolderName)
	if existing ~= nil then
		existing:Destroy() -- stale runtime folder (never saved with the place; defensive)
	end
	local created = Instance.new("Folder")
	created.Name = RigContract.AvatarsFolderName
	created.Parent = ReplicatedStorage
	folder = created

	CharacterService.CombatantAdded:Connect(onCombatantAdded)
	CharacterService.CombatantRemoving:Connect(onCombatantRemoving)
	CharacterService.StateChanged:Connect(function(combatant: Combatant, newState: number, _oldState: number)
		onStateChanged(combatant, newState)
	end)

	local registry = AvatarPool.newRegistry()
	local source = FriendSource.new({
		MaxPages = FRIENDS.MaxPages,
		PageWait = FRIENDS.PageWait,
		Interval = FRIENDS.Interval,
		RetryAfter = FRIENDS.RetryAfter,
		MaxAttempts = FRIENDS.MaxAttempts,
		CacheSeconds = FRIENDS.CacheSeconds,
		FailedRetryAfter = FRIENDS.FailedRetryAfter, -- (audit 2026-11-13, Lows: server_meta#51) a friend whose avatar failed is tried again
	})
	friendSource = source
	-- (2026-11-06, live audit) One AssetVetting (cache + lookup budget) for both pools and every bot build.
	if VETTING.Enabled then
		vetter = AssetVetting.new({
			DenyIds = VETTING.DenyIds,
			MaxPerMinute = VETTING.MaxPerMinute,
			MaxPerLook = VETTING.MaxPerLook,
			Timeout = VETTING.Timeout,
			LegacyOnly = VETTING.LegacyContentOnly,
			CheckItems = VETTING.CheckItems,
			CheckContent = VETTING.CheckContent,
			MissingSeconds = VETTING.MissingSeconds, -- (audit 2026-11-13, Lows: server_meta#52) a "Missing" answer expires
		})
	end
	-- (yields, the pools' background loops) broken catalog items leave a fetched look
	local function vetDescription(description: HumanoidDescription)
		local checker = vetter
		if checker == nil then
			return
		end
		local ok, problem = pcall(function()
			checker:VetDescription(description)
		end)
		if not ok then
			log:Warn("asset vetting of a pooled look failed: %s", tostring(problem))
		end
	end
	randomPool = AvatarPool.new({
		MinUserId = RANDOM.MinUserId,
		MaxUserId = RANDOM.MaxUserId,
		Target = RANDOM.PoolSize,
		Interval = RANDOM.Interval,
		OfflineAfter = RANDOM.OfflineAfter,
		OfflineInterval = RANDOM.OfflineInterval,
		Registry = registry,
		Vet = vetDescription, -- (2026-11-06) broken items leave pooled looks
		Accept = function(userId: number): boolean
			return not source:IsPresent(userId) -- never the avatar of a player in the server
		end,
	})
	friendPool = AvatarPool.new({
		MinUserId = RANDOM.MinUserId,
		MaxUserId = RANDOM.MaxUserId,
		Target = FRIENDS.PoolSize,
		Interval = FRIENDS.DescriptionInterval,
		OfflineAfter = FRIENDS.OfflineAfter,
		OfflineInterval = FRIENDS.OfflineInterval,
		Registry = registry,
		Vet = vetDescription, -- (2026-11-06) broken items leave pooled looks
		-- (audit 2026-11-13, Lows: server_meta#51) a friend whose avatar could not be fetched goes back to FriendSource (Fail):
		-- handed out again after Friends.FailedRetryAfter instead of never again on this server
		Fetch = function(userId: number): HumanoidDescription?
			local description = AvatarPool.fetchFromRoblox(userId)
			if description == nil then
				source:Fail(userId)
			end
			return description
		end,
		NextId = function(): number?
			return source:NextCandidate()
		end,
		Accept = function(userId: number): boolean
			return source:IsEligible(userId)
		end,
	})
	wardrobe = Wardrobe.new({
		Random = randomPool,
		Friends = friendPool,
		Source = source,
		Registry = registry,
		Share = FRIENDS.Share,
	})
end

function AvatarService:Start()
	started = true
	local pool = randomPool
	if pool ~= nil then
		pool:Start() -- background prefetch of random real avatars for bots
	end
	-- The Default template first: it stands in for everyone whose own avatar is still loading.
	enqueue({ Id = DEFAULT_ID, UserId = 0, Kind = "Default", Cancelled = false, Pick = nil, Source = nil }, true)
	for _, combatant in CharacterService:GetCombatants() do
		onCombatantAdded(combatant)
	end
	pump()

	-- (Chat 36) the humans in the server (no bot looks like one) and, when enabled, their friends
	table.insert(connections, Players.PlayerAdded:Connect(onPlayerAdded))
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
	-- (2026-11-08) a saved Settings change, or a profile that loads after the first build, can change a player's body
	local data = dataService()
	if data ~= nil and RigChoice.isEnabled() then
		table.insert(connections, data.ProfileLoaded:Connect(scheduleRigRefresh) :: any)
		table.insert(connections, data.SettingsChanged:Connect(scheduleRigRefresh) :: any)
	end
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	if FRIENDS.Enabled then
		local source = friendSource
		if source ~= nil then
			source:Start()
		end
		local friends = friendPool
		if friends ~= nil then
			friends:Start()
		end
	end
	task.spawn(function()
		while not stopping do
			task.wait(FRIENDS.RedressInterval)
			if stopping then
				break
			end
			local ok, problem = pcall(function(): string?
				redressStep()
				return nil
			end)
			if not ok then
				log:Warn("redress step failed: %s", tostring(problem))
			end
		end
	end)
end

function AvatarService:Stop()
	stopping = true
	for _, job in jobs do
		job.Cancelled = true
	end
	table.clear(queue)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, swap in swaps do
		swap.Job.Cancelled = true
	end
	-- (Chat 44) prebuilt looks: builds cancelled, ready ones dropped
	for _, job in stageJobs do
		job.Cancelled = true
	end
	stage:SetTarget(0)
	for _, look in stage:Trim() do
		local item = look.Item :: Staged
		discardStaged(item.Template, item.Pick)
	end
	for _, pool in { randomPool, friendPool } do
		if pool ~= nil then
			pool:Stop()
		end
	end
	local source = friendSource
	if source ~= nil then
		source:Stop()
	end
	for _, watch in rigAccessWatch do -- (audit 2026-11-12, shared#47)
		watch:Disconnect()
	end
	table.clear(rigAccessWatch)
end

-- Diagnostics of the random real-avatar pool (bots).
-- (2026-11-06, live audit) What AssetVetting kept off bot looks since boot (nil while switched off).
function AvatarService:GetVettingStats(): AssetVetting.Stats?
	local checker = vetter
	return if checker ~= nil then checker:GetStats() else nil
end

function AvatarService:GetRandomPoolStats(): AvatarPool.Stats?
	local pool = randomPool
	return if pool then pool:GetStats() else nil
end

--------------------------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------------------------

function AvatarService:GetTemplate(combatantId: number): Model?
	if type(combatantId) ~= "number" then
		error("AvatarService:GetTemplate: combatantId must be a number", 2)
	end
	return templates[combatantId]
end

function AvatarService:GetDefaultTemplate(): Model?
	return templates[DEFAULT_ID]
end

-- True while the combatant's template is queued or being built.
function AvatarService:IsPending(combatantId: number): boolean
	return jobOf(combatantId) ~= nil
end

-- (yields) The combatant's template once built (nil after `timeout` seconds, default 30).
function AvatarService:WaitForTemplate(combatantId: number, timeout: number?): Model?
	local deadline = os.clock() + (timeout or 30)
	while templateOf(combatantId) == nil and os.clock() < deadline do
		if jobOf(combatantId) == nil and combatantId ~= DEFAULT_ID and CharacterService:GetCombatant(combatantId) == nil then
			return nil -- neither built nor pending: the combatant is unknown or was removed
		end
		task.wait(0.1)
	end
	return templateOf(combatantId)
end

-- (Chat 36) What a bot wears: Source ("Friend" | "Random" | "Generated" | "Mannequin") and the user
-- id of a real avatar. Nil for players and bots without a published template.
function AvatarService:GetLook(combatantId: number): Wardrobe.Wear?
	if type(combatantId) ~= "number" then
		error("AvatarService:GetLook: combatantId must be a number", 2)
	end
	local closet = wardrobe
	return if closet then closet:GetWear(combatantId) else nil
end

-- (Chat 36) Diagnostics of the friends' avatars.
function AvatarService:GetFriendStats(): FriendStats?
	local closet = wardrobe
	if closet == nil then
		return nil
	end
	local bots = #botIds()
	local swapCount = 0
	for _ in swaps do
		swapCount += 1
	end
	local source = friendSource
	local pool = friendPool
	return {
		Enabled = FRIENDS.Enabled,
		Share = closet:GetShare(),
		Bots = bots,
		Target = if source ~= nil and source:HasHumans() then Wardrobe.target(bots, closet:GetShare()) else 0,
		Wearing = closet:FriendSlots(),
		Swaps = swapCount,
		Source = if source then source:GetStats() else nil,
		Pool = if pool then pool:GetStats() else nil,
	}
end

--[[
	(Chat 44) Keeps `count` bot looks prebuilt for the bots that register next. RotationService asks for the
	next round's bots when a round ends (built during its results and the vote), for 0 once they registered
	and for a few spares while a round plays. Builds run in the background (at most STAGE_MAX_BUILDING at
	once, STAGE_START_GAP apart, only while no registered bot waits for its own build); a ready look waits in
	the Avatars folder as "Staged<n>" and a registering bot takes the oldest at once. Lowering `count` drops
	the newest ready looks beyond it; builds in flight finish and go to a bot still waiting for its look, else
	into the stock while it has room. Friends' looks keep about the friends' share of `count`.
]]
function AvatarService:StageBotLooks(count: number)
	if type(count) ~= "number" or count ~= count or count < 0 or count % 1 ~= 0 or count > MAX_STAGED then
		error(string.format("AvatarService:StageBotLooks: count must be an integer 0..%d", MAX_STAGED), 2)
	end
	stage:SetTarget(count)
	for _, look in stage:Trim() do
		local item = look.Item :: Staged
		discardStaged(item.Template, item.Pick)
	end
	scheduleStagePump()
end

-- (Chat 44) Diagnostics of the prebuilt bot looks: the stock now and the totals since the boot.
function AvatarService:GetStagedLooks(): StagedStats
	local counts = stage:Counts()
	return {
		Target = counts.Target,
		Ready = counts.Ready,
		Building = counts.Building,
		Friends = counts.Friends,
		Built = stageTotals.Built,
		Handed = stageTotals.Handed,
		Adopted = stageTotals.Adopted,
		Discarded = stageTotals.Discarded,
		Failed = stageTotals.Failed,
	}
end

-- (Chat 36, tests) Overrides the friends' share (0..1); nil restores AvatarConfig.Friends.Share.
function AvatarService:SetFriendShare(share: number?)
	if share ~= nil and (type(share) ~= "number" or share < 0 or share > 1) then
		error("AvatarService:SetFriendShare: share must be a number 0..1 or nil", 2)
	end
	local closet = wardrobe
	if closet ~= nil then
		closet:SetShare(share or FRIENDS.Share)
	end
end

return AvatarService

--!strict
--[[
	AvatarConfig — how every combatant's own Roblox avatar becomes its kid form (Chat 18B).

	The server (AvatarService) builds one sanitised R15 template per combatant from its
	HumanoidDescription (bots and failures: generated default avatars), normalised to one body height;
	every client clones it as the kid-form puppet (CharacterVisualController). Visual only: hurtboxes
	stay logical (PlayerConfig.Hurtbox), so nothing here changes gameplay.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

local rgb = Color3.fromRGB

return Immutable.deepFreeze({
	-- Every avatar is scaled (Model:ScaleTo) so that its body — soles to the top of the head,
	-- accessories excluded — is this tall. The logical kid hurtbox is 5.8 studs tall
	-- (PlayerConfig.Hurtbox.KidHeight): hair and hats fill the rest, so what players see matches
	-- what shots hit.
	BodyHeight = 5.3,
	-- A measured body outside this range is a broken rig: the combatant gets a generated avatar.
	MinMeasuredHeight = 1,
	MaxMeasuredHeight = 60,

	-- HumanoidDescription scale clamps, applied before the model is built (narrow ranges: after the
	-- height normalisation every silhouette stays close to the kid hurtbox radius).
	Scales = {
		HeightScale = { Min = 0.95, Max = 1.05 },
		WidthScale = { Min = 0.8, Max = 1 },
		DepthScale = { Min = 0.8, Max = 1 },
		HeadScale = { Min = 0.95, Max = 1.05 },
		BodyTypeScale = { Min = 0, Max = 0.35 },
		ProportionScale = { Min = 0, Max = 0.5 },
	},

	Accessories = {
		-- Removed by type: the ink tank is everyone's back item.
		DropTypes = { "Back" },
		-- Removed when, after the normalisation, a side of the handle is longer than MaxSize, it rises
		-- more than MaxAboveHead above the head, reaches further than MaxReach from the body axis or
		-- hangs lower than MaxBelowFeet under the soles: nobody hides behind a giant hat.
		MaxSize = 4.5,
		MaxAboveHead = 2.6,
		MaxReach = 3,
		MaxBelowFeet = 0.4,
	},

	-- Players:GetHumanoidDescriptionFromUserId: attempts and the waits between them (seconds)
	-- before falling back to a generated avatar. Descriptions are cached per UserId.
	Fetch = {
		Attempts = 3,
		Backoff = { 1, 3 },
		-- (Chat 38) a player whose description could not be fetched wears the generated look meanwhile;
		-- the fetch is tried again after these waits (the last one repeats RetryRepeats more times) and the
		-- real avatar replaces the fallback as soon as it arrives.
		RetryAfter = { 6, 15, 30, 60 },
		RetryRepeats = 8,
	},
	-- Concurrent template builds (CreateHumanoidModelFromDescription loads assets) and attempts per
	-- description before the next fallback (player description -> generated -> mannequin).
	MaxConcurrentBuilds = 2, -- bots
	-- (Chat 38) players and the Default template build on their own lane, never behind the bots' builds.
	MaxConcurrentPlayerBuilds = 3,
	BuildAttempts = 2,

	-- Bots wear random REAL Roblox avatars (user request): AvatarService keeps a background pool of
	-- HumanoidDescriptions of random existing users (AvatarService/AvatarPool), one request every
	-- Interval seconds, skipping missing/terminated users and blank default avatars. Each bot gets a
	-- different pooled avatar; the source user's name is never used (since Chat 36 the user id is the
	-- bot's AvatarUserId record attribute, for headshot thumbnails that match its look).
	RandomAvatars = {
		MinUserId = 1000000,
		MaxUserId = 4000000000, -- dense with existing accounts
		PoolSize = 8, -- descriptions kept ready
		Interval = 0.75,
		OfflineAfter = 15, -- consecutive failures: offline (no web access) -> generated avatars
		OfflineInterval = 10,
		TakeTimeout = 10, -- a bot waits this long for a pooled avatar
		Attempts = 3, -- pooled descriptions tried per bot before the generated fallback
	},

	-- (Chat 36, wave H §4.6, user request) While humans are in the server about Share of the bots wear
	-- avatars of those humans' FRIENDS (Players:GetFriendsAsync, ids only: a friend's name is never
	-- read or shown), the rest random real avatars; friends already in the server are skipped and no
	-- two bots look alike (one look registry for both pools). Bots dressed before the humans came
	-- change look when they die (hidden) until the share is reached; a bot dressed as a player who then
	-- joins the server changes at its next death, or after PresentWearerMaxWait seconds.
	-- AvatarService/FriendSource + Wardrobe.
	Friends = {
		Enabled = true,
		Share = 0.4, -- of the bots (rounded), while at least one human is present
		MaxPages = 2, -- friend-list pages read per human
		PageWait = 0.5, -- seconds between two pages of one list
		Interval = 2, -- seconds between friend-list requests (one human per request)
		RetryAfter = 20, -- seconds before a failed friend-list request is retried
		MaxAttempts = 3, -- friend-list requests per human before giving up for this session
		CacheSeconds = 600, -- a human's friend list is reused for this long (rejoins)
		PoolSize = 4, -- friends' avatars kept ready
		DescriptionInterval = 0.75, -- seconds between friends' avatar requests
		OfflineAfter = 8, -- consecutive failed avatar requests: stop asking often
		OfflineInterval = 15,
		RedressInterval = 2, -- seconds between checks that dress one more bot in a friend's avatar
		RedressDelay = 0.75, -- seconds after a bot's death before its new look is published (unseen)
		PresentWearerMaxWait = 20,
	},

	-- Generated avatars (the Default template; bots and players only when Roblox avatars cannot be
	-- fetched): plain R15 bodies with colours picked deterministically from a seed.
	Generated = {
		Skin = { rgb(255, 204, 153), rgb(234, 184, 146), rgb(204, 142, 105), rgb(160, 95, 53), rgb(124, 92, 70), rgb(86, 66, 54) },
		Shirt = { rgb(245, 245, 245), rgb(52, 58, 72), rgb(239, 184, 56), rgb(33, 84, 185), rgb(196, 40, 28), rgb(91, 154, 76), rgb(107, 50, 124) },
		Pants = { rgb(27, 42, 53), rgb(99, 95, 98), rgb(56, 88, 124), rgb(105, 64, 40), rgb(40, 40, 44) },
	},
	-- Seed of the Default template (shown while a combatant's own avatar loads).
	DefaultSeed = 7,
})

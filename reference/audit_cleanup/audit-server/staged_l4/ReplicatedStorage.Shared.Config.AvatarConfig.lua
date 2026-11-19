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

	-- (audit 2026-11-13, decision 3 / server_meta#14) a bot dressed in a present player's friend's look keeps the LOOK (the
	-- 10-03 pick) but its AvatarUserId record attribute stays unset, so no client learns the friend's UserId (headshots
	-- show the placeholder). false = the old behaviour (the friend's id replicated).
	HideFriendIds = true,

	-- (2026-11-08, user request; reference/avatar_r6) Which body combatants wear. Players get R6 unless their Settings
	-- pick R15 (AVATAR TYPE, SettingsConfig.AvatarRig). Bots: "R6" or "R15". R15Access: "Everyone", or "Special" (only
	-- admins and SpecialUserIds; the Settings row is hidden for the rest and the server ignores their pick).
	-- ChangeDelay: seconds a change waits before the rebuild (at most one rebuild per player per ChangeDelay).
	-- Enabled = false is the rollback: R15 for everyone (the look before 2026-11-08) and no Settings row.
	Rig = {
		Enabled = true,
		Bots = "R6",
		R15Access = "Special", -- (2026-11-08, user pick: "Special people only")
		-- (audit 2026-11-12, shared#47) this list replicates to every client. The server reads AvatarService/RigAccess (which
		-- includes these ids) and publishes CanPickR15; once FinalLayout reads that attribute, move ids there, keep this empty.
		SpecialUserIds = {} :: { number }, -- beyond the admins: UserIds allowed to pick R15
		ChangeDelay = 1,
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
	BuildRetryWait = 1, -- (audit 2026-11-13, Lows: server_meta#52) seconds between two attempts of one build (a short backoff)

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
		-- (audit 2026-11-13, Lows: server_meta#51) a friend whose avatar could not be fetched is handed out again after this
		-- long (behind the friends no bot wore yet); before, never again on that server
		FailedRetryAfter = 120,
		PoolSize = 4, -- friends' avatars kept ready
		DescriptionInterval = 0.75, -- seconds between friends' avatar requests
		OfflineAfter = 8, -- consecutive failed avatar requests: stop asking often
		OfflineInterval = 15,
		RedressInterval = 2, -- seconds between checks that dress one more bot in a friend's avatar
		RedressDelay = 0.75, -- seconds after a bot's death before its new look is published (unseen)
		PresentWearerMaxWait = 20,
	},

	-- (2026-11-06, live audit; reference/live_audit_2026-11-06/fixes/bot_avatars) Bots never wear items whose
	-- assets fail to load for everyone (AvatarService/AssetVetting).
	--   * Pooled looks lose deny-listed catalog items. This runs in AvatarPool's background loop.
	--     CheckItems stays false: GetProductInfo answers HTTP 400 for valid off-sale items (14 of the 15 items it
	--     flagged among 127 friends' avatars on 11-06 rendered fine), and Roblox already leaves truly
	--     moderated items out of a build.
	--   * Built bot templates lose accessories whose mesh / texture is deny-listed, missing or of the wrong asset
	--     type. Example: Roblox's "Brown Hair" 62234425 uses the MESH 81504106 as its texture. This runs in the
	--     build job.
	-- Neither layer runs on a bot's spawn path. Lookups are cached once per id per server, MaxPerMinute shared,
	-- MaxPerLook per look, waited for at most Timeout s. An unanswered lookup keeps the item (fail open).
	-- Players' own avatars are not touched. Enabled = false is the rollback (the old behaviour).
	AssetVetting = {
		Enabled = true,
		CheckItems = false, -- no GetProductInfo lookups for catalog items (see above); deny-listed ones always go
		CheckContent = true, -- look built accessories' content up (deny-listed ones always go)
		LegacyContentOnly = true, -- only legacy "http://www.roblox.com/asset/?id=" content is looked up
		MaxPerMinute = 60,
		MaxPerLook = 16,
		Timeout = 2,
		-- (audit 2026-11-13, Lows: server_meta#52) a "Missing" answer (HTTP 400 / 404 / invalid) is trusted this long, then the
		-- id is looked up again when a look has it; before, for the server's whole life
		MissingSeconds = 600,
		-- Seen failing for everyone in the WIP logs (10-17 .. 11-07). They are dropped without a lookup.
		-- Mesh ids used as textures: 81504106 ("Brown Hair" 62234425), 413143035 ("KittyEars - MP").
		-- The rest are moderated ("Asset is not approved for the requester").
		DenyIds = {
			81504106,
			413143035,
			1565204,
			1588533,
			1593591,
			1593733,
			1608490,
			1621084,
			1625491,
			1657047,
			1668310,
			1705275,
			1739562,
			1775687,
			1821394,
			6652573611,
			7152939724,
			113749057944064,
		},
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

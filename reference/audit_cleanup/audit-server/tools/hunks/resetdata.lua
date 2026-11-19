-- path: ServerScriptService.Server.Services.AdminService.Commands.resetdata
-- High #2 (server_meta#2, server_meta#12): every paid field kept, unlisted fields kept, crate skins kept, a backup of the
-- old profile first (no backup, no reset), the save in pcall, never another admin's data.
return {
	{ [==[⇥(titles build 2026-10-12) Then TitleService:Refresh, so the TitleId attributes drop the old title at once
⇥(a developer gets the Developer title back the same way).
]]]==], [==[⇥(titles build 2026-10-12) Then TitleService:Refresh, so the TitleId attributes drop the old title at once
⇥(a developer gets the Developer title back the same way).
⇥(audit 2026-11-12, server_meta#2 / #12) Every paid field is kept too: Gems (gem packs are Robux products), Currency (coin
⇥packs are Robux products too, Shop v2 D45), Crates / Consumables / Boosts (bought with gems) and CrateLog (the record of
⇥those openings); crate skin copies stay like premium ones. Only the RESET fields are reset: a field added to the profile
⇥later is KEPT until someone lists it (Audit/Server/ResetData fails until every profile field is in KEEP or RESET). First
⇥the old profile is written to the player's backup key (DataService:BackupProfile; no backup, no reset); the save runs in
⇥pcall; another admin's data can't be reset (an admin may reset their own).
]]]==] },
	{ [==[local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ProfileSchema = require(script.Parent.Parent.Parent.DataService.ProfileSchema)

-- Top-level fields the reset leaves alone (everything else takes ProfileSchema.new's value).
local KEEP: { [string]: boolean } = {]==], [==[local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Guards = require(script.Parent.Parent.Guards)
local ProfileSchema = require(script.Parent.Parent.Parent.DataService.ProfileSchema)

-- Top-level fields the reset leaves alone. (audit 2026-11-12, server_meta#2) Every paid field is here; a field in neither
-- list is kept too (never wiped by accident).
local KEEP: { [string]: boolean } = {]==] },
	{ [==[⇥Logins = true,
}
]==], [==[⇥Logins = true,
⇥Gems = true, -- (audit 2026-11-12) gem packs are Robux products
⇥Currency = true, -- (audit 2026-11-12) coin packs are Robux products too (Shop v2 D45)
⇥Crates = true, -- (audit 2026-11-12) bought with gems (or earned: kept either way)
⇥Consumables = true, -- (audit 2026-11-12) bought with gems
⇥Boosts = true, -- (audit 2026-11-12) running boosts, bought with gems
⇥CrateLog = true, -- (audit 2026-11-12) the record of the crate openings (support)
}

-- (audit 2026-11-12, server_meta#2) The progress a reset clears: each takes ProfileSchema.new's value (Inventory and
-- Favorites as the header says). Every other field is kept.
local RESET: { [string]: boolean } = {
⇥Level = true,
⇥Xp = true,
⇥TotalXp = true,
⇥OwnedCosmetics = true,
⇥Stats = true,
⇥Medals = true,
⇥RecentMatches = true,
⇥Loadouts = true,
⇥SelectedLoadout = true,
⇥Inventory = true,
⇥Favorites = true,
⇥WeaponKills = true,
⇥Quests = true,
⇥EquippedTitle = true,
⇥Passives = true,
⇥Seen = true,
⇥KeyBinds = true,
⇥SkinByGun = true,
⇥Missions = true,
}
]==] },
	{ [==[⇥local skin = ItemCatalog.Skins[copy.SkinId]
⇥return skin ~= nil and skin.Premium == true
end]==], [==[⇥local skin = ItemCatalog.Skins[copy.SkinId]
⇥-- (audit 2026-11-12, server_meta#2) crate skins too: they come from crates, which are bought with gems
⇥return skin ~= nil and (skin.Premium == true or skin.Crate ~= nil)
end]==] },
	{ [==[⇥for _, key in keys do
⇥⇥if not KEEP[key] then
⇥⇥⇥profile[key] = fresh[key]
⇥⇥end
⇥end]==], [==[⇥for _, key in keys do
⇥⇥if RESET[key] and not KEEP[key] then -- (audit 2026-11-12) only the listed progress
⇥⇥⇥profile[key] = fresh[key]
⇥⇥end
⇥end]==] },
	{ [==[⇥local fresh = ProfileSchema.new(now)
⇥local premium = 0]==], [==[⇥-- (audit 2026-11-12, server_meta#2 / #12) a copy of the old profile first: no backup, no reset
⇥local caller = ctx.Caller
⇥local by = if type(caller) == "table" or typeof(caller) == "Instance" then tostring((caller :: any).UserId) else "?"
⇥local called, backedUp, backupWhy = pcall(function()
⇥⇥return data:BackupProfile(player, string.format("resetdata by %s", by))
⇥end)
⇥if not called or backedUp ~= true then
⇥⇥return ctx.Fail(
⇥⇥⇥"Couldn't back up %s's data first, so nothing was reset: %s",
⇥⇥⇥target.Name,
⇥⇥⇥reasonText(if called then backupWhy else backedUp)
⇥⇥)
⇥end
⇥ctx.Log("backed up the data of %s (%d) before the reset", target.Name, target.UserId)
⇥local fresh = ProfileSchema.new(now)
⇥local premium = 0]==] },
	{ [==[⇥local saved = data:SaveAsync(player) == true]==], [==[⇥local saveRan, saveResult = pcall(function() -- (audit 2026-11-12, server_meta#12)
⇥⇥return data:SaveAsync(player)
⇥end)
⇥local saved = saveRan and saveResult == true]==] },
	{ [==[⇥Confirm = true,
⇥Args = {
⇥⇥{ Name = "player", Type = "Player" },
⇥},
⇥Run = run,]==], [==[⇥Confirm = true,
⇥Args = {
⇥⇥{ Name = "player", Type = "Player" },
⇥},
⇥Guards = { notAnotherAdmin }, -- (audit 2026-11-12, server_meta#12)
⇥Run = run,]==] },
	{ [==[local function run(ctx: any, target: any): any]==], [==[-- (audit 2026-11-12, server_meta#12) another admin's data can't be reset (an admin may reset their own: test profiles).
local function notAnotherAdmin(ctx: any): (string?, number?)
⇥for _, target in Guards.targetsOf(ctx.Args[1]) do
⇥⇥if target.Player ~= ctx.Caller and Guards.isAdminTarget(ctx.Admins, target) then
⇥⇥⇥return string.format("%s is an admin", tostring(target.Name)), 1
⇥⇥end
⇥end
⇥return nil
end

local function run(ctx: any, target: any): any]==] },
}

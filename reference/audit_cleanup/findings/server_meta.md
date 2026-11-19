# Audit findings: Server meta (55)

Source: the InkShot code audit (12 Nov 2026), findings.json. Each id is AREA#n. Line numbers are from the audit's read of the place on 12 Nov; re-check the live source before editing.

## server_meta#1 [High] `DataService.ProfileSchema:867-878` (crates), `:973-984` (consumables), `:911-934` (passives), `:827-832` (title). Checked twice.
- **What:** `reconcile` runs on every load and drops every entry whose id is not in the current config (`CrateConfig.IsCrate`, `ConsumableConfig.IsItem`, and so on). The cleaned profile is then saved. The schema version only protects new top-level fields, not new ids inside an existing field.
- **Why:** A new build adds a crate id. A player earns 3 of them, then lands on an older server still running after the publish (or the build is rolled back). Both builds are schema v13, so the load is accepted, the unknown crates are dropped and the save makes it permanent. The only trace is one log line. The code's own header describes a loss of this kind on 2026-11-06, one level up.
- **Fix:** Keep unknown ids on load (check only shape and range) and let the owning service ignore ids it does not know. Or bump `CurrentVersion` whenever an id is added to a config that reconcile checks. Log what was removed into the profile.
- **Library page:** `Data and saving/Data Schema Design and Migrations`; `Data and saving/Global State and Live Config`. The Library's reconcile only fills missing fields and never removes; the code's reconcile rebuilds the profile. Both sides stand: the code's way gives clean data, but every config removal or rollback is a silent delete.

## server_meta#2 [High] `AdminService.Commands.resetdata:32-42`. Checked twice.
- **What:** The list of fields a reset keeps has `Receipts`, `GiftTokens`, `PendingGift`, `RecentMatchIds`, `Settings` and account dates. It does not have `Gems`, `Crates` or `Consumables`. The header says a reset "keeps their Robux purchases".
- **Why:** Once gem packs are on sale: a player buys gems, an admin resets them, the gems (and crates and boosts bought with gems) go to zero while the receipt says "already granted". Paid currency is gone and nothing can grant it again.
- **Fix:** Add `Gems` to the keep list and decide on `Crates` and `Consumables`. Add a test that fails when the profile gains a paid field that the reset wipes.
- **Library page:** `Field notes/Resetting One Player's Data Safely`; `Monetization and live ops/Refunds Chargebacks and Purchase Support`

## server_meta#3 [Medium] `DataService.ProfileManager:606-614` with `DataConfig.LockWaitMax = 30`. Checked twice.
- **What:** A live session lock (the other server is healthy) is taken by force after 30 seconds of waiting.
- **Why:** A player teleports from server A to B while A's final save is slow (budget wait plus 1, 2, 4, 8 s retries). B takes the lock and loads the copy from A's last autosave, up to 60-90 s old. A's save is then discarded. The player loses that last minute (match rewards, coins). Nothing is duplicated, because saves are fenced.
- **Fix:** Kick with "your data is still saving, rejoin in a minute" while the heartbeat is fresh, or only steal when the heartbeat is older than one autosave interval plus a margin.
- **Library page:** `Data and saving/Session Locking and Profile Libraries` and `Roblox docs/Session locking` say never take a live lease: kick or keep waiting. The code comment says the steal is on purpose so players are not stuck. Both sides stand.

## server_meta#4 [Medium] `DataService.ProfileManager:544-551`. Checked twice.
- **What:** When the load function itself throws, the code logs "load crashed" and returns. It does not kick, does not give a fallback profile and does not release the lock. Every other failure path kicks.
- **Why:** A stored profile that makes `ProfileSchema.load` throw leaves that player in the server with no profile: nothing they do is saved and they are never told. The lock stays for up to 180 s.
- **Fix:** In that branch release the lock and call `_failLoad`, so the player is kicked on live servers.
- **Library page:** `Data and saving/Session Locking and Profile Libraries` (failed load: kick or a clearly marked no-save mode); `Data and saving/Data Loss Prevention and Recovery`

## server_meta#5 [Medium] `StoreService.Store:301-307` and the log lines at `:1007-1014`, `:1551-1562`
- **What:** There is no saved purchase log. The profile keeps only a capped list of 200 PurchaseId strings. Product, Robux spent (`CurrencySpent` is never read), time and what was granted go only to the server log.
- **Why:** A support request ("I bought the gem pack and got nothing") or a Roblox refund notice cannot be matched to a product or to the items granted, so a purchase can be neither confirmed nor reversed.
- **Fix:** In the same update that records the PurchaseId, append one compact row (purchase id, product, Robux spent, time, grant) to a capped `PurchaseLog`.
- **Library page:** `Monetization and live ops/Developer Products and ProcessReceipt` (purchase log); `Monetization and live ops/Refunds Chargebacks and Purchase Support`

## server_meta#6 [Medium] `CrateService.CrateRoll:82-97`, `Shared.Config.CrateConfig`, `StoreService.Store:483`; `CrateService.CrateCore:626`
- **What:** (a) Only tier odds exist. The chance of one skin is the tier percent divided by the number of skins in the tier; nothing computes that, and the Store catalog sent to clients carries no odds. (b) `PolicyService` is checked when a crate is bought with gems (fail closed), but not when a crate is opened. (c) A duplicate pays coins instead of the skin, which belongs next to the odds.
- **Why:** Crates are bought with gems, and gems are meant to be sold for Robux, so crates are paid random items. Roblox requires the real odds of every final outcome before purchase. Whether the client shows them is for Audit/Client UI meta to confirm. A restricted player who already holds crates can still open them.
- **Fix:** Add `CrateConfig.finalOdds(crateId)` (per skin, sums to 100), use it for the display and let `CrateRoll` pick from the same list. Decide the rule for restricted players who own crates. Do this before any gem pack goes on sale.
- **Library page:** `Monetization and live ops/Paid Random Items and Odds Disclosure in Practice` (one source of truth, final-outcome odds, restricted players)

## server_meta#7 [Medium] `SecurityService.SuspicionModel:338-391` with `Shared.Config.SecurityConfig:130-133, 260-265`
- **What:** One category alone can take a player to Kick. Plausibility and Integrity have no cap, a repeated Noise category is promoted to Integrity, and Kick needs only score 140 and evidence 60.
- **Why:** A player who mashes a low-limit button (about 3 presses per second on a 1 per second remote) for 45-60 s is kicked on rate-limit reports alone. A client bug that sends one bad payload 3 times per 2 s kicks honest players after about 20 s.
- **Fix:** Cap Plausibility and promoted floods below the Kick threshold, or require two evidence categories for Kick unless the category is a certain one (wrong direction, unauthorised debug command).
- **Library page:** `Security/False Positives Lag and Fair Enforcement` (per-rule caps; a consequence needs two categories unless one certain signal fired). The config comments argue a flood is never lag and the kick is polite. Both sides stand.

## server_meta#8 [Medium] `AdminService.PowerEffects.PowerCommand:168-180, 216-237`; `Commands.fillink:21-28` (checked twice), `pausetimer:23-31`, `kill:23`, `team:39`, `charge:20`, `freeze`, `skip:46`
- **What:** No power command and none of these match commands checks for a ranked round. Powers last for the whole server session. Only startround, endround, time, bots and clearink refuse on ranked.
- **Why:** An admin turns on `oneshot` in a casual round and the next round on that server is ranked: the power is still on and the match is rated. `fillink 1` paints the whole map for one team in a ranked round.
- **Fix:** One shared guard: refuse these commands during a ranked match, and clear all powers when a ranked match starts. Depends on RankedService, which this audit did not read.
- **Library page:** `Security/Admin Commands Done Safely - Permissions and Audit Logs` (debug powers never left on in production)

## server_meta#9 [Medium] `AdminService.Powers:226-229`; `AdminService.PowerEffects:428-457`
- **What:** A non-admin who is given a power keeps full XP, coins and quest progress (only admins are skipped). When the last admin leaves, powers on non-admins stay on until those players leave.
- **Why:** Admin gives a friend `oneshot` and `infink`, then leaves. The friend one-shots everyone for the rest of the session and is paid in full each round.
- **Fix:** Skip rewards for any player who had a power on in the round, and clear powers on non-admins (and frozen players) when the last admin leaves.
- **Library page:** `Security/Admin Commands Done Safely - Permissions and Audit Logs`; `Security/Economy Exploits - Dupes Races and Purchase Abuse`. A code comment says keeping a non-admin's rewards was a deliberate fix on 2026-10-14. Both sides stand.

## server_meta#10 [Medium] `AdminService.Commands.craterig:37-54`, `opencrate:91-115`, `crate:150-167`
- **What:** These test tools are not Studio-only. `craterig` forces the rarity of the caller's next crate rolls on a live server, the skins are saved for real, and the opening is shown to the lobby as a normal roll.
- **Why:** An admin can give themselves crates, rig them to Legendary and open them; other players see fake "lucky" drops. It only affects the admin's own account.
- **Fix:** Make `craterig` Studio-only, or mark rigged openings and keep them out of the feed.
- **Library page:** `Monetization and live ops/Paid Random Items and Odds Disclosure in Practice`; `Security/Admin Commands Done Safely - Permissions and Audit Logs`

## server_meta#11 [Medium] `AdminService.Audit:34-48`; `AdminService:544-571`
- **What:** The admin audit is a 200-entry buffer in server memory. It is lost when the server closes, and refused attempts are not recorded. Coin, XP, level, crate and quest grants leave no record in saved data (item and title grants do carry `admin:<UserId>`).
- **Why:** An admin gives 1,000,000 coins and the server closes: nothing durable says who granted it.
- **Fix:** Flush the buffer to a DataStore key in batches and at shutdown. Add an admin-grant entry in the profile for currency and level changes.
- **Library page:** `Security/Admin Commands Done Safely - Permissions and Audit Logs` (every attempt written, flushed to a DataStore and in BindToClose)

## server_meta#12 [Medium] `AdminService.Commands.resetdata:154-216`
- **What:** A reset can target any online player, including another admin. The confirm is one boolean in the same request. No copy of the old profile is kept. `SaveAsync` at `:191` is not in `pcall`.
- **Why:** An admin picks the wrong name and confirms: the progress is gone for good and the only record is a line in the memory buffer.
- **Fix:** Store or log a snapshot of the old profile first, add `Guards.NotAdmin(1)`, wrap the save in `pcall`.
- **Library page:** `Field notes/Resetting One Player's Data Safely` (dump first, log the reset)

## server_meta#13 [Medium] `AdminService.AdminConfig:8`; `Commands.give:246-263`, `setlevel`, `crate`, `item`, `quest:110-131`, `missions`, `title`
- **What:** One role runs everything, and the economy commands have no confirm step and no daily total. `quest ... complete` then `quest ... reroll` can be repeated and pays the quest coins each time.
- **Why:** The same list entry that allows `nametags` also allows `ban`, `shutdown`, `resetdata` and unlimited coins. Fine with two trusted developers; risky the day a helper is added.
- **Fix:** Add a capability per command and roles in `AdminConfig` before the list grows. Add `Confirm` and a daily total to the economy commands.
- **Library page:** `Security/Admin Commands Done Safely - Permissions and Audit Logs` (roles with capabilities; economy commands capped per call and per day)

## server_meta#14 [Medium] `AvatarService:380-411, 590`; `AvatarService.TemplateBuilder:450`; `AvatarService.FriendSource:105-111`
- **What:** A bot that wears a friend's avatar carries that friend's real UserId in the replicated attribute `AvatarUserId`, and its template is marked Source = "Friend". Clients show that user's headshot to everyone.
- **Why:** Player A's friend C has never played InkShot, yet every player in the server sees C's avatar and headshot, and any client can read C's UserId and that it came from a friend list. No opt-in or PolicyService check exists.
- **Fix:** Decide it on purpose. Lower-risk options: write `AvatarUserId` only for random looks, mark friend templates as "Random", or show friend looks only to the player whose friend it is.
- **Library page:** `Platform features/Avatar Context Menus Profiles and Social Surfaces` ("never show what the player did not choose to share"); `Networking and multiplayer/Server Browsers and Server Lists`. The code protects names only and treats the avatar as fine. This is a product decision.

## server_meta#15 [Low] `DataService:273-278, 309-326`
- **What:** `ProfileReleasing` fires only when a player leaves, never at shutdown. Services stop in reverse boot order (`Shared.Core.Loader:306-318`, checked twice), so QuestService flushes its pending damage in its own `Stop` first; what is lost at shutdown is only the "leaver" count for the running match.
- **Why:** `ProfileReleasing` fires only when a player leaves, never at shutdown. Services stop in reverse boot order (`Shared.Core.Loader:306-318`, checked twice), so QuestService flushes its pending damage in its own `Stop` first; what is lost at shutdown is only the "leaver" count for the running match.
- **Fix:** Fire `ProfileReleasing` for every loaded player at the start of `DataService:Stop`.
- **Library page:** `Data and saving/Saving Correctly - Autosave and BindToClose`

## server_meta#16 [Low] `DataService:294-304`
- **What:** The autosave loop body has no `pcall`. One error would end autosaves and lock heartbeats on that server; after 180 s other servers could take its locks. No throwing line was found.
- **Why:** The autosave loop body has no `pcall`. One error would end autosaves and lock heartbeats on that server; after 180 s other servers could take its locks. No throwing line was found.
- **Fix:** Wrap the tick body in `pcall` and log.
- **Library page:** Same page

## server_meta#17 [Low] `DataService.ProfileManager:843-891`; `DataService.ItemExists:379-411`
- **What:** The "saving" flag is cleared after the call, but the budget read is outside `pcall`. If it ever threw, later saves of that profile would wait forever.
- **Why:** The "saving" flag is cleared after the call, but the budget read is outside `pcall`. If it ever threw, later saves of that profile would wait forever.
- **Fix:** Clear the flag in a protected way.
- **Library page:** Same page (retry helper)

## server_meta#18 [Low] `DataService.ProfileManager:156, 296-297`; `ItemExists:95, 333-334`
- **What:** The "do not retry" list has only codes 101-106, and backoff has no jitter. A permanent error is retried for 15 s; after an outage all servers retry at the same moments.
- **Why:** The "do not retry" list has only codes 101-106, and backoff has no jitter. A permanent error is retried for 15 s; after an outage all servers retry at the same moments.
- **Fix:** Add the codes and a random factor.
- **Library page:** Same page (lists 101-107, 403, 509, 511-513; "with jitter")

## server_meta#19 [Low] `DataService.ProfileManager:999-1018`
- **What:** Shutdown saves use the normal retry policy (up to 10 s budget wait, 5 attempts), which can pass the 25 s shutdown budget during a slowdown.
- **Why:** Shutdown saves use the normal retry policy (up to 10 s budget wait, 5 attempts), which can pass the 25 s shutdown budget during a slowdown.
- **Fix:** A shorter policy for the shutdown reason.
- **Library page:** Same page ("fewer attempts in shutdown")

## server_meta#20 [Low] `DataService.ItemExists:374-410`
- **What:** Every server writes one shared key for serials and counts. Safe today (timeouts fall back to "numbered later"), but it will throttle with hundreds of servers.
- **Why:** Every server writes one shared key for serials and counts. Safe today (timeouts fall back to "numbered later"), but it will throttle with hundreds of servers.
- **Fix:** Shard by catalog key when server count grows.
- **Library page:** `Data and saving/Global State and Live Config`

## server_meta#21 [Low] `DataService:126-132`; `ProfileSchema:1787-1849`
- **What:** Every `Update` deep-copies the profile twice, validates all of it and sends the whole view to the owner (once per frame at most). Costly if a service updates often during a match; several services also call `GetProfileData` (a full copy) more than once per request.
- **Why:** Every `Update` deep-copies the profile twice, validates all of it and sends the whole view to the owner (once per frame at most). Costly if a service updates often during a match; several services also call `GetProfileData` (a full copy) more than once per request.
- **Fix:** Send changed sections only; read the profile once per request.
- **Library page:** `Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice`

## server_meta#22 [Low] `DataService.ProfileManager:869-871`
- **What:** `MigrationBackup` (a full copy of the pre-migration profile) is never removed, so migrated records stay about twice the size.
- **Why:** `MigrationBackup` (a full copy of the pre-migration profile) is never removed, so migrated records stay about twice the size.
- **Fix:** Drop it after some days or saves.
- **Library page:** `Data and saving/Data Schema Design and Migrations` (the Library supports keeping a trail)

## server_meta#23 [Low] `DataService.ProfileSchema:155-168`
- **What:** Gift tokens store another player's UserId inside the giver's profile; an erasure request for the receiver cannot find them by key. Short-lived by design.
- **Why:** Gift tokens store another player's UserId inside the giver's profile; an erasure request for the receiver cannot find them by key. Short-lived by design.
- **Fix:** Note it in the erasure runbook.
- **Library page:** `Data and saving/Data Schema Design and Migrations`

## server_meta#24 [Low] `DataService:197-200`
- **What:** `SettingsChanged` fires even when the update was refused.
- **Why:** `SettingsChanged` fires even when the update was refused.
- **Fix:** Fire only on success.
- **Library page:** -

## server_meta#25 [Low] `StoreService.Store:985-989`
- **What:** A bundle receipt grants nothing when the buyer came to own the bundle during the prompt and already holds 50 gift tokens; it still answers `PurchaseGranted`. Needs two rare things at once.
- **Why:** A bundle receipt grants nothing when the buyer came to own the bundle during the prompt and already holds 50 gift tokens; it still answers `PurchaseGranted`. Needs two rare things at once.
- **Fix:** Pay a gem equivalent or answer `NotProcessedYet`.
- **Library page:** `Monetization and live ops/Developer Products and ProcessReceipt` ("grant an equivalent rather than nothing")

## server_meta#26 [Low] `StoreService.Store:1048-1070, 1862-1900`
- **What:** A gift receipt stays `NotProcessedYet` while the buyer holds 50 tokens, which can stay stuck for a long time.
- **Why:** A gift receipt stays `NotProcessedYet` while the buyer holds 50 tokens, which can stay stuck for a long time.
- **Fix:** Let a paid receipt always fit; enforce the cap only before the prompt.
- **Library page:** Same page

## server_meta#27 [Low] `StoreService:296, 317-318, 363-367`
- **What:** `ProcessReceipt` is set in `Init` but answers `NotProcessedYet` at once until `Start`. A pending receipt in that short gap waits for the next join.
- **Why:** `ProcessReceipt` is set in `Init` but answers `NotProcessedYet` at once until `Start`. A pending receipt in that short gap waits for the next join.
- **Fix:** Set the callback in `Start`, or wait briefly.
- **Library page:** Same page

## server_meta#28 [Low] `StoreService.Store:588-654`; `Remotes:125`
- **What:** Each Gift request for a player not in the server costs one web call and one DataStore `GetAsync`, at up to 1 per second per client; failed name lookups are not cached and the name cache is never pruned. A few abusive clients can eat the read budget. The answer also tells the caller whether any user owns a bundle.
- **Why:** Each Gift request for a player not in the server costs one web call and one DataStore `GetAsync`, at up to 1 per second per client; failed name lookups are not cached and the name cache is never pruned. A few abusive clients can eat the read budget. The answer also tells the caller whether any user owns a bundle.
- **Fix:** A slower limit for the Gift kind, cache negative lookups, cap the cache.
- **Library page:** `Security/Economy Exploits - Dupes Races and Purchase Abuse`; `Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice`

## server_meta#29 [Low] `StoreService.Store:1466-1493`
- **What:** A coin or gem pack bought at the balance cap is clamped silently and the answer reports the full amount. The cap is 1,000,000,000, so this is far from normal play.
- **Why:** A coin or gem pack bought at the balance cap is clamped silently and the answer reports the full amount. The cap is 1,000,000,000, so this is far from normal play.
- **Fix:** Refuse the prompt when the pack would pass the cap.
- **Library page:** `Monetization and live ops/Developer Products and ProcessReceipt` ("refuse at prompt time")

## server_meta#30 [Low] `StoreService.Store:2004-2011, 2093-2131`
- **What:** A gift whose delivery failed is retried only when the buyer rejoins, and the buyer cannot redirect it. Nothing is lost or doubled.
- **Why:** A gift whose delivery failed is retried only when the buyer rejoins, and the buyer cannot redirect it. Nothing is lost or doubled.
- **Fix:** Retry on a timer in the session.
- **Library page:** Same page

## server_meta#31 [Low] `StoreService:92-110`
- **What:** The policy is read once per session; if it fails the player stays "restricted" until they rejoin (the safe direction). A player who leaves during the call is written back into the table after cleanup (tiny leak).
- **Why:** The policy is read once per session; if it fails the player stays "restricted" until they rejoin (the safe direction). A player who leaves during the call is written back into the table after cleanup (tiny leak).
- **Fix:** Retry in the background; write only if the player is still here.
- **Library page:** `Monetization and live ops/Paid Random Items and Odds Disclosure in Practice`

## server_meta#32 [Low] `CrateService.CrateCore:309-343`; `ConsumableService.ConsumableCore:96, 185`
- **What:** `MaxGive` is named in config and messages but not enforced by `Give` (the total is still clamped to MaxOwned). Admin path only.
- **Why:** `MaxGive` is named in config and messages but not enforced by `Give` (the total is still clamped to MaxOwned). Admin path only.
- **Fix:** Enforce it or change the text.
- **Library page:** -

## server_meta#33 [Low] `InventoryService.Inventory:762-812`. Checked twice.
- **What:** The purchase lock is released only on the normal path. `DataService:Update` already catches mutator errors, so the lock sticks only if the serial counter or `Update` itself raised; the player would then get "Busy" until rejoin.
- **Why:** The purchase lock is released only on the normal path. `DataService:Update` already catches mutator errors, so the lock sticks only if the serial counter or `Update` itself raised; the player would then get "Busy" until rejoin.
- **Fix:** Wrap the locked section in `pcall`.
- **Library page:** `Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice` ("always release, even on error")

## server_meta#34 [Low] `InventoryService.Arsenal:137-141` against `Ownership:64-75`
- **What:** Two ownership rules disagree for titles: `InventoryService:Owns` counts a price-0 title as owned by level, `Ownership` says never. Title equip uses its own check and is safe; any other caller of `Owns` for a title would be wrong.
- **Why:** Two ownership rules disagree for titles: `InventoryService:Owns` counts a price-0 title as owned by level, `Ownership` says never. Title equip uses its own check and is safe; any other caller of `Owns` for a title would be wrong.
- **Fix:** One rule in one place.
- **Library page:** `Roblox docs/Validating remotes on the server`

## server_meta#35 [Low] `ProgressionService.RewardPolicy:43-59`; `Progression:405-410`
- **What:** An unknown match source is paid as "Queue" (fails open), and results with no valid `MatchId` are paid and cannot be recognised a second time. Input is server-made, so this needs a server bug.
- **Why:** An unknown match source is paid as "Queue" (fails open), and results with no valid `MatchId` are paid and cannot be recognised a second time. Input is server-made, so this needs a server bug.
- **Fix:** Pay only when the source is known to be rewarded; refuse results without a `MatchId`.
- **Library page:** `Security/Economy Exploits - Dupes Races and Purchase Abuse`

## server_meta#36 [Low] `InventoryService.Inventory:1156-1160`
- **What:** The 2 second spawn-loadout cache is not cleared by `SaveLoadout`, so a save right after a spawn can be missed by a re-equip.
- **Why:** The 2 second spawn-loadout cache is not cleared by `SaveLoadout`, so a save right after a spawn can be missed by a re-equip.
- **Fix:** Clear the cache after a save of the selected loadout.
- **Library page:** -

## server_meta#37 [Low] `InventoryService.Passives:141-150`
- **What:** A `Shop:<day>` Seen key is accepted for any day number. A client can send a far-future day and block its own Shop NEW badge. Affects only the sender.
- **Why:** A `Shop:<day>` Seen key is accepted for any day number. A client can send a far-future day and block its own Shop NEW badge. Affects only the sender.
- **Fix:** Accept only days up to today.
- **Library page:** `Roblox docs/Validating remotes on the server`

## server_meta#38 [Low] `TitleService.TitleCore:270-277`
- **What:** Every title change calls `RequestSave`; a client alternating two titles asks for a save every second. Bounded by the 2 s save tick.
- **Why:** Every title change calls `RequestSave`; a client alternating two titles asks for a save every second. Bounded by the 2 s save tick.
- **Fix:** Let the autosave carry it.
- **Library page:** `Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice`

## server_meta#39 [Low] `MissionsService.MissionsCore:405, 416-431`. Checked twice.
- **What:** A season-track tier is marked claimed before the item grant, and the grant can add nothing (player already at MaxOwned, or an unknown reward kind). The answer still reports "+1".
- **Why:** A season-track tier is marked claimed before the item grant, and the grant can add nothing (player already at MaxOwned, or an unknown reward kind). The answer still reports "+1".
- **Fix:** Validate the reward before marking; report what was really added.
- **Library page:** `Security/Economy Exploits - Dupes Races and Purchase Abuse` (plan, validate, apply, record)

## server_meta#40 [Low] `QuestService.QuestTracker:357`; `Shared.Missions.MissionsRules:124-129`
- **What:** The period test is "different" rather than "later", so a server whose clock is a few seconds behind at the weekly or daily boundary redraws the old period. Also, at the daily rollover finished but unclaimed dailies are redrawn and lost (looks like a product choice).
- **Why:** The period test is "different" rather than "later", so a server whose clock is a few seconds behind at the weekly or daily boundary redraws the old period. Also, at the daily rollover finished but unclaimed dailies are redrawn and lost (looks like a product choice).
- **Fix:** Only roll forward; consider auto-paying finished dailies at rollover.
- **Library page:** `Scripting/Cookbook/Cookbook - Tables Strings and Time`; `Gameplay/Quests and Objectives`

## server_meta#41 [Low] `SecurityService:292-324`
- **What:** The only hard consequence is a kick. No ban, no saved record; a rejoin starts at zero and nobody can later count kicks.
- **Why:** The only hard consequence is a kick. No ban, no saved record; a rejoin starts at zero and nobody can later count kicks.
- **Fix:** Save a small case record per kick.
- **Library page:** `Security/False Positives Lag and Fair Enforcement`; `Security/Logging Bans and Appeals`

## server_meta#42 [Low] `AnalyticsService:92-102, 196-232`
- **What:** It never calls Roblox analytics; events live in a 200-entry memory ring and die with the server. It has no `Stop`, so its connections are never released.
- **Why:** It never calls Roblox analytics; events live in a 200-entry memory ring and die with the server. It has no `Stop`, so its connections are never released.
- **Fix:** Forward a small fixed set of events to Roblox analytics in `pcall`, or rename the service so nobody assumes data is collected. Add `Stop`.
- **Library page:** `Monetization and live ops/Analytics and Funnels`

## server_meta#43 [Low] `QuestService:435-446`; `AdminDashboardService:48-53`
- **What:** One attribute-signal connection per joining player is kept until `Stop`. Memory only, on long-lived servers.
- **Why:** One attribute-signal connection per joining player is kept until `Stop`. Memory only, on long-lived servers.
- **Fix:** Keep them per player and disconnect on leave.
- **Library page:** `Performance and debugging/Hunting Memory Leaks Step by Step`

## server_meta#44 [Low] `LobbyPlateService:58-68`
- **What:** Walker collision is switched off only for collision groups that exist when `Init` runs. A group registered later still collides with walkers, whose root is client-owned. Boot order not checked.
- **Why:** Walker collision is switched off only for collision groups that exist when `Init` runs. A group registered later still collides with walkers, whose root is client-owned. Boot order not checked.
- **Fix:** Run the loop again in `Start`.
- **Library page:** `Security/Detecting Movement Exploits - Speed Fly Noclip Teleport`

## server_meta#45 [Low] `SecurityService:488-493`; `AdminService:857-862`; `AvatarService:1018-1022, 1149-1180`
- **What:** `Stop` does not undo everything `Init` installed (Net handlers and filters, Powers, PowerEffects, three CharacterService connections). No effect on a normal shutdown; matters for tests or a soft restart.
- **Why:** `Stop` does not undo everything `Init` installed (Net handlers and filters, Powers, PowerEffects, three CharacterService connections). No effect on a normal shutdown; matters for tests or a soft restart.
- **Fix:** Store and release them in `Stop`.
- **Library page:** `Roblox docs/Cleaning up connections`

## server_meta#46 [Low] `AdminService.Actions:338-379, 494`; `AdminService:73`
- **What:** A freeze is not released when the admin leaves. `fly` exempts any target from movement checks while speed and jump exempt admins only. Only kick and ban protect an admin target.
- **Why:** A freeze is not released when the admin leaves. `fly` exempts any target from movement checks while speed and jump exempt admins only. Only kick and ban protect an admin target.
- **Fix:** Release freezes with the last admin; use one exemption rule; drive target protection from a field on the command.
- **Library page:** `Security/Admin Commands Done Safely - Permissions and Audit Logs`

## server_meta#47 [Low] `AdminService:726`; `AdminService.Powers:177`
- **What:** The `IsAdmin` and `Admin<Power>` attributes replicate, so any client can see who is an admin and who has a power. The UserId list itself is not exposed.
- **Why:** The `IsAdmin` and `Admin<Power>` attributes replicate, so any client can see who is an admin and who has a power. The UserId list itself is not exposed.
- **Fix:** Accept on purpose, or tell only the admin's own client.
- **Library page:** `Roblox kit/Architecture/Security checklist`

## server_meta#48 [Low] `AdminService.Dispatcher:89-95`; `Commands.unban:48-57`; `Commands.ban:49, 55`
- **What:** The confirm is a boolean in the same request. `unban` has no confirm. `ban` needs the target online (a cheater who leaves cannot be banned from the panel) and has no upper limit on duration.
- **Why:** The confirm is a boolean in the same request. `unban` has no confirm. `ban` needs the target online (a cheater who leaves cannot be banned from the panel) and has no upper limit on duration.
- **Fix:** Server-issued confirm token; let `ban` take a UserId; cap the duration.
- **Library page:** `Security/Admin Commands Done Safely - Permissions and Audit Logs`; `Security/Logging Bans and Appeals`

## server_meta#49 [Low] `AdminService:299, 308, 544-571`; `Commands.logs:44`
- **What:** Broadcast text is filtered without a public text context, and the audit and `logs` show other admins the raw, unfiltered text that was typed.
- **Why:** Broadcast text is filtered without a public text context, and the audit and `logs` show other admins the raw, unfiltered text that was typed.
- **Fix:** Pass `Enum.TextFilterContext.PublicChat`; log ids or the filtered text.
- **Library page:** `Scripting/Text Filtering - TextService for Names, Signs and Messages`

## server_meta#50 [Low] `AdminService.Commands.shutdown:117-131`; `Commands.bots:94-96`
- **What:** `shutdown` kicks everyone without asking for saves first (it relies on the leave save). `bots` drives the rotation through an API named for tests.
- **Why:** `shutdown` kicks everyone without asking for saves first (it relies on the leave save). `bots` drives the rotation through an API named for tests.
- **Fix:** Request saves after the warning; give the rotation a real admin setting.
- **Library page:** `Data and saving/Saving Correctly - Autosave and BindToClose`

## server_meta#51 [Low] `AvatarService:163, 188-200`; `FriendSource:124-130, 218-227, 298-310`
- **What:** The description cache and friend lists are never cleared (a rejoining player keeps their old avatar; memory grows on long servers), and a friend whose fetch failed is never tried again on that server.
- **Why:** The description cache and friend lists are never cleared (a rejoining player keeps their old avatar; memory grows on long servers), and a friend whose fetch failed is never tried again on that server.
- **Fix:** Clear on leave or by age; release failed candidates.
- **Library page:** `3D modeling/Avatars and UGC/HumanoidDescription and Outfit Systems`

## server_meta#52 [Low] `AvatarService:485-511, 237-250, 647-874`; `AssetVetting:125-145`
- **What:** `publish` runs outside the `pcall`, so an error there would leak a build slot. Retries have no wait. Staged and swap builds bypass the build lanes (up to 8 builds at once, not 5). A "400 / invalid" answer is cached as "missing" for the server's life.
- **Why:** `publish` runs outside the `pcall`, so an error there would leak a build slot. Retries have no wait. Staged and swap builds bypass the build lanes (up to 8 builds at once, not 5). A "400 / invalid" answer is cached as "missing" for the server's life.
- **Fix:** Put `publish` in the protected block; add a short backoff; count all builds in lanes; expire "missing".
- **Library page:** Same page; `Scripting/Error Handling - pcall xpcall and Promise Patterns`

## server_meta#53 [Low] `AvatarService:195`; `AvatarPool:110`; `TemplateBuilder:505`; `AssetVetting:127`; `StoreService:193-207`
- **What:** Older method names: `GetHumanoidDescriptionFromUserId`, `CreateHumanoidModelFromDescription`, `GetProductInfo`. They still work.
- **Why:** Older method names: `GetHumanoidDescriptionFromUserId`, `CreateHumanoidModelFromDescription`, `GetProductInfo`. They still work.
- **Fix:** Rename to the `...Async` forms.
- **Library page:** `Engine reference/API renames and deprecations`; `Engine reference/Deprecated APIs`

## server_meta#54 [Low] All 132 scripts, line 2; `SecurityService:152-194`; `AdminService.Powers:83`; `AvatarService:148, 176`
- **What:** Project AI rules: line 2 is the block opener `--[[` (the job text starts on line 3) instead of a one-line `--` comment; services use `Init` / `Start` with capitals; a few modules build objects at require time (the security score model, one BindableEvent, two constructors). None yields.
- **Why:** Project AI rules: line 2 is the block opener `--[[` (the job text starts on line 3) instead of a one-line `--` comment; services use `Init` / `Start` with capitals; a few modules build objects at require time (the security score model, one BindableEvent, two constructors). None yields.
- **Fix:** Decide whether a `--[[` header counts; move the constructors into `Init`.
- **Library page:** Project `AI rules`

## server_meta#55 [Low] `DataService:3-37, 361-362`; `ProfileSchema:3, 7`; `CrateService:4-5`; `Commands.resetdata:3`; `Shared.Config.CrateConfig:11`; `ShopCatalog:45`
- **What:** Stale header comments: "schema v12 / v10 / v4" (it is 13), "only admin commands open crates" (players can), "keeps their Robux purchases" (see finding 2), "nothing on this screen is random" (crate offers are). A reader who trusts them will repeat old mistakes.
- **Why:** Stale header comments: "schema v12 / v10 / v4" (it is 13), "only admin commands open crates" (players can), "keeps their Robux purchases" (see finding 2), "nothing on this screen is random" (crate offers are). A reader who trusts them will repeat old mistakes.
- **Fix:** Update the headers.
- **Library page:** `Data and saving/Data Schema Design and Migrations`

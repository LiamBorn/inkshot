# Audit findings: Shared (47)

Source: the InkShot code audit (12 Nov 2026), findings.json. Each id is AREA#n. Line numbers are from the audit's read of the place on 12 Nov; re-check the live source before editing.

## shared#1 [High] `Maps.MapQuery`:46-59 and 119-122, called from `StarterPlayer...Client.Controllers.MapController`:1299
- **What:** `getSpawnPad` walks every instance in the map, tests a tag on each and sorts the hits. The tactical map calls it inside its render step (bound at line 1732) on every full step.
- **Why:** Confirmed in MapController:1271-1299. A map may hold up to 2,500 parts, so a phone spends frame time on a whole-map scan every frame the map is open, for a pad that does not move. The cost was not measured.
- **Fix:** In MapController keep the pad per map and team, and look it up again only when the map or team changes.
- **Library page:** Library/Skills/nighty-roblox-performance (no `GetDescendants` scans per frame)

## shared#2 [Medium] `Config.SecurityConfig`:110-370
- **What:** The whole anti-cheat scoring policy is replicated to every client, but only the server reads it (confirmed: 11 server readers, no client or Shared reader). It lists score weights, which categories never count as kick evidence, the join grace, the Watch / Throttle / Ignore / Kick scores and the validation slacks.
- **Why:** A cheater can read which behaviour is never punished. The module's own comment at 216-221 says a steady speed hack stays at "Watch". The game and the Library disagree: the module header (6-8) says these are not secrets because the server still rejects bad requests; the Library says anti-cheat thresholds are server-only.
- **Fix:** Move `SecurityConfig` to ServerScriptService. It only requires `Core.Immutable`; the 11 readers change one path each.
- **Library page:** Library/Networking and multiplayer/Project Structure and Bootstrapping ("ReplicatedStorage is public"); Library/Scripting/Module Scripts and Requiring (section 8)

## shared#3 [Medium] `Config.PlayerConfig`:196-236, 270-283; `Config.NetworkConfig`:30-36; `Config.WeaponConfig`:120-142; `Config.SubWeaponConfig`:40-54; `Config.MeleeConfig`:54-58; `Config.SlideConfig`:64-71
- **What:** Server checking tolerances sit inside configs the client also needs: speed tolerance and slack, hover and stall limits, allowed clock skew, lag-compensation window, allowed muzzle offset, melee range and angle slack, slide cooldown slack.
- **Why:** A cheater does not have to probe: they can run, shoot from an offset muzzle or melee at exactly the allowed limit on the first try. This is disclosure only; the server reads its own copy (for example WeaponService:262).
- **Fix:** Split the `Validation` and `Server` blocks into a server-side module, after checking no client or Shared code reads each field.
- **Library page:** same as finding 2

## shared#4 [Medium] `Weapons.ShotMath`:48-51, `Weapons.WeaponClient`:701, `Weapons.Archetypes.Common.ShooterRules`:95; confirmed in `ServerScriptService...WeaponService`:1678
- **What:** The spread seed of a shot is a public hash of the combatant id and the shot's sequence number. The client knows both before it fires, and the server uses the same seed for the next number in sequence.
- **Why:** A modified client can work out the spread offset of its next shot and send a direction turned the opposite way, so every shot lands on the crosshair (no spread), and it can centre a pellet pattern. Skipping sequence numbers to pick a lucky seed is already blocked. This is the price of exact client prediction; it is not written down as an accepted risk.
- **Fix:** Cheapest: accept it knowingly and add an aim-statistics signal. Stronger: mix a server secret per life into the seed and send the final direction back to the shooter.
- **Library page:** Library/Security/Detecting Combat Exploits - Reach Rate and Aim; Library/Lessons/Never trust the client

## shared#5 [Medium] `Config.BalanceConfig.Apply`:304-348, loaded by name from `ItemCatalog`:158-162, `PlayerConfig`:474, `WeaponConfig`:772, `SpecialConfig`:147, `SubWeaponConfig`:140, `PassiveConfig`:135, `SlideConfig`:93, `MeleeConfig`:88
- **What:** Logic lives in the Config folder and runs while modules load: `Apply` overwrites numbers in eight other configs. It is found with `FindFirstChild`; if it is not found, the config silently keeps its old numbers.
- **Why:** The numbers typed in `WeaponConfig`, `PlayerConfig` and `ItemCatalog` are not what the game runs (example: changing the InkSniper price in `ItemCatalog`:151 does nothing). If a client ever required one of these before `BalanceConfig` had replicated, it would keep the old numbers all session while the server used the new ones (not confirmed that this can happen). Breaks two project rules: nothing runs at require time, and Shared config is data.
- **Fix:** Pick one home for the numbers: bake `BalanceConfig` into the eight configs and delete `Apply` and `Paths`, or require `Apply` with a normal `require` so a missing module is a loud error.
- **Library page:** Library/Scripting/Module Design and Dependency Injection (section 6); Library/Networking and multiplayer/Project Structure and Bootstrapping ("Config: one source of numbers")

## shared#6 [Medium] `Config.CrateConfig`:11, 45, 250-263; seller `Config.ShopCatalog`:85, 224, 481
- **What:** Crates are now paid random items (bought with gems, and gems are bought with Robux), but the buy confirm shows the odds per rarity tier only.
- **Why:** Confirmed in ShopView:1607-1636: no list of skins, no chance per skin, no line for the duplicate refund. Checked and good: odds sum to 100, the server rolls from its own copy (CrateRoll:47), and PolicyService is checked and fails closed (StoreService:98). The Library wants every outcome listed with its odds; the game lists tiers. Two comments in `CrateConfig` still say crates are not sold.
- **Fix:** Show each skin with its chance (tier % divided by the skins in that tier) and the duplicate refund, built from the same `CrateConfig` data. Hand to the monetization audit.
- **Library page:** Library/Monetization and live ops/Paid Random Items and Odds Disclosure in Practice

## shared#7 [Medium] `Config.ShopCatalog`:182, 232-267; `Config.BundleCatalog`:51-69
- **What:** The featured bundle is `TestBundle` ("TEST BUNDLE", "4x Value") and every developer product id is 0.
- **Why:** Confirmed safe: the server allows id 0 only in Studio (StoreService:262-265) and otherwise answers "NoProduct" (Store:701, 795, 1261); the client shows "SOON". So nothing can be sold for Robux on a live server and a test name is on a live screen. A launch blocker, not an exploit.
- **Fix:** Create the products, fill in the ids and replace the test bundle before launch.
- **Library page:** Library/Monetization and live ops/Developer Products and ProcessReceipt

## shared#8 [Medium] `Config.ShopCatalog`:183-184, 580, 592-595
- **What:** The featured card's old price and "-30 %" badge are computed from two fixed numbers, and the shown price is one cached server value per product.
- **Why:** Once the real product costs anything other than 799 the badge is wrong for everyone. A player with regional pricing sees the default price, not what they will be charged. The live price is used where it exists (confirmed in ShopView:582).
- **Fix:** Compute the badge from the live price; look the price up on the client, or accept the default-price display knowingly.
- **Library page:** Library/Monetization and live ops/Pricing and Store Design (section 1)

## shared#9 [Medium] `Core.Loader`:256-285 with `ServerScriptService.Server.Bootstrap`:49-64
- **What:** When a service throws during start, Bootstrap sets `BootState = "Failed"` and re-raises. Services already started keep running and the server stays open.
- **Why:** If service 40 of 100 fails, services 1 to 39 run, their remotes exist, and players keep joining a server where, for example, data loads but matches never start. The Library starter kit skips the bad module instead; either choice is valid, but a failed boot is left half alive.
- **Fix:** In Bootstrap's failure branch, kick current and future players with a clear message, or shut the server down.
- **Library page:** Library/Starter kit/Framework code

## shared#10 [Medium] `ReplicatedFirst.LoadingScreen.V2`:2075-2076 (with 2011, 2073)
- **What:** On a match server the screen leaves only when every roster seat is shown filled. The Roster stage's 25-second timeout and the "match is live" flag do not override this.
- **Why:** If a seat's player left before the start, the screen stays up to the 45-second cap while the round may already be running. Not confirmed against the client LoadingController.
- **Fix:** Count the roster as settled when the Roster stage timed out or the match is live.
- **Library page:** Library/UI and UX/Player QoL/Loading Screen Skip and First-Session Goals; Library/Field notes/Streaming Joins - Frozen Players and Loading Screen Teardown

## shared#11 [Medium] `Paint.PaintMath`:79-99
- **What:** The splat wobble builds 14 constants with `math.sin` and `math.cos`; the header says the cell test does not depend on the platform.
- **Why:** The Library says sine and cosine can differ in the last bits between machines (that page is marked unverified). One differing bit can give one edge cell a different owner, the batch hash check fails and the client asks for a full snapshot. It heals itself but costs a snapshot.
- **Fix:** Round the 14 constants to a fixed grid before use.
- **Library page:** Library/World and levels/Seeds Determinism and Reproducible Worlds

## shared#12 [Medium] `Paint.PaintTransport`:100-104
- **What:** `PaintTransport.Client()` returns a dead transport for good if the client networking is not initialised at that moment.
- **Why:** If PaintController asked before `Net.Client.Init` finished, the client would never receive paint and nothing would warn. Not confirmed that the start order makes this impossible (the `Net` header says Bootstrap initialises it first).
- **Fix:** Check `IsInitialized()` inside `On` and `Fire`, or warn once when the inactive transport is returned.
- **Library page:** Library/Scripting/Module Scripts and Requiring

## shared#13 [Medium] `Maps.MapQuery`:46-59, 137-146
- **What:** No result is cached; every getter walks and sorts the whole map.
- **Why:** Eight server callers (BotService, NavBuilder, DamageService.Adapter, ObjectiveService, FlagSetup, SpawnModel, SuperJumpService.Adapter, RotationService.MapSupport). Any that calls per hit, spawn or tick pays a full map walk each time. Call rates were not checked.
- **Fix:** Cache per map and tag, cleared when the map changes.
- **Library page:** Library/Skills/nighty-roblox-performance

## shared#14 [Medium] `Maps.BaseFields`:464-500
- **What:** The base forcefield cache is re-read when `ActiveMap` appears and then only every rescan interval.
- **Why:** On a client, `ActiveMap` appears before all its parts have arrived, so the first read can find few or no panels, and the client answers "no field" until the next rescan. The server is not affected.
- **Fix:** On the client, also refresh when parts are added under the forcefield folder.
- **Library page:** Library/Networking and multiplayer/Instance Streaming

## shared#15 [Medium] `Maps.MapPaint`:46-116
- **What:** It re-implements the paint-face rules of `Paint.SurfaceMapping`, with differences (case-sensitive face names, its own thresholds copied into `MapConventions`).
- **Why:** A part with `PaintFaces = "top,front"` is painted in the match but has no paint faces for `MapPaint`, which the bots' navigation uses (Bots.NavBuilder:21), so bots would not see that wall as climbable.
- **Fix:** Make `MapPaint` call `SurfaceMapping`, or read the same `PaintConfig` keys.
- **Library page:** Library/Scripting/Module Scripts and Requiring

## shared#16 [Low] `Weapons.Subs.RequestGate`:72-82; confirmed in `BombService`:581, 630
- **What:** Bomb throw spacing compares client times only.
- **Why:** A client can stamp two throws at opposite edges of the allowed clock window and throw about one second early, once. Ink cost still applies.
- **Fix:** Also refuse a throw that arrives too soon after the last accepted arrival.
- **Library page:** Library/Security/Detecting Combat Exploits - Reach Rate and Aim

## shared#17 [Low] `Quests.QuestDraw`:77-82; `Missions.MissionsDraw`:242; confirmed in `QuestService.QuestTracker`:685
- **What:** Quest and mission draws are seeded from the user id, the week or day and a salt that is in replicated config. The paid Quest Reroll only adds the server's unix second.
- **Why:** A cheater can run the same module and know next week's quests and the result of a reset, and can time the reroll to get the quest they want. The reward per tier is the same, so this only picks the easiest quest.
- **Fix:** Pass a server-only secret into the salt, or use an unseeded random for the paid reroll.
- **Library page:** none found

## shared#18 [Low] `Networking.Net`:404-416
- **What:** A validator is optional. A client-to-server message with none reaches its handler with an unchecked table.
- **Why:** Today all 49 have one (confirmed by search). Nothing checks it at start, so a new remote added without `SetValidator` would be accepted silently.
- **Fix:** After the services start, raise an error for any client-to-server name with a handler and no validator.
- **Library page:** Library/Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice (section 1)

## shared#19 [Low] `Networking.Net`:424-430
- **What:** The admission filter (how SecurityService drops a throttled or ignored player's messages) lets the message through when the filter itself errors.
- **Why:** A bug in the filter turns the throttle and ignore actions off without anyone noticing. Documented in the code as fail open.
- **Fix:** Log once when the filter errors; consider dropping instead.
- **Library page:** Library/Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice

## shared#20 [Low] `Networking.Remotes`:65-97
- **What:** Seven empty-payload messages name the payload type `ClientReady` (`{ ClientVersion: string? }`), and `MatchLoadedIn` is validated with the LeaveQueue schema (MatchmakingService:1553).
- **Why:** Only naming: a reader looking up the type gets the wrong shape.
- **Fix:** Add an `Empty` payload type and use it.
- **Library page:** none

## shared#21 [Low] `Networking.RequestSchemas`:169-176; `Paint.PaintTransport`:51-60; `Input.KeyBinds`:116-121, 734
- **What:** Small work at require time (a loop over titles, an assert loop over remotes, a loop over every `Enum.KeyCode`).
- **Why:** Project rule: nothing runs at require time. None of it yields. A missing remote name makes the require of `PaintTransport` fail and with it PaintService and PaintController.
- **Fix:** Move the checks into the first call.
- **Library page:** Library/Scripting/Module Design and Dependency Injection

## shared#22 [Low] `Weapons.WorldQuery`:84-108
- **What:** The world cast passes through at most 5 grate parts, then returns "no hit".
- **Why:** A shot or line-of-sight check crossing 5 grates in one line ignores a wall behind them. Maps were not checked for this.
- **Fix:** When the loop runs out, treat the last grate as solid.
- **Library page:** Library/Gameplay/Hitboxes and Hit Detection

## shared#23 [Low] `Weapons.ArchetypeRegistry`:64-81; callers `WeaponService`:762, `GunGameMode`:107
- **What:** The server requires client archetype code only to ask whether a weapon type exists.
- **Why:** The server loads client prediction code it never runs. If an archetype ever fails to load on the server, the weapon is marked missing for the whole session and never retried.
- **Fix:** Add an `Exists` that only does `FindFirstChild` and use it on the server.
- **Library page:** Library/Scripting/Module Scripts and Requiring

## shared#24 [Low] `Weapons.Recoil`:81-103; `Weapons.WeaponTuning`:43-49
- **What:** Live tuning switches: an attribute read and a new `pcall` closure for every shot.
- **Why:** Waste per shot per viewer; cosmetic only.
- **Fix:** Read once and update on the attribute's changed signal, or remove when tuning is over.
- **Library page:** Library/Skills/nighty-roblox-performance

## shared#25 [Low] `Weapons.Archetypes.Shooter`:94-234
- **What:** Shooter keeps its own copy of the `Common.AutoFire` loop and the `Common.Rounds` renderer.
- **Why:** A fix to fire timing must be made in two places.
- **Fix:** Move Shooter onto the common modules when the loop next changes.
- **Library page:** Library/Code style

## shared#26 [Low] `Paint.TurfGrid`:222-245; `Paint.PaintCodec`:546-551
- **What:** The layout hash a snapshot is checked against leaves out dead cells.
- **Why:** A client with different dead cells still passes the check and would count coverage differently. No player sees the client's own coverage today (only a Studio tool reads it).
- **Fix:** Add the dead flags to the layout hash.
- **Library page:** Library/Performance and debugging/Multi-Client and Live Testing

## shared#27 [Low] `Paint.PaintCodec`:493-496, 556-559; `Paint.SurfaceMapping`:912-925; `Paint.TurfGrid`:320-323
- **What:** Four small guards are missing: `DecodeSnapshotOwners` has no type or length check; `ApplySnapshot` loads owners before checking the hash; `FaceToCell` does not handle NaN; `prepare` does not check the position is finite.
- **Why:** No live case: the only callers check first and the server never decodes paint bytes from a client (confirmed: decode runs only in the client PaintController.Replica).
- **Fix:** Add the guards when the files are next touched.
- **Library page:** Library/Scripting/Buffers and Binary Data

## shared#28 [Low] `Paint.TurfGrid`:357, 595, 621; `Paint.PaintMath`:84; `Characters.Gait`:177-194; `ReplicatedFirst.LoadingScreen.V2`:1465-1732
- **What:** New small tables on hot paths: five per paint record, one per moving kid per frame, several per loading-screen frame.
- **Why:** Garbage on busy frames; the cost was not measured.
- **Fix:** Reuse scratch tables if a profile shows it.
- **Library page:** Library/Skills/nighty-roblox-performance

## shared#29 [Low] `Maps.BaseFields`:36, 397-411; `Movement.JumpPads`:32; `Maps.MapConventions`
- **What:** Copies of things owned elsewhere: the name "ActiveMap" is hard-coded twice instead of read from `Types.Keys`; `splatReach` copies the reach formula of `TurfGrid.prepare`; `MapConventions` copies paint thresholds from `PaintConfig`.
- **Why:** A rename or a tuning change in the owner silently leaves the copy behind.
- **Fix:** Read the name from `Keys`; export and call the one formula.
- **Library page:** none

## shared#30 [Low] `Movement.GroundModel`:109-120; `Movement.WallSwim`:250
- **What:** A NaN `Move` vector gives a NaN velocity that sticks until a teleport; a `Move` longer than 1 speeds up side-swim on walls.
- **Why:** Callers were not confirmed. The server decides movement limits from its own state (confirmed in MovementValidationService:285-356, 472-507), so this affects the local simulation and bots only.
- **Fix:** Clamp `Move` to length 1 and reject NaN at the top of the step.
- **Library page:** Library/Lessons/Clamp dt and guard every CFrame write

## shared#31 [Low] `Movement.Grates`:176-205
- **What:** `RailProbe` scans every rail on each call.
- **Why:** Cost not measured; rail count not measured.
- **Fix:** Use the spatial index if a profile shows it.
- **Library page:** Library/Skills/nighty-roblox-performance

## shared#32 [Low] `Core.Loader`:306-318 with `Server.Bootstrap`:153-155
- **What:** On shutdown every service's `Stop()` runs one after another inside one `BindToClose`.
- **Why:** A slow early stop leaves less of the 30 seconds for later ones. Whether saves are at risk depends on DataService having its own `BindToClose` (for the server audit to confirm).
- **Fix:** Confirm DataService saves on its own; if not, run the stops in parallel.
- **Library page:** Library/Skills/nighty-roblox-code-review (Data)

## shared#33 [Low] `Utilities.RateLimiter` as used by `MatchmakingService.CustomLobbyCore`:377-388, 858 and `PartyCore`:1018
- **What:** The join-code and invite limiters are reset when the player leaves.
- **Why:** Rejoining refills the bucket, so the limit costs one rejoin per burst.
- **Fix:** Do not reset on leave; let buckets refill by time and clear old keys on a timer.
- **Library page:** Library/Skills/nighty-roblox-security (rate limiting)

## shared#34 [Low] `Utilities.Log`:38, 52
- **What:** The log level is "Info" and nothing live changes it.
- **Why:** Every info line prints on live servers and in each player's console.
- **Fix:** Set "Warn" outside Studio in the two Bootstrap scripts.
- **Library page:** Library/Performance and debugging/Debugging Live Servers

## shared#35 [Low] `Utilities.Signal`:182-242
- **What:** `Wait` has no timeout, destroying a signal strands waiting threads, and the shared runner thread is reused without a liveness check.
- **Why:** Theoretical: no live caller was found that triggers either case.
- **Fix:** One-line liveness check when the file is next touched.
- **Library page:** Library/Scripting/Building a Signal Library

## shared#36 [Low] `Config.AdminDashboardConfig`:95-237, 208
- **What:** The full admin command list replicates to every client. The "Rig Next Crate" command lets an admin force a crate tier, and rigged rolls show in the public feed.
- **Why:** The server gate holds (confirmed in AdminService.Dispatcher:78-81; the admin list is server-side). Information leak only. Now that crates are paid, a rigged Legendary shown to the lobby misstates the odds.
- **Fix:** Keep rigged rolls out of the public feed, or allow the command in Studio only.
- **Library page:** Library/Security/How Exploits Work - The Client Boundary; Library/Monetization and live ops/Paid Random Items and Odds Disclosure in Practice

## shared#37 [Low] `Config.BotNames`:131-141; `Config.GunGameConfig`; `Weapons.Archetypes.Common.BotUse`; `Ranked.*` except `Tiers`; `Objectives.*`; `Modes.Awards`; `Missions.MissionsStore`, `MissionsRules`, `MissionsDraw`; `Maps.MapValidator` and children; `Maps.MapReachability`
- **What:** Modules only the server (or only tests and dev tools) reads, placed in ReplicatedStorage.
- **Why:** `BotNames` ships a list of slurs (its deny list) to every client and shows how bot names are made. The map validator is about 2,750 lines of tool code sent to players. None of it lets a client change a result.
- **Fix:** Move each next to its reader on the server, if the creator agrees.
- **Library page:** Library/Networking and multiplayer/Project Structure and Bootstrapping

## shared#38 [Low] `Config.RankedConfig`:173 with `Config.QueueConfig`:238-239
- **What:** Ranked records are kept in memory only (`UseDataStores = false`) while ranked playlists are marked queueable.
- **Why:** Not reachable today (confirmed: QueueRules:54-56 refuses ranked playlists in the current deployment). If the deployment mode changed, every rating would vanish with the server.
- **Fix:** Refuse ranked explicitly while the store is off outside Studio.
- **Library page:** Library/Skills/nighty-roblox-data

## shared#39 [Low] `Config.UpdateLog`:44-120
- **What:** The ten update cards are sample text, and the list is not frozen.
- **Why:** The list opens by itself on join with placeholder text (one card promises a 3-second shield; `PlayerConfig` says 1.6).
- **Fix:** Replace the text before launch and freeze the table.
- **Library page:** Library/Skills/nighty-game-launch

## shared#40 [Low] `Config.MatchConfig`:141; `Config.GunGameConfig`:31-35
- **What:** The rotation fallback is the "Dummy" test mode; the Gun Game ladder contains three weapons that `ItemCatalog` marks hidden.
- **Why:** If no rotation entry is playable, live players get a test mode. Whether that can happen was not traced.
- **Fix:** Point the fallback at Turf War; decide on the ladder.
- **Library page:** none

## shared#41 [Low] `Config.ShotVfxConfig`:98-100, 675-688
- **What:** Three particle textures are other creators' assets with no fallback entry (not confirmed).
- **Why:** If an owner restricts one, swirl rings, specks and every teardrop effect draw nothing.
- **Fix:** Upload own copies or add fallbacks.
- **Library page:** Library/Skills/nighty-clean-room

## shared#42 [Low] `Config.MapPictures`:50; `Config.BalanceConfig`:13; `Config.AdminDashboardConfig`:245; `Config.QuestCatalog`:67-288; `Config.RecoilConfig`:105; `Config.ViewFeelConfig`:140
- **What:** These return tables that are not frozen, or frozen only at the top level.
- **Why:** Any script on the same side can change them by mistake for every other reader.
- **Fix:** Use `Immutable.deepFreeze` like the other configs.
- **Library page:** Library/Scripting/Module Design and Dependency Injection (section 6)

## shared#43 [Low] `Missions.MissionsRules`:120-123
- **What:** A new track season replaces the whole track, including tiers reached but not claimed.
- **Why:** A player loses unclaimed rewards when the season number is raised. The header says this is the rule.
- **Fix:** Pay or queue unclaimed tiers before the reset, or tell players they expire.
- **Library page:** none found

## shared#44 [Low] `ReplicatedFirst.LoadingScreen.V2`:94, 2073
- **What:** The loading screen is held for at least 10 seconds with no skip.
- **Why:** A returning player loaded in 3 seconds waits 7 more. This was the creator's request (comment at V2:92). The Library says a loading screen should leave as soon as the player can act.
- **Fix:** Creator's choice: lower the `MinSeconds` attribute.
- **Library page:** Library/UI and UX/Player QoL/Loading Screen Skip and First-Session Goals

## shared#45 [Low] `ReplicatedFirst.LoadingScreen`:818-1528; `LoadingScreen.V2`:600-606, 1031, 1107; `LoadingBoot`:91-92
- **What:** The V1 rollback look ignores the match variant; V2 picks its status text from the bar fill, not the real stage; V2 uses the older `GetTextSize` and a `Font` enum; the default loading screen is removed even if our screen has no parent.
- **Why:** Small: wrong text during a slow save, and a rollback that would misbehave on match servers.
- **Fix:** Fix when the loading screen is next touched.
- **Library page:** Library/Engine reference/Deprecated APIs

## shared#46 [Low] `Admin.AdminProtocol`:33 vs `Types.Keys`:88-90; `Movement.SquidForm`:28, `Movement.CharacterRig`:45, `Characters.RigContract`:25; `UpdateLogModel`:43
- **What:** Duplicated definitions: three admin attribute names, the `Form` type (declared four times), and a maximum copied from `SettingsConfig`.
- **Why:** A rename in one place breaks the other with no error.
- **Fix:** Read from the one owner.
- **Library page:** none

## shared#47 [Low] `Config.AvatarConfig`:57; `Config.RankedConfig`:174-191; `ReplicatedFirst.LoadingScreen.V2`:163, 173
- **What:** A user-id allow-list (empty today), DataStore names and two hard-coded developer user ids are in replicated code.
- **Why:** No leak today. The day ids are typed into the allow-list, every client can read them.
- **Fix:** Keep such lists on the server and replicate only a yes or no.
- **Library page:** Library/Security/How Exploits Work - The Client Boundary

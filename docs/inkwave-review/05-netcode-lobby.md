> Part of the INKWAVE → Roblox review ([index](00-README.md) · [plan](../../PLAN.md)). Source: [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) @ `53b9aa3`; `file:line` references point into that repo (M0 puts a local copy in `reference/inkwave/`). Written by a review agent on 2026-09-29.
> **Editor's note:** the Roblox docs say UnreliableRemoteEvent payloads over **1,000 bytes** are dropped. The 900 B figure below is a safety margin. The plan recommends one place with public, room and solo servers first, and a Hub/Arena split later (PLAN §3.1).

# INKWAVE networking and online lobby

## 0. Overview
- **Topology:** a star relay used as a mesh. Every client broadcasts its own ticks. Hits and lobby requests go to a single recipient. The relay stamps each message with its sender (`m|<id>|`), so the sender can't be spoofed.
- **Authority:** each human owns their own squidkid. The **host** is the oldest member of the relay room. It owns the bots, the boss, the clock and match state, the judge and the lobby.
- **docs/NET.md is out of date.** Where it disagrees with the code, the code is right:
  - Playback delay is `p95(gap)+p90(late)+12 ms`, clamped to **70–300 ms** (netmatch.js:220). NET.md says 85–300.
  - Clock steering is ±8 % while the error is under 120 ms, otherwise −20/+25 %, with a 0.5× floor when starving (255-257). NET.md says 0.35×.
  - The in-match silence timeout is **20 s** (index.js:28). NET.md says 10 s.

## 1. Transport (transport.js)
- **URL:** `wss://inkwave-net.inkwave.workers.dev/room/<CODE>?name=&v=1[&create=1]`.
- **Frames:**
  - Out: `b|json` broadcasts, `s|<to>|json` goes to one member.
  - In: `m|<from>|json`.
  - Control: `welcome{id,host,members}`, `join{m}`, `leave{id,host}`, `err{e}`, and the host-only `{t:'lock',v}`.
- **Timing:**
  - The connect timeout is 8 s.
  - The client sends `"ping"` every 2 s; it doubles as the liveness signal.
  - RTT is an EMA with α 0.3.
  - `?netlag/netjitter/netspike` simulate a bad network.
- **Relay limits:**
  - 8 members and 64 KB per message.
  - 90 msg/s. Four seconds over the limit closes the socket, and more than 270 messages in 1 s closes it at once.

## 2. Lobby (session.js)
- **Room codes:** 5 characters from `BCEFGHJKLMNPQRTUVXYZ23456789`, about 17.2 M codes (line 15).
  - The alphabet leaves out 0/O and 1/I, and W/A/S/D because those keys move the menu cursor.
  - `create` retries up to 4 times if the code is taken.
  - `join` uppercases the code, strips other characters, and needs at least 4 of them (68-82).

| msg | dir | payload |
|---|---|---|
| `me` | guest→host | `{name?,weapon?,style?,ready?,team?:0\|1\|'auto',ping?}`. Sent on join, on each change, and as `{ping}` every 2 s |
| `lobby` | host→all | `{l:{map,time,duration,bots,difficulty,palette,mode,players:[{id,name,team,weapon,style,ready,ping}]}}`. The full snapshot, sent after every `me` including ping reports. Only accepted from the host |
| `emote` | any→all | `{n}`, up to 16 chars, not validated. The UI enforces a 1.3 s cooldown |
| `start` | host→all | `{roster:[{nid,owner,bot,team,slot,name,weapon,style}],map,time,duration,difficulty,palette,mode,host,id}`. `id` is a 6-char match id |
| `ready`/`go` | guest→host / host→all | `{id}` |

- **Join and leave (142-162):**
  - The host adds a joiner as `{team:'auto', ready:false, random style}`, rebalances and rebroadcasts.
  - A `leave` message names the new host. The host rebalances, and `match.onLeave` runs.
- **Teams (170-176, 220-223):**
  - An explicit 0 or 1 is kept while that side has 4 or fewer players.
  - `auto` goes to the smaller side (team 0 on a tie).
  - A request for a full side is refused. Balance isn't enforced, so 3v1 is legal.
  - Guests echo their own changes locally right away, except team.
- **Host settings (228-244):**
  - Map, day or dusk, duration (60–600 s), bots, difficulty, palette, and turf or boss mode.
  - `noBots` stages force bots off.
  - Boss mode on a `noBoss` stage switches the map via `bossFallbackMap`.
  - `canStart` requires every non-host to be ready and no `noBotsStartBlock` (a humans-only stage needs 2+ players, one on each side).
- **Roster (260-280):**
  - Each team gets its humans, then bots up to 4.
  - In boss mode everyone is team 0 and the squad fills to 8.
  - Bots get weapons that are unique within their team, sequential `nid`s, and `owner=host`.
- **Start handshake:**
  1. The host sends `lock(true)`, then `start`.
  2. Each client runs its own countdown: 3/2/1 at 0.35/1.2/2.05 s, GO at 2.9 s, then a 0.5–1.3 s super-jump. The launch is capped at 7 s (menus.js:326, 3402).
  3. The client builds the match and warms shaders for up to 8 s (main.js:610-647), then sends `ready`.
  4. The host sends `go` once every human is ready (players who left count as ready), or 12 s after the first ready (309-317).
  5. The intro runs: 4.2 s for turf, 7.2 s for boss.
- **After results:** the host sends `end` 12 s after results appear, or sooner if it chooses (main.js:342, 849). `endMatch` unlocks the room, clears ready and rebroadcasts. The room persists.
- **The host decides:**
  - team placement, settings and stage rules
  - the roster (slots, bot weapons, names, styles) and the match id
  - `go`
  - bots, boss, clock, finish, and judge (including tie-breaks)
  - when to return to the lobby
- **The relay decides:** room existence, the cap of 8, the lock, host identity, player ids and timeouts.

## 3. Match (netmatch.js)

### Tick `{k:'t', ts, a, e?, c?, B?}`
- Every client sends one at 20 Hz, from its render loop (171-184).
- `ts` is the sender's `performance.now()/1000`, rounded to 3 decimals. There is no shared clock.
- `c` is sent by the host every 0.5 s: `[state, time]`.
- `B` is the host's boss snapshot.
- `a` holds one array per actor the client owns (679-706):

| i | field | quantization |
|---|---|---|
| 0 | nid | int |
| 1-3 | x, **y+smoothY**, z | r2 (1 cm) |
| 4-6 | vx, vy, vz | r2 |
| 7-9 | yaw, aimYaw, aimPitch | r3 |
| 10 | flags | int |
| 11-13 | hp, ink, special | round |
| 14 | charge (burstFrac while streaming) | r2 |
| 15 | turf | round |
| 16 | netTp (teleport counter) | int |
| 17-19 | wall normal (only while climbing) | r2 |
| 20 | dualies lockT | r2 |

- **Flags (39-43):** alive 1, squid 2, sub 4, climb 8, grounded 16, gt1 32 (own ink underfoot), gt2 64 (enemy ink underfoot), charging 128, rolling 256, streaming 512, dodge 1024, subAim 2048, firing 4096, special 8192, sjCharge 16384, sjFlight 32768, flick 65536, slosh 131072, invuln 262144, enemy 524288.

### Event records in `e`: `[ts, type, …]` (105-135)
- **`s`** `[x,y,z, radius, team, seed(r3), kind|0, sx,sy,sz, stretchAmt]`: every non-cosmetic owner splat (paint.js:393-399).
- **`p`** `[nid, type, wid, pos3, vel3, +17 flight/look params]`: every owned projectile (weapons.js:598).
- **`b`** `[nid, 'bomb'|'storm', pos3, vel3]`.
- **`tr`** `[nid, trigger, numeric data]`: shoot, flick, slosh, dodge, charge_release, throw, jump, land, hit`{x,z,amp}`, spawn, special_leap, special_slam (81-93).
- **`ev`** `[name, payload]`: actor:jump, superjump`{phase,to}`, superjump:land, special:use, special:slam`{pos,radius}`, weapon:dodge, weapon:fire`{weapon,muzzle,dir,hand,charge,len}`, splatted`{victim,attacker,cause}`, respawn. Actors are sent as `{n}` and vectors as `[x,y,z]`.
- **Host boss records:**
  - `bm {id,t0,s:u32 seed,d:[tele,act,rec],p}` (bossBrain.js:291-294)
  - `bc [crab,x,y,z,killed]` (boss.js:386)
- Receivers play each sender's records when that sender's playback clock passes `ts` (420-457). This keeps shots, ink and deaths in sync with the animation on screen.

### Direct messages
- **`hit`** `{v,a,d,w}`: sent immediately from the shooter to the victim's owner.
- **`bhit`** `{a,d,weak,w,c}`: guest to host.
- **`st`** `{s,t}`: host to all, on every state change.
- **`res`** `{cov,win,mode,bo,st:[[nid,turf,splats,deaths,bossDmg,weakHits]]}`.
- **`end`**.
- **`own`**: reserved, does nothing.

### Drawing remote actors
- **Playback clock, one per sender (205-260):**
  - The offset is the fastest `now−ts` seen, drifting up 0.25 % per packet.
  - The delay window covers 60 packets. It grows at 2/s and shrinks at 0.35/s.
  - It resyncs if more than 0.5 s off.
- **Interpolation:**
  - x/z use Hermite. y uses Hermite too, unless either end is grounded; then it's clamped to ±2 cm. Everything else is linear, except hp, which steps at the midpoint.
  - Past the newest sample, it extrapolates ballistically for up to 180 ms, then holds. A change in `tp` snaps (264-279, 721-741).
- **Corrections** settle on a damped spring (ω 13). Jumps of 4 m or more are shown as cuts.
- The buffer holds 40 samples.
- Respawning actors stay hidden until the first sample of their new life.
- When actors bump, only the local one yields.

### Clock, state, judge
- **Guests are `follower`s** and never finish or judge (match.js:174, 179).
  - `c` halves any clock error over 0.2 s.
  - `st` snaps time and state, except `judge` (598-608).
  - Intro start skew equals the relay latency.
- **Judging:** the host judges its own grid (a tie is a coin flip). Guests adopt the stats in `res` (match.js:216-228).
- **XP** is computed on each client and stored in localStorage (main.js:821-833).

### Ownership, leaving, migration
- An actor's snapshots are accepted only from its owner (224).
- **When a player leaves** (including 20 s of silence) (627-663):
  - The host takes ownership and adopts the squidkid.
  - It gets a BotBrain at the room difficulty, starts from the last drawn pose, keeps `netTp`, and finishes any pending respawn.
  - Everyone else glides onto the new path (`handoff`).
  - On humans-only stages the squidkid is removed with an ink burst instead.
- **When the host leaves:**
  - The relay promotes the oldest member.
  - The new host adopts the old host's squidkid and bots, sets `follower=false`, and pushes the clock immediately.
  - On the new host, the boss runs `adopt()` (a new BossBrain from its displayed state). Everyone else runs `handoff()`.
- **Gaps:**
  - On a bot stage, a player who leaves between `start` and `bind` (up to about 15 s) is never adopted. `onLeave` returns while `nm.match` is null (628), leaving an actor that is invisible, alive and frozen.
  - If the host leaves after its successor has already sent `ready`, no one ever sends `go`.

### Ink
- **Owners record, then paint.**
  - Replays set `applying` so they aren't re-recorded.
  - Other players' projectiles and bombs are local visual copies (ghosts). They step under `mute++`, so they never paint (paint.js:397; weapons.js:1117-1123, 1288).
  - Online, cosmetic droplets never claim turf (main.js:125-130).
- **Grid:** 0.25 m cells, a pure function of center, radius, team, seed, kind and stretch. The edge shape comes from `blobWobble(seed)`.
- **Rounding leak:** the owner paints with unrounded values but sends r2/r3 values.
  - Edge cells can differ between clients.
  - Kinds inferred from radius can differ too (thresholds 0.3/1.05/1.9 m).
  - The host's grid decides the result regardless.
- **Turf credit:** comes from snapshots (merged by max) and from `res`. The victim's owner paints the 1.7 m death splat in the attacker's ink (actor.js:199-204).
- **Bandwidth (my estimates from the JSON formats, not measured):**
  - Sizes: actor ≈89 B, envelope ≈40 B, `s` 54–69 B, `p` ≈130 B, `weapon:fire` ≈118 B, `tr` ≈30 B.
  - An idle client sends ≈2.6 KB/s. A host running 4 bots sends ≈10 KB/s.
  - A Spritzer firing continuously produces about 95 splats/s, ≈11 KB/s up.
  - Downstream is all 7 peers, up to about 70–80 KB/s. Each client sends about 22 msg/s.

### Hits
- **Routing (`shouldApplyHit`, 667-673):**
  - A remote attacker's hit is dropped: ghosts never hurt.
  - A hit on a remote victim is sent as `hit`, and the shooter shows a predicted hit marker.
  - Otherwise the hit applies locally.
- **What the victim's owner checks (589-595):** the victim is its own and alive, and the attacker exists and is an enemy. `damage()` then applies:
  - invulnerability: 1.6 s after spawning, and during super-jump flight
  - slam armor ×0.25
  - death, which emits `splatted`; that is the shooter's kill confirmation
- **There is no anti-cheat.**
  - Nothing checks that the sender owns the attacker, or checks damage, range, line of sight or fire rate.
  - `s`, `ev` and `tr` records are unauthenticated.
  - The only limit: boss hits are clamped to 2000 per message (boss.js:358).
- **Victim-side exceptions:** Ink Tempest clouds (weapons.js:1319-1328) and boss hazards (bossHazards.js:1-6) are decided by the victim's owner.

### Specials, super jump, respawn
- **Tidal Slam:** `special:use` plus the special flag and the leap/slam triggers.
  - Its ink is the owner's splats: 1 plus a ring of 9.
  - Damage goes through the owner's `applyHit` with a line-of-sight check (actor.js:823-847).
- **Ink Tempest:** a `b` storm record becomes a ghost cloud that doesn't paint.
- **Super jump:** the sjCharge/sjFlight flags plus `superjump{to}`, which draws the landing rings.
- **Respawn:** the owner's timer runs 5.5 s and increments `netTp`. Receivers keep the actor hidden until they see the new `tp`.

### Boss `B`
- **Format:** `[bt, x,y,z, yaw, vx,vz, hp, phase, flags(stun1|dead2|invuln4|visible8), moveT0, anim, turn, flashN, weakN, killer, crabs[[id,x,y,z,yaw,hp]], maxHp, move?]`. The full move is included every 10th tick (boss.js:421-434).
- **Guests** sample it on the host's clock, and `bt` never goes backwards.
- **Hazards** are pure functions of `bm` plus `bt`. The host paints hazard ink.

## 4. Mock (mock.js)
- `?netmock=1` provides the same `G.net` contract offline, for the UI only. It never builds a match.
- It emulates:
  - latency
  - the failure codes ZZZZZ, FULLY, BUZYY and NETXX
  - a simulated host plus 1–3 players whose changes arrive every 0.9–2.8 s
  - ping jitter
  - host migration
  - a guest auto-launch into a fake 6 s match
- A debug API lives at `G.net.mock.*`.

## 5. Roblox port notes

### What Roblox provides, so it goes away
- **The relay and transport.js.**
  - `Player:GetNetworkPing()` replaces the ping.
  - `PlayerRemoving` replaces the liveness checks.
  - The player cap and room lock become checks the arena server runs when a player arrives.
- **Host election and migration**, `follower`, `st`, `own`, and adoption handoffs.
  - Only a "room leader" remains: it holds settings and start rights, and the role passes to the oldest member.
  - Both gaps above disappear.
- **Clock-offset estimation:** use `workspace:GetServerTimeNow()` instead.
- **Character interpolation:** engine physics replication handles it. Keep netmatch's sampler only for anything moved by CFrame, such as the boss or crablets.
- **start/ready/go** becomes a "loaded" barrier plus an `IntroAt` server timestamp, so all intros start together.

### Authority
- **The server owns:**
  - roster, teams, settings, Phase and `EndsAt`
  - the turf grid and every splat
  - bots (the server is their network owner)
  - the boss (`bt = serverTime − epoch`) and its hazards
  - HP, respawn, invulnerability, armor, and ink chip damage and regen
  - the special gauge, turf, judge, and XP (in DataStore)
- **When a player leaves mid-match:** call `SetNetworkOwner(nil)` and attach a BotBrain to the same actor. On humans-only stages, remove the actor with the ink burst instead.
- **Clients own** their own physics, input, aim, ghost projectiles, and predicted ink.
- **The server validates:**
  - movement: speed caps per form
  - super-jump arcs: the server computes `{from,to,t0,dur}` and broadcasts it
  - respawns: replicated through a teleport counter

### Channels
- **Attributes** (reliable, and late joiners get them automatically):
  - Room code, leader and settings.
  - Per player: Team, Weapon, Style, Ready, Ping.
  - Match: Phase, IntroAt, EndsAt and Result.
- **UnreliableRemoteEvent (URE):** payloads of 900 B or less; only the newest state matters. Use it for continuous state, the boss, and cosmetic FX.
- **RemoteEvent (RE):** reliable and ordered. Use it for fires, hit claims, splats, deaths, specials and boss moves.
- Use `buffer` payloads, and type- and length-check everything.

| Remote | Kind | Dir | Payload | Limit |
|---|---|---|---|---|
| LobbyReq | RE | C→S | setMe; settings and start (leader only); emote | 10/s; 1.3 s between emotes |
| Loaded | RE | C→S | matchId | once; go when all loaded, or after 12 s |
| Input | URE | C→S | 10 B: seq, aim i16×2, flags u16, charge, lock | 20 Hz; drop above 30/s |
| State | URE | S→C | t + n×14 B {actor, flags u24, aim, hp, ink, sp, charge, lock, tp} | 20 Hz, ≈2.5 KB/s |
| Fire | RE | C→S | n×22 B {shot u16, t, weapon/kind, muzzle i16×3 in cm, dir i16×3, charge, hand, seed u16} | token bucket at 1.2/fireInterval, burst 3; ink tracked by the server |
| Hit | RE | C→S | n×10 B {shot, drop, target, point i16×3} | ≤1 per round; ≤1 per victim per volley; ≤40/s |
| Action | RE | C→S | special, slamLand, superJump, rollHit | ≤10/s plus cooldowns |
| Splats | RE | S→C | t0 + n×16 B | 20 Hz batches |
| Ghosts | URE | S→others | fire FX and animation triggers | 20 Hz; split at 900 B |
| Events | RE | S→C | splatted, respawn, special, super-jump arc, bomb, boss move, crablet, result | per frame |
| HitAck | RE | S→shooter | victim, dmg, killed | per accepted hit |
| Boss | URE | S→C | about 40 B + 10 B per crablet | 20 Hz |

### Hit lag compensation
- **History:** keep 1 s of per-actor history at 30 Hz: position, capsule (kid or squid), alive, invulnerable.
- **Fire checks:**
  - Clamp `t_fire` to [now−0.35 s, now].
  - The muzzle must be within 2.5 m of the shooter.
  - The shooter must have that weapon equipped, not be in squid form, and have at least 90 % of the ink cost.
- **Hit checks:**
  - The shot must still be live, and the victim must be an alive, non-invulnerable enemy.
  - Rebuild the ballistic path: a straight phase, then gravity 28 with drag. The claimed point must be within 1 m of the path at some time τ.
  - Rewind the victim to `t_fire+τ−ping/2−interp` (interp ≈ 0.1 s), capped at 300 ms back. Accept if the point is within `radius·0.95+size+0.4 m` of the victim's capsule.
  - Raycast from the muzzle to the point, allowing 0.3 m of slack.
- **Damage comes only from the server's tables:**
  - Flick falloff uses the server's path length.
  - Sloshers hit once per volley.
  - Charger damage uses the server-validated charge, with the hitscan tested against the rewound pose.
  - The roller box is −0.2 to 1.35 m forward, with lateral reach up to rollWidth/2 + 0.35 m plus 0.4 m of slack.
- **Area damage** is simulated on the server. Test boss hazards for each victim at `bt − ping/2 − interp`.
- **Direct hits that land on a kid:** simulate each round from the moment its Fire arrives, and hold its ground impact about 100 ms. A direct-hit claim arrives with the same latency and cancels the impact, since in the original a round that hits a kid doesn't paint.
- **Strikes:** count impossible claims and kick repeat offenders.

### Splats to clients
- **Simulation:** the server steps each round from its Fire record at a fixed 60 Hz. It uses the same trail cadence: the first drop at 2.5 m, then one every `trailEvery`. It paints, and credits turf and special.
- **Quantize, then apply:** the server rasterizes the already-rounded record, and clients rasterize the same bytes. The grids come out bit-identical, which fixes the rounding leak.
- **16 B record:**
  - position: i16×3, in cm
  - radius: u8, in steps of 1/50 m
  - team and kind: u8
  - seed: u16
  - stretch: i8×3
  - stretchAmt: u8
  - actor: u8
  - tOff: u8, in 4 ms steps
- That is 3.5–4× smaller than the JSON. Send it in 50 ms batches, and have clients play it on the delayed timeline.
- **Load:**
  - About 1.5 KB/s per shooter firing continuously.
  - About 12 KB/s if all 8 players fire at once; 2–5 KB/s is typical.
  - Grouping splats per round brings a record down to about 9 B.
- **Prediction:** the shooter predicts its own splats. The server's echo carries (actor, shot), so duplicate FX can be skipped; re-applying a splat to the grid changes nothing.
- **Reconnects:** send the whole grid at 2 bits per cell, run-length encoded.

### Private rooms with 5-character codes
- **Create (hub):**
  1. Generate a code from the same alphabet.
  2. Claim it with `MemoryStoreService:GetHashMap("Rooms"):UpdateAsync`, retrying up to 4 times.
  3. `TeleportService:ReserveServer(ARENA)` returns the access code and private server id.
  4. Store `{a, ps, n, locked}` with a 180 s TTL, plus `ServerRooms[ps]=code`.
  5. Call `TeleportAsync` with `ReservedServerAccessCode`.
- **Join (hub):** if the room is missing, full (8) or locked, return the original's errors.
- **Arena server:**
  - Re-check on `PlayerAdded` and send the player back if the room is full or locked.
  - Resolve its own code through `game.PrivateServerId`. Don't use TeleportData for this; it passes through the client.
  - Refresh the TTL every 60 s.
  - Delete the entry when the room empties or on `BindToClose`. Otherwise a stale access code could spawn an empty room.
- **Roblox VIP private servers** are owned and shared by link, so they can't use codes.

### Public 4v4 queue
- **Queue:** a MemoryStore SortedMap of parties, scored by enqueue time.
- **Matchmaker:** one hub holds a 10 s lease. Every 1–2 s it:
  1. Groups 8 players. Each party (up to 4) stays on one team; teams are balanced by party size, then skill.
  2. Calls `ReserveServer`.
  3. Writes `Assign[userId]` with a 60 s TTL.
- **Delivery:** hubs poll for their players' assignments and teleport each group with one `TeleportAsync`.
- **Timeout:** after 30–45 s, start with 2 or more humans and fill the rest with bots, as `start()` does.
- **Public arenas** have no leader. The server rotates maps and starts matches automatically.

### Places
- **Hub** (start place): menus, locker, DataStore profile, code entry, queue, parties.
- **Arena** (reserved servers only): a room's whole life. The cycle is lobby phase, match, results, then back to the lobby phase; the room persists, as in the original.
- **Studio:** it can't teleport, so keep a mock.js-style fake behind the room interface.
- **Also:**
  - Filter custom names with TextService.
  - Never trust damage, turf or results reported by a client.

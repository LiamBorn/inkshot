# Second first-person live pass (scripted)

Blocks to paste into `execute_luau` one after another during a Play in the WIP place (Studio in front: 60 fps).
Take `reference/admin_dashboard/build/.playtest_lock` first; check `pmset -g batt` (no playtest under 25 % on battery).

| Block | Datamodel | What |
|---|---|---|
| `A_join.lua` | Client | waits for the lobby, closes the bundle card, records the saved `MatchView`, freezes the bots, joins Duels 1v1 |
| `B_skip_SERVER.lua` | Server | skips the matchmaking wait, waits for the round |
| `C_setup.lua` | Client | `pausetimer on`, `god me on`, `infink me on`, `MatchView` = First, starts the driver (`FppLive` / `FppFire` attributes) |
| `D_gun.lua` | Client | one gun (edit the `GUN, HOLD, WATCH, PULSE` line): equips it with the admin `weapon` command, fires standing, prints the camera's and the gun's kick; leaves the trigger held for a capture |
| `E_sights.lua` | Client | the AK in the sights: the pose, the kick; trigger held for a capture |
| `F_carry.lua` | Client | the pistol (slot 2): circle run, the carry's pose and swing, the trigger out of the carry frame by frame |
| `G1_squid_dry.lua` | Client | kid -> squid on bare floor, twice: the eye must stay at 1.700 (the 2026-11-12 fix) |
| `G2_ink_line.lua` | Client | taps a dotted line of ink while running, swims it back and forth; prints the profile timeline for `../gap_sim.py` |
| `H_land_sway.lua` | Client | (never run; replaced by H2) a jump, a fast turn |
| `H2_land_sway.lua` | Client | (after A and B; `LABEL`, `SETUP` on its first line) two standing jumps and five turns of the view, every render frame recorded and replayed through the real `ViewFeel` module: the gaps it prints are the live rig against the module. Spawned: lines tagged `[FPP-H <label>]` in the log, the summary on the attribute `FppH_<label>`. Then `I_restore.lua` |
| `I_restore.lua` | Client | driver off, `MatchView` back to what A found; then stop Play and remove the lock |
| `R_recheck.lua` | Client | (after A and B, instead of C..I) straight runs with the AK and the pistol: the root's velocity dips counted next to the carry's drops, the time back to the hip after a stop; restores `MatchView` itself |

`screen_capture` after C, each D, E, F and G2. Then `python3 ../gap_sim.py "<profile timeline>"`.

Notes from the two runs on 2026-11-12: admin commands typed before the round is really up (`MatchPhase` Playing AND the gameplay HUD showing) do not take (`pausetimer`, `weapon`); a long block should `task.spawn` its work, write its lines to a player attribute and `print` them, because the tool gives up after about 30 s while the block runs on; straight runs along the freest raycast direction beat circles (a circle bumps into boxes and reads as a carry drop).

Notes from the 2026-11-12 morning run (H2): with Studio in the background the render step runs at about 16 a second while Heartbeat keeps 60, so a recorder must write ONE row per render step (the first run wrote every pose four times); Studio can stall for seconds there (single frames of 1.4 s, 1.5 s and 9.2 s were recorded) and a client call then answers "Target is not reachable"; `AddLook` is scaled by the camera's look scale (x 1.5 here), so measure the turn from the camera, do not trust the asked angle; the rig's turn in camera space is the feel's Turn, and the point G of its pivot frame (`BodyRest * Grip` of the template in ReplicatedStorage.FPSViewModels) sits at P + G + Offset, with P moving a little with the field of view (FovMatch); `../land_check.py <file> "<segment name>"` replays a jump's rows through a port of the inertia layer; the breathing drift is switched off for exact comparisons with the attribute `Breath = false` on ViewFeelConfig IN THE PLAY CLIENT only (cleared by the block). Raw lines of that run: `../../captures/live3/`.

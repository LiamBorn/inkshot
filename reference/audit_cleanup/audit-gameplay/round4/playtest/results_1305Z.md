# Round 4 measurement playtest (2026-11-13 13:05:32-13:13:06Z, both locks; Studio e52500d5-..., in Edit before and after)

Studio drawing (55-56 fps, Heartbeat). Client captures through DiagnosticsController DevBridge (PerfCapture / PerfProbe),
PaintRenderer DevBridge BeginMeasure/EndMeasure + Profile (SplatGenerator phases), FX / Audio / Map stats. Studio test
profile (DataStore InkwaveProfiles_Studio); nothing else changed. Scripts: this folder (p1..p5).

Note: the gcinfo() allocation sampler in p2 measured the command VM (heap 10.5 MB), not the game scripts' VM: not used.
The game VM's heap is PerfCapture Memory LuaHeapStart/End/Max.

## 1. Lobby, the background CTF bot round on TidewaterPlaza (11 combatants), 13:09:53Z + 40.2 s (right after boot)
- 2246 frames, 55.9 fps; frame ms avg 17.9 / p50 16.6 / p95 33.5 / p99 47.4 / max 203.7; measured work avg 2.97 (p95 7.53)
- PaintRenderer 1.125 ms/f (max 29.66); CharacterVisualController 0.262; Recv.PaintSplatBatch 0.248; PassController 0.200;
  FXController 0.178 (max 21.69); ProjectileRenderer 0.157; Recv.ShotsFired 0.123; MatchHud 0.100; MapController 0.069;
  WeaponController 0.043; AudioController 0.024; MobileController 0.014; RenderStepMs avg 2.34
- LuaHeap (game) start 74.0 / end 90.6 / max 105.9 MB; GuiMb 220.4; TotalMb 8404 (Studio)
- PaintRenderer: RendererMsAvg 1.115, max 29.66; StepsOverBudget 83 of 2246 (3.7 %); EvaluateMsMax 26.34; FlushMsMax 15.66
  (FlushCalls 4204, FlushMsTotal 189.9 = 0.08 ms/frame); IntakeMsMax 13.85; 4931 records in the window; pages 4,
  imageMB 12.08 + cpuMB 15.31 (Quality 3 = High)
- SplatGenerator profile (s over the window): Setup 0.2745, Rows 0.8121, Sort 0.0561, Extras 0.0621 = 1.205 s
  = 0.54 ms/frame; 5971 stamps (0.20 ms each); Sort 9.4 us per stamp
- FX: Tier High, Records 11, Instances 63. Audio: Played 211, Stolen 78, Dropped 93, Culled 1165, Loops 4.
- Map: Raster 200 x 352 (EditableImage), BuildMs 7439 (sliced), Refreshes 0 in the lobby (nothing refreshes while undeployed).

## 2. 1,000-coin QuestBurst in front of the camera (lobby), 6.1 s
- 53.3 fps; frame avg 18.8 / p95 37.3 / p99 54.3 / max 66.5; work avg 4.37 (max 42.5)
- FXController 1.081 ms/f (lobby baseline 0.178), max 32.75 ms (the burst's start frame); +447 Workspace instances at the peak
- LuaHeap 73.1 -> 93.2 MB

## 3. Bot duel (Duels1v1, 2 combatants), 13:11:28Z + 37.9 s (Intro > Playing)
- 2122 frames, 56.0 fps; frame avg 17.9 / p95 23.7 / p99 43.2 / max 203.3; work avg 2.16
- MatchHud 0.729 (not mine); PaintRenderer 0.316; CharacterVisualController 0.109 (0.208/call); FXController 0.084;
  ProjectileRenderer 0.082; MapController 0.082 (max 18.92); WeaponController 0.079 (0.149/call); CameraController 0.078
  (0.148/call); MovementController 0.072; InputController 0.017; MobileController 0.013; AudioController 0.011
- Paint: RendererMsAvg 0.31, max 7.6; FlushMsMax 4.09; SplatGenerator Setup 0.053 / Rows 0.182 / Sort 0.039 / Extras 0.086 s
- Map: Raster 96 x 128, 23 refreshes in 38 s
- The camera was not at the head at the window's end (third person, or the intro): CameraController 0.15 ms per call either way.

## 4. Same duel, next round (Intro, no character), 15.1 s
- Recv.PaintSnapshot: one call of 131.1 ms (the new round's Reset + Snapshot); Recv.PaintReset 12.3 ms; MapController
  1.04 ms per call (max 20.1: the new raster build)

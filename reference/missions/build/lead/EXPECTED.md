# Expected live checksums after every Missions push (lead's verify list)

Sum = `(h * 31 + byte) % 2^32` over Source. Updated as sessions report.

| Script | bytes / sum | from |
|---|---|---|
| Drafts.PassScreen_Missions (ScreenGui) | Missions: Frame 32 + 1, ImageButton 8, ImageLabel 58, ScrollingFrame 2, TextLabel 21; Minimal 76 desc.; anchors 0 off | ms-import (verified by lead 22:5x) |
| Client.Controllers.PassController.Missions.MissionsInk | 72952 / 1875038709 (v2) | ms-ink |
| Client.Controllers.PassController.Missions.MissionsMotion | 22549 / 1506176443 | ms-screen (live) |
| Client.Controllers.PassController.Missions.MissionsLayout | 19335 / 1546234901 | ms-screen (live) |
| Client.Controllers.PassController.Missions (binder) | 150540 / 4124028483 | ms-screen (pending) |
| Client.Controllers.PassController | 47267 / 3912319894 | ms-screen (pending) |
| Client.Controllers.LobbyController | 129448 / 19023051 (on 125529 / 2782974317) | ms-screen (pending) |
| Client.Controllers.LobbyController.InputRouting | 4416 / 1160459010 | ms-screen (pending) |
| Server.Services.QuestService.QuestTracker | 27979 / 3204099614 | ms-systems (verified 22:48) |
| Server.Services.QuestService | 28506 / 3080298527 | ms-systems (verified 22:48) |
| Shared.Networking.RequestSchemas | 9690 / 2564921544 | ms-systems (verified 22:48) |
| Shared.Networking.Remotes | 15464 / 3635151554 | ms-systems (verified 22:48) |
| Shared.Types.Net | 27045 / 731171658 | ms-systems (verified 22:48) |
| Tests.UIKit.Contracts.spec | 20727 / 3339461220 | ms-systems |
| Tests.QA.Integration.RemoteFuzz.spec | 25555 / 2288196285 | ms-systems |
| Client.Controllers.QuestController.QuestToast | 35064 / 225728625 | ms-systems |
| Server.Bootstrap | 7553 / 545651548 | ms-systems |
| Server.Services.AdminService.Commands.missions | 5967 / 2116763534 | ms-systems (new) |
| Tests.Missions.MissionsRules.spec | 22705 / 2824657089 | ms-systems (new) |
| Tests.Missions.MissionsService.spec | 24823 / 2774889839 | ms-systems (new) |
| Tests.Missions.MissionsController.spec | 10096 / 3393775857 | ms-systems (new) |
| Shared.Config.MissionsConfig | 5636 / 2386452760 | ms-systems (live) |
| Server.Services.DataService.ProfileSchema | 73790 / 2096706258 | ms-systems (live) |
| Client.Controllers.MissionsController | 14594 / 839180535 | ms-systems (live) |
| Server.Services.MissionsService | 17782 / 3831125635 (+ MissionsCore 26630 / 2527589990) | ms-systems (live) |

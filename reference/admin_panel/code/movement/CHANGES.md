# Movement helper changes (admin panel, 2026-10-08)

Local copies of everything below are in this folder; the pre-change sources are in `original/`.

| Script | Change | Checksum before → after |
|---|---|---|
| `ServerScriptService.Server.Services.MovementValidationService` | `SetExempt(id, on, reason?)`, `IsExempt(id)` (CONTRACT §6) | 220874824 → 77863490 |
| `…MovementValidationService.MovementValidator` | per-track exemption reasons; `exempt()`, `_checkInkState`, grounded-request leniency; `SetExempt` / `IsExempt`; off = `Reset(position, HandBackGrace)` | 800713795 → 68654279 |
| `ReplicatedStorage.Shared.Movement.CharacterDriver` | `StepFly`, `FlyDirection`, `FlyVelocity`, `Flying`; `Step` / `SetPassive` hand the motor back at rest | 1190167933 → 1942029028 |
| `StarterPlayer…Controllers.MovementController` | `AdminFly` attribute → `StepFly`; raw FlyConfig keys; `IsFlying()`; DevBridge State `FlyOn` / `Flying` | 1594327867 → 2245066880 |
| `ReplicatedStorage.Shared.Config.FlyConfig` | new | 3429123813 |
| `…AdminService.Actions` | new (live instance + `Actions.new(services)` for specs) | 4075798284 |
| `…AdminService.Commands.to / bring / tp / fly / freeze / unfreeze` | new | 2053434753 / 3713442662 / 1089954037 / 691127557 / 4273552462 / 129647042 |
| `ServerStorage.Tests.Admin["Actions.spec"]` | new, 14 pass | 2986988182 |
| `ServerStorage.Tests.Admin["MovementCommands.spec"]` | new, 10 pass | 2110566672 |
| `ServerStorage.Tests.Admin["MovementExempt.spec"]` | new, 10 pass | 3563343306 |
| `ServerStorage.Tests.Admin["FlyDriver.spec"]` | new, 8 pass | 3182584932 |
| `ServerStorage.Tests.Admin.Integration["AdminLive.spec"]` | new (Play only; skips in Edit) | 718553397 |

Regression filters after the engine push (same counts as the baseline): Movement 95/0/1, Squid 71/0/3,
Character 192/0/2, Security 67/0/3, Bots 114/0/10.

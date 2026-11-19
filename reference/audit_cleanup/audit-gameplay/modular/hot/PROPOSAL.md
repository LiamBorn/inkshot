# View-gun feel code in two files (MODULAR.md): proposal, NOT pushed

CVC.ViewGun (the hands-free gun that guns without a rig still use) and CVC.ViewFeel (the six template rigs) carry two
IDENTICAL pieces; everything else (stride bob, sway lag, inertia, run carry) is two different implementations with
different numbers (CameraConfig.FirstPerson.Gun vs ViewFeelConfig): merging those would change the fallback's feel.

Drafted, bit-identical (same floats, same operation order), built on the 14:41Z copies:
- hunks/MathUtil.lua (mine, additive): MathUtil.clampVector(v, limit) 1205170446 -> 1629719359
- hot/ViewFeel.lua (first-person polish's file): clampVector -> MathUtil alias; new pure ViewFeel.breath(w, breath, k) ->
  (offset, roll), used by its Breath layer. 604165972 -> 869582038
- hot/ViewGun.lua (CVC child): require ViewFeel (no cycle); clampVector alias; its breath lines -> ViewFeel.breath with
  its own Breath numbers. 408995289 -> 1732764681

Both are hot files: each needs the weapon-inspect session's OK (first-person polish owns ViewFeel). On 2026-11-12 ~23:xxZ
neither session was running (not in the session list), so nothing was sent or pushed. Next: the lead / the user decides
(OK -> push with Characters/ + InputCamera/ specs; or "skip: owners' call").

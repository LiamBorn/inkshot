
(2026-11-18, FinalV5: reference/gameplay_ui_build/crosshair/CHANGES.md; reference/gameplay_ui_plan/PLAN.md round 3
point 2, D24 / D25, §5 M6-M9 / M14) The ammo bar: a box with ArcLook = "Ticks" (the FinalV5 template) draws, in place
of the ink arc and its bubbles, one white tick per round of the gun in hand on the board's quarter ring
(CrosshairConfig.AmmoBar: centre + (3, 1), r 56.4-64.8, from the bottom end round to the right), lit from the bottom.
  * A shot dims the top lit tick on its frame (Shot: predicted; the record's Ammo then takes it); a top-up relights
    them; low (AmmoModel.isLow, never a full magazine) pulses the lit ones toward red (the arc's I4); the shot that
    empties the magazine dims them all with one pink flash (M7).
  * A reload hides the ticks (0.08 s) and the solid ring (the AmmoRing picture, cut by a UIGradient through the ring's
    centre) rises from the bottom end over the reload (ReloadEndsAt + ServerNow in the Step input, else the gun's
    ReloadTime); it lands with every tick lit and a x1.06 pop (M9). A switch rebuilds the bar for the new magazine at
    once. A slot without a magazine (the grenade) shows the solid ring as the ink tank (the gauge's share, white); a
    one-round magazine (the rocket) is one tick: the whole ring.
  * It stays on while a gun is held (D24; ArcAlways = false on the box: the arc's fade), turns with the squid tilt at
    full strength, and shakes with its spent ticks flashing red on a refused trigger (the arc's I5).
  * AmmoBarLook = "Video" on the box: the user's video's dark spent ticks and dark track under the solid ring.
Every other box (FinalV4) draws the ink arc exactly as before.

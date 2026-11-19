
-- (2026-11-18, FinalV5) The ammo bar's parts (made at the bind on a "Ticks" box, else on its first frame): the track
-- under the solid ring, the ticks (a pool of Frames), a one-round magazine's tick (the whole ring), the solid ring and
-- its cut.
type BarParts = {
    Track: Part,
    Ticks: { Part },
    Round: Part,
    Fill: Part,
    Cut: UIGradient,
    CutShare: number, -- the share the cut was last written for (-1: never)
}

-- (2026-11-18, FinalV5) The ammo bar's state: stepped from GameplayScreen's frame input (stepBar), drawn by drawBar.
type BarState = {
    On: boolean, -- the box draws the bar (ArcLook "Ticks") as of the last Step / Render
    Weapon: string?, -- the gun in hand
    Mag: number, -- rounds in its full magazine (0: the slot fires from the tank)
    Record: number?, -- the record's Ammo, whole rounds
    Pending: { number }, -- predicted shots (Shot's clock) the record hasn't taken yet
    Lit: number, -- ticks lit
    Reloading: boolean,
    ReloadFrom: number, -- when the bar saw the reload start
    ReloadTo: number, -- when it ends (ReloadEndsAt on the server's clock, else the gun's ReloadTime)
    ReloadRecord: number?, -- the record's Ammo when it started (a landed reload shows full until that changes)
    LandedUntil: number,
    DoneAt: number, -- M9: the landed pop
    EmptyAt: number, -- M7: the pink flash
    -- the last frame (Inspect)
    Alpha: number,
    TickAlpha: number,
    Fill: number, -- the solid ring's share
    Pop: number,
    Flash: number,
    Low: boolean,
    Drawn: string, -- "Ticks", "Reload", "Ink", "Round", "Share" or "None"
    Ticks: number, -- tick parts drawn
}


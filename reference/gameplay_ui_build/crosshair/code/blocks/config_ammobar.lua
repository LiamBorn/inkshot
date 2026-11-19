
    -- (2026-11-18, FinalV5: reference/gameplay_ui_build/crosshair/CHANGES.md; reference/gameplay_ui_plan/PLAN.md round 3
    -- point 2, D24 / D25, §5 M6-M9 / M14) The ammo bar, drawn by CrosshairRig in place of the ink arc on a Crosshair box
    -- with ArcLook = "Ticks" (the FinalV5 template): one tick per round of the gun in hand on the board's quarter ring
    -- (Figma GameplayShowcase 2214:2339, "Ammo Bar" 2396:32), lit from its bottom end, and the drawn solid ring (2352:167,
    -- the AmmoRing picture) for a reload's rise and the grenade's ink. Design px from the crosshair's centre; angles in
    -- degrees clockwise from screen right (90 = straight down). The motion numbers are the plan preview's
    -- (preview/gameplayui.js buildTicks, setArc, ui._empty, ui._reload).
    AmmoBar = {
        Centre = Vector2.new(3, 1), -- the ring's centre (board 963, 541)
        Inner = 56.4,
        Outer = 64.8,
        From = 90, -- the bottom end: the first round, where the ticks light from
        To = 0, -- the top-right end
        RingImage = "rbxassetid://89660530223561", -- AmmoRing: the white quarter ring r 56.4-64.8, its centre the top-left
        RingBox = 64.8, -- the picture's box (its top-left corner on Centre)
        -- a tick's share of its step: Share, ShareFew with Few rounds or fewer (the board's 30 ticks)
        Share = 0.7,
        ShareFew = 0.8,
        Few = 12,
        Pool = 64, -- tick Frames made at the bind; a bigger magazine draws the solid ring as its share
        Lit = { Color = Color3.new(1, 1, 1), Opacity = 0.95 }, -- white, not team ink
        -- the spent ticks and the track under the solid ring, by the box's AmmoBarLook: "Plan" (the default: white 22 %,
        -- no track) or "Video" (the user's video, measured 2026-11-18: black about 62 % for both)
        Looks = {
            Plan = { Spent = { Color = Color3.new(1, 1, 1), Opacity = 0.22 }, Track = { Color = Color3.new(1, 1, 1), Opacity = 0 } },
            Video = { Spent = { Color = Color3.new(0, 0, 0), Opacity = 0.62 }, Track = { Color = Color3.new(0, 0, 0), Opacity = 0.62 } },
        },
        Empty = { Color = Color3.fromRGB(244, 52, 118), Opacity = 0.82, Time = 0.45 }, -- M7: #F43476, one flash (quad out)
        Hide = 0.08, -- M8: s the ticks take to hide when a reload starts (quad out)
        Pop = { Scale = 1.06, Time = 0.22 }, -- M9: a landed reload pops the bar 1.06 -> 1 (quad out) about Centre
        Predict = 0.5, -- s a shot's tick stays dim before the record's Ammo takes it (else it lights again)
        Landed = 0.4, -- s a landed reload shows full while the record's Ammo hasn't arrived
        EndSlack = 0.3, -- s: a reload that stops earlier than this before its end was cut short (no pop)
        ReloadTime = 1.6, -- s: a reload's length when neither ReloadEndsAt nor the gun's Magazine gives one
        Edge = 0.6, -- px: the solid ring's soft front
        MinShare = 0.002, -- no solid ring under this share
        FullShare = 0.999, -- uncut from here
    },


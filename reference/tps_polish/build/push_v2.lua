local HUNKS = {
	{ "ReplicatedStorage.Shared.Characters.KidPoser",
[==[    RecoilHead: number?, -- share of the rise the head nods back
}]==],
[==[    RecoilHead: number?, -- share of the rise the head nods back
    -- (2026-11-12, third-person polish: the on-screen check) true on a body whose torso is one piece (R6; set by Puppet):
    -- there the legs hang from the chest, so whatever leans the chest tips the whole body unless the legs turn back
    Rigid: boolean?,
}]==] },
	{ "ReplicatedStorage.Shared.Characters.KidPoser",
[==[        crouch(pose, SHOOT.Brace * brace * (0.4 + 0.6 * still))
        P[CHEST] -= (SHOOT.BraceChest + SHOOT.FireLean * clamp01(k.FireHold or 0)) * brace
        P[HEAD] += SHOOT.BraceChest * 0.6 * brace
        R[HIPL] -= SHOOT.BraceStance * brace * still
        R[HIPR] += SHOOT.BraceStance * brace * still]==],
[==[        crouch(pose, SHOOT.Brace * brace * (0.4 + 0.6 * still))
        local lean = (SHOOT.BraceChest + SHOOT.FireLean * clamp01(k.FireHold or 0)) * brace
        P[CHEST] -= lean
        P[HEAD] += SHOOT.BraceChest * 0.6 * brace
        R[HIPL] -= SHOOT.BraceStance * brace * still
        R[HIPR] += SHOOT.BraceStance * brace * still
        -- (2026-11-12, the on-screen check) on a one-piece torso the lean tipped the legs along: the body stood like a
        -- leaning plank. The legs turn back by the lean there (by LegCounter of it on a jointed body). Standing still,
        -- the left foot goes forward and the right one back (Stagger): a shooter's stance; the ankles keep the feet flat
        local counter = lean * (if k.Rigid == true then 1 else (SHOOT.LegCounter or 0))
        local stagger = (SHOOT.Stagger or 0) * brace * still
        local behind = stagger * (SHOOT.StaggerBack or 1)
        P[HIPL] += counter + stagger
        P[ANL] -= counter + stagger
        P[HIPR] += counter - behind
        P[ANR] -= counter - behind]==] },
	{ "ReplicatedStorage.Shared.Characters.KidPoser",
[==[        P[CHEST] += (k.RecoilTorso or 0) * rise
        P[HEAD] += (k.RecoilHead or 0) * rise]==],
[==[        local rock = (k.RecoilTorso or 0) * rise
        P[CHEST] += rock
        P[HEAD] += (k.RecoilHead or 0) * rise
        if k.Rigid == true then
            -- (2026-11-12, the on-screen check) a one-piece torso: the legs stay planted while it rocks back (they swung
            -- forward with it, the feet skating a fifth of a stud on a heavy shot)
            P[HIPL] -= rock
            P[HIPR] -= rock
        end]==] },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet",
[==[    if (kidMode ~= "Hidden" or eyeHidden) and avatar ~= nil then
        KidPoser.solve(anim.Kid, self._kidPose)]==],
[==[    if (kidMode ~= "Hidden" or eyeHidden) and avatar ~= nil then
        -- (2026-11-12, third-person polish) a one-piece torso (R6): KidPoser keeps its legs from tipping with the chest
        anim.Kid.Rigid = avatar.Skeleton.Rig == "R6"
        KidPoser.solve(anim.Kid, self._kidPose)]==] },
	{ "ReplicatedStorage.Shared.Config.CharacterVisualConfig",
[==[            BraceStance = 0.05, -- radians each leg stands out (feet apart), standing still]==],
[==[            BraceStance = 0.05, -- radians each leg stands out (feet apart), standing still
            -- (2026-11-12, the on-screen check) standing still the left foot goes forward by Stagger radians and the
            -- right one back by StaggerBack of it. LegCounter: how much of the chest's lean the legs turn back on a
            -- jointed (R15) body; a one-piece (R6) torso always gets all of it, or the whole body tips like a plank
            Stagger = 0.16,
            StaggerBack = 0.75,
            LegCounter = 0,]==] },
	{ "ReplicatedStorage.Shared.Characters.PuppetAnimator",
[==[        _fireHold: number,
]==],
[==[        _fireHold: number,
        _brace: number, -- (2026-11-12) the firing stance's own blend (the inspect's arm hold raises Kid.AimBlend, not this)
]==] },
	{ "ReplicatedStorage.Shared.Characters.PuppetAnimator",
[==[    self._fireHold = 0
]==],
[==[    self._fireHold = 0
    self._brace = 0
]==] },
	{ "ReplicatedStorage.Shared.Characters.PuppetAnimator",
[==[        self._fireHold = damp(self._fireHold, if firing then 1 else 0, if firing then shoot.FireHoldIn else shoot.FireHoldOut, dt)
        kid.Brace, kid.FireHold = kid.AimBlend, self._fireHold]==],
[==[        self._fireHold = damp(self._fireHold, if firing then 1 else 0, if firing then shoot.FireHoldIn else shoot.FireHoldOut, dt)
        -- (2026-11-12, the on-screen check) its own blend: Kid.AimBlend is raised by the inspect's arm hold further down
        -- and kept from frame to frame, so the stance leaked into a weapon inspect (the body leaned while showing the gun)
        self._brace = damp(self._brace, if aiming then 1 else 0, KID.AimLambda, dt)
        kid.Brace, kid.FireHold = self._brace, self._fireHold]==] },
}

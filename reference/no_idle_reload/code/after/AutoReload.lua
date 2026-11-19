--!strict
--[[
	AutoReload — (2026-10-11, user request: "Remove the thing if you shoot and u stop for a second it starts auto
	reloading. reloading is per each gun and keeps their ammo as it is okay.") when the gun in hand reloads without
	the player asking. WeaponController asks it every frame (stepArsenal); notes in reference/no_idle_reload.

	Only an EMPTY magazine reloads by itself: no reload runs, none is already due (the emptying shot schedules one
	Magazine.AutoReloadDelay later, and the server starts its own then) and the last automatic try was at least
	RetryInterval ago (a tank without one round's ink refuses it; it is tried again). That covers a gun emptied by
	its last shot, an empty gun switched into hand and an empty gun whose ink tank refilled.
	A part-used magazine never reloads by itself: not after a pause in firing (the 2026-10-08 idle top-up is gone)
	and not after a switch. Each gun keeps its own rounds until the player reloads it (R / pad X / the touch RELOAD
	button: InputController.ReloadPressed) or empties it; every (re)spawn refills them all (Arsenal.Refill, on the
	server and in the prediction).
	Pure: specs drive it (Tests/Weapons/AutoReload).

		AutoReload.ShouldStart(facts): boolean
		AutoReload.RetryInterval                  seconds between automatic tries of an empty magazine
]]

export type Facts = {
	UsesMagazine: boolean, -- the slot in hand has a magazine (not the grenade, not a retired ink-per-shot weapon)
	Ammo: number, -- rounds in that magazine
	Reloading: boolean, -- a reload runs
	Due: boolean, -- the emptying shot's automatic reload is still scheduled
	SinceTry: number, -- seconds since the last automatic try
}

local AutoReload = {}

AutoReload.RetryInterval = 0.5

function AutoReload.ShouldStart(facts: Facts): boolean
	return facts.UsesMagazine
		and facts.Ammo < 1
		and not facts.Reloading
		and not facts.Due
		and facts.SinceTry >= AutoReload.RetryInterval
end

return table.freeze(AutoReload)

#!/usr/bin/env python3
"""SPAWN's shine (lobby, 2026-10-06): a soft white band sweeps across the SPAWN plate every 2 s.

Reads the live sources pulled from Studio (../received/shine_*.lua) and writes code/UiFx.shine.lua and
code/LobbyScreen.lua (plus *.before.lua copies). Every edit is an exact anchor that must match once.
  UiFx.Shine: opt-in options Sweep (seconds a pass takes), Easing (of a pass) and Mask (the band's shape:
              a white silhouette for coloured art). Without them it behaves exactly as before.
  LobbyScreen binder: the shine on SPAWN's plate art while SPAWN can be pressed, when the art names a
              "ShineMask" (Group 367's lime plate does; Group 315's rollback art doesn't: no shine).
"""
import os
import shutil

HERE = os.path.dirname(os.path.abspath(__file__))
RECEIVED = os.path.join(HERE, "..", "received")


def patch(source, out_name, edits):
    path = os.path.join(RECEIVED, source)
    text = open(path, encoding="utf-8").read()
    shutil.copyfile(path, os.path.join(HERE, out_name.replace(".lua", ".before.lua")))
    for old, new in edits:
        count = text.count(old)
        assert count == 1, "%s: anchor matched %d times:\n%s" % (out_name, count, old)
        text = text.replace(old, new)
    open(os.path.join(HERE, out_name), "w", encoding="utf-8").write(text)
    print(out_name, "patched:", len(edits), "edits,", len(text.encode("utf-8")), "bytes")


UIFX = [
    (
        """	  UiFx.Shine(target, options?) -> Shine   a soft light band sweeping over an image (none with reduced
	                                          motion)
""",
        """	  UiFx.Shine(target, options?) -> Shine   a soft light band sweeping over an image (none with reduced
	                                          motion); options Period / Width / Strength / Rotation, and
	                                          Sweep / Easing (a pass) / Mask (the band's shape: a white
	                                          silhouette for coloured art)
""",
    ),
    (
        """export type ShineOptions = {
	Period: number?, -- seconds between sweeps (default 3.6)
	Width: number?, -- half-width of the band, 0..0.5 (default 0.12)
	Strength: number?, -- 0..1 (default 0.35)
	Rotation: number?, -- degrees (default 20)
}
""",
        """export type ShineOptions = {
	Period: number?, -- seconds between sweeps (default 3.6)
	Width: number?, -- half-width of the band, 0..0.5 (default 0.12)
	Strength: number?, -- 0..1 (default 0.35)
	Rotation: number?, -- degrees (default 20)
	Sweep: number?, -- seconds one pass takes (default 35 % of Period); it waits out the rest of the period
	Easing: Enum.EasingStyle?, -- of a pass, in-out (default Sine); Linear crosses at an even speed
	Mask: string?, -- the band's shape (default: the target's own image, i.e. white art). For coloured art a
	-- white silhouette of it, same framing: a copy of coloured art can't brighten it
}
""",
    ),
    (
        """	local period = math.max(0.5, opts.Period or 3.6)
	local width = math.clamp(opts.Width or 0.12, 0.02, 0.45)
	local strength = math.clamp(opts.Strength or 0.35, 0, 1)
""",
        """	local period = math.max(0.5, opts.Period or 3.6)
	local sweep = math.clamp(opts.Sweep or period * 0.35, 0.1, period)
	local width = math.clamp(opts.Width or 0.12, 0.02, 0.45)
	local strength = math.clamp(opts.Strength or 0.35, 0, 1)
	local mask = if type(opts.Mask) == "string" and opts.Mask ~= "" then opts.Mask else nil
""",
    ),
    (
        """	overlay.Image = source.Image
	overlay.ImageRectOffset = source.ImageRectOffset
	overlay.ImageRectSize = source.ImageRectSize
""",
        """	overlay.Image = mask or source.Image
	if mask == nil then
		overlay.ImageRectOffset = source.ImageRectOffset
		overlay.ImageRectSize = source.ImageRectSize
	end
""",
    ),
    (
        """		TweenInfo.new(period * 0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, period * 0.65),
""",
        """		TweenInfo.new(sweep, opts.Easing or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, period - sweep),
""",
    ),
]

BINDER = [
    (
        """LobbyScreen.VotePlate = "OrangePlate" -- (Chat 43) shows as VOTE while a map vote runs
""",
        """LobbyScreen.VotePlate = "OrangePlate" -- (Chat 43) shows as VOTE while a map vote runs
-- SPAWN's shine (user reference 2026-10-06): a soft white band sweeps across the plate every 2 s (a 0.8 s
-- pass at an even speed) while SPAWN can be pressed. Its shape is the plate art's "ShineMask" attribute,
-- a white silhouette of the coloured art; art without one (Group 315) gets no shine.
LobbyScreen.SpawnShine = table.freeze({
	Period = 2,
	Sweep = 0.8,
	Easing = Enum.EasingStyle.Linear,
	Width = 0.2,
	Strength = 1,
	Rotation = 20,
})
""",
    ),
    (
        """		local handle = UiFx.Button(spawnButton, { Sound = UiFx.Sounds.Confirm })
		table.insert(connections, handle.Activated:Connect(function()
			actions.Deploy()
		end))
	end
""",
        """		local handle = UiFx.Button(spawnButton, { Sound = UiFx.Sounds.Confirm })
		table.insert(connections, handle.Activated:Connect(function()
			actions.Deploy()
		end))
	end

	-- SPAWN's shine (LobbyScreen.SpawnShine): on while SPAWN can be pressed (SetSpawn), off on Destroy
	local spawnArt: Instance? = if spawnButton ~= nil then spawnButton:FindFirstChild("Plate") else nil
	local shineMask: any = if spawnArt ~= nil then spawnArt:GetAttribute("ShineMask") else nil
	local spawnShine: UiFx.Shine? = nil
	local function setShine(on: boolean)
		if on and spawnShine == nil then
			if spawnArt ~= nil and spawnArt:IsA("ImageLabel") and type(shineMask) == "string" and shineMask ~= "" then
				local options = table.clone(LobbyScreen.SpawnShine) :: any
				options.Mask = shineMask
				spawnShine = UiFx.Shine(spawnArt, options)
			end
		elseif not on and spawnShine ~= nil then
			(spawnShine :: UiFx.Shine):Destroy()
			spawnShine = nil
		end
	end
	setShine(true)
""",
    ),
    (
        """		local handle = UiFx.Get(spawnButton)
		if handle ~= nil and handle:IsDisabled() == enabled then
			handle:SetDisabled(not enabled)
		end
		spawnButton:SetAttribute("SpawnState", state)
""",
        """		local handle = UiFx.Get(spawnButton)
		if handle ~= nil and handle:IsDisabled() == enabled then
			handle:SetDisabled(not enabled)
		end
		setShine(enabled)
		spawnButton:SetAttribute("SpawnState", state)
""",
    ),
    (
        """			SpawnTitle = Common.labelText(spawnTitle),
""",
        """			SpawnTitle = Common.labelText(spawnTitle),
			SpawnShine = spawnArt ~= nil and spawnArt:FindFirstChild("UiFxShine") ~= nil,
""",
    ),
    (
        """	function self.Destroy(_self: Binder)
		cancelTweens()
""",
        """	function self.Destroy(_self: Binder)
		cancelTweens()
		setShine(false)
""",
    ),
]

if __name__ == "__main__":
    patch("shine_UiFx.lua", "UiFx.shine.lua", UIFX)
    patch("shine_LobbyScreen.lua", "LobbyScreen.lua", BINDER)

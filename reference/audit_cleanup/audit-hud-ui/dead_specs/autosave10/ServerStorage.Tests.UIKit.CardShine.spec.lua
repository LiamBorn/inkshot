--!strict
-- UIKit/CardShine (2026-11-08; reference/game_loadout/build/CHANGES.md): the band that flows through Legendary cards on the
-- Loadout Select, Weapons and Inventory screens is the lobby PLAY button's band, on the same timing.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local CardShine = require(Client.UI.CardShine) :: any
local LobbyMotion = require(Client.Controllers.LobbyController.Screens.LobbyScreen.HudPolished.Motion) :: any

return function(t: TestKit.Context)
	t.it("runs on the lobby PLAY button's timing and tilt", function()
		t.expect(CardShine.Period).toBe(LobbyMotion.Spawn.ShinePeriod)
		t.expect(CardShine.Pass).toBe(LobbyMotion.Spawn.ShinePass)
		t.expect(CardShine.Rotation).toBe(20)
	end)

	t.it("is the bundle pop-up's narrow band, and whiter at its centre", function()
		local picture = Instance.new("ImageLabel")
		CardShine.attach(picture)
		local points = (picture:FindFirstChild("Band") :: UIGradient).Transparency.Keypoints
		t.expect(#points).toBe(5)
		t.expect(points[2].Time).toBeCloseTo(0.38, 1e-3)
		t.expect(points[3].Value).toBeCloseTo(0, 1e-3)
		t.expect(points[4].Time).toBeCloseTo(0.62, 1e-3)
		t.expect(CardShine.Strength).toBeGreaterThan(0.45)
		picture:Destroy()
	end)

	t.it("crosses from -1 to 1 in one pass, waits out the period, and is off before its first pass", function()
		t.expect(CardShine.offset(0)).toBe(-1)
		t.expect(CardShine.offset(0.4)).toBeCloseTo(0, 1e-6)
		t.expect(CardShine.offset(0.8)).toBeCloseTo(1, 1e-6)
		t.expect(CardShine.offset(0.81)).toBeNil()
		t.expect(CardShine.offset(1.99)).toBeNil()
		t.expect(CardShine.offset(2.4)).toBeCloseTo(0, 1e-6)
		t.expect(CardShine.offset(-0.1)).toBeNil()
	end)

	t.it("step shows the picture and moves its band during a pass, and hides it otherwise", function()
		local picture = Instance.new("ImageLabel")
		picture.Visible = false
		CardShine.attach(picture)
		local band = picture:FindFirstChild("Band") :: UIGradient
		t.expect(band:IsA("UIGradient")).toBe(true)
		t.expect(band.Offset.X).toBe(-1)
		CardShine.step(picture, 0.4, true)
		t.expect(picture.Visible).toBe(true)
		t.expect(math.abs(band.Offset.X) < 1e-6).toBe(true)
		CardShine.step(picture, 1.5, true)
		t.expect(picture.Visible).toBe(false)
		CardShine.step(picture, 0.4, false)
		t.expect(picture.Visible).toBe(false)
		picture:Destroy()
	end)
end

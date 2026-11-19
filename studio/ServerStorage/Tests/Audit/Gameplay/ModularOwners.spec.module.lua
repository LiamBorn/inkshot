--!strict
--[[
	Audit/Gameplay/ModularOwners (audit 2026-11-12, Modular; reference/audit_cleanup/audit-gameplay/CHANGES.md)
	Values that had copies now come from one owner. Pins, each with today's numbers:
	  * MapConventions' paint thresholds and dead-cell probe are PaintConfig's (shared#29)
	  * BaseFields.splatReach / TurfGrid.Reach give the formula BaseFields copied before (kept below verbatim) (shared#29)
	  * AdminProtocol's attribute names are Keys.PlayerAttributes' (shared#46)
	  * MatchPhases.IsUnderway = Loading / Intro / Playing / FinalPhase (the server's copies); every consumable a Rare card
	  * MapController.MapUi: new sets Parent last; onScreen follows the ScreenGui and the Visible chain (the map views'
	    shared helpers)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local AdminProtocol = require(ReplicatedStorage.Shared.Admin.AdminProtocol) :: any
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields) :: any
local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig) :: any
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) :: any
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) :: any
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig) :: any
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid) :: any
local MapUi = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MapUi) :: any

-- BaseFields.splatReach as it was before (today's numbers), verbatim but for the margin constant
local function oldSplatReach(spec: any): number
	local radius = spec.Radius
	local reach: number
	if spec.Shape == "Stripe" then
		local length = spec.Length
		local halfLength = if type(length) == "number" then length * 0.5 else PaintConfig.StripeHalfLength * radius
		local halfWidth = PaintConfig.StripeHalfWidth * radius
		reach = math.sqrt(halfLength * halfLength + halfWidth * halfWidth)
			+ (PaintConfig.StripeCorner + PaintConfig.StripeExtentMargin) * radius
	else
		reach = radius * (1 + math.max(0, spec.Stretch or 0)) * PaintConfig.WobbleClip
	end
	reach = math.max(reach, radius) + 0.01
	return math.sqrt(reach * reach + radius * radius) + 0.5
end

return function(t: TestKit.Context)
	t.describe("Audit: values with one owner (Modular)", function()
		t.it("MapConventions reads PaintConfig's thresholds (today's numbers)", function()
			local limits, paint = MapConventions.Limits, MapConventions.Paint
			t.expect(limits.WallMaxNormalY).toBe(PaintConfig.SlopeMinNormalY)
			t.expect(limits.TurfMinNormalY).toBe(PaintConfig.ScoreableMinNormalY)
			t.expect(limits.FloorMinNormalY).toBe(PaintConfig.FloorMinNormalY)
			t.expect(paint.DeadCellProbe).toBe(PaintConfig.DeadCellProbeOffset)
			t.expect(limits.WallMaxNormalY).toBe(0.5)
			t.expect(limits.TurfMinNormalY).toBe(0.7)
			t.expect(limits.FloorMinNormalY).toBe(0.96)
			t.expect(paint.DeadCellProbe).toBe(0.24)
		end)

		t.it("splatReach and TurfGrid.Reach give the old formula's numbers", function()
			for _, radius in { 0.5, 1, 2.5, 4, 6.25 } do
				for _, stretch in { 0, 0.5, 1.5, 3, -1 } do
					local round = { Radius = radius, Shape = "Round", Stretch = stretch }
					t.expect(BaseFields.splatReach(round)).toBe(oldSplatReach(round))
				end
				local noStretch = { Radius = radius, Shape = "Round" }
				t.expect(BaseFields.splatReach(noStretch)).toBe(oldSplatReach(noStretch))
				for _, length in { 3, 10, 0.5 } do
					local stripe = { Radius = radius, Shape = "Stripe", Length = length }
					t.expect(BaseFields.splatReach(stripe)).toBe(oldSplatReach(stripe))
				end
				local defaultStripe = { Radius = radius, Shape = "Stripe" }
				t.expect(BaseFields.splatReach(defaultStripe)).toBe(oldSplatReach(defaultStripe))
				local reach = TurfGrid.Reach(radius, false, nil, 0.5)
				t.expect(reach).toBe(math.max(radius * 1.5 * PaintConfig.WobbleClip, radius) + 0.01)
			end
		end)

		t.it("AdminProtocol's attribute names are Keys.PlayerAttributes'", function()
			local attributes, player = AdminProtocol.Attributes, Keys.PlayerAttributes :: any
			t.expect(attributes.IsAdmin).toBe(player.IsAdmin)
			t.expect(attributes.Fly).toBe(player.AdminFly)
			t.expect(attributes.Frozen).toBe(player.AdminFrozen)
			t.expect(attributes.IsAdmin .. "," .. attributes.Fly .. "," .. attributes.Frozen).toBe("IsAdmin,AdminFly,AdminFrozen")
		end)

		t.it("MatchPhases.IsUnderway is Loading / Intro / Playing / FinalPhase; every consumable is a Rare card", function()
			local underway = { Loading = true, Intro = true, Playing = true, FinalPhase = true }
			for _, phase in MatchPhases.Order do
				t.expect(MatchPhases.IsUnderway(phase)).toBe(underway[phase] == true)
			end
			t.expect(MatchPhases.IsUnderway(nil)).toBe(false)
			t.expect(#ConsumableConfig.List > 0).toBe(true)
			for _, item in ConsumableConfig.List do
				t.expect(item.Rarity).toBe("Rare")
			end
		end)

		t.it("MapUi: new sets Parent last; onScreen follows the ScreenGui and the Visible chain", function()
			local screen = Instance.new("ScreenGui")
			local ok, problem = pcall(function()
				local outer = MapUi.new("Frame", { Name = "Outer", Size = UDim2.fromOffset(10, 20), Parent = screen })
				local inner = MapUi.new("Frame", { Name = "Inner", Parent = outer })
				t.expect(outer.Parent).toBe(screen)
				t.expect(outer.Size).toBe(UDim2.fromOffset(10, 20))
				t.expect(MapUi.onScreen(inner)).toBe(true)
				outer.Visible = false
				t.expect(MapUi.onScreen(inner)).toBe(false)
				outer.Visible = true
				screen.Enabled = false
				t.expect(MapUi.onScreen(inner)).toBe(false)
				t.expect(MapUi.onScreen(Instance.new("Frame"))).toBe(false)
				t.expect(MapUi.onScreen(nil)).toBe(false)
			end)
			screen:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end

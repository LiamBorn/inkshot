--!strict
-- UI/HitPops — the attacker's hit pops (UIController Widgets/HitPops) in the HUD's "+N p" style: the
-- same label as SpecialOrb's point pops, "+Np" damage at the victim (crits bigger and yellow), a
-- yellow Crit!, a red Kill!, pellet merging, rows, clean-up, on a DETACHED HUD canvas with a fixed clock.

local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local HitPopModel = require(UIController.ViewModels.HitPopModel)
local HitPops = require(UIController.Widgets.HitPops)
local SpecialOrb = require(UIController.Widgets.SpecialOrb)
local Theme = require(UIController.Theme)

local COLOR = Theme.Color

local function rig(): (HitPops.HitPops, Folder, any)
	local host = Instance.new("Folder")
	host.Name = "HitPopsSpec"
	local gui = Instance.new("ScreenGui")
	gui.Name = "InkHud"
	gui.Parent = host
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.Parent = gui
	local ctx: any = { Layers = { Fx = canvas, Hud = canvas, Overlay = canvas } }
	return HitPops.new(ctx), host, ctx
end

-- Feet position that puts the pop `distance` studs in front of the edit camera.
local function inFront(distance: number): Vector3
	local cf = (Workspace.CurrentCamera :: Camera).CFrame
	return cf.Position + cf.LookVector * distance - Vector3.new(0, HitPopModel.Damage.Lift, 0)
end

local function hit(amount: number, killed: boolean?, position: Vector3?, victim: number?): any
	return { VictimId = victim or 7, Amount = amount, Killed = killed == true, Blocked = false, Position = position or inFront(30) }
end

local function at(widget: HitPops.HitPops, t: number)
	widget:Step({ Dt = 1 / 60, Now = t, ServerNow = t, Canvas = Vector2.new(1920, 1080), Scale = 1, Camera = Workspace.CurrentCamera })
end

local function run(widget: HitPops.HitPops, from: number, to: number)
	local t = from
	while t < to do
		t = math.min(to, t + 1 / 30)
		at(widget, t)
	end
end

-- The visible pop labels showing `text`.
local function shown(widget: HitPops.HitPops, text: string): { TextLabel }
	local found: { TextLabel } = {}
	for _, child in widget.Layer:GetChildren() do
		if child:IsA("TextLabel") and child.Visible and child.Text == text then
			table.insert(found, child)
		end
	end
	return found
end

local function strokeOf(label: Instance): UIStroke
	return label:FindFirstChildOfClass("UIStroke") :: UIStroke
end

return function(t: TestKit.Context)
	t.describe("HitPops look", function()
		t.it("draws with the same label as the HUD's +N p pops (font, size, colour, outline)", function()
			local widget, host, ctx = rig()
			local orb = SpecialOrb.new(ctx)
			local pointPops = ctx.Layers.Hud:FindFirstChild("PointPops") :: Frame
			local turf = pointPops:FindFirstChildOfClass("TextLabel") :: TextLabel
			widget:OnHit(hit(36), 0)
			at(widget, 0.1)
			local pop = shown(widget, "+36p")[1]
			t.expect(pop).never.toBeNil()
			t.expect(pop.FontFace).toBe(turf.FontFace)
			t.expect(pop.FontFace).toBe(Theme.Font.Display)
			t.expect(pop.TextSize).toBe(turf.TextSize)
			t.expect(pop.TextColor3).toBe(COLOR.White)
			t.expect(strokeOf(pop).Thickness).toBe(strokeOf(turf).Thickness)
			t.expect(strokeOf(pop).Color).toBe(strokeOf(turf).Color)
			orb:Destroy()
			widget:Destroy()
			host:Destroy()
		end)

		t.it("crit hits are the big pop size in yellow with a yellow Crit!; the splatting hit adds a red Kill!", function()
			local widget, host = rig()
			widget:OnHit(hit(36, false, nil, 8), 0)
			widget:OnHit(hit(125), 0)
			at(widget, 0.05)
			local view = widget:Inspect()
			t.expect(view.CritDamage).toBe(1)
			t.expect(view.Words).toEqual({ "Crit!" })
			local crit = shown(widget, "+125p")[1]
			local normal = shown(widget, "+36p")[1]
			t.expect(crit.TextSize).toBe(36)
			t.expect(crit.TextSize).toBeGreaterThan(normal.TextSize)
			t.expect(crit.TextColor3).toBe(COLOR.Yellow)
			t.expect(shown(widget, "Crit!")[1].TextColor3).toBe(COLOR.Yellow)
			widget:OnHit(hit(40, true), 0.3)
			at(widget, 0.35)
			t.expect(widget:Inspect().Words).toContain("Kill!")
			local kill = shown(widget, "Kill!")[1]
			t.expect(kill).never.toBeNil()
			t.expect(kill.TextColor3).toBe(COLOR.Danger)
			widget:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("HitPops hits", function()
		t.it("every hit shows +Np at the victim; blocked hits and hits behind the camera show nothing", function()
			local widget, host = rig()
			widget:OnHit(hit(36), 0)
			widget:OnHit({ VictimId = 7, Amount = 0, Killed = false, Blocked = true, Position = inFront(30) }, 0.02)
			at(widget, 0.1)
			t.expect(widget:Inspect().Damage).toEqual({ "+36p" })
			t.expect(widget:Inspect().Words).toEqual({})
			t.expect(#shown(widget, "+36p")).toBe(1)
			local cf = (Workspace.CurrentCamera :: Camera).CFrame
			widget:OnHit(hit(48, false, cf.Position - cf.LookVector * 30, 8), 0.12)
			at(widget, 0.15)
			t.expect(#widget:Inspect().Damage).toBe(2)
			t.expect(#shown(widget, "+48p")).toBe(0)
			widget:Destroy()
			host:Destroy()
		end)

		t.it("pellets landing together add into one pop; later hits line up beside it", function()
			local widget, host = rig()
			widget:OnHit(hit(36), 0)
			widget:OnHit(hit(36), 0.03)
			t.expect(widget:Inspect().Damage).toEqual({ "+72p" })
			widget:OnHit(hit(36), 0.2)
			t.expect(widget:Inspect().Damage).toEqual({ "+72p", "+36p" })
			widget:Destroy()
			host:Destroy()
		end)

		t.it("damage pops are gone after 0.7 s, the words after their flight", function()
			local widget, host = rig()
			widget:OnHit(hit(40, true), 0)
			run(widget, 0, 0.8)
			t.expect(widget:Inspect().Damage).toEqual({})
			t.expect(widget:Inspect().Words).toEqual({ "Kill!" }) -- Kill! flies 1.1 s
			run(widget, 0.8, 1.2)
			t.expect(widget:Inspect().Words).toEqual({})
			widget:Destroy()
			host:Destroy()
		end)

		t.it("a crit right after a crit flies to the other side, tilting the other way", function()
			local widget, host = rig()
			widget:OnHit(hit(125, false, nil, 7), 0)
			widget:OnHit(hit(125, false, nil, 8), 0.2)
			at(widget, 0.3)
			local crits = shown(widget, "Crit!")
			t.expect(#crits).toBe(2)
			t.expect(math.sign(crits[1].Rotation)).toBe(-math.sign(crits[2].Rotation))
			widget:Destroy()
			host:Destroy()
		end)

		t.it("Clear removes every pop", function()
			local widget, host = rig()
			widget:OnHit(hit(125, true), 0)
			at(widget, 0.1)
			widget:Clear()
			local view = widget:Inspect()
			t.expect(view.Damage).toEqual({})
			t.expect(view.Words).toEqual({})
			for _, child in widget.Layer:GetChildren() do
				if child:IsA("TextLabel") then
					t.expect(child.Visible).toBe(false)
				end
			end
			widget:Destroy()
			host:Destroy()
		end)
	end)
end

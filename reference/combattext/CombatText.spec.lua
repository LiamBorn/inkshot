--!strict
-- UI/CombatText — the attacker's floating combat text (UIController Widgets/CombatText) on the authored
-- template StarterGui.UI.CombatTextScreen: the template contract and colours (Crit! and +100p yellow,
-- Kill! red, the imported font), numbers at the victim, crit numbers and the Crit!/Kill! words, pellet
-- merging, the splat popup's slam, clean-up and visibility, on DETACHED guis driven with a fixed clock.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local CombatText = require(UIController.Widgets.CombatText)
local CombatTextModel = require(UIController.ViewModels.CombatTextModel)
local Theme = require(UIController.Theme)

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("CombatTextScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function node(root: Instance?, path: string): any
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

local function rig(source: (() -> ScreenGui?)?): (CombatText.CombatText, Folder)
	local host = Instance.new("Folder")
	host.Name = "CombatTextSpec"
	local overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "InkHudOverlay"
	overlayGui.Parent = host
	local canvas = Instance.new("Frame")
	canvas.Parent = overlayGui
	local ctx: any = { Layers = { Fx = canvas, Hud = canvas, Overlay = canvas } }
	return CombatText.new(ctx, source or template), host
end

-- Feet position that puts the number `distance` studs in front of the edit camera.
local function inFront(distance: number): Vector3
	local cf = (Workspace.CurrentCamera :: Camera).CFrame
	return cf.Position + cf.LookVector * distance - Vector3.new(0, CombatTextModel.Number.Lift, 0)
end

local function hit(amount: number, killed: boolean?, position: Vector3?, victim: number?): any
	return { VictimId = victim or 7, Amount = amount, Killed = killed == true, Blocked = false, Position = position or inFront(30) }
end

local function at(widget: CombatText.CombatText, t: number)
	widget:Step({ Dt = 1 / 60, Now = t, ServerNow = t, Canvas = Vector2.new(1920, 1080), Scale = 1, Camera = Workspace.CurrentCamera })
end

local function run(widget: CombatText.CombatText, from: number, to: number)
	local t = from
	while t < to do
		t = math.min(to, t + 1 / 30)
		at(widget, t)
	end
end

local function cleanup(widget: CombatText.CombatText, host: Folder)
	widget:Destroy()
	host:Destroy()
end

local function gradientEnds(instance: Instance?): (Color3?, Color3?)
	local gradient = if instance ~= nil then instance:FindFirstChildOfClass("UIGradient") else nil
	if gradient == nil then
		return nil, nil
	end
	local keys = gradient.Color.Keypoints
	return keys[1].Value, keys[#keys].Value
end

local function yellowish(color: Color3?): boolean
	return color ~= nil and color.R > 0.9 and color.G > 0.6 and color.B < 0.5
end

local function reddish(color: Color3?): boolean
	return color ~= nil and color.R > 0.8 and color.G < 0.5 and color.B < 0.5
end

-- The world layer's labels showing `text`.
local function shown(host: Folder, text: string): { TextLabel }
	local found: { TextLabel } = {}
	local world = node(host, "InkCombatText.Screen.World")
	if world ~= nil then
		for _, child in world:GetChildren() do
			if child:IsA("TextLabel") and child.Visible and child.Text == text then
				table.insert(found, child)
			end
		end
	end
	return found
end

local function scaleOf(label: Instance?): number
	local scale = if label ~= nil then label:FindFirstChild("Pop") else nil
	return if scale ~= nil and scale:IsA("UIScale") then scale.Scale else -1
end

return function(t: TestKit.Context)
	t.describe("CombatText template", function()
		t.it("the authored StarterGui.UI.CombatTextScreen has every text, in the imported font and the asked colours", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			t.expect((gui :: ScreenGui).Enabled).toBe(false)
			for _, path in { "Screen.HitText.Damage", "Screen.HitText.Crit", "Screen.HitText.Kill", "Screen.PointsPopup.PlayerName", "Screen.PointsPopup.Points" } do
				local label = node(gui, path)
				if label == nil or not label:IsA("TextLabel") then
					t.fail("the template is missing the TextLabel " .. path)
				else
					t.expect(string.find(label.FontFace.Family, "FredokaOne", 1, true)).never.toBeNil()
				end
			end
			local critTop, critBottom = gradientEnds(node(gui, "Screen.HitText.Crit"))
			t.expect(yellowish(critTop) and yellowish(critBottom)).toBe(true)
			local killTop, killBottom = gradientEnds(node(gui, "Screen.HitText.Kill"))
			t.expect(reddish(killTop) and reddish(killBottom)).toBe(true)
			local pointsTop, pointsBottom = gradientEnds(node(gui, "Screen.PointsPopup.Points"))
			t.expect(yellowish(pointsTop) and yellowish(pointsBottom)).toBe(true)
			t.expect(string.match((node(gui, "Screen.PointsPopup.Points") :: TextLabel).Text, "^%+%d+p$")).never.toBeNil()
		end)

		t.it("builds its own script-free gui just above the HUD's effects layer, and removes it", function()
			local widget, host = rig()
			widget:OnHit(hit(36), 0)
			local gui = host:FindFirstChild("InkCombatText") :: ScreenGui
			t.expect(gui).never.toBeNil()
			t.expect(gui.DisplayOrder).toBe(Theme.DisplayOrder.Fx + 1)
			for _, descendant in gui:GetDescendants() do
				t.expect(descendant:IsA("BaseScript")).toBe(false)
			end
			t.expect(node(gui, "Screen.HitText")).toBeNil()
			t.expect(node(gui, "Screen.World")).never.toBeNil()
			widget:Destroy()
			t.expect(host:FindFirstChild("InkCombatText")).toBeNil()
			host:Destroy()
		end)

		t.it("without the template there is no combat text and no error", function()
			local widget, host = rig(function(): ScreenGui?
				return nil
			end)
			widget:OnHit(hit(125, true), 0)
			widget:OnSplat("Juno", 0)
			run(widget, 0, 0.3)
			local view = widget:Inspect()
			t.expect(view.Built).toBe(false)
			t.expect(view.Numbers).toEqual({})
			cleanup(widget, host)
		end)
	end)

	t.describe("CombatText hits", function()
		t.it("every hit shows its damage at the victim; blocked hits and hits behind the camera show nothing", function()
			local widget, host = rig()
			widget:OnHit(hit(36), 0)
			widget:OnHit({ VictimId = 7, Amount = 0, Killed = false, Blocked = true, Position = inFront(30) }, 0.02)
			at(widget, 0.1)
			t.expect(widget:Inspect().Numbers).toEqual({ "36" })
			t.expect(widget:Inspect().Words).toEqual({})
			t.expect(#shown(host, "36")).toBe(1)
			local cf = (Workspace.CurrentCamera :: Camera).CFrame
			widget:OnHit(hit(48, false, cf.Position - cf.LookVector * 30, 8), 0.12)
			at(widget, 0.15)
			t.expect(#widget:Inspect().Numbers).toBe(2)
			t.expect(#shown(host, "48")).toBe(0)
			cleanup(widget, host)
		end)

		t.it("crit hits are bigger and yellow with a Crit! word; the splatting hit adds a red Kill!", function()
			local widget, host = rig()
			widget:OnHit(hit(36, false, nil, 8), 0)
			widget:OnHit(hit(125), 0)
			at(widget, 0.05)
			local view = widget:Inspect()
			t.expect(view.CritNumbers).toBe(1)
			t.expect(view.Words).toEqual({ "Crit!" })
			local crit = shown(host, "125")[1]
			local normal = shown(host, "36")[1]
			t.expect(crit).never.toBeNil()
			t.expect(crit.TextSize).toBeGreaterThan(normal.TextSize)
			local top, bottom = gradientEnds(crit)
			local critTop, critBottom = gradientEnds(node(template(), "Screen.HitText.Crit"))
			t.expect(top).toBe(critTop)
			t.expect(bottom).toBe(critBottom)
			widget:OnHit(hit(40, true), 0.3)
			at(widget, 0.35)
			t.expect(widget:Inspect().Words).toContain("Kill!")
			local kill = shown(host, "Kill!")[1]
			t.expect(kill).never.toBeNil()
			t.expect(reddish((gradientEnds(kill)))).toBe(true)
			cleanup(widget, host)
		end)

		t.it("pellets landing together add into one number; later hits line up beside it", function()
			local widget, host = rig()
			widget:OnHit(hit(36), 0)
			widget:OnHit(hit(36), 0.03)
			t.expect(widget:Inspect().Numbers).toEqual({ "72" })
			widget:OnHit(hit(36), 0.2)
			t.expect(widget:Inspect().Numbers).toEqual({ "72", "36" })
			cleanup(widget, host)
		end)

		t.it("numbers are gone after 0.7 s and the gui switches off when nothing is left", function()
			local widget, host = rig()
			widget:OnHit(hit(36), 0)
			run(widget, 0, 0.5)
			t.expect(widget:Inspect().Visible).toBe(true)
			run(widget, 0.5, 1)
			t.expect(widget:Inspect().Numbers).toEqual({})
			t.expect(widget:Inspect().Visible).toBe(false)
			cleanup(widget, host)
		end)

		t.it("a crit right after a crit flies to the other side, tilting the other way", function()
			local widget, host = rig()
			widget:OnHit(hit(125, false, nil, 7), 0)
			widget:OnHit(hit(125, false, nil, 8), 0.2)
			at(widget, 0.25)
			local rotations: { number } = {}
			for _, label in shown(host, "Crit!") do
				table.insert(rotations, label.Rotation)
			end
			table.sort(rotations)
			t.expect(rotations).toEqual({ -5, 5 })
			cleanup(widget, host)
		end)
	end)

	t.describe("CombatText splat popup", function()
		t.it("slams the victim's name in, then pops the template's points in", function()
			local widget, host = rig()
			widget:OnSplat("Juno", 0)
			local popup = widget:Inspect().Popup
			t.expect(popup.Visible).toBe(true)
			t.expect(popup.Name).toBe("Juno")
			t.expect(popup.Points).toBe((node(template(), "Screen.PointsPopup.Points") :: TextLabel).Text)
			at(widget, 0.05)
			local name = node(host, "InkCombatText.Screen.PointsPopup.PlayerName") :: TextLabel
			local points = node(host, "InkCombatText.Screen.PointsPopup.Points") :: TextLabel
			local slam = scaleOf(name)
			t.expect(points.Visible).toBe(false)
			run(widget, 0.05, 0.5)
			-- (the settled UIScale is the screen fit of the fixed TextSize, 1 at 1080p)
			local settled = scaleOf(name)
			t.expect(slam / settled).toBeCloseTo(CombatTextModel.Popup.SlamScale, 1e-6)
			t.expect(points.Visible).toBe(true)
			t.expect(scaleOf(points)).toBeCloseTo(settled, 1e-6)
			cleanup(widget, host)
		end)

		t.it("fades out after its hold and restarts on the next splat", function()
			local widget, host = rig()
			widget:OnSplat("Juno", 0)
			run(widget, 0, 0.5)
			local name = node(host, "InkCombatText.Screen.PointsPopup.PlayerName")
			local settled = scaleOf(name)
			run(widget, 0.5, 3.7)
			t.expect(widget:Inspect().Popup.Visible).toBe(false)
			widget:OnSplat("Suki", 3.8)
			at(widget, 3.85)
			t.expect(widget:Inspect().Popup.Name).toBe("Suki")
			t.expect(scaleOf(name) / settled).toBeCloseTo(CombatTextModel.Popup.SlamScale, 1e-6)
			cleanup(widget, host)
		end)
	end)

	t.describe("CombatText visibility", function()
		t.it("hides with the HUD and Clear removes everything", function()
			local widget, host = rig()
			widget:OnHit(hit(125, true), 0)
			widget:OnSplat("Juno", 0)
			at(widget, 0.1)
			t.expect(widget:Inspect().Visible).toBe(true)
			widget:SetVisible(false)
			at(widget, 0.2)
			t.expect(widget:Inspect().Visible).toBe(false)
			widget:SetVisible(true)
			at(widget, 0.25)
			t.expect(widget:Inspect().Visible).toBe(true)
			widget:Clear()
			local view = widget:Inspect()
			t.expect(view.Numbers).toEqual({})
			t.expect(view.Words).toEqual({})
			t.expect(view.Popup.Visible).toBe(false)
			t.expect(view.Visible).toBe(false)
			cleanup(widget, host)
		end)
	end)
end

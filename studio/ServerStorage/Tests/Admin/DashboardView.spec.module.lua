--!strict
--[[
	DashboardView (admin dashboard, 2026-10-14): AdminDashboardController.DashView binds the real template
	(ServerStorage.AdminUi.AdminDashboardScreen, Version AdminDashboardV2) on a non-Archivable copy and is driven by
	Step(dt) only: five pages of 16 plates, open / close, a toggle that sends and flips back when refused, a slider
	value, a dropdown that opens, lists and sends the pick, a page switch, the "Sure?" confirm and toasts.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController
local DashView = require(Folder.DashView) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function setup(): (any, any, ScreenGui)
	local template = ServerStorage:FindFirstChild("AdminUi") and ServerStorage.AdminUi:FindFirstChild("AdminDashboardScreen")
	assert(template, "no ServerStorage.AdminUi.AdminDashboardScreen")
	local gui = template:Clone() :: any
	gui.Name = "DashboardViewSpec"
	gui.Archivable = false
	gui.Parent = StarterGui
	local acts = {}
	local view = DashView.new(gui, {
		Act = function(rv, what, payload)
			table.insert(acts, { Title = rv and rv.Row.Title, What = what, Payload = payload })
		end,
		Options = function(_rv)
			return { { Label = "First", Value = "a", Wire = "a" }, { Header = "Group", Label = "Group" }, { Label = "Second", Value = "b", Wire = "b" } }
		end,
		Lobby = function()
			return false
		end,
	})
	return view, acts, gui
end
local function run(view: any, seconds: number)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		view:Step(1 / 60)
	end
end

return function(t: TestKit.Context)
	t.it("is the V2 template and builds five pages of 16 plates", function()
		local view, _, gui = setup()
		t.expect(gui:GetAttribute("Version")).toBe("AdminDashboardV2")
		local n = 0
		for _, pv in view.Pages do
			n += 1
			t.expect(#pv.Rows).toBe(16)
		end
		t.expect(n).toBe(5)
		view:Destroy()
		gui:Destroy()
	end)

	t.it("opens, lands every plate, and hides itself after closing", function()
		local view, _, gui = setup()
		t.expect(gui.Enabled).toBe(false)
		view:Open()
		run(view, 1)
		t.expect(gui.Enabled).toBe(true)
		for _, rv in view.Pages.Powers.Rows do
			t.expect(rv.Group.GroupTransparency < 0.01).toBe(true)
			t.expect(math.abs(rv.Scale.Scale - 1) < 0.01).toBe(true)
		end
		view:Close()
		run(view, 0.6)
		t.expect(gui.Enabled).toBe(false)
		view:Destroy()
		gui:Destroy()
	end)

	t.it("sends a toggle at once and flips it back when the server refuses", function()
		local view, acts, gui = setup()
		view:Open()
		run(view, 1)
		local rv = view:Find("Powers", "Infinite Ink")
		view:Press(rv, "On")
		t.expect(acts[1].What).toBe("Toggle")
		t.expect(acts[1].Payload).toBe(true)
		t.expect(rv.On).toBe(true)
		view:Answer(rv, false, "No")
		t.expect(rv.On).toBe(false)
		view:Press(rv, "Off")
		t.expect(#acts).toBe(1) -- already off: a nudge, nothing sent
		view:Destroy()
		gui:Destroy()
	end)

	t.it("snaps and sends a slider value", function()
		local view, acts, gui = setup()
		view:Open()
		run(view, 1)
		view:Press(view:Find("Powers", "Movement Speed"), "Value", 2.1)
		t.expect(acts[1].What).toBe("Value")
		t.expect(acts[1].Payload).toBe(2)
		view:Destroy()
		gui:Destroy()
	end)

	t.it("opens a dropdown list, skips headers and sends the pick", function()
		local view, acts, gui = setup()
		view:Open()
		run(view, 1)
		local rv = view:Find("Powers", "Equip Weapon")
		view:Press(rv, "Open")
		run(view, 0.3)
		t.expect(view.List ~= nil).toBe(true)
		t.expect(#view.List.Items).toBe(3)
		view:Press(rv, "Pick", 2) -- the header
		t.expect(#acts).toBe(0)
		view:Press(rv, "Pick", 3)
		t.expect(acts[1].What).toBe("Pick")
		t.expect(acts[1].Payload.Label).toBe("Second")
		run(view, 0.5)
		t.expect(view.List).toBeNil()
		view:Destroy()
		gui:Destroy()
	end)

	t.it("switches pages and asks Sure? before a risky send", function()
		local view, acts, gui = setup()
		view:Open()
		run(view, 1)
		view:SetPage("Match")
		run(view, 0.8)
		t.expect(view:Inspect().Page).toBe("Match")
		t.expect(view.Pages.Powers.Frame.Visible).toBe(false)
		local rv = view:Find("Match", "End Round")
		view:Press(rv, "Confirm")
		t.expect(#acts).toBe(0)
		run(view, 0.5)
		view:Press(rv, "Confirm")
		t.expect(acts[1].What).toBe("Send")
		view:Destroy()
		gui:Destroy()
	end)

	t.it("waits for the clicks to stop before sending a stepper", function()
		local view, acts, gui = setup()
		view:Open()
		view:SetPage("Match")
		run(view, 1)
		local rv = view:Find("Match", "Round Timer")
		view:Press(rv, "Plus")
		view:Press(rv, "Plus")
		run(view, 0.2)
		t.expect(#acts).toBe(0)
		run(view, 0.4)
		t.expect(#acts).toBe(1)
		t.expect(acts[1].Payload).toBe(180)
		view:Destroy()
		gui:Destroy()
	end)

	t.it("(review fixes) no Players target at first; a mass button on a group asks Sure? first", function()
		local view, acts, gui = setup()
		view:Open()
		view:SetPage("Players")
		run(view, 1)
		t.expect(view.Pages.Players.Target.Kind).toBe("None")
		local rv = view:Find("Players", "Splat or Respawn")
		rv.Page.Target = { Wire = "all", Label = "Everyone", Kind = "Group" }
		view:Press(rv, "Button", 1)
		t.expect(#acts).toBe(0)
		run(view, 0.2)
		view:Press(rv, "Button", 1)
		t.expect(#acts).toBe(1)
		t.expect(acts[1].Payload.Label).toBe("Splat")
		view:Press(rv, "Button", 2) -- Respawn isn't a mass button
		t.expect(#acts).toBe(2)
		rv.Page.Target = { Wire = "u:7", Label = "Bob", Kind = "Player", UserId = 7 }
		view:Press(rv, "Button", 1) -- one player: at once
		t.expect(#acts).toBe(3)
		view:Destroy()
		gui:Destroy()
	end)

	t.it("(review fixes) the ban length starts as the 1 day the plate shows; a silent answer makes no toast", function()
		local view, _, gui = setup()
		t.expect(view.Pages.Moderation.Stored.length).toBe(86400)
		view:Open()
		run(view, 1)
		view:Answer(view:Find("Powers", "Infinite Ink"), true, "Done", nil, true)
		run(view, 0.2)
		t.expect(view:Inspect().Toasts).toBe(0)
		view:Destroy()
		gui:Destroy()
	end)

	t.it("stacks toasts and lets them go", function()
		local view, _, gui = setup()
		view:Open()
		view:Toast("One", true)
		view:Toast("Two", false)
		run(view, 0.2)
		t.expect(view:Inspect().Toasts).toBe(2)
		run(view, 3.5)
		t.expect(view:Inspect().Toasts).toBe(0)
		view:Destroy()
		gui:Destroy()
	end)
end

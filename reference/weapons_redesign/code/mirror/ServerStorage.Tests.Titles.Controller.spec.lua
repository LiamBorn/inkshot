--!strict
--[[
	Titles/Controller (titles build, helper B2, 2026-10-12; reference/titles/build/CONTRACT.md §5): TitleController's
	public API with a stand-in renderer (TitleController:UseRender, Support.PlacementFakes.render): IsTitle,
	MountRow / MountOverhead handles (the billboard of CONTRACT §5, the row mount on the cell's left edge), the one
	render loop (Step: draws at <= 30 Hz, nothing while hidden, the camera turn for Holo Foil), RowBoard, the box
	sizes, and no leaks after Destroy / Stop. Edit mode, no Workspace writes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PlacementFakes = require(script.Parent.Support.PlacementFakes) :: any

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local TitleController = require(Controllers.TitleController) :: any
local TitleMount = require(Controllers.TitleController.TitleMount) :: any

local INK = Color3.fromRGB(64, 120, 255)

local function cell(): (Frame, Frame)
	local holder = Instance.new("Frame")
	holder.Name = "Bar"
	holder.Size = UDim2.fromOffset(849, 50)
	local player = Instance.new("Frame")
	player.Name = "Player"
	player.Size = UDim2.fromOffset(230, 40)
	player.Parent = holder
	return holder, player
end

local function anchor(): (Part, Attachment)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CFrame = CFrame.new(0, 3, 0)
	local attachment = Instance.new("Attachment")
	attachment.Name = "HeadTop"
	attachment.Position = Vector3.new(0, 2.5, 0)
	attachment.Parent = part
	return part, attachment
end

return function(t: TestKit.Context)
	t.describe("TitleController", function()
		t.afterEach(function()
			TitleController:Stop()
		end)

		t.it("is a client Loader unit that waits for the puppets and never yields on require", function()
			t.expect(TitleController.Name).toBe("TitleController")
			t.expect(table.find(TitleController.Dependencies, "CharacterVisualController")).never.toBeNil()
			t.expect(type(TitleController.Init)).toBe("function")
			t.expect(type(TitleController.Start)).toBe("function")
			t.expect(type(TitleController.MountRow)).toBe("function")
			t.expect(type(TitleController.MountOverhead)).toBe("function")
			t.expect(type(TitleController.GetTitle)).toBe("function")
			t.expect(TitleController.TitleAttribute).toBe("TitleId")
			t.expect(TitleController.PlayerTitleAttribute).toBe("TitleId")
		end)

		t.it("knows a title id: never empty or not a string; TitleConfig's list when it is there", function()
			t.expect(TitleController.IsTitle(nil)).toBe(false)
			t.expect(TitleController.IsTitle("")).toBe(false)
			t.expect(TitleController.IsTitle(5)).toBe(false)
			t.expect(TitleController.IsTitle("FreshInk")).toBe(true)
			local config = ReplicatedStorage.Shared.Config:FindFirstChild("TitleConfig")
			if config ~= nil then
				t.expect(TitleController.IsTitle("NotATitle")).toBe(false)
				t.expect(TitleController.IsTitle("Developer")).toBe(true)
			end
			t.expect(TitleController:GetTitle(-424242)).toBeNil()
		end)

		t.it("mounts a Row render on the name cell's left edge and steps it only while shown, at <= 30 Hz", function()
			local stub = PlacementFakes.render()
			TitleController:UseRender(stub)
			local bar, player = cell()
			t.expect(TitleController:MountRow(player, "", "Liam", INK)).toBeNil()
			local handle = TitleController:MountRow(player, "FreshInk", "Liam", INK)
			t.expect(handle).never.toBeNil()
			local render = stub.latest("FreshInk")
			t.expect(render.Opts.Surface).toBe("Row")
			t.expect(render.Opts.Size).toBe(TitleMount.RowSize)
			t.expect(render.Opts.Ink).toBe(INK)
			local mount = player:FindFirstChild("TitleRow") :: Frame
			t.expect(mount).never.toBeNil()
			t.expect(mount.AnchorPoint).toEqual(Vector2.new(0, 0.5))
			t.expect(mount.Position).toEqual(UDim2.fromScale(0, 0.5))
			t.expect(render.Frame.Parent).toBe(mount)
			t.expect(TitleController:Inspect().Rows).toBe(1)
			-- hidden (the board is closed): no draws
			TitleController:Step(1 / 60)
			t.expect(render.Steps).toBe(0)
			handle:SetShown(true)
			for _ = 1, 4 do
				TitleController:Step(1 / 60)
			end
			t.expect(render.Steps).toBe(2) -- the first step draws at once, then every 1/30 s
			t.expect(render.LastLod == "Full" or render.LastLod == "Lite").toBe(true)
			t.expect(type(render.Cam)).toBe("number") -- rows sweep the camera turn (Holo Foil)
			t.expect(render.Cam >= -1 and render.Cam <= 1).toBe(true)
			handle:SetShown(false)
			TitleController:Step(1)
			t.expect(render.Steps).toBe(2)
			handle:Destroy()
			handle:Destroy() -- idempotent
			t.expect(render.Gone).toBe(true)
			t.expect(player:FindFirstChild("TitleRow")).toBeNil()
			t.expect(TitleController:Inspect().Mounted).toBe(0)
			bar:Destroy()
		end)

		t.it("mounts an Overhead billboard as CONTRACT §5 says, adorned and drawing, with the camera turn", function()
			local stub = PlacementFakes.render()
			TitleController:UseRender(stub)
			local part, attachment = anchor()
			local handle = TitleController:MountOverhead(attachment, "GoldVolt", "Liam", INK)
			t.expect(handle).never.toBeNil()
			local gui = handle.Root :: BillboardGui
			t.expect(gui:IsA("BillboardGui")).toBe(true)
			t.expect(gui.Size).toEqual(UDim2.fromScale(320 / 45, 140 / 45)) -- Bounds 10 x 4.375 at size 32, in studs (2026-10-12: pinned when zooming)
			-- 2026-10-12: the name's centre sits NameRise design px above the head top + Lift
			t.expect(math.abs(gui.SizeOffset.Y - 22 / (gui.Size.Y.Scale * 45)) < 1e-3).toBe(true) -- studs-sized box (45 design px per stud)
			t.expect((function(g) local a = g.Adornee; local p = a and a.Parent; local drop = (a and p and p:IsA("BasePart")) and math.max(0, a.Position.Y - p.Size.Y / 2) or 0; return math.abs(g.StudsOffsetWorldSpace.Y - (0.65 - drop)) < 1e-3 end)(gui)).toBe(true) -- 2026-10-12: Lift 0.65 studs above the head part's top
			t.expect(gui.AlwaysOnTop).toBe(false)
			t.expect(gui.MaxDistance).toBe(120)
			t.expect(gui.Adornee).toBe(attachment)
			t.expect(gui.Enabled).toBe(true)
			t.expect(gui:FindFirstChild("Name")).toBeNil() -- never a child named "Name"
			local render = stub.latest("GoldVolt")
			t.expect(render.Opts.Surface).toBe("Overhead")
			t.expect(render.Opts.Size).toBe(32)
			TitleController:Step(1 / 60)
			t.expect(render.Steps).toBe(1)
			t.expect(render.Cam ~= nil and render.Cam >= -1 and render.Cam <= 1).toBe(true)
			handle:SetShown(false)
			t.expect(gui.Enabled).toBe(false)
			t.expect(render.Steps).toBe(2) -- one "Off" step: the render hides and drops its Rig
			t.expect(render.LastLod).toBe("Off")
			TitleController:Step(1)
			t.expect(render.Steps).toBe(2)
			handle:Destroy()
			t.expect(render.Gone).toBe(true)
			t.expect(gui.Parent).toBeNil()
			part:Destroy()
		end)

		t.it("sizes the billboard from TitleRender.Bounds, else by size class", function()
			local stub = PlacementFakes.render()
			t.expect(TitleMount.box(stub, "NebulaDrift", nil)).toEqual(Vector2.new(440, 220))
			t.expect(TitleMount.box({ new = stub.new }, "Whatever", "Showcase")).toEqual(Vector2.new(440, 220))
			t.expect(TitleMount.box({ new = stub.new }, "Whatever", "Standard")).toEqual(Vector2.new(320, 140))
			t.expect(TitleMount.box(nil, "Whatever", nil)).toEqual(Vector2.new(320, 140))
			t.expect(TitleMount.Rate <= 30).toBe(true)
		end)

		t.it("keeps plain names when the renderer declines, and leaks nothing on Stop", function()
			local broken = { new = function(): any
				return nil -- a renderer that declines (an error would warn once: a real bug)
			end }
			TitleController:UseRender(broken)
			local bar, player = cell()
			t.expect(TitleController:MountRow(player, "FreshInk", "Liam", INK)).toBeNil()
			t.expect(player:FindFirstChild("TitleRow")).toBeNil()
			local stub = PlacementFakes.render()
			TitleController:UseRender(stub)
			local part, attachment = anchor()
			TitleController:MountRow(player, "FreshInk", "Liam", INK)
			TitleController:MountOverhead(attachment, "Glitch", "Liam", INK)
			t.expect(TitleController:Inspect().Mounted).toBe(2)
			TitleController:Stop()
			t.expect(stub.Created).toBe(2)
			t.expect(stub.Destroyed).toBe(2)
			t.expect(TitleController:Inspect().Mounted).toBe(0)
			t.expect(player:FindFirstChild("TitleRow")).toBeNil()
			bar:Destroy()
			part:Destroy()
		end)

		t.it("hands LeaderboardScreen a row board", function()
			local board = TitleController:RowBoard()
			t.expect(type(board.Restyle)).toBe("function")
			t.expect(type(board.Prune)).toBe("function")
			t.expect(type(board.SetShown)).toBe("function")
			t.expect(type(board.Clear)).toBe("function")
			board:Destroy()
		end)
	end)
end

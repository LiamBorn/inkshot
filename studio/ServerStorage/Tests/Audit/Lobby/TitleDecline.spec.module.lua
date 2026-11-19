--!strict
--[[
	Audit/Lobby/TitleDecline (2026-11-12, audit fix client_ui_meta#20; reference/audit_cleanup/audit-lobby-ui/CHANGES.md):
	TitleController.OverheadTitles remembers a title the renderer declines (TitleRender.new answered nil) and tries it
	again only when the title, name or ink changes. Before the fix every pass (10 a second in a match) made a
	BillboardGui, a frame and a UIScale and destroyed them again, per character. (LobbyTitle got the same change.)
	OverheadTitles with the Titles/Overhead.spec fakes (Support.PlacementFakes) and a renderer that declines one look.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local OverheadTitles = require(Controllers.TitleController.OverheadTitles) :: any

local STATE = CharacterState.Id
local ME = 1

local function fakes(): any?
	local titles = ServerStorage:FindFirstChild("Tests") and ServerStorage.Tests:FindFirstChild("Titles")
	local support = titles and titles:FindFirstChild("Support")
	local module = support and support:FindFirstChild("PlacementFakes")
	return if module ~= nil then require(module :: ModuleScript) :: any else nil
end

-- player 2 wears `titleId`; the renderer declines `declined` (counts every new())
local function world(titleId: string, declined: string): any?
	local PlacementFakes = fakes()
	if PlacementFakes == nil then
		return nil
	end
	local w: any = {
		Fakes = PlacementFakes,
		Records = PlacementFakes.records({
			{ Id = ME, TeamId = 1 },
			{ Id = 2, TitleId = titleId, TeamId = 1, State = STATE.KidGround },
		}),
		Puppets = PlacementFakes.puppets(),
		Stub = PlacementFakes.render(),
		Parent = Instance.new("Folder"),
		Camera = PlacementFakes.camera(Vector3.new(0, 6, 40), Vector3.new(0, 3, 0)),
		Calls = 0,
		Declined = declined,
	}
	w.Puppets:Add(ME, Vector3.new(-6, 3, 0))
	w.Puppets:Add(2, Vector3.new(0, 3, 0))
	local render = setmetatable({
		new = function(parent: GuiObject, id: string, name: string, opts: any): any
			w.Calls += 1
			if id == w.Declined then
				return nil -- declined: the plain name stays
			end
			return w.Stub.new(parent, id, name, opts)
		end,
	}, { __index = w.Stub })
	w.Titles = OverheadTitles.new({
		Records = w.Records,
		PaintOwners = Instance.new("Folder"),
		Attachment = w.Puppets.Attachment,
		Root = function(id: number): BasePart?
			return w.Puppets.Parts[id]
		end,
		Camera = function(): any
			return w.Camera
		end,
		ViewerId = function(): number?
			return ME
		end,
		Parent = function(): Instance?
			return w.Parent
		end,
		Render = function(): any
			return render
		end,
		Quality = function(): number?
			return nil
		end,
		Suppressed = function(): boolean
			return false
		end,
		SizeClass = function(_id: string): string?
			return "Standard"
		end,
	})
	return w
end

local function cleanup(w: any)
	w.Titles:Destroy()
	w.Puppets:Destroy()
	w.Records:Destroy()
	w.Parent:Destroy()
end

return function(t: TestKit.Context)
	t.describe("client_ui_meta#20: a declined title is not rebuilt every pass", function()
		t.it("30 passes over a declined look ask the renderer once and leave no billboard churn", function()
			local w = world("GoldVolt", "GoldVolt")
			if w == nil then
				return
			end
			for _ = 1, 30 do
				w.Titles:Refresh()
			end
			t.expect(w.Calls).toBe(1)
			t.expect(w.Stub.Created).toBe(0)
			cleanup(w)
		end)

		t.it("a new title on that player is tried again (and drawn when the renderer has it)", function()
			local w = world("GoldVolt", "GoldVolt")
			if w == nil then
				return
			end
			w.Titles:Refresh()
			t.expect(w.Calls).toBe(1)
			w.Records:FindFirstChild("2"):SetAttribute(w.Fakes.TitleAttribute, "FreshInk")
			w.Titles:Refresh()
			t.expect(w.Calls).toBe(2)
			t.expect(w.Stub.Created).toBe(1)
			t.expect(w.Stub.latest("FreshInk")).never.toBeNil()
			cleanup(w)
		end)

		t.it("a look the renderer draws is built once, as before", function()
			local w = world("FreshInk", "None")
			if w == nil then
				return
			end
			for _ = 1, 10 do
				w.Titles:Refresh()
			end
			t.expect(w.Calls).toBe(1)
			t.expect(w.Stub.Created).toBe(1)
			cleanup(w)
		end)
	end)
end

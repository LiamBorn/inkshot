--!strict
--[[
	Titles/Overhead (titles build, helper B2, 2026-10-12; reference/titles/build/CONTRACT.md §5, PLAN.md §4.2 / §4.3):
	TitleController.OverheadTitles and LobbyTitle with fake records, fake puppet attachments (parts outside the
	Workspace), a fake camera and a stand-in renderer (Support.PlacementFakes).
	  * Visibility: your own title hidden, splatted hidden (and the intro again on respawn), an enemy swimming hidden
	    in its ink hidden, a teammate swimming shown on SquidTop, no puppet hidden, nobody without a title gets one,
	    the lobby view hides every match title.
	  * LOD caps (assignLod, pure, and through Refresh): the nearest 6 Standard / 3 Showcase on screen within 60 studs
	    are Full (4 studs of hysteresis), the rest within 120 Lite, off screen / farther Off; graphics 1-3: no Full.
	    Only Full kid-form titles get the Rig anchors.
	  * Pooling and leaks: a changed title rebuilds its render on the same billboard, a leaver's billboard goes back
	    to the pool, Destroy leaves no render and no billboard.
	  * LobbyTitle: your title over the pedestal puppet (HeadTop, SquidTop in the loading pose), off without a title
	    or an avatar, Lite on low graphics; in walk mode a title over every walker with one (you while your avatar
	    shows, other players); LobbyWalk.current() / LobbyView.current() are nil while no lobby view runs.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PlacementFakes = require(script.Parent.Support.PlacementFakes) :: any

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local OverheadTitles = require(Controllers.TitleController.OverheadTitles) :: any
local LobbyTitle = require(Controllers.TitleController.LobbyTitle) :: any
local LobbyView = require(Controllers.LobbyController.LobbyView) :: any

local ATTR = Keys.CombatantAttributes
local STATE = CharacterState.Id
local TITLE = PlacementFakes.TitleAttribute
local ME = 1

type World = {
	Records: Folder,
	Puppets: any,
	Stub: any,
	Parent: Folder,
	Camera: any,
	Titles: any,
	Lobby: boolean,
	Quality: number?,
}

-- The camera at (0, 6, 40) looking at the origin; everyone stands near the origin unless moved.
local function world(specs: { PlacementFakes.RecordSpec }): World
	local self: World = {
		Records = PlacementFakes.records(specs),
		Puppets = PlacementFakes.puppets(),
		Stub = PlacementFakes.render(),
		Parent = Instance.new("Folder"),
		Camera = PlacementFakes.camera(Vector3.new(0, 6, 40), Vector3.new(0, 3, 0)),
		Titles = nil,
		Lobby = false,
		Quality = nil,
	}
	for index, spec in specs do
		self.Puppets:Add(spec.Id, Vector3.new((index - 1) * 3 - 6, 3, 0))
	end
	self.Titles = OverheadTitles.new({
		Records = self.Records,
		PaintOwners = Instance.new("Folder"),
		Attachment = self.Puppets.Attachment,
		Root = function(id: number): BasePart?
			return self.Puppets.Parts[id]
		end,
		Camera = function(): any
			return self.Camera
		end,
		ViewerId = function(): number?
			return ME
		end,
		Parent = function(): Instance?
			return self.Parent
		end,
		Render = function(): any
			return self.Stub
		end,
		Quality = function(): number?
			return self.Quality
		end,
		Suppressed = function(): boolean
			return self.Lobby
		end,
		SizeClass = function(id: string): string?
			return if id == "NebulaDrift" or id == "ShadowAura" then "Showcase" else "Standard"
		end,
	})
	return self
end

local function cleanup(self: World)
	self.Titles:Destroy()
	self.Puppets:Destroy()
	self.Records:Destroy()
	self.Parent:Destroy()
end

local function byId(self: World): { [number]: any }
	local map = {}
	for _, item in self.Titles:Inspect().Titles do
		map[item.Id] = item
	end
	return map
end

local function record(self: World, id: number): Instance
	return self.Records:FindFirstChild(tostring(id)) :: Instance
end

return function(t: TestKit.Context)
	t.describe("OverheadTitles visibility", function()
		t.it("hides your own, splatted, no-puppet titles and enemies swimming in ink; shows teammates (squid: SquidTop)", function()
			local w = world({
				{ Id = ME, TitleId = "FreshInk", TeamId = 1, State = STATE.KidGround },
				{ Id = 2, TitleId = "FreshInk", TeamId = 1, State = STATE.KidGround }, -- teammate
				{ Id = 3, TitleId = "GoldVolt", TeamId = 2, State = STATE.SquidSwimming }, -- enemy hidden in ink
				{ Id = 4, TitleId = "Glitch", TeamId = 1, State = STATE.SquidSwimming }, -- teammate swimming
				{ Id = 5, TitleId = "Inferno", TeamId = 2, Alive = false, State = STATE.Dead }, -- splatted
				{ Id = 6, TeamId = 2, State = STATE.KidGround }, -- no title: nothing (D3)
				{ Id = 7, TitleId = "HoloFoil", TeamId = 2, State = STATE.KidGround }, -- no puppet
				{ Id = 8, TitleId = "TidalWave", TeamId = 2, State = STATE.SquidDry }, -- enemy squid on dry ground
			})
			w.Puppets:Remove(7)
			w.Titles:Refresh()
			local view = byId(w)
			t.expect(view[ME].Reason).toBe("Self")
			t.expect(view[ME].Enabled).toBe(false)
			t.expect(view[2].Reason).toBe("Shown")
			t.expect(view[2].Enabled).toBe(true)
			t.expect(view[2].Anchor).toBe("HeadTop")
			t.expect(view[3].Reason).toBe("Submerged")
			t.expect(view[3].Enabled).toBe(false)
			t.expect(view[4].Reason).toBe("Shown")
			t.expect(view[4].Anchor).toBe("SquidTop")
			t.expect(view[4].Enabled).toBe(true)
			t.expect(view[5].Reason).toBe("Splatted")
			t.expect(view[5].Enabled).toBe(false)
			t.expect(view[6]).toBeNil()
			t.expect(view[7].Reason).toBe("NoPuppet")
			t.expect(view[7].Enabled).toBe(false)
			t.expect(view[8].Reason).toBe("Shown")
			t.expect(view[8].Anchor).toBe("SquidTop")
			-- the billboards: one per titled combatant, adorned to the puppet, CONTRACT §5's numbers
			local gui = w.Parent:FindFirstChild("Title2") :: BillboardGui
			t.expect(gui).never.toBeNil()
			t.expect(gui.Adornee).toBe(w.Puppets.Attachment(2, "HeadTop"))
			t.expect((function(g) local a = g.Adornee; local p = a and a.Parent; local drop = (a and p and p:IsA("BasePart")) and math.max(0, a.Position.Y - p.Size.Y / 2) or 0; return math.abs(g.StudsOffsetWorldSpace.Y - (0.65 - drop)) < 1e-3 end)(gui)).toBe(true) -- 2026-10-12: Lift 0.65 studs above the head part's top
			t.expect(math.abs(gui.SizeOffset.Y - 22 / (gui.Size.Y.Scale * 45)) < 1e-3).toBe(true) -- studs-sized box (45 design px per stud)
			t.expect(gui.AlwaysOnTop).toBe(false)
			t.expect(gui.MaxDistance).toBe(120)
			-- an enemy surfacing from its ink shows again; your own never does
			record(w, 3):SetAttribute(ATTR.State, STATE.KidGround)
			w.Titles:Refresh()
			t.expect(byId(w)[3].Reason).toBe("Shown")
			t.expect(byId(w)[3].Anchor).toBe("HeadTop")
			-- the lobby view is up: no match titles at all
			w.Lobby = true
			w.Titles:Refresh()
			for _, item in w.Titles:Inspect().Titles do
				t.expect(item.Enabled).toBe(false)
				t.expect(item.Reason).toBe("Lobby")
			end
			cleanup(w)
		end)

		t.it("draws only shown titles, plays the intro again on respawn and rebuilds a changed title", function()
			local w = world({
				{ Id = ME, TeamId = 1 },
				{ Id = 2, TitleId = "FreshInk", TeamId = 2, State = STATE.KidGround },
			})
			w.Titles:Step(1 / 60) -- the first step runs the pass at once
			local render = w.Stub.latest("FreshInk")
			t.expect(render).never.toBeNil()
			t.expect(render.Steps).toBe(1)
			for _ = 1, 30 do
				w.Titles:Step(1 / 60)
			end
			t.expect(render.LastT > 0.4).toBe(true)
			-- splatted: hidden, not drawn
			record(w, 2):SetAttribute(ATTR.Alive, false)
			w.Titles:Refresh()
			local steps = render.Steps
			for _ = 1, 10 do
				w.Titles:Step(1 / 60)
			end
			t.expect(render.Steps).toBe(steps)
			-- respawned: shown, the intro from t = 0
			record(w, 2):SetAttribute(ATTR.Alive, true)
			w.Titles:Refresh()
			w.Titles:Step(1 / 60)
			t.expect(render.LastT < 0.1).toBe(true)
			-- a new title: a new render on the same billboard, the old one destroyed
			local gui = w.Parent:FindFirstChild("Title2")
			record(w, 2):SetAttribute(TITLE, "GoldVolt")
			w.Titles:Refresh()
			t.expect(render.Gone).toBe(true)
			local next = w.Stub.latest("GoldVolt")
			t.expect(next).never.toBeNil()
			t.expect(w.Parent:FindFirstChild("Title2")).toBe(gui)
			-- unequipped: its billboard goes back to the pool, nothing else is made
			record(w, 2):SetAttribute(TITLE, nil)
			w.Titles:Refresh()
			t.expect(next.Gone).toBe(true)
			t.expect(#w.Titles:Inspect().Titles).toBe(0)
			t.expect(w.Titles:Inspect().Pool).toBe(1)
			cleanup(w)
		end)

		t.it("leaks nothing on Destroy", function()
			local specs = {}
			for id = 1, 12 do
				table.insert(specs, { Id = id, TitleId = if id % 3 == 0 then "NebulaDrift" else "FrostGlint", TeamId = 1 + id % 2, State = STATE.KidGround })
			end
			local w = world(specs)
			for _ = 1, 20 do
				w.Titles:Step(1 / 30)
			end
			record(w, 4):Destroy() -- a leaver
			w.Titles:Refresh()
			t.expect(w.Stub.Destroyed).toBe(1)
			local created = w.Stub.Created
			t.expect(created).toBe(12) -- every record has a title (your own too, hidden)
			w.Titles:Destroy()
			w.Titles:Destroy() -- idempotent
			t.expect(w.Stub.Destroyed).toBe(created)
			t.expect(#w.Parent:GetChildren()).toBe(0)
			w.Titles:Step(1) -- a destroyed one does nothing
			t.expect(w.Stub.Created).toBe(created)
			w.Puppets:Destroy()
			w.Records:Destroy()
			w.Parent:Destroy()
		end)
	end)

	t.describe("OverheadTitles LOD", function()
		local function item(distance: number, showcase: boolean?, previous: string?, onScreen: boolean?): any
			return { Distance = distance, OnScreen = onScreen ~= false, Showcase = showcase == true, Previous = previous or "Off" }
		end

		t.it("caps Full at the nearest 6 Standard and 3 Showcase within 60 studs (assignLod, pure)", function()
			local list = {}
			for index = 1, 10 do
				table.insert(list, item(index * 5)) -- 5 .. 50 studs, Standard
			end
			for index = 1, 5 do
				table.insert(list, item(index * 4, true)) -- 4 .. 20 studs, Showcase
			end
			local lods = OverheadTitles.assignLod(list, false)
			local fullStandard, fullShowcase, lite = 0, 0, 0
			for index, lod in lods do
				if lod == "Full" then
					if list[index].Showcase then
						fullShowcase += 1
					else
						fullStandard += 1
					end
				elseif lod == "Lite" then
					lite += 1
				end
			end
			t.expect(fullStandard).toBe(6)
			t.expect(fullShowcase).toBe(3)
			t.expect(lite).toBe(6)
			for index = 1, 6 do
				t.expect(lods[index]).toBe("Full") -- the nearest Standard ones
			end
			t.expect(lods[7]).toBe("Lite")
		end)

		t.it("uses the ranges, the hysteresis, the screen and the graphics level", function()
			local lods = OverheadTitles.assignLod({
				item(70), -- past 60: Lite
				item(119), -- Lite
				item(121), -- past 120: Off
				item(10, false, "Off", false), -- off screen: Off
				item(62, false, "Full"), -- was Full: stays within 64
				item(62, false, "Lite"), -- was Lite: no
			}, false)
			t.expect(lods).toEqual({ "Lite", "Lite", "Off", "Off", "Full", "Lite" })
			local low = OverheadTitles.assignLod({ item(5), item(10, true), item(80) }, true)
			t.expect(low).toEqual({ "Lite", "Lite", "Lite" })
		end)

		t.it("applies the caps through Refresh: 8 teammates in view, Full for the nearest 6, no Full on graphics 1-3", function()
			local specs: { any } = { { Id = ME, TeamId = 1 } }
			for id = 2, 9 do
				table.insert(specs, { Id = id, TitleId = "FrostGlint", TeamId = 1, State = STATE.KidGround })
			end
			local w = world(specs)
			-- line them up 3 studs apart, nearest first: ids 2..9 at 10 .. 31 studs from the camera
			for id = 2, 9 do
				w.Puppets:Remove(id)
				w.Puppets:Add(id, Vector3.new(0, 3, 40 - 10 - (id - 2) * 3))
			end
			w.Titles:Refresh()
			local view = byId(w)
			local full = 0
			for id = 2, 9 do
				if view[id].Lod == "Full" then
					full += 1
				end
			end
			t.expect(full).toBe(6)
			t.expect(view[2].Lod).toBe("Full")
			t.expect(view[9].Lod).toBe("Lite")
			-- Full kid titles get the Rig anchors, Lite ones none
			local nearest = w.Stub.latest("FrostGlint", "P2")
			t.expect(nearest.World).never.toBeNil()
			t.expect(nearest.World.HeadTop).toBe(w.Puppets.Attachment(2, "HeadTop"))
			t.expect(w.Stub.latest("FrostGlint", "P9").World).toBeNil()
			-- squid form: no Rig anchors even at Full
			record(w, 2):SetAttribute(ATTR.State, STATE.SquidDry)
			w.Titles:Refresh()
			t.expect(nearest.World).toBeNil()
			-- low graphics: nobody Full
			w.Quality = 2
			w.Titles:Refresh()
			for _, entry in w.Titles:Inspect().Titles do
				t.expect(entry.Lod ~= "Full").toBe(true)
			end
			-- turned away: everything Off (billboards off)
			w.Quality = nil
			w.Camera = PlacementFakes.camera(Vector3.new(0, 6, 40), Vector3.new(0, 6, 80))
			w.Titles:Refresh()
			for _, entry in w.Titles:Inspect().Titles do
				t.expect(entry.Lod).toBe("Off")
				t.expect(entry.Enabled).toBe(false)
			end
			cleanup(w)
		end)
	end)

	t.describe("LobbyTitle", function()
		local function puppet(position: Vector3): (any, Part)
			local part = Instance.new("Part")
			part.Anchored = true
			part.CFrame = CFrame.new(position)
			local model = Instance.new("Model")
			part.Parent = model
			model.PrimaryPart = part
			for name, lift in { HeadTop = 2.5, SquidTop = 0.8 } do
				local attachment = Instance.new("Attachment")
				attachment.Name = name
				attachment.Position = Vector3.new(0, lift, 0)
				attachment.Parent = part
			end
			local handle = {
				Model = model,
				GetAttachment = function(_self: any, name: string): Attachment?
					local found = part:FindFirstChild(name)
					return if found ~= nil and found:IsA("Attachment") then found else nil
				end,
			}
			return handle, part
		end

		type Lobby = { Titles: any, Stub: any, Parent: Folder, State: { [string]: any } }

		-- a fake lobby view: GetAvatar (the local avatar) and, in walk mode, GetWalkers; titles by UserId (0 = local)
		local function lobbyOf(): Lobby
			local stub = PlacementFakes.render()
			local parent = Instance.new("Folder")
			local state: { [string]: any } = { View = nil, Titles = {}, Quality = nil }
			local titles = LobbyTitle.new({
				View = function(): any
					return state.View
				end,
				TitleOf = function(userId: number?, isLocal: boolean): any
					return state.Titles[if isLocal then 0 else userId or -1]
				end,
				NameOf = function(userId: number?, isLocal: boolean): string?
					return if isLocal then "Liam" else "User" .. tostring(userId)
				end,
				Camera = function(): any
					return PlacementFakes.camera(Vector3.new(0, 6, 20), Vector3.new(0, 4, 0))
				end,
				Parent = function(): Instance?
					return parent
				end,
				Render = function(): any
					return stub
				end,
				Quality = function(): number?
					return state.Quality
				end,
			})
			return { Titles = titles, Stub = stub, Parent = parent, State = state }
		end

		local function byKey(lobby: Lobby): { [string]: any }
			local map = {}
			for _, item in lobby.Titles:Inspect().Titles do
				map[item.Key] = item
			end
			return map
		end

		t.it("puts your own title over the pedestal puppet (SquidTop while loading), off without a title or avatar", function()
			local lobby = lobbyOf()
			local display, part = puppet(Vector3.new(0, 1, 0))
			local avatar: any = { Puppet = display, Form = "Kid", Ink = Color3.new(1, 0, 0) }
			lobby.State.View = { GetAvatar = function(): any
				return avatar
			end }
			lobby.State.Titles[0] = "FreshInk"
			lobby.Titles:Step(1 / 60)
			local view = lobby.Titles:Inspect()
			t.expect(view.Mode).toBe("Pedestal")
			local mine = byKey(lobby).Local
			t.expect(mine.Reason).toBe("Shown")
			t.expect(mine.Lod).toBe("Full")
			t.expect(mine.Anchor).toBe("HeadTop")
			t.expect(mine.Enabled).toBe(true)
			local render = lobby.Stub.latest("FreshInk", "Liam")
			t.expect(render.Opts.Surface).toBe("Overhead")
			t.expect(render.Opts.Ink).toBe(Color3.new(1, 0, 0))
			t.expect(render.Steps).toBe(1)
			t.expect(render.World ~= nil and render.World.Root == part).toBe(true)
			-- the squid loading pose: SquidTop, no Rig
			avatar = { Puppet = display, Form = "Squid", Ink = Color3.new(1, 0, 0) }
			lobby.Titles:Refresh()
			t.expect(byKey(lobby).Local.Anchor).toBe("SquidTop")
			t.expect(render.World).toBeNil()
			-- low graphics: Lite
			lobby.State.Quality = 1
			lobby.Titles:Refresh()
			t.expect(byKey(lobby).Local.Lod).toBe("Lite")
			-- the avatar hidden under a screen: the title goes (the intro again when it is back)
			avatar = nil
			lobby.Titles:Refresh()
			t.expect(byKey(lobby).Local).toBeNil()
			t.expect(render.Gone).toBe(true)
			-- no title: nothing
			avatar = { Puppet = display, Form = "Kid" }
			lobby.State.Titles[0] = nil
			lobby.Titles:Refresh()
			t.expect(byKey(lobby).Local).toBeNil()
			lobby.State.Titles[0] = "GoldVolt"
			lobby.Titles:Refresh()
			t.expect(byKey(lobby).Local.TitleId).toBe("GoldVolt")
			-- off the lobby: nothing
			lobby.State.View = nil
			lobby.Titles:Refresh()
			t.expect(#lobby.Titles:Inspect().Titles).toBe(0)
			lobby.Titles:Destroy()
			t.expect(lobby.Stub.Created).toBe(lobby.Stub.Destroyed)
			t.expect(#lobby.Parent:GetChildren()).toBe(0)
			lobby.Parent:Destroy()
			local model = part.Parent :: Instance
			model:Destroy()
		end)

		t.it("titles every walker on the plate that has one: you (while your avatar shows) and other players", function()
			local lobby = lobbyOf()
			local mine, myPart = puppet(Vector3.new(0, 1, 0))
			local theirs, theirPart = puppet(Vector3.new(4, 1, 0))
			local plain, plainPart = puppet(Vector3.new(-4, 1, 0))
			local avatar: any = { Puppet = mine, Form = "Kid", Ink = Color3.new(0, 1, 0) }
			local walkers = {
				{ UserId = 100, Local = true, Puppet = mine, Root = myPart },
				{ UserId = 200, Local = false, Puppet = theirs, Root = theirPart },
				{ UserId = 300, Local = false, Puppet = plain, Root = plainPart }, -- no title: their own name tag
			}
			lobby.State.View = {
				GetAvatar = function(): any
					return avatar
				end,
				GetWalkers = function(): any
					return walkers
				end,
			}
			lobby.State.Titles[0] = "FreshInk"
			lobby.State.Titles[200] = "NebulaDrift"
			lobby.Titles:Refresh()
			t.expect(lobby.Titles:Inspect().Mode).toBe("Walk")
			local view = byKey(lobby)
			t.expect(view.Local.Reason).toBe("Shown")
			t.expect(view.Local.Enabled).toBe(true)
			t.expect(view.User200.Reason).toBe("Shown")
			t.expect(view.User200.Anchor).toBe("HeadTop")
			t.expect(view.User200.Enabled).toBe(true)
			t.expect(view.User200.Name).toBe("User200")
			t.expect(view.User300).toBeNil()
			t.expect(lobby.Stub.latest("FreshInk", "Liam").Opts.Ink).toBe(Color3.new(0, 1, 0))
			t.expect(lobby.Stub.latest("NebulaDrift", "User200").World.Root).toBe(theirPart)
			-- your avatar under the shop preview: only the others keep theirs
			avatar = nil
			lobby.Titles:Refresh()
			view = byKey(lobby)
			t.expect(view.Local).toBeNil()
			t.expect(view.User200.Enabled).toBe(true)
			-- a walker leaves: its billboard goes back to the pool
			table.remove(walkers, 2)
			lobby.Titles:Refresh()
			t.expect(byKey(lobby).User200).toBeNil()
			t.expect(lobby.Titles:Inspect().Pool >= 1).toBe(true)
			-- a new title on a walker: picked up at the next poll
			lobby.State.Titles[300] = "Glitch"
			lobby.Titles:Refresh()
			t.expect(byKey(lobby).User300.TitleId).toBe("Glitch")
			lobby.Titles:Destroy()
			t.expect(lobby.Stub.Created).toBe(lobby.Stub.Destroyed)
			t.expect(#lobby.Parent:GetChildren()).toBe(0)
			lobby.Parent:Destroy()
			for _, part in { myPart, theirPart, plainPart } do
				local model = part.Parent :: Instance
				model:Destroy()
			end
		end)

		t.it("finds the lobby views: LobbyWalk.current() / LobbyView.current() (nil while none runs)", function()
			t.expect(type(LobbyView.current)).toBe("function")
			t.expect(LobbyView.current()).toBeNil()
			local walk = Controllers.LobbyController:FindFirstChild("LobbyWalk")
			if walk ~= nil then
				local LobbyWalk = (require :: any)(walk)
				t.expect(type(LobbyWalk.current)).toBe("function")
				t.expect(LobbyWalk.current()).toBeNil()
			end
		end)
	end)
end

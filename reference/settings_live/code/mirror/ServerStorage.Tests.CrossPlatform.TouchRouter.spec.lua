--!strict
-- The touch state machine with a recording sink: multi-touch roles, the dynamic stick, look drags,
-- button holds (incl. two fingers on one button), drag-to-aim slop, the MAP toggle and the
-- Hidden / MapOnly modes. The same router receives real touches and the Studio DevBridge touches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local HudLayout = require(Controllers.UIController.Layout)
local TouchLayout = require(Controllers.MobileController.TouchLayout)
local TouchRouter = require(Controllers.MobileController.TouchRouter)

type Router = TouchRouter.TouchRouter

local PHONE = Vector2.new(844, 390)

-- Rounded, with negative zero printed as 0 (Vector2 math can produce -0).
local function num(value: number, decimals: number): string
	local factor = 10 ^ decimals
	local rounded = math.floor(value * factor + 0.5) / factor
	if rounded == 0 then
		rounded = 0
	end
	return string.format("%." .. decimals .. "f", rounded)
end

local function newRouter(size: Vector2?): (Router, { string }, TouchLayout.Layout)
	local events: { string } = {}
	local router = TouchRouter.new({
		SetAction = function(action: string, down: boolean)
			table.insert(events, (if down then "+" else "-") .. action)
		end,
		SetMove = function(vector: Vector2)
			table.insert(events, "move:" .. num(vector.X, 2) .. "," .. num(vector.Y, 2))
		end,
		AddLook = function(pixels: Vector2)
			table.insert(events, "look:" .. num(pixels.X, 1) .. "," .. num(pixels.Y, 1))
		end,
	})
	local viewport = size or PHONE
	local layout =
		TouchLayout.compute(viewport, { HudScale = HudLayout.computeScale(viewport, true), TopInset = 0 })
	router:SetLayout(layout)
	router:SetMode("Full")
	return router, events, layout
end

local function center(layout: TouchLayout.Layout, name: string): Vector2
	return layout.Buttons[name].Center
end

local function mapCenter(layout: TouchLayout.Layout): Vector2
	return (layout.Map.Min + layout.Map.Max) / 2
end

return function(t: TestKit.Context)
	t.describe("move stick", function()
		t.it("appears where the thumb lands and drives the move vector", function()
			local router, events, layout = newRouter()
			local down = Vector2.new(150, 250)
			t.expect(router:Began("a", down)).toBe("Stick")
			t.expect(events).toEqual({}) -- no movement until the thumb moves
			router:Moved("a", down + Vector2.new(0, -layout.StickRadius))
			t.expect(events).toEqual({ "move:0.00,1.00" })
			local stick = router:GetStick()
			t.expect(stick.Active).toBe(true)
			t.expect(stick.Base).toEqual(down)
			router:Ended("a", down + Vector2.new(0, -layout.StickRadius))
			t.expect(events[#events]).toBe("move:0.00,0.00")
			t.expect(router:GetStick().Active).toBe(false)
		end)

		t.it("ignores thumb jitter inside the dead zone", function()
			local router, events, layout = newRouter()
			router:Began("a", Vector2.new(150, 250))
			router:Moved("a", Vector2.new(150 + layout.StickRadius * 0.05, 250 - layout.StickRadius * 0.05))
			t.expect(events).toEqual({})
		end)

		t.it("drags the base along when the thumb leaves the ring", function()
			local router, events, layout = newRouter()
			local down = Vector2.new(150, 250)
			local radius = layout.StickRadius
			router:Began("a", down)
			router:Moved("a", down + Vector2.new(radius * 3, 0))
			local stick = router:GetStick()
			t.expect(stick.Base).toBeCloseTo(down + Vector2.new(radius * 2, 0), 1e-3)
			t.expect(events[#events]).toBe("move:1.00,0.00")
			-- Coming back one travel reverses fully at once (the base followed the thumb).
			router:Moved("a", down + Vector2.new(radius, 0))
			t.expect(events[#events]).toBe("move:-1.00,0.00")
		end)

		t.it("gives a second left-side finger a look drag instead of a second stick", function()
			local router, events = newRouter()
			t.expect(router:Began("a", Vector2.new(150, 250))).toBe("Stick")
			t.expect(router:Began("b", Vector2.new(250, 200))).toBe("Look")
			router:Moved("b", Vector2.new(260, 200))
			t.expect(events).toEqual({ "look:10.0,0.0" })
		end)
	end)

	t.describe("look drags", function()
		t.it("turn the camera by the finger's pixel delta on the right side", function()
			local router, events = newRouter()
			t.expect(router:Began("r", Vector2.new(600, 120))).toBe("Look")
			router:Moved("r", Vector2.new(610, 115))
			router:Moved("r", Vector2.new(610, 115)) -- no change, no event
			router:Ended("r", Vector2.new(640, 115))
			t.expect(events).toEqual({ "look:10.0,-5.0", "look:30.0,0.0" })
		end)
	end)

	t.describe("buttons", function()
		t.it("press and release their InputController actions", function()
			local router, events, layout = newRouter()
			for _, name in TouchConfig.ButtonOrder do
				local action = TouchConfig.Buttons[name].Action
				table.clear(events)
				t.expect(router:Began(name, center(layout, name))).toBe("Button")
				t.expect(router:IsPressed(name)).toBe(true)
				router:Ended(name, center(layout, name))
				t.expect(events).toEqual({ "+" .. action, "-" .. action })
				t.expect(router:IsPressed(name)).toBe(false)
			end
		end)

		t.it("give one press and one release when two fingers hold the same button", function()
			local router, events, layout = newRouter()
			local fire = center(layout, "Fire")
			router:Began(1, fire)
			router:Began(2, fire + Vector2.new(6, 6))
			router:Ended(1, fire)
			t.expect(events).toEqual({ "+Fire" })
			t.expect(router:IsPressed("Fire")).toBe(true)
			router:Ended(2, fire)
			t.expect(events).toEqual({ "+Fire", "-Fire" })
		end)

		t.it("aim with the FIRE finger once it moved past the slop", function()
			local router, events, layout = newRouter()
			local fire = center(layout, "Fire")
			local slop = TouchConfig.Look.ButtonDragSlop
			router:Began("f", fire)
			router:Moved("f", fire + Vector2.new(slop - 2, 0)) -- jitter: ignored
			router:Moved("f", fire + Vector2.new(slop + 2, 0)) -- drag starts here
			router:Moved("f", fire + Vector2.new(slop + 12, -4))
			router:Ended("f", fire + Vector2.new(slop + 12, -4))
			t.expect(events).toEqual({ "+Fire", "look:10.0,-4.0", "-Fire" })
		end)

		t.it("do not aim with JUMP or SPECIAL drags", function()
			local router, events, layout = newRouter()
			local jump = center(layout, "Jump")
			router:Began("j", jump)
			router:Moved("j", jump + Vector2.new(-40, -30))
			router:Ended("j", jump + Vector2.new(-60, -30))
			t.expect(events).toEqual({ "+Jump", "-Jump" })
		end)

		t.it("keep holding when the finger slides off the button (hold-drag bomb)", function()
			local router, events, layout = newRouter()
			local bomb = center(layout, "SubWeapon")
			router:Began("b", bomb)
			router:Moved("b", bomb + Vector2.new(-150, -80))
			t.expect(router:IsPressed("SubWeapon")).toBe(true)
			router:Ended("b", bomb + Vector2.new(-150, -80))
			t.expect(events[1]).toBe("+SubWeapon")
			t.expect(events[#events]).toBe("-SubWeapon")
		end)
	end)

	t.describe("multi-touch", function()
		t.it("keeps stick, FIRE and a look drag independent", function()
			local router, events, layout = newRouter()
			local fire = center(layout, "Fire")
			local radius = layout.StickRadius
			router:Began("stick", Vector2.new(150, 250))
			router:Began("fire", fire)
			router:Began("look", Vector2.new(600, 120))
			router:Moved("stick", Vector2.new(150 + radius, 250))
			router:Moved("look", Vector2.new(605, 120))
			router:Ended("fire", fire)
			router:Moved("stick", Vector2.new(150, 250 + radius))
			router:Ended("look", Vector2.new(605, 120))
			router:Ended("stick", Vector2.new(150, 250 + radius))
			t.expect(events).toEqual({
				"+Fire",
				"move:1.00,0.00",
				"look:5.0,0.0",
				"-Fire",
				"move:0.00,-1.00",
				"move:0.00,0.00",
			})
			t.expect(router:GetFingerCount()).toBe(0)
		end)

		t.it("ends the old role first when a finger id begins twice", function()
			local router, events, layout = newRouter()
			router:Began("x", center(layout, "Squid"))
			router:Began("x", center(layout, "Jump"))
			t.expect(events).toEqual({ "+Squid", "-Squid", "+Jump" })
			t.expect(router:GetFingerCount()).toBe(1)
		end)

		t.it("ignores unknown fingers and non-finite positions", function()
			local router, events = newRouter()
			router:Moved("ghost", Vector2.new(1, 1))
			router:Ended("ghost", Vector2.new(1, 1))
			t.expect(router:Began("nan", Vector2.new(0 / 0, 5))).toBeNil()
			t.expect(events).toEqual({})
		end)
	end)

	t.describe("MAP target and modes", function()
		t.it("toggles the map on each tap of the minimap corner", function()
			local router, events, layout = newRouter()
			t.expect(router:Began("m", mapCenter(layout))).toBe("Map")
			router:Ended("m", mapCenter(layout))
			t.expect(router:IsMapOpen()).toBe(true)
			router:Began("m", mapCenter(layout))
			router:Ended("m", mapCenter(layout))
			t.expect(events).toEqual({ "+Map", "-Map" })
			t.expect(router:IsMapOpen()).toBe(false)
		end)

		t.it("MapOnly (splatted) releases everything but keeps the map usable", function()
			local router, events, layout = newRouter()
			local fire = center(layout, "Fire")
			router:Began("fire", fire)
			router:Began("stick", Vector2.new(150, 250))
			router:Moved("stick", Vector2.new(150, 250 - layout.StickRadius))
			router:SetMode("MapOnly")
			t.expect(events).toEqual({ "+Fire", "move:0.00,1.00", "-Fire", "move:0.00,0.00" })
			router:Moved("stick", Vector2.new(150, 250 + layout.StickRadius)) -- released: ignored
			router:Ended("fire", fire)
			t.expect(router:Began("again", fire)).toBeNil()
			t.expect(router:Began("look", Vector2.new(600, 120))).toBeNil()
			t.expect(router:Began("map", mapCenter(layout))).toBe("Map")
			t.expect(events).toEqual({ "+Fire", "move:0.00,1.00", "-Fire", "move:0.00,0.00", "+Map" })
			-- Respawned: everything is back.
			router:SetMode("Full")
			t.expect(router:Began("fire2", fire)).toBe("Button")
			t.expect(router:IsMapOpen()).toBe(true)
		end)

		t.it("Hidden (menus, locked phases, other devices) releases everything and closes the map", function()
			local router, events, layout = newRouter()
			router:Began("map", mapCenter(layout))
			router:Ended("map", mapCenter(layout))
			router:Began("squid", center(layout, "Squid"))
			router:SetMode("Hidden")
			t.expect(events).toEqual({ "+Map", "+Squid", "-Squid", "-Map" })
			t.expect(router:Began("late", center(layout, "Fire"))).toBeNil()
			router:Ended("squid", center(layout, "Squid"))
			t.expect(#events).toBe(4)
			t.expect(router:GetFingerCount()).toBe(0)
		end)

		t.it("ReleaseAll forgets held fingers so their later moves and ends do nothing", function()
			local router, events, layout = newRouter()
			local fire = center(layout, "Fire")
			router:Began("fire", fire)
			router:Began("look", Vector2.new(600, 120))
			router:ReleaseAll()
			router:Moved("look", Vector2.new(640, 120))
			router:Ended("fire", fire)
			t.expect(events).toEqual({ "+Fire", "-Fire" })
			-- A new press works normally afterwards.
			router:Began("fire", fire)
			t.expect(events[#events]).toBe("+Fire")
		end)

		t.it("rejects unknown modes", function()
			local router = newRouter()
			t.expect(function()
				router:SetMode("Sideways" :: any)
			end).toThrow("unknown mode")
		end)
	end)

	t.describe("layouts", function()
		t.it("routes the lifted portrait buttons", function()
			local router, events, layout = newRouter(Vector2.new(390, 844))
			router:Began("f", center(layout, "Fire"))
			t.expect(events).toEqual({ "+Fire" })
		end)
	end)
end

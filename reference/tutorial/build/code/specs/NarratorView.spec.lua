--!strict
--[[
	Lobby/NarratorView (2026-11-24, the tutorial's narrator; reference/tutorial/build/CHANGES.md): COACH's box from the
	user's TextPrompt frame and the Narrator Prompt plan's picks. Built in ServerStorage (AbsoluteSize 0: the layout
	falls back to 1920 x 1080), driven only by Step(dt): the typing schedule (30 letters a second, holds after , and .),
	the letter pop as RichText, open -> type -> wait -> close, a press while typing, hand-over and read-time closes, the
	replies' pop and SKIP TUTORIAL's SURE? (D18), the next line in an open box, and the device scales.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers.TutorialController
local NarratorView = require(Folder.NarratorView) :: any

local function stage(): Folder
	local f = Instance.new("Folder")
	f.Name = "NarratorViewSpecStage"
	f.Parent = ServerStorage
	return f
end

local function run(view: any, seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		view:Step(1 / 60)
	end
end

return function(t: TestKit.Context)
	local holder: Folder? = nil
	t.afterEach(function()
		if holder ~= nil then
			holder:Destroy()
			holder = nil
		end
	end)

	t.describe("NarratorView: typing", function()
		t.it("30 letters a second, spaces count; holds after , ; : (0.12 s) and . ! ? (0.25 s)", function()
			local times = NarratorView.schedule("Hi, you. Go")
			t.expect(#times).toBe(11)
			t.expect(times[1]).toBeCloseTo(0, 0.0001)
			t.expect(times[2]).toBeCloseTo(1 / 30, 0.0001)
			t.expect(times[3]).toBeCloseTo(2 / 30, 0.0001) -- the comma itself
			t.expect(times[4]).toBeCloseTo(3 / 30 + 0.12, 0.0001) -- the space after it waits
			t.expect(times[10]).toBeCloseTo(9 / 30 + 0.12 + 0.25, 0.0001) -- "G" after ". "
		end)

		t.it("RichText: typed letters plain, the newest growing from 35 %, the rest laid out but invisible", function()
			local times = NarratorView.schedule("ABC")
			local text, all = NarratorView.richAt("ABC", times, 0, 20)
			t.expect(all).toBe(false)
			t.expect(text).toBe('<font size="7">A</font><font transparency="1">BC</font>')
			text, all = NarratorView.richAt("ABC", times, 1, 20)
			t.expect(text).toBe("ABC")
			t.expect(all).toBe(true)
		end)

		t.it("escapes RichText characters", function()
			t.expect(NarratorView.escape("<b>&'\"")).toBe("&lt;b&gt;&amp;&apos;&quot;")
			local text = NarratorView.richAt("a<b", NarratorView.schedule("a<b"), 5, 19)
			t.expect(text).toBe("a&lt;b")
		end)

		t.it("reading time: 0.05 s a letter, at least 2 s", function()
			t.expect(NarratorView.readTime("short")).toBe(2)
			t.expect(NarratorView.readTime(string.rep("x", 100))).toBeCloseTo(5, 0.0001)
		end)
	end)

	t.describe("NarratorView: a line's life", function()
		t.it("opens, types (first letter at +0.2 s), waits with the cue, closes on a press, then calls back", function()
			holder = stage()
			local view = NarratorView.new(holder)
			local done: { any } = {}
			view:Say({ Speaker = "Coach", Text = "Hello there.", Wait = true }, function(reply: string?)
				table.insert(done, reply or "none")
			end)
			t.expect(view:Inspect().Phase).toBe("Opening")
			t.expect(view:Inspect().Speaker).toBe("COACH")
			run(view, 0.15)
			t.expect(view:Inspect().Rendered).toBe("")
			run(view, 0.1)
			t.expect(view:Inspect().Phase).toBe("Typing")
			run(view, 1.2)
			t.expect(view:Inspect().Phase).toBe("Done")
			t.expect(view:Inspect().Rendered).toBe("Hello there.")
			run(view, 0.4)
			t.expect(view:Inspect().Cue).toBe(true)
			run(view, 3) -- a waiting line waits
			t.expect(view:Inspect().Phase).toBe("Done")
			t.expect(view:Press()).toBe(true)
			t.expect(view:Inspect().Phase).toBe("Closing")
			run(view, 0.2)
			t.expect(view:IsOpen()).toBe(false)
			task.wait() -- the callback is spawned
			t.expect(done).toEqual({ "none" })
			view:Destroy()
		end)

		t.it("a press while typing shows the rest at once", function()
			holder = stage()
			local view = NarratorView.new(holder)
			view:Say({ Speaker = "Coach", Text = "A long line that takes a while to type out.", Wait = true })
			run(view, 0.3)
			t.expect(view:IsTyping()).toBe(true)
			view:Press()
			run(view, 1 / 60)
			t.expect(view:Inspect().Phase).toBe("Done")
			t.expect(view:Inspect().Rendered).toBe("A long line that takes a while to type out.")
			view:Destroy()
		end)

		t.it("a hand-over line closes itself 0.8 s after it is typed; an Auto line after its reading time", function()
			holder = stage()
			local view = NarratorView.new(holder)
			view:Say({ Speaker = "Coach", Text = "Go.", HandOver = true })
			run(view, 0.5)
			t.expect(view:Inspect().Phase).toBe("Done")
			run(view, 0.6)
			t.expect(view:Inspect().Phase).toBe("Done") -- 0.7 s after it was typed
			run(view, 0.1)
			t.expect(view:Inspect().Phase).toBe("Closing") -- 0.8 s: it hands over
			run(view, 0.2)
			t.expect(view:IsOpen()).toBe(false)
			view:Say({ Speaker = "Coach", Text = "Bye.", Auto = true, Compact = true })
			run(view, 0.6)
			t.expect(view:Inspect().Compact).toBe(true)
			run(view, 1.2)
			t.expect(view:IsOpen()).toBe(true)
			run(view, 1.2)
			t.expect(view:IsOpen()).toBe(false)
			view:Destroy()
		end)

		t.it("SKIP TUTORIAL: pops after the line, the first press asks SURE?, the second chooses it", function()
			holder = stage()
			local view = NarratorView.new(holder)
			local chosen: { any } = {}
			view:Say({
				Speaker = "Coach",
				Text = "Ready?",
				Wait = true,
				Replies = { { Id = "Skip", Text = "Skip tutorial", Color = "Grey", Confirm = true } },
			}, function(reply: string?)
				table.insert(chosen, reply or "none")
			end)
			run(view, 0.6)
			t.expect(#view:Inspect().Replies).toBe(1)
			run(view, 0.5)
			t.expect(view:Inspect().Replies[1].Scale).toBeCloseTo(1, 0.001)
			t.expect(view:Inspect().Replies[1].Text).toBe("SKIP TUTORIAL")
			t.expect(view:Choose("Skip")).toBe(true)
			t.expect(view:Inspect().Replies[1].Text).toBe("SURE?")
			t.expect(view:Inspect().Phase).toBe("Done")
			run(view, 3.2) -- SURE? goes back
			t.expect(view:Inspect().Replies[1].Text).toBe("SKIP TUTORIAL")
			view:Choose("Skip")
			view:Choose("Skip")
			t.expect(view:Inspect().Phase).toBe("Choosing")
			run(view, 0.7)
			t.expect(view:IsOpen()).toBe(false)
			task.wait()
			t.expect(chosen).toEqual({ "Skip" })
			view:Destroy()
		end)

		t.it("a press on the card goes on from a line whose only reply is SKIP", function()
			holder = stage()
			local view = NarratorView.new(holder)
			view:Say({
				Speaker = "Coach",
				Text = "Ok.",
				Wait = true,
				Replies = { { Id = "Skip", Text = "Skip tutorial", Color = "Grey", Confirm = true } },
			})
			run(view, 1)
			t.expect(view:Press()).toBe(true)
			t.expect(view:Inspect().Phase).toBe("Closing")
			view:Destroy()
		end)

		t.it("the next line in an open box types again without re-opening; the old callback gets nil", function()
			holder = stage()
			local view = NarratorView.new(holder)
			local first: { any } = {}
			view:Say({ Speaker = "Coach", Text = "One.", Wait = true }, function(reply: string?)
				table.insert(first, reply or "none")
			end)
			run(view, 0.8)
			local openAt = view.OpenAt
			view:Say({ Speaker = "Coach", Text = "Two.", Wait = true })
			t.expect(view.OpenAt).toBe(openAt)
			t.expect(view:Inspect().Phase).toBe("Typing")
			run(view, 0.6)
			t.expect(view:Inspect().Rendered).toBe("Two.")
			task.wait()
			t.expect(first).toEqual({ "none" })
			view:Destroy()
		end)
	end)

	t.describe("NarratorView: devices", function()
		t.it("PC by height, TV x1.15 in the safe area, phone 0.76, tablet x1.5, compact x0.68 over the kill feed", function()
			local s, left, bottom = NarratorView.layoutFor(Vector2.new(1920, 1080), "PC", false)
			t.expect(s).toBeCloseTo(1, 0.0001)
			t.expect(left).toBeCloseTo(70, 0.0001)
			t.expect(bottom).toBeCloseTo(76, 0.0001)
			s, left, bottom = NarratorView.layoutFor(Vector2.new(1920, 1080), "Console", false)
			t.expect(s).toBeCloseTo(1.15, 0.0001)
			t.expect(left).toBeCloseTo(70 * 1.15 + 96, 0.001)
			t.expect(bottom).toBeCloseTo(76 * 1.15 + 54, 0.001)
			s = NarratorView.layoutFor(Vector2.new(844, 390), "Phone", false)
			t.expect(s).toBeCloseTo(0.76, 0.0001)
			s = NarratorView.layoutFor(Vector2.new(1024, 768), "Tablet", false)
			t.expect(s).toBeCloseTo(768 / 1080 * 1.5, 0.0001)
			s, _, bottom = NarratorView.layoutFor(Vector2.new(1920, 1080), "PC", true)
			t.expect(s).toBeCloseTo(0.68, 0.0001)
			t.expect(bottom).toBeCloseTo(324, 0.001)
		end)

		t.it("its own ScreenGui on the Narrator layer (60), kept by the tutorial's hider", function()
			holder = stage()
			local view = NarratorView.new(holder)
			local gui = holder:FindFirstChild("NarratorScreen") :: ScreenGui
			t.expect(gui).never.toBeNil()
			t.expect(gui.DisplayOrder).toBe(60)
			t.expect(gui:GetAttribute("Tutorial")).toBe(true)
			view:Destroy()
		end)
	end)
end

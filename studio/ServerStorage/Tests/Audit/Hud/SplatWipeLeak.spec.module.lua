--!strict
-- Audit/Hud/SplatWipeLeak (2026-11-12, audit client_ui_meta#1 = the audit's fix 8, measured in its playtest: 12 Droplet
-- frames stayed in the SplatDroplets layer per wipe, 132 after 11 wipes): SplatWipe keeps one droplet spray per layer
-- and reuses it, so 20 wipes on one InkSplatterScreen leave its instance count unchanged (finished wipes, wipes
-- cancelled with droplets in the air, and a new wipe that cuts the last one short). The High graphics tier is forced
-- (InkSplat.Configure) so every wipe really throws its droplets.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
local SplatWipe = require(StarterPlayer.StarterPlayerScripts.Client.UI.SplatWipe)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local LIME = Color3.fromRGB(178, 240, 44)

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("InkSplatterScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function droplets(gui: ScreenGui): number
	local count = 0
	for _, d in gui:GetDescendants() do
		if d.Name == "Droplet" then
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	t.describe("SplatWipe droplets (audit fix 8)", function()
		t.it("20 wipes on one screen leave its instance count unchanged", function()
			local authored = template()
			t.expect(authored).never.toBeNil()
			if authored == nil then
				return
			end
			InkSplat.Configure({
				Tier = function(): string
					return "High"
				end,
			})
			local ok, err = pcall(function()
				local host = Instance.new("Folder")
				local gui = ScreenCloner.CloneScreen(authored, host, 70)
				-- a whole wipe: both sprays thrown, covered, released, the hole blasted open
				local function whole()
					local handle = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false, Hold = 0.12 })
					handle:StepAt(InkSplat.scaled(0.2))
					local wait = SplatWipe.coverTime() + 0.2
					handle:StepAt(wait)
					handle:Release(wait)
					handle:StepAt(wait + 0.12 + InkSplat.scaled(SplatWipe.Reveal) + 0.01)
					t.expect(handle:IsDone()).toBe(true)
				end
				whole()
				local thrown = droplets(gui)
				t.expect(thrown > 0).toBe(true) -- the first wipe made its droplets
				local total = #gui:GetDescendants()
				for _ = 2, 20 do
					whole()
				end
				t.expect(droplets(gui)).toBe(thrown)
				t.expect(#gui:GetDescendants()).toBe(total)
				-- cancelled with droplets in the air, and cut short by the next wipe: still nothing new
				for _ = 1, 10 do
					local handle = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false })
					handle:StepAt(InkSplat.scaled(0.2))
					handle:Cancel()
					local next = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false })
					next:StepAt(InkSplat.scaled(0.2))
				end
				whole()
				t.expect(droplets(gui)).toBe(thrown)
				t.expect(#gui:GetDescendants()).toBe(total)
				host:Destroy()
			end)
			InkSplat.Configure({ Tier = nil })
			if not ok then
				error(err, 0)
			end
		end)

		t.it("a new screen gets its own droplets (the old screen's layer is not reused)", function()
			local authored = template()
			if authored == nil then
				return
			end
			InkSplat.Configure({
				Tier = function(): string
					return "High"
				end,
			})
			local ok, err = pcall(function()
				local function run(gui: ScreenGui)
					local handle = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false })
					handle:StepAt(InkSplat.scaled(0.2))
					handle:Cancel()
				end
				local firstHost = Instance.new("Folder")
				local first = ScreenCloner.CloneScreen(authored, firstHost, 70)
				run(first)
				local thrown = droplets(first)
				t.expect(thrown > 0).toBe(true)
				firstHost:Destroy()
				local secondHost = Instance.new("Folder")
				local second = ScreenCloner.CloneScreen(authored, secondHost, 70)
				run(second)
				t.expect(droplets(second)).toBe(thrown)
				secondHost:Destroy()
			end)
			InkSplat.Configure({ Tier = nil })
			if not ok then
				error(err, 0)
			end
		end)
	end)
end

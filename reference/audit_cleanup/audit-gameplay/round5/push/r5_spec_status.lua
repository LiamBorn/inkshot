-- audit-gameplay Round 5, the sixth spec (shared#45's switch StatusFromStage, R5-6): creates it in Tests.Audit.Gameplay.
local folder = game.ServerStorage.Tests.Audit.Gameplay
local SES = game:GetService("ScriptEditorService")
local function sum(x) local h = 0 for i = 1, #x do h = (h * 31 + string.byte(x, i)) % 4294967296 end return h end
local NAME, SIZE, SUM = "StatusFromStage.spec", 3711, 2131799964
local SOURCE = [=====[
--!strict
--[[
	Audit/Gameplay/StatusFromStage (audit 2026-11-14, Round 5, shared#45; reference/audit_cleanup/audit-gameplay/
	CHANGES.md "Round 5"): the V2 loading screen's status line behind the switch StatusFromStage on
	ReplicatedFirst.LoadingScreen.V2. Off (unset): the line follows the bar's fill (one of V2's five fill texts), so a
	slow save shows no note. On: the line is the core's stage status, as V1 shows it: "Fetching your save..." while the
	save is the first stage not done, then "Your save is taking a while..." for a moment when it times out (20 s).
	Both cases run on compiled copies of V2 (a detached clone carries the switch); the place's own value is not touched.
]]

local ReplicatedFirst = game:GetService("ReplicatedFirst")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
local template = ReplicatedFirst:FindFirstChild("LoadingGuiV2")
local v2Module = if module ~= nil then module:FindFirstChild("V2") else nil

-- V2's own fill texts (its STATUS list)
local FILL_TEXTS: { [string]: boolean } = {
	["Joining the server..."] = true,
	["Starting up..."] = true,
	["Fetching your save..."] = true,
	["Loading the lobby..."] = true,
	["Loading pictures..."] = true,
}

-- V2 compiled from its Source with `script` = a detached copy whose StatusFromStage is `on`.
local function loadWith(on: boolean): (any, Instance)
	local copy = (v2Module :: Instance):Clone()
	copy:SetAttribute("StatusFromStage", on)
	local chunk = (loadstring :: any)((v2Module :: any).Source, "=LoadingScreen.V2 (spec copy)")
	setfenv(chunk, setmetatable({ script = copy }, { __index = getfenv() }))
	return chunk(), copy
end

-- A join screen whose Join and Boot stages are done, so the save is the first stage not done from its first step
-- (0.5 s); stepped every 0.25 s. Returns the status line at 0.5 s and at 21 s (the save timed out at 20.5 s).
local function statusLines(V2: any, LoadingScreen: any): (string, string)
	local holder = Instance.new("Folder")
	local screen = V2.new({
		TemplateV2 = template,
		Parent = holder,
		Manual = true,
		Mode = "Full",
		Reduced = false,
		Low = false,
		Watch = true,
		Dev = "Liam",
		Rare = false,
		Seed = 7,
		Loaded = function(): boolean
			return true
		end,
		BootState = function(): string?
			return "Booting"
		end,
	}, LoadingScreen._core)
	screen:Finish("Join")
	screen:Finish("Boot")
	local function line(): string
		return (screen.Gui :: any).Fader.Board.Loading.Status.Text
	end
	screen:StepAt(0.5)
	local early = line()
	local at = 0.5
	while at < 21 - 1e-9 do
		at += 0.25
		screen:StepAt(at)
	end
	local late = line()
	screen:Destroy()
	holder:Destroy()
	return early, late
end

return function(t: TestKit.Context)
	if module == nil or template == nil or v2Module == nil then
		t.skip("no ReplicatedFirst.LoadingScreen.V2 / LoadingGuiV2 in this place", function() end)
		return
	end
	local LoadingScreen = require(module) :: any

	t.describe("LoadingScreen.V2 status line (shared#45, switch StatusFromStage)", function()
		t.it("off (a compiled copy): the fill's text, and no note when the save times out", function()
			local V2, copy = loadWith(false)
			local early, late = statusLines(V2, LoadingScreen)
			t.expect(FILL_TEXTS[early]).toBe(true)
			t.expect(FILL_TEXTS[late]).toBe(true)
			copy:Destroy()
		end)

		t.it("on (a compiled copy): the first stage not done, then the save's note when it times out", function()
			local V2, copy = loadWith(true)
			local early, late = statusLines(V2, LoadingScreen)
			t.expect(early).toBe("Fetching your save...")
			t.expect(late).toBe("Your save is taking a while...")
			copy:Destroy()
		end)
	end)
end
]=====]
assert(folder:FindFirstChild(NAME) == nil, NAME .. " already exists")
local m = Instance.new("ModuleScript")
m.Name = NAME
m.Parent = folder
SES:UpdateSourceAsync(m, function() return SOURCE end)
return string.format("%s %d B %d (want %d / %d)", NAME, #m.Source, sum(m.Source), SIZE, SUM)

PATH = "ServerStorage.Tests.Hud.GameplayNew.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    # header, requires and helpers: the template cases are gone with the parked GameplayNew template
    ("replace", L(1, 114), L(1, 7) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked GameplayNew template is gone, and with it the
-- four cases that drew a round on it. MatchHud still requires GameplayNew (it binds only on Layout = "GameplayNew", which
-- no template has): what stays is that it binds nothing on the live HUD (or a bare screen) and its pure helpers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local GameplayNew = require(MatchHudFolder.Screens.GameplayNew)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

""")),
    ("drop_case", "has the Figma parts, keeps the live ones and drops the replaced ones"),
    ("drop_case", "at 1920 x 1080 the moved live parts clear the new ones (kill feed under the roster, map above the plate)"),
    ("drop_case", "draws the round: scores (viewer's team left), clock, TDM 5v5, cards by team rank, health, slots and keys"),
    ("drop_case", "the special slot: charge, the live 5 s lock with its seconds, READY"),
    ("replace", T("""        t.it("binds nothing on a template without the Figma parts (the parked V1 HUD)", function()
            local gui = Instance.new("ScreenGui")
            local screen = Instance.new("Frame")
            screen.Name = "Screen"
            screen.Parent = gui
            t.expect(GameplayNew.new({ Gui = gui, Store = Store.new() })).toBeNil()
            gui:Destroy()
        end)
"""), T("""        t.it("binds nothing on a template without the Figma parts: a bare screen, the live HUD", function()
            local gui = Instance.new("ScreenGui")
            local screen = Instance.new("Frame")
            screen.Name = "Screen"
            screen.Parent = gui
            t.expect(GameplayNew.new({ Gui = gui, Store = Store.new() })).toBeNil()
            gui:Destroy()
            -- (2026-10-28) the live template (Final) has none of them either
            local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
            local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
            t.expect(live).never.toBeNil()
            if live ~= nil and live:IsA("ScreenGui") then
                local host = Instance.new("Folder")
                local copy = ScreenCloner.CloneScreen(live, host)
                t.expect(GameplayNew.new({ Gui = copy, Store = Store.new() })).toBeNil()
                host:Destroy()
            end
        end)
""")),
]

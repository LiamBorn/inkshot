-- Equip frame v2 live playtest snippets (Client datamodel; pasted inline: client execute_luau has no HttpService GET).

-- [A] state: the controller's Inspect, trimmed
local P = game.Players.LocalPlayer
local E = P.PlayerScripts.Client.Controllers.EquipController.DevBridge
local s = E:Invoke("State")
local m = s.Model or {}
local function j(v) return game:GetService("HttpService"):JSONEncode(v) end
return j({ Design = s.Design, Bound = s.Bound, Enabled = s.Enabled, Broken = s.Broken, Source = s.Source, Selected = s.Selected,
	Session = s.Session, Phase = m.Phase, Step = m.Step, Sel = m.Selected, Slots = m.Loadout, Random = m.Random,
	Edited = m.Edited, Choices = m.Choices, View = s.View and { Open = s.View.Open, Mode = s.View.Mode, Tiles = s.View.Tiles,
	Locked = s.View.Locked, EditedCards = s.View.EditedCards }, Sender = s.Sender, SessionDraft = s.SessionDraft })

-- [B] the combatant's weapons (what the server equipped)
local P = game.Players.LocalPlayer
local id = P:GetAttribute("CombatantId")
local rec = id and game.ReplicatedStorage.Combatants:FindFirstChild(tostring(id))
if not rec then return "no record" end
return string.format("Alive=%s Primary=%s Secondary=%s Utility=%s SkinPrimary=%s Deployed=%s LoadoutIndex=%s",
	tostring(rec:GetAttribute("Alive")), tostring(rec:GetAttribute("WeaponPrimary")), tostring(rec:GetAttribute("WeaponSecondary")),
	tostring(rec:GetAttribute("WeaponUtility")), tostring(rec:GetAttribute("SkinPrimary")), tostring(P:GetAttribute("Deployed")),
	tostring(P:GetAttribute("LoadoutIndex")))

-- [C] sea death (Heartbeat steps the root toward (x, -15, -300) at ~100 studs/s for up to 3 s)
local P = game.Players.LocalPlayer
local root = P.Character and P.Character:FindFirstChild("HumanoidRootPart")
if not root then return "no root" end
local t0 = os.clock()
local c
c = game:GetService("RunService").Heartbeat:Connect(function(dt)
	if os.clock() - t0 > 3 or root.Parent == nil then c:Disconnect() return end
	local target = Vector3.new(root.Position.X, -15, -300)
	local step = (target - root.Position)
	if step.Magnitude > 1 then
		root.CFrame = root.CFrame + step.Unit * math.min(step.Magnitude, 100 * dt)
	end
end)
return "stepping"

-- Edit check: the new HUD binder with the stage map open hides the gun row (and its weapon name), the abilities, the HP
-- bar, the coin feed, the version line and the kill feed, and shows them again when it closes.
local RS, SS, SG, W = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("StarterGui"), game:GetService("Workspace")
local F = loadstring(SS.DevTools.FreshRequire.Source)().new()
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local MH = C.UIController.MatchHud
local Keys = F:Require(RS.Shared.Types.Keys)
local Store = F:Require(MH.Store)
local HudNew = F:Require(MH.Screens.GameplayHUDNew)
local ScreenCloner = F:Require(C.UiScreens.ScreenCloner)
local A = Keys.CombatantAttributes
local host = Instance.new("Folder")
host.Parent = SS
local out = {}
local ok, err = pcall(function()
	local gui = ScreenCloner.CloneScreen(SG.UI.GameplayHUDScreen, host)
	local s = gui.Screen
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.new(0.6, 1, 0.1))
	store:SetTeam(2, "Magenta", Color3.new(1, 0.2, 0.9))
	for id = 1, 4 do
		store:ApplyAttribute(id, A.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, A.HP, 200)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:ApplyAttribute(1, A.WeaponPrimary, "InkSniper")
	store:ApplyAttribute(1, A.ActiveSlot, 1)
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = {} })
	local t = 0
	local function step(open)
		for _ = 1, 10 do
			t += 1 / 60
			hud:Step({ Dt = 1 / 60, Now = t, ServerNow = W:GetServerTimeNow() + t, Device = "KeyboardMouse" }, { Visible = true, MapOpen = open, BoardOpen = false })
		end
	end
	local function shown(g)
		while g and g ~= s do
			if g:IsA("GuiObject") and not g.Visible then return false end
			g = g.Parent
		end
		return true
	end
	local parts = { "GunSlots.WeaponName", "GunSlots", "Abilities", "Player", "CoinFeed", "Version", "KillFeed" }
	for _, open in { false, true, false } do
		step(open)
		local row = {}
		for _, path in parts do
			local g = s
			for n in string.gmatch(path, "[^%.]+") do g = g:FindFirstChild(n) end
			table.insert(row, path .. "=" .. tostring(shown(g)))
		end
		table.insert(out, "map " .. (if open then "OPEN " else "shut ") .. table.concat(row, " "))
	end
	hud:Destroy()
end)
host:Destroy()
return if ok then table.concat(out, "\n") else "ERROR " .. tostring(err)

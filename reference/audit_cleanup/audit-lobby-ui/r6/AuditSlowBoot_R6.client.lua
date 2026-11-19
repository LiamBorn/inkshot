-- AuditSlowBoot_R6 (audit-lobby-ui, round 6, client_ui_lobby#26). TEMPORARY: made in ReplicatedFirst right before the
-- measurement playtest and removed right after it (reference/audit_cleanup/audit-lobby-ui/r6/CHANGES_R6.md). Studio
-- only. A starved client for its first BURN_FOR s (every frame burns BURN s of CPU, ~1 / (BURN + frame) fps), and the
-- times (s after this script started) at which UiScreens binds the lobby's five screens and the lobby starts
-- (LobbyController's DevBridge "State".Started). Lines "[R6SB] <event> <seconds>" in the Studio log.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local Players = game:GetService("Players")

local BURN, BURN_FOR = 0.15, 30
local t0 = os.clock()
local function mark(event: string)
	print(string.format("[R6SB] %s %.2f", event, os.clock() - t0))
end
mark("start")

local heartbeat: RBXScriptConnection? = nil
heartbeat = RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - t0 > BURN_FOR then
		if heartbeat ~= nil then
			heartbeat:Disconnect()
		end
		mark("burn-end")
		return
	end
	local stop = now + BURN
	while os.clock() < stop do
	end
end)

local WATCH = { LobbyScreen = true, WeaponsScreen = true, WeaponShopScreen = true, MonetizationPackScreen = true, GunPreviewScreen = true }
task.spawn(function()
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui", 60)
	if gui == nil then
		mark("no-playergui")
		return
	end
	local function seen(child: Instance)
		if child:IsA("ScreenGui") and WATCH[child.Name] then
			WATCH[child.Name] = nil
			mark("bound " .. child.Name)
		end
	end
	for _, child in gui:GetDescendants() do
		seen(child)
	end
	gui.DescendantAdded:Connect(seen)
end)

task.spawn(function()
	local player = Players.LocalPlayer
	local deadline = os.clock() + 90
	while os.clock() < deadline do
		local scripts = player:FindFirstChild("PlayerScripts")
		local client = scripts and scripts:FindFirstChild("Client")
		local controllers = client and client:FindFirstChild("Controllers")
		local lobby = controllers and controllers:FindFirstChild("LobbyController")
		local bridge = lobby and lobby:FindFirstChild("DevBridge")
		if bridge ~= nil and bridge:IsA("BindableFunction") then
			local ok, state = pcall(function()
				return bridge:Invoke("State")
			end)
			if ok and type(state) == "table" and state.Started == true then
				mark("lobby-started")
				return
			end
		end
		task.wait(0.1)
	end
	mark("lobby-start-timeout")
end)

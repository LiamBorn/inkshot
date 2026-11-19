-- Client datamodel probe (pasted inline into execute_luau; client loadstring is blocked in play).
-- Drawing check + WeaponController DevBridge State/Arsenal + the renderer's fireball counter + Admin* attributes.
local P = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local HS = game:GetService("HttpService")
local WC = P.PlayerScripts:FindFirstChild("WeaponController", true)
local B = WC and WC:FindFirstChild("DevBridge")
local frames = 0
local c = RunService.RenderStepped:Connect(function() frames += 1 end)
task.wait(0.5)
c:Disconnect()
local st = B and B:Invoke("State")
local ar = B and B:Invoke("Arsenal")
local r = st and st.Renderer or {}
return HS:JSONEncode({
	vp = tostring(workspace.CurrentCamera.ViewportSize), frames = frames,
	weapon = st and st.WeaponId, pink = st and st.PredictedInk, sink = st and st.ServerInk,
	shots = st and st.Stats.Shots, fireReq = st and st.Stats.FireRequests,
	fireballs = r.Fireballs, explosions = r.Explosions,
	ammo = ar and ar.Ammo, active = ar and ar.Active, mag = ar and ar.MagSize, reloading = ar and ar.Reloading,
	attrs = {
		InfInk = P:GetAttribute("AdminInfInk"), FireRate = P:GetAttribute("AdminFireRate"),
		Explosive = P:GetAttribute("AdminExplosive"), OneShot = P:GetAttribute("AdminOneShot"),
		BigInk = P:GetAttribute("AdminBigInk"), CombatantId = P:GetAttribute("CombatantId"),
	},
})

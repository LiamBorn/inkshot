-- audit-server round 4 check playtest, client half (Client DM): SplatPayout listener + the drop requests
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local lp = game:GetService("Players").LocalPlayer
local function find(name)
	for _, d in RS:GetDescendants() do
		if d.Name == name and (d:IsA("RemoteEvent") or d:IsA("UnreliableRemoteEvent")) then
			return d
		end
	end
	return nil
end
local splat = find("SplatPayout")
local act = find("RequestObjectiveAction")
lp:SetAttribute("AuditSplat", "")
lp:SetAttribute("AuditDrop", "")
if splat then
	splat.OnClientEvent:Connect(function(p)
		local ok, s = pcall(HttpService.JSONEncode, HttpService, p)
		lp:SetAttribute("AuditSplat", (lp:GetAttribute("AuditSplat") or "") .. (ok and s or "?") .. "\n")
	end)
end
task.spawn(function()
	local deadline = os.clock() + 900
	while os.clock() < deadline and workspace:GetAttribute("AuditCarry") == nil do
		task.wait(0.03)
	end
	local id = workspace:GetAttribute("AuditCarry")
	if id and act then
		local t = os.clock()
		act:FireServer({ ObjectiveId = id, Action = "DropFlag" })
		task.wait(1.7)
		act:FireServer({ ObjectiveId = id, Action = "DropFlag" })
		lp:SetAttribute("AuditDrop", string.format("first request at once, second %.2f s later", os.clock() - t))
	end
end)
return string.format("client ready: SplatPayout %s; RequestObjectiveAction %s", tostring(splat and splat:GetFullName()), tostring(act and act:GetFullName()))

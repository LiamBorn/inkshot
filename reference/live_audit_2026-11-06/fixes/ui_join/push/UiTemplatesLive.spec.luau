local function cs(s) local h=0 for i=1,#s do h=(h*31+string.byte(s,i))%4294967296 end return h end
local scr = game.ServerStorage.Tests.UIKit.Integration["UiTemplatesLive.spec"]
local src = scr.Source
if cs(src) ~= 1754199204 then return "BEFORE MISMATCH " .. cs(src) end
local edits = {
	{ "\tlocal player = Players:GetPlayers()[1]\n\tif player == nil then",
	"\t-- (2026-11-06, live audit #4: reference/live_audit_2026-11-06/fixes/ui_join) the parked copies stay on the server\n\tt.it(\"(2026-11-06) parks StarterGui.UI.Drafts in ServerStorage.UITemplateDrafts, not in the replicated folder\", function()\n\t\tlocal folder = ReplicatedStorage:FindFirstChild(Keys.Instances.UiTemplates) :: Instance\n\t\tt.expect(folder:FindFirstChild(\"Drafts\")).toBeNil()\n\t\tlocal report = services.UiTemplateService:GetReport()\n\t\tt.expect(type(report.DraftsMoved)).toBe(\"number\")\n\t\tlocal parked = game:GetService(\"ServerStorage\"):FindFirstChild(\"UITemplateDrafts\")\n\t\tif report.DraftsMoved > 0 then\n\t\t\tt.expect(parked).never.toBeNil()\n\t\t\tt.expect(report.Drafts).toBe(parked)\n\t\t\tt.expect(#(parked :: Instance):GetChildren() > 0).toBe(true)\n\t\tend\n\tend)\n\n\tlocal player = Players:GetPlayers()[1]\n\tif player == nil then" },
}
for i, e in edits do
	local a, b = string.find(src, e[1], 1, true)
	if a == nil then return "anchor missing " .. i end
	if string.find(src, e[1], b + 1, true) then return "anchor twice " .. i end
	src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
end
if cs(src) ~= 1624343359 then return "AFTER MISMATCH (not pushed) " .. cs(src) end
local f, err = loadstring(src)
if f == nil then return "COMPILE " .. tostring(err) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(scr, function() return src end)
return "pushed " .. scr:GetFullName() .. " " .. cs(scr.Source) .. " " .. #scr.Source

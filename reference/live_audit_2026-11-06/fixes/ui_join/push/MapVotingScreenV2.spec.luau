local function cs(s) local h=0 for i=1,#s do h=(h*31+string.byte(s,i))%4294967296 end return h end
local scr = game.ServerStorage.Tests.Hud["MapVotingScreenV2.spec"]
local src = scr.Source
if cs(src) ~= 3694994123 then return "BEFORE MISMATCH " .. cs(src) end
local edits = {
	{ "\tt.describe(\"idle\", function()\n",
	"\t-- (2026-11-06, live audit B2: reference/live_audit_2026-11-06/fixes/ui_join) bare \"rbxassetid://\" strings always\n\t-- reported Failure for images, so the bind's preload never warmed the map pictures\n\tt.describe(\"picture preload\", function()\n\t\tt.it(\"(2026-11-06) preloads the map pictures through one unparented ImageLabel per distinct id\", function()\n\t\t\tlocal holders = BinderV2.pictureHolders({\n\t\t\t\tMapA = { Default = \"rbxassetid://11\", CaptureTheFlag = \"rbxassetid://12\", FreeForAll = \"rbxassetid://11\" },\n\t\t\t\tMapB = { Default = \"rbxassetid://13\", TeamDeathmatch = \"\" },\n\t\t\t\tBroken = \"rbxassetid://14\",\n\t\t\t})\n\t\t\tlocal ids: { string } = {}\n\t\t\tfor _, holder in holders do\n\t\t\t\tt.expect(holder:IsA(\"ImageLabel\")).toBe(true)\n\t\t\t\tt.expect(holder.Parent).toBeNil()\n\t\t\t\tt.expect(holder.Archivable).toBe(false)\n\t\t\t\ttable.insert(ids, holder.Image)\n\t\t\t\tholder:Destroy()\n\t\t\tend\n\t\t\ttable.sort(ids)\n\t\t\tt.expect(ids).toEqual({ \"rbxassetid://11\", \"rbxassetid://12\", \"rbxassetid://13\" })\n\t\t\tt.expect(#BinderV2.pictureHolders(nil)).toBe(0)\n\t\t\t-- the real MapPictures: every distinct picture once\n\t\t\tlocal module = ReplicatedStorage.Shared.Config:FindFirstChild(\"MapPictures\")\n\t\t\tif module ~= nil then\n\t\t\t\tlocal MapPictures = require(module) :: any\n\t\t\t\tlocal distinct: { [string]: boolean } = {}\n\t\t\t\tlocal count = 0\n\t\t\t\tfor _, entry in MapPictures.Pictures do\n\t\t\t\t\tfor _, id in entry do\n\t\t\t\t\t\tif id ~= \"\" and not distinct[id] then\n\t\t\t\t\t\t\tdistinct[id] = true\n\t\t\t\t\t\t\tcount += 1\n\t\t\t\t\t\tend\n\t\t\t\t\tend\n\t\t\t\tend\n\t\t\t\tlocal real = BinderV2.pictureHolders(MapPictures.Pictures)\n\t\t\t\tt.expect(#real).toBe(count)\n\t\t\t\tfor _, holder in real do\n\t\t\t\t\tt.expect(distinct[holder.Image]).toBe(true)\n\t\t\t\t\tholder:Destroy()\n\t\t\t\tend\n\t\t\tend\n\t\tend)\n\tend)\n\n\tt.describe(\"idle\", function()\n" },
}
for i, e in edits do
	local a, b = string.find(src, e[1], 1, true)
	if a == nil then return "anchor missing " .. i end
	if string.find(src, e[1], b + 1, true) then return "anchor twice " .. i end
	src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
end
if cs(src) ~= 2754128304 then return "AFTER MISMATCH (not pushed) " .. cs(src) end
local f, err = loadstring(src)
if f == nil then return "COMPILE " .. tostring(err) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(scr, function() return src end)
return "pushed " .. scr:GetFullName() .. " " .. cs(scr.Source) .. " " .. #scr.Source

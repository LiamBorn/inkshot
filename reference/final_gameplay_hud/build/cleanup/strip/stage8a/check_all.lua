-- read-only: sums of every script under UIController + ServerStorage.Tests + DevTools, posted to dump/<NAME>
-- (the 12:22Z check1222 code; compare with dump/view1222 by tools in STRIP.md stage 8). Set NAME before running.
local NAME = "check_reopen.txt"
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local roots = {
	game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.UIController,
	game:GetService("ServerStorage").Tests,
	game:GetService("ServerStorage").DevTools,
}
local lines = {}
local n = 0
for _, root in roots do
	local list = root:GetDescendants()
	table.insert(list, 1, root)
	for _, d in list do
		if d:IsA("LuaSourceContainer") then
			local s = SES:GetEditorSource(d)
			table.insert(lines, string.format("%s\t%d\t%d", d:GetFullName(), #s, sum(s)))
			n += 1
			if n % 100 == 0 then task.wait() end
		end
	end
end
local body = table.concat(lines, "\n")
local reply = Http:PostAsync("http://127.0.0.1:8897/save?dir=dump&name=" .. NAME, body, Enum.HttpContentType.TextPlain)
return n .. " scripts; " .. reply

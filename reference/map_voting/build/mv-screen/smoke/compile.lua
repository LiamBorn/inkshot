-- mv-screen: compile-check every source served from build/mv-screen (nothing runs, nothing changes)
local Http = game:GetService("HttpService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local out = {}
for _, file in { "code/MapVotingScreenV2.lua", "code/MapVotingScreen.lua", "code/VoterField.lua", "after/VoteModel.lua",
	"code/specs/VoterField.spec.lua", "code/specs/MapVotingScreenV2.spec.lua", "after/VoteModel.spec.lua",
	"after/VoterIcons.spec.lua", "after/HudScreens.spec.lua" } do
	local src = Http:GetAsync("http://127.0.0.1:8896/" .. file .. "?t=" .. tostring(os.clock()), true)
	local fn, err = loadstring(src, "=" .. file)
	table.insert(out, string.format("%s %d %d %s", file, #src, sum(src), if fn ~= nil then "compiles" else ("ERROR " .. tostring(err))))
end
return table.concat(out, "\n")

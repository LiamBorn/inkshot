local SES = game:GetService("ScriptEditorService")
local function sum(src)
	local h, n, i = 0, #src, 1
	while i <= n do
		local j = math.min(i + 3999, n)
		local b = { string.byte(src, i, j) }
		for k = 1, #b do h = (h * 31 + b[k]) % 4294967296 end
		i = j + 1
	end
	return h
end
local spec = game.ServerStorage.Tests.Missions:FindFirstChild("MissionsController.spec")
local src = spec.Source
assert(#src == 10182 and sum(src) == 3076861993, "live spec changed: " .. #src .. "/" .. sum(src))
local edits = {
{ [==[	Deployed: boolean,
	Connections: { any },
}]==], [==[	Deployed: boolean,
	Open: boolean, -- (2026-11-05) the Missions screen shows (MissionsOpen)
	Connections: { any },
}]==] },
{ [==[Clock = 100, Deployed = false, Connections = {} }]==], [==[Clock = 100, Deployed = false, Open = false, Connections = {} }]==] },
{ [==[			table.insert(env.Banners, info)
		end,
	})
]==], [==[			table.insert(env.Banners, info)
		end,
		MissionsOpen = function(): boolean
			return env.Open
		end,
	})
]==] },
{ [==[	t.it("ClaimableCount = done and unclaimed daily + special rows + claimable tiers (the PASS badge)", function()
]==], [==[	t.it("MissionComplete while the Missions screen shows: no banner (the CLAIM pop-up says it), Completed still fires", function()
		local env = fake()
		local completed = {}
		local c = Controller.Completed:Connect(function(data: any)
			table.insert(completed, data)
		end)
		env.Open = true
		env.Handlers.Notify({
			Kind = "MissionComplete",
			Text = "Splat 15 enemies",
			Data = { Kind = "Daily", Slot = 1, Day = DAY, Title = "SPLAT 15 ENEMIES", Coins = 250, Gems = 10 },
		})
		t.expect(#completed).toBe(1)
		t.expect(#env.Banners).toBe(0)
		t.expect(Controller:Inspect().Stats.BannersHidden).toBe(1)
		env.Open = false
		env.Handlers.Notify({
			Kind = "MissionComplete",
			Text = "Ink 1,000p of turf",
			Data = { Kind = "Daily", Slot = 2, Day = DAY, Title = "INK 1,000P OF TURF", Coins = 250, Gems = 10 },
		})
		t.expect(#completed).toBe(2)
		t.expect(#env.Banners).toBe(1)
		t.expect(env.Banners[1].Key).toBe("Mission:20761:2")
		c:Disconnect()
		done(env)
	end)

	t.it("ClaimableCount = done and unclaimed daily + special rows + claimable tiers (the PASS badge)", function()
]==] },
}
for i, e in ipairs(edits) do
	local a, b = string.find(src, e[1], 1, true)
	assert(a, "edit " .. i .. " anchor not found")
	assert(string.find(src, e[1], b + 1, true) == nil, "edit " .. i .. " anchor not unique")
	src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
end
assert(#src == 11309 and sum(src) == 3128045840, "result " .. #src .. "/" .. sum(src))
local ok, err = loadstring(src)
assert(ok, "compile: " .. tostring(err))
SES:UpdateSourceAsync(spec, function() return src end)
local back = spec.Source
return string.format("spec pushed, read back %d/%d", #back, sum(back))

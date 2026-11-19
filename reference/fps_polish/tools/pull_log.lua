-- fps_polish: pull live sources through the Studio log (HTTP to this Mac is blocked for execute_luau).
-- Paste into execute_luau (Edit). Prints `[FPP] C <name> <idx> <chunk>|` lines from a task.spawn, so the
-- call itself returns at once; tools/unpull.py rebuilds the files and checks each checksum.
local RUN = "RUN_ID" -- replaced per call
local ITEMS = {
	-- { "game.Path.To.Script", "LocalName" },
}
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function resolve(path: string): Instance?
	local segs = string.split(path, ".")
	local i = if segs[1] == "game" then 2 else 1
	local cur: Instance = game
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil
		end
		cur = found
	end
	return cur
end
local function esc(s: string): string
	return (string.gsub(s, "[%c\128-\255\\|]", function(c)
		return string.format("\\x%02X", string.byte(c))
	end))
end
task.spawn(function()
	task.wait(0.1)
	print("[FPP] BEGIN " .. RUN .. "|")
	local n = 0
	for _, item in ITEMS do
		local inst = resolve(item[1])
		if inst == nil or not inst:IsA("LuaSourceContainer") then
			print("[FPP] MISSING " .. item[2] .. "|")
			continue
		end
		local src = (inst :: any).Source
		-- The Studio log cuts a line at ~1022 characters, so slice the ESCAPED text (never inside a \xHH).
		local e = esc(src)
		local idx, at = 0, 1
		while at <= #e do
			local stop = math.min(at + 849, #e)
			if stop < #e then
				for back = 0, 3 do
					if string.sub(e, stop - back, stop - back) == "\\" then
						stop = stop - back - 1
						break
					end
				end
			end
			idx += 1
			print(string.format("[FPP] C %s %d %s|", item[2], idx, string.sub(e, at, stop)))
			at = stop + 1
			n += 1
			if n % 25 == 0 then
				task.wait()
			end
		end
		print(string.format("[FPP] E %s %d %d %d|", item[2], idx, #src, sum(src)))
	end
	print("[FPP] DONE " .. RUN .. "|")
end)
return "started " .. RUN

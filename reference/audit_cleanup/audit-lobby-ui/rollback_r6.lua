-- audit-lobby-ui ROUND 6 rollback (2026-11-14): the round-6 scripts back to their pre-round-6 live copies (base_r6/), all or none. RUN FIRST: rollback_r6 -> the Gamemode Selector rollback_hunks -> rollback.lua.
-- Paste into execute_luau (Edit). Refuses to change anything unless every script is at its after-checksum (or already
-- at its before-checksum). Built by tools/mkrollback.py from the tools/h_*.py hunks (checked: after -> before exactly).
local DRY_RUN = false -- true: check every script and reverse hunk, change nothing
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local R = {}
table.insert(R, { Path = "StarterPlayer.StarterPlayerScripts.Client.Crates.CrateShow", After = 3604772611, AfterLen = 38719, Before = 4115001522, BeforeLen = 35204, H = {
		{ "\t\t\tLod = if lite or heavy.Skip then \"Lite\" else \"Full\", -- (audit 2026-11-14, round 6, client_ui_meta#31) a show set Lite says Lite\n", "\t\t\tLod = if lite then \"Lite\" else \"Full\",\n" },
		{ "\t\treturn CrateShow.shakeAt(times, t, best)\n\tend\n\n\t-- (audit 2026-11-14, round 6, client_ui_meta#31) CrateController's Full / Lite switch on a running show\n\t-- (only with opts.LiveLod). \"Lite\" on a Full build: each heavy effect is stepped once at t = -1 (before all of\n\t-- them: each hides itself there) and not again, the guns go, a style hides its own heavy parts on its next Step\n\t-- (LiteNow), the ink trails are dropped (CrateInk.crate's key .. \":Trail\"); the crate and its card play on. One\n\t-- way: nothing is created after play, so \"Full\" is true only for a show that is still Full.\n\tif opts.LiveLod == true then\n\t\thandle.SetLod = function(_self: Handle, level: string): boolean\n\t\t\tif level ~= \"Lite\" then\n\t\t\t\treturn level == \"Full\" and not lite and not heavy.Skip\n\t\t\tend\n\t\t\tif lite or heavy.Skip or done then\n\t\t\t\treturn true\n\t\t\tend\n\t\t\theavy.Skip = true\n\t\t\ttable.clear(frame.Parts)\n\t\t\ttable.clear(frame.CFrames)\n\t\t\tfor effect in heavy.Effects do\n\t\t\t\tpcall(effect.Step, -1, frame)\n\t\t\tend\n\t\t\tfor _, run in runs do\n\t\t\t\tif run.Gun ~= nil and run.GunShown then\n\t\t\t\t\trun.GunShown = false;\n\t\t\t\t\t(run.Gun :: CrateReveal.Gun).Show(nil, 1)\n\t\t\t\tend\n\t\t\tend\n\t\t\tif ink ~= nil then\n\t\t\t\tlocal inkApi = ink :: CrateInk.Effects\n\t\t\t\tfor k = 1, count do\n\t\t\t\t\tpcall(inkApi.Drop, folder.Name .. \":\" .. k .. \":Trail\")\n\t\t\t\tend\n\t\t\tend\n\t\t\tif #frame.Parts > 0 then\n\t\t\t\tWorkspace:BulkMoveTo(frame.Parts, frame.CFrames, Enum.BulkMoveMode.FireCFrameChanged)\n\t\t\tend\n\t\t\treturn true\n\t\tend\n\tend\n\n", "\t\treturn CrateShow.shakeAt(times, t, best)\n\tend\n\n" },
		{ "\t\t\tif shot.At > lastT and shot.At <= t and not (heavy.Skip and shot.Heavy) then -- (audit 2026-11-14, round 6, client_ui_meta#31)\n", "\t\t\tif shot.At > lastT and shot.At <= t then\n" },
		{ "\t\tfor _, effect in effects do\n\t\t\tif not (heavy.Skip and heavy.Effects[effect]) then -- (audit 2026-11-14, round 6, client_ui_meta#31)\n\t\t\t\teffect.Step(t, frame)\n\t\t\tend\n\t\tend\n", "\t\tfor _, effect in effects do\n\t\t\teffect.Step(t, frame)\n\t\tend\n" },
		{ "\t\t\tif gun ~= nil and not heavy.Skip then -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite: no gun\n\t\t\t\tgun.Show(pose.Gun, pose.GunScale)\n", "\t\t\tif gun ~= nil then\n\t\t\t\tgun.Show(pose.Gun, pose.GunScale)\n" },
		{ "\t\t\trun.Gun = CrateReveal.gun(item.ItemId, item.SkinId, folder, gunLength)\n\t\t\theavy.Building = false\n\t\telseif beam ~= nil then\n", "\t\t\trun.Gun = CrateReveal.gun(item.ItemId, item.SkinId, folder, gunLength)\n\t\telseif beam ~= nil then\n" },
		{ "\t\tif not lite then\n\t\t\theavy.Building = true -- (audit 2026-11-14, round 6, client_ui_meta#31) this block is Full-only\n\t\t\t-- landing (crate-type colour): marker, then the landing ring and the open ring, on one part\n", "\t\tif not lite then\n\t\t\t-- landing (crate-type colour): marker, then the landing ring and the open ring, on one part\n" },
		{ "\t\t\tInk = ink, -- (crate VFX v2)\n\t\t\tOpenerPosition = opts.OpenerPosition,\n\t\t\t-- (audit 2026-11-14, round 6, client_ui_meta#31) true once handle:SetLod(\"Lite\") ran: the style stops drawing\n\t\t\t-- its own heavy parts (Koi: the spirits, the chest light, the gun)\n\t\t\tLiteNow = function(): boolean\n\t\t\t\treturn heavy.Skip\n\t\t\tend,\n\t\t})\n\t\theavy.Building = false\n\tend\n", "\t\t\tInk = ink, -- (crate VFX v2)\n\t\t\tOpenerPosition = opts.OpenerPosition,\n\t\t})\n\tend\n" },
		{ "\tif style ~= nil then\n\t\theavy.Building = not lite -- (audit 2026-11-14, round 6, client_ui_meta#31) a style's Full build is all Full-only\n\t\tstyled = style.build({\n", "\tif style ~= nil then\n\t\tstyled = style.build({\n" },
		{ "\tlocal function addEffect(effect: CrateFx.Effect)\n\t\ttable.insert(effects, effect)\n\t\tif heavy.Building then\n\t\t\theavy.Effects[effect] = true -- (audit 2026-11-14, round 6, client_ui_meta#31)\n\t\tend\n\tend\n\tlocal function oneShot(at: number, name: string, fire: () -> ())\n\t\ttable.insert(oneShots, { At = at, Name = name, Fire = fire, Heavy = heavy.Building })\n\tend\n", "\tlocal function addEffect(effect: CrateFx.Effect)\n\t\ttable.insert(effects, effect)\n\tend\n\tlocal function oneShot(at: number, name: string, fire: () -> ())\n\t\ttable.insert(oneShots, { At = at, Name = name, Fire = fire })\n\tend\n" },
		{ "\tlocal ink: CrateInk.Effects? = if opts.Effects ~= nil and not lite then opts.Effects else nil -- (crate VFX v2)\n\t-- (audit 2026-11-14, round 6, client_ui_meta#31) what a Full build adds that a Lite build leaves out is marked\n\t-- heavy while it is built (Building); handle:SetLod(\"Lite\") turns Skip on and the heavy part is not drawn again\n\tlocal heavy: { Skip: boolean, Building: boolean, Effects: { [any]: boolean } } = { Skip = false, Building = false, Effects = {} }\n", "\tlocal ink: CrateInk.Effects? = if opts.Effects ~= nil and not lite then opts.Effects else nil -- (crate VFX v2)\n" },
		{ "type OneShot = { At: number, Name: string, Fire: () -> (), Heavy: boolean? } -- Heavy: (audit 2026-11-14, round 6, client_ui_meta#31) Full-only\n", "type OneShot = { At: number, Name: string, Fire: () -> () }\n" },
		{ "\tShake: (self: Handle, now: number?) -> Vector3,\n\tSetLod: ((self: Handle, lod: string) -> boolean)?, -- (audit 2026-11-14, round 6, client_ui_meta#31) only with opts.LiveLod\n\tTimes: CrateMath.Times,\n", "\tShake: (self: Handle, now: number?) -> Vector3,\n\tTimes: CrateMath.Times,\n" },
		{ "\tEffects: CrateInk.Effects?,\n\t-- (audit 2026-11-14, round 6, client_ui_meta#31) true: the handle gets SetLod (CrateController.LiveLod); nil / false: no SetLod\n\tLiveLod: boolean?,\n}\n", "\tEffects: CrateInk.Effects?,\n}\n" },
		{ "\t  handle:Shake(now?) -> Vector3              the opener's camera shake at now (studs; session.js shake)\n\t  handle:SetLod(lod) -> boolean              (audit 2026-11-14, round 6, client_ui_meta#31) only when opts.LiveLod: \"Lite\" on a\n\t                                             Full show puts its heavy effects away for the rest of the show\n\t                                             (true); \"Full\" is true only while it is still Full (Lite stays Lite)\n", "\t  handle:Shake(now?) -> Vector3              the opener's camera shake at now (studs; session.js shake)\n" }
	} })
table.insert(R, { Path = "StarterPlayer.StarterPlayerScripts.Client.Crates.Styles.Koi", After = 1839935666, AfterLen = 34825, Before = 1528526633, BeforeLen = 33996, H = {
		{ "\t\t\tstepFish(run, fish, if skip then -1 else t, moves) -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite: the spirits go\n", "\t\t\tstepFish(run, fish, t, moves)\n" },
		{ "\t\t\t\tgun.Show(if visible then cf else nil, size)\n\t\t\t\trun.GunShown = visible\n\t\t\telseif gun ~= nil and run.GunShown then\n\t\t\t\trun.GunShown = false\n\t\t\t\tgun.Show(nil, 1)\n\t\t\tend\n", "\t\t\t\tgun.Show(if visible then cf else nil, size)\n\t\t\t\trun.GunShown = visible\n\t\t\tend\n" },
		{ "\t\t\tif gun ~= nil and not skip then -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite: no gun\n\t\t\t\tlocal cf = CFrame.new(at)\n", "\t\t\tif gun ~= nil then\n\t\t\t\tlocal cf = CFrame.new(at)\n" },
		{ "\t\t\tlocal on = glowLevel > 0.02 and not skip -- (audit 2026-11-14, round 6, client_ui_meta#31) off once set Lite\n", "\t\t\tlocal on = glowLevel > 0.02\n" },
		{ "\t\tlocal s = run.Scale\n\t\tlocal skip = ctx.LiteNow ~= nil and (ctx.LiteNow :: () -> boolean)() -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite\n\t\t-- body: fall (no tumble, a quarter-turn yaw into place), heavy land, charge hops, slam, sink\n", "\t\tlocal s = run.Scale\n\t\t-- body: fall (no tumble, a quarter-turn yaw into place), heavy land, charge hops, slam, sink\n" },
		{ "\tOneShot: (at: number, name: string, fire: () -> ()) -> (),\n\tLiteNow: (() -> boolean)?, -- (audit 2026-11-14, round 6, client_ui_meta#31) true once CrateShow's handle:SetLod(\"Lite\") ran\n}\n", "\tOneShot: (at: number, name: string, fire: () -> ()) -> (),\n}\n" },
		{ "\tsplats, globs, glow sprite or lights.\n\t(audit 2026-11-14, round 6, client_ui_meta#31) ctx.LiteNow() true (CrateShow's handle:SetLod(\"Lite\") on a Full show):\n\tfrom the next Step the spirits, the chest light and the gun stop (CrateShow stops the effects added here).\n", "\tsplats, globs, glow sprite or lights.\n" }
	} })
table.insert(R, { Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController", After = 615736559, AfterLen = 46426, Before = 753494168, BeforeLen = 45263, H = {
		{ "\t\tCoins = request.Coins,\n\t\tGems = request.Gems,\n\t\tBalance = request.Balance, -- (audit 2026-11-14, round 6, client_ui_meta#32) nil = not in the server's answer\n\t}\nend\n", "\t\tCoins = request.Coins,\n\t\tGems = request.Gems,\n\t}\nend\n" },
		{ "\t      Coins, Gems?, Balance?, Actions = { Done: () -> (), Again: (n) -> (boolean, string?) } }\n\t      (audit 2026-11-14, round 6, client_ui_meta#32) Balance: the server's coins after the open, handed to the frame\n", "\t      Coins, Gems?, Actions = { Done: () -> (), Again: (n) -> (boolean, string?) } }\n" },
		{ "\t\t\t\tlocal ok, took = pcall(handle.SetLod, handle, lod)\n\t\t\t\tif ok and took ~= false then -- (audit 2026-11-14, round 6, client_ui_meta#31) false: it can't (Lite stays Lite)\n", "\t\t\t\tlocal ok = pcall(handle.SetLod, handle, lod)\n\t\t\t\tif ok then\n" },
		{ "\t\tEffects = crateInk(), -- (crate VFX v2)\n\t\tLiveLod = CrateController.LiveLod == true, -- (audit 2026-11-14, round 6, client_ui_meta#31) CrateShow's SetLod\n", "\t\tEffects = crateInk(), -- (crate VFX v2)\n" },
		{ "CrateController.CameraShake = true -- the opener's camera shake (handle:Shake, session.js shake); false = off\n-- (audit 2026-11-14, round 6, client_ui_meta#31) LiveLod: the LOD reaches a running show. On: shows are played\n-- with opts.LiveLod, so one that drifts past the Full radius or loses its Full slot stops drawing its heavy effects\n-- (particles, globs, splats, glow, lights, ink, gun, koi spirits) for the rest of the show and the \"3 Full at most\"\n-- budget holds. Off (default = before the audit): a show keeps the LOD it started with.\nCrateController.LiveLod = false\n", "CrateController.CameraShake = true -- the opener's camera shake (handle:Shake, session.js shake); false = off\n" },
		{ "\t    A Full <-> Lite change reaches a running show only through handle:SetLod when CrateShow has it.\n\t    (audit 2026-11-14, round 6, client_ui_meta#31) CrateShow has it only while LiveLod is on: Full -> Lite in place\n\t    (its heavy effects stop for the rest of the show); a Lite show stays Lite (SetLod false: the entry keeps Lite).\n", "\t    A Full <-> Lite change reaches a running show only through handle:SetLod when CrateShow has it.\n" }
	} })
table.insert(R, { Path = "StarterPlayer.StarterPlayerScripts.Client.Crates.CrateReveal", After = 1710210953, AfterLen = 14072, Before = 135846816, BeforeLen = 13561, H = {
		{ "\t\tif pixels > 0 then\n\t\t\tlocal stroke = math.max(1, pixels * 8 / 700)\n\t\t\tif stroke ~= written.Stroke then\n\t\t\t\twritten.Stroke = stroke\n\t\t\t\tpanelStroke.Thickness = stroke\n\t\t\tend\n\t\tend\n", "\t\tif pixels > 0 then\n\t\t\tpanelStroke.Thickness = math.max(1, pixels * 8 / 700)\n\t\tend\n" },
		{ "\t\tif height ~= written.Height then\n\t\t\twritten.Height = height\n\t\t\tgui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)\n\t\tend\n", "\t\tgui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)\n" },
		{ "\t\tif not visible or scale <= 0 or fade <= 0 then\n\t\t\tif written.Shown then\n\t\t\t\twritten.Shown = false\n\t\t\t\tgui.Enabled = false\n\t\t\tend\n\t\t\treturn\n\t\tend\n\t\tif not written.Shown then\n\t\t\twritten.Shown = true\n\t\t\tgui.Enabled = true\n\t\tend\n", "\t\tif not visible or scale <= 0 or fade <= 0 then\n\t\t\tgui.Enabled = false\n\t\t\treturn\n\t\tend\n\t\tgui.Enabled = true\n" },
		{ "\tlocal lastFade = 1\n\tlocal lastScale = -1\n\t-- (audit 2026-11-14, round 6, client_ui_meta#31) written only when they change (they were written every frame)\n\tlocal written: { Shown: boolean, Height: number?, Stroke: number } = { Shown = false, Height = nil, Stroke = 3 }\n\tlocal card = {} :: Card\n", "\tlocal lastFade = 1\n\tlocal lastScale = -1\n\tlocal card = {} :: Card\n" }
	} })
table.insert(R, { Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController", After = 4190780433, AfterLen = 70364, Before = 1772393615, BeforeLen = 69963, H = {
		{ "\tcurrent.WasShown = env.IsShown()\n\tlocal balance = data.Balance -- (audit 2026-11-14, round 6, client_ui_meta#32)\n\tcurrent.Balance = if type(balance) == \"number\" and balance == balance then balance else nil\n\tif openFrame(current) then\n", "\tcurrent.WasShown = env.IsShown()\n\tif openFrame(current) then\n" },
		{ "\t\tGems = state.Gems,\n\t\tBalance = current.Balance, -- (audit 2026-11-14, round 6, client_ui_meta#32) nil = not in the answer\n\t\tActions = {\n", "\t\tGems = state.Gems,\n\t\tActions = {\n" },
		{ "\tHudHidden: boolean, -- (HideLobbyHud) the lobby HUD went away for the show\n\tBalance: number?, -- (audit 2026-11-14, round 6, client_ui_meta#32) the server's coins after the open (CrateResult Balance)\n}\n", "\tHudHidden: boolean, -- (HideLobbyHud) the lobby HUD went away for the show\n}\n" }
	} })
table.insert(R, { Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController.CrateOpenScreen", After = 2124096705, AfterLen = 32817, Before = 426073869, BeforeLen = 32254, H = {
		{ "\tlocal refund = Model.refund(self._items)\n\t-- (audit 2026-11-14, round 6, client_ui_meta#32) the server's balance after the open when its answer had\n\t-- it, else the coins at the open + the refunds (a client-side sum) as before\n\tlocal balance = info.Balance\n\tif balance ~= nil then\n\t\tif balance ~= info.Coins then\n\t\t\tself._count:To(balance)\n\t\tend\n\telseif refund > 0 then\n\t\tself._count:To(info.Coins + refund)\n\tend\n", "\tlocal refund = Model.refund(self._items)\n\tif refund > 0 then\n\t\tself._count:To(info.Coins + refund)\n\tend\n" },
		{ "\t\tSessionId = if type(data.SessionId) == \"string\" then data.SessionId else nil,\n\t\t-- (audit 2026-11-14, round 6, client_ui_meta#32) the server's coins after the open (nil = not in its answer)\n\t\tBalance = if type(info.Balance) == \"number\" and info.Balance == info.Balance then math.max(0, math.floor(info.Balance)) else nil,\n\t}\n", "\t\tSessionId = if type(data.SessionId) == \"string\" then data.SessionId else nil,\n\t}\n" },
		{ "\t  binder:Begin(info) -> number      info = { Data = CrateShow Data, CrateId?, Left, Coins, Gems?, Balance? }; (re)starts the\n", "\t  binder:Begin(info) -> number      info = { Data = CrateShow Data, CrateId?, Left, Coins, Gems? }; (re)starts the\n" }
	} })
table.insert(R, { Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController", After = 3045770531, AfterLen = 148224, Before = 1998940116, BeforeLen = 146966, H = {
		{ "\tlocal guis: { [string]: ScreenGui } = {}\n\tfor i, name in order do\n\t\t-- (audit 2026-11-14, round 6, client_ui_lobby#26) StartEarly (this ModuleScript's attribute; unset = the order\n\t\t-- above): the lobby starts once LobbyScreen is bound; the rest are waited for and bound behind it in their own\n\t\t-- thread, each one bound after the start through catchUp (the late-screen path), so a slow Weapons / shop / card\n\t\t-- / HUD bind no longer holds SPAWN and the keys. Without a LobbyScreen in time: the order above.\n\t\tif i == 2 and guis[order[1]] ~= nil and script:GetAttribute(\"StartEarly\") == true then\n\t\t\tlocal lobbyGui = guis[order[1]]\n\t\t\tbinders[order[1]](lobbyGui)\n\t\t\ttask.spawn(function()\n\t\t\t\tfor k = 2, #order do\n\t\t\t\t\tlocal rest = order[k]\n\t\t\t\t\tlocal restGui = tracker:Wait(rest)\n\t\t\t\t\tif restGui ~= nil then\n\t\t\t\t\t\tbinders[rest](restGui)\n\t\t\t\t\t\tif started then\n\t\t\t\t\t\t\tcatchUp(rest, restGui)\n\t\t\t\t\t\tend\n\t\t\t\t\tend\n\t\t\t\tend\n\t\t\t\tbindShowroomScreens(tracker, lobbyGui, binders) -- (weapon showroom)\n\t\t\t\tif started then\n\t\t\t\t\trefreshScreens()\n\t\t\t\t\trefreshDevice()\n\t\t\t\tend\n\t\t\t\ttracker:Watch()\n\t\t\t\tfor _, late in tracker:GetLate() do\n\t\t\t\t\tlog:Warn(\"%s is not bound yet (UiScreens is still binding); it binds when it appears\", late)\n\t\t\t\tend\n\t\t\t\tlog:Info(\"lobby screens bound behind the early start (StartEarly)\")\n\t\t\tend)\n\t\t\treturn\n\t\tend\n\t\tlocal gui = tracker:Wait(name)\n", "\tlocal guis: { [string]: ScreenGui } = {}\n\tfor _, name in order do\n\t\tlocal gui = tracker:Wait(name)\n" }
	} })
-- 1) all or none: every script must be at its after- (or already at its before-) checksum
local plan, problems = {}, {}
for _, r in R do
	local inst = resolve(r.Path)
	local src = if inst ~= nil and inst:IsA("LuaSourceContainer") then inst.Source else nil
	if src == nil then
		table.insert(problems, "MISSING " .. r.Path)
	elseif sum(src) == r.Before and #src == r.BeforeLen then
		-- already rolled back
	elseif sum(src) ~= r.After or #src ~= r.AfterLen then
		table.insert(problems, "CHANGED " .. r.Path .. " " .. sum(src))
	else
		local out = src
		for i, h in r.H do
			local a, b = string.find(out, h[1], 1, true)
			if a == nil or string.find(out, h[1], b + 1, true) ~= nil then
				table.insert(problems, "HUNK " .. i .. " " .. r.Path)
				break
			end
			out = string.sub(out, 1, a - 1) .. h[2] .. string.sub(out, b + 1)
		end
		if sum(out) ~= r.Before or #out ~= r.BeforeLen then
			table.insert(problems, "RESULT " .. r.Path .. " " .. sum(out))
		elseif loadstring(out) == nil then
			table.insert(problems, "COMPILE " .. r.Path)
		else
			table.insert(plan, { Inst = inst, Source = out, Path = r.Path, Before = r.Before })
		end
	end
end
if #problems > 0 then
	return "NOTHING CHANGED:\n" .. table.concat(problems, "\n")
end
if DRY_RUN then
	return "DRY RUN ok: would roll back " .. #plan .. " of " .. #R .. " (the rest are already back)"
end
-- 2) write them
local done = {}
for _, p in plan do
	SES:UpdateSourceAsync(p.Inst, function() return p.Source end)
	table.insert(done, string.format("%s %s", if sum(p.Inst.Source) == p.Before then "ok" else "CHECK", p.Path))
end
return "rolled back " .. #done .. " of " .. #R .. " (the rest were already back):\n" .. table.concat(done, "\n")

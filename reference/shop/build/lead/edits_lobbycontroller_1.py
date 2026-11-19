"""Lead edit 1 to LobbyController (Shop build, 2026-11-04). Applies the exact-string edits to the pulled copy and writes
code/LobbyController.lua + edits_lobbycontroller_1.json (the same edits, for multi_edit). Each old string must match once."""
import json
src = open("pull/LobbyController.lua", encoding="utf-8").read()
E = []
E.append((
"\t\tlobbyBinder:SetCurrency(data.Coins, nil) -- (Group 367) counts up while the lobby shows\n",
"\t\tlobbyBinder:SetCurrency(data.Coins, (data :: any).Gems) -- (Group 367) counts up while the lobby shows; (2026-11-04, Shop build) gems from the profile (nil = 0)\n"))
E.append((
"\tif screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then\n\t\tlobbyBinder:SetCurrency(data.Coins, nil)\n\telseif screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then\n",
"\tif screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then\n\t\tlobbyBinder:SetCurrency(data.Coins, (data :: any).Gems) -- (2026-11-04, Shop build) the profile's gems\n\telseif screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then\n"))
E.append((
"\t\t\t\tif shownScreen == screen then\n\t\t\t\t\tweaponsUi.Call(\"PlayIntro\")\n\t\t\t\tend\n\t\t\tend\n\t\t\telse nil,\n",
"\t\t\t\tif shownScreen == screen then\n\t\t\t\t\tweaponsUi.Call(\"PlayIntro\")\n\t\t\t\tend\n\t\t\tend\n"
"\t\t\t-- (2026-11-04, Shop build; reference/shop/build/CONTRACT.md §4.2) the Final Shop's M1 open lands as the open wipe's\n"
"\t\t\t-- hole opens (at once without a wipe); the Group 364 binder has no PlayIntro\n"
"\t\t\telseif screen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil and (shopBinder :: any).PlayIntro ~= nil\n"
"\t\t\tthen function()\n"
"\t\t\t\tlocal shop = shopBinder :: any\n"
"\t\t\t\tif shownScreen == screen and shop ~= nil then\n"
"\t\t\t\t\tlocal ok, problem = pcall(shop.PlayIntro, shop)\n"
"\t\t\t\t\tif not ok then\n"
"\t\t\t\t\t\tlog:Warn(\"ShopFinal:PlayIntro failed: %s\", tostring(problem))\n"
"\t\t\t\t\tend\n"
"\t\t\t\tend\n"
"\t\t\tend\n"
"\t\t\telse nil,\n"))
E.append((
"\t\t\tlocal ok, handled = pcall(weaponsBinder.HandleBack, weaponsBinder)\n\t\t\tif ok and handled == true then\n\t\t\t\treturn true\n\t\t\tend\n\t\tend\n\t\tdispatch({ Kind = \"Back\" })\n",
"\t\t\tlocal ok, handled = pcall(weaponsBinder.HandleBack, weaponsBinder)\n\t\t\tif ok and handled == true then\n\t\t\t\treturn true\n\t\t\tend\n\t\tend\n"
"\t\t-- (2026-11-04, Shop build) Esc / B / Backspace on the Final Shop: its HandleBack closes a Studio test prompt first, else\n"
"\t\t-- plays the close (M9) and goes Back when it ends (true = handled); the Group 364 binder has none\n"
"\t\tlocal shopFinal = shopBinder :: any\n"
"\t\tif shownScreen == Keys.UiScreens.WeaponShopScreen and shopFinal ~= nil and shopFinal.HandleBack ~= nil then\n"
"\t\t\tlocal ok, handled = pcall(shopFinal.HandleBack, shopFinal)\n"
"\t\t\tif ok and handled == true then\n"
"\t\t\t\treturn true\n"
"\t\t\tend\n"
"\t\tend\n"
"\t\tdispatch({ Kind = \"Back\" })\n"))
E.append((
"function LobbyController.soonRoute(screen: string): string\n\tif (screen == \"Shop\" or screen == \"Pass\") and LobbyController.minimalSoon() then\n",
"--[[\n"
"\t(2026-11-04, Shop build D1; reference/shop/build/CONTRACT.md) the SHOP tab opens the Final Shop while the live\n"
"\tWeaponShopScreen template is the Final design (gui attribute Version = \"ShopFinal\"); the Group 364 template (the\n"
"\trollback) brings the coming-soon route back. Module fields, not locals (194 / 200 top-level locals).\n"
"]]\n"
"function LobbyController.shopFinal(): boolean\n"
"\tlocal ok, final = pcall(function(): boolean\n"
"\t\tlocal gui = UiScreens:Get(Keys.UiScreens.WeaponShopScreen)\n"
"\t\treturn gui ~= nil and gui:GetAttribute(\"Version\") == \"ShopFinal\"\n"
"\tend)\n"
"\treturn ok and final == true\n"
"end\n"
"\n"
"function LobbyController.soonRoute(screen: string): string\n"
"\tif screen == \"Shop\" and LobbyController.shopFinal() then\n"
"\t\treturn screen\n"
"\tend\n"
"\tif (screen == \"Shop\" or screen == \"Pass\") and LobbyController.minimalSoon() then\n"))
E.append((
"\t\t-- (2026-10-29, Lobby Minimal D9) no badge on a Shop that is coming soon\n\t\tlobby:SetBadge(\"Shop\", if LobbyController.minimalSoon() then 0 else fresh)\n",
"\t\t-- (2026-10-29, Lobby Minimal D9) no badge on a Shop that is coming soon. (2026-11-04, Shop build D18) the Final Shop's\n"
"\t\t-- badge is ShopController's count of deals new since the last visit (LobbyController.WireShopBadge)\n"
"\t\tif LobbyController.shopFinal() then\n"
"\t\t\tfresh = tonumber((LobbyController :: any).ShopBadge) or 0\n"
"\t\telseif LobbyController.minimalSoon() then\n"
"\t\t\tfresh = 0\n"
"\t\tend\n"
"\t\tlobby:SetBadge(\"Shop\", fresh)\n"))
E.append((
"\t\tLobbyController.WireInventoryBadge() -- (2026-10-13, Inventory build)\n",
"\t\tLobbyController.WireInventoryBadge() -- (2026-10-13, Inventory build)\n\t\tLobbyController.WireShopBadge() -- (2026-11-04, Shop build D18)\n"))
E.append((
"\t\ttable.insert(connections, connection)\n\tend\n\tapply(nil)\nend\n\nreturn LobbyController\n",
"\t\ttable.insert(connections, connection)\n\tend\n\tapply(nil)\nend\n\n"
"-- (2026-11-04, Shop build D18; reference/shop/build/CONTRACT.md §4.6) the hotbar's SHOP badge on the Final Shop = deals new\n"
"-- since the last visit (ShopController.BadgeChanged / :GetBadge()); refreshLobbyEntry reads LobbyController.ShopBadge.\n"
"-- No ShopController (or the Group 364 template live): nothing changes.\n"
"function LobbyController.WireShopBadge()\n"
"\tlocal module = script.Parent:FindFirstChild(\"ShopController\")\n"
"\tif module == nil or not module:IsA(\"ModuleScript\") then\n"
"\t\treturn\n"
"\tend\n"
"\tlocal ok, shop = pcall(require, module)\n"
"\tif not ok or type(shop) ~= \"table\" then\n"
"\t\treturn\n"
"\tend\n"
"\tlocal function apply(count: number?)\n"
"\t\tlocal n = count\n"
"\t\tif n == nil and type((shop :: any).GetBadge) == \"function\" then\n"
"\t\t\tlocal okCount, value = pcall((shop :: any).GetBadge, shop)\n"
"\t\t\tn = if okCount then tonumber(value) else nil\n"
"\t\tend\n"
"\t\t(LobbyController :: any).ShopBadge = n or 0\n"
"\t\tlocal binder = lobbyBinder :: any\n"
"\t\tif binder ~= nil and type(binder.SetBadge) == \"function\" and LobbyController.shopFinal() then\n"
"\t\t\tpcall(binder.SetBadge, binder, \"Shop\", n or 0)\n"
"\t\tend\n"
"\tend\n"
"\tlocal changed = (shop :: any).BadgeChanged\n"
"\tif changed ~= nil then\n"
"\t\tlocal connected, connection = pcall(function()\n"
"\t\t\treturn changed:Connect(apply)\n"
"\t\tend)\n"
"\t\tif connected and connection ~= nil then\n"
"\t\t\ttable.insert(connections, connection)\n"
"\t\tend\n"
"\tend\n"
"\tapply(nil)\n"
"end\n"
"\n"
"return LobbyController\n"))
out = src
for i, (old, new) in enumerate(E):
    n = out.count(old)
    assert n == 1, f"edit {i+1}: old string matches {n} times"
    out = out.replace(old, new)
open("code/LobbyController.lua", "w", encoding="utf-8").write(out)
json.dump([{"old_string": o, "new_string": n} for o, n in E], open("edits_lobbycontroller_1.json", "w", encoding="utf-8"), ensure_ascii=False)
h = 0
for b in out.encode("utf-8"): h = (h * 31 + b) % 4294967296
print("edits ok:", len(E), "| new LobbyController", len(out.encode("utf-8")), h)

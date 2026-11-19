local out = {}
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal.ShopInk", 3274991487, 64020, {
	{ "\tself:_finishGems(true)\n\tlocal closeAt = now + within\n\tself._closeAt = closeAt\n\t-- (2026-11-12, audit client_ui_lobby#35) the close ends even when nobody steps the ink any more (the screen hid): what\n\t-- is left goes once the close time has passed (a Step that got there first cleared _closeAt)\n\ttask.delay(within + 0.05, function()\n\t\tif not self._destroyed and self._closeAt == closeAt then\n\t\t\tself:_purge()\n\t\tend\n\tend)\nend", "\tself:_finishGems(true)\n\tself._closeAt = now + within\nend" }
}, 2322415690, 63653))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal", 747218118, 111145, {
	{ "\tself._phase = \"Closed\"\n\tself:_bindPad(false)\n\tlocal done = self._closeDone", "\tself._phase = \"Closed\"\n\tself:_bindPad(false)\n\tself:_inkCall(\"Clear\") -- (2026-11-12, audit client_ui_lobby#35) nothing of the ink outlives the close\n\tlocal done = self._closeDone" }
}, 1323919180, 111249))
return table.concat(out, "\n")

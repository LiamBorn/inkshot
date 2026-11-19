local out = {}
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range", 1998141081, 53477, {
	{ "\t\tcurrentHud:Notice(\"BUYING...\")\n", "\t\t-- (2026-11-13, audit client_ui_lobby#39) BUYING... only for a buy that went out: the lobby drops a press inside\n\t\t-- its purchase spacing (or a failed send) back to Idle, and then the range says so instead\n\t\tlocal _, _, sent = readOwned()\n\t\tif sent ~= nil and sent.Phase == \"Idle\" then\n\t\t\tplayCue(\"UiError\")\n\t\t\tcurrentHud:Deny(\"Please wait a moment\")\n\t\t\treturn\n\t\tend\n\t\tcurrentHud:Notice(\"BUYING...\")\n" }
}, 1826865586, 53847))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions", 2104072318, 160743, {
	{ "\tself._shown = true\n\tself._phase = \"waiting\"\n", "\tself._shown = true\n\tself._shows = (self._shows or 0) + 1 -- (2026-11-13, audit client_ui_meta#37) which show a BACK close belongs to\n\tself._phase = \"waiting\"\n" },
	{ "\t\tself:_after(Missions.CloseDelay, function()\n\t\t\tif self._shown and self._phase ~= \"closing\" then\n", "\t\t-- (2026-11-13, audit client_ui_meta#37) only this show's close: a hide before it runs leaves the job behind\n\t\t-- (Step doesn't run hidden), and it must not close the next show\n\t\tlocal show = self._shows\n\t\tself:_after(Missions.CloseDelay, function()\n\t\t\tif self._shown and self._shows == show and self._phase ~= \"closing\" then\n" }
}, 2857012143, 161087))
return table.concat(out, "\n")

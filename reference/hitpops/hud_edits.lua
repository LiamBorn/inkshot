-- The HitPops hook-up in StarterPlayer...UIController.Hud: exact insertions (each anchor must match once).
-- Applied with execute_luau in Edit mode; revert by removing the inserted lines (see CHANGES.md).
return {
	{ "local DeathScreen = require(script.Parent.Widgets.DeathScreen)\n",
	  "local DeathScreen = require(script.Parent.Widgets.DeathScreen)\nlocal HitPops = require(script.Parent.Widgets.HitPops)\n" },
	{ "\twidgets.Crosshair = Crosshair.new(ctx)\n",
	  "\twidgets.Crosshair = Crosshair.new(ctx)\n\twidgets.HitPops = HitPops.new(ctx) -- \"+Np\" / Crit! / Kill! pops in the \"+N p\" style\n" },
	{ "\t\t\t\"Crosshair\",\n",
	  "\t\t\t\"Crosshair\",\n\t\t\t\"HitPops\",\n" },
	{ "\t\t\tself._widgets.Crosshair:OnHit(payload.Amount, payload.Blocked, payload.Killed, self._now)\n",
	  "\t\t\tself._widgets.Crosshair:OnHit(payload.Amount, payload.Blocked, payload.Killed, self._now)\n\t\t\tself._widgets.HitPops:OnHit(payload, self._now)\n" },
	{ "\t\tself._widgets.HealthFx:Clear()\n\t\tself._widgets.Crosshair:ClearArcs()\n",
	  "\t\tself._widgets.HealthFx:Clear()\n\t\tself._widgets.Crosshair:ClearArcs()\n\t\tself._widgets.HitPops:Clear()\n" },
	{ "\t\tcallouts:Clear()\n\t\tself:ShowCallout(\"TimesUp\")\n",
	  "\t\tcallouts:Clear()\n\t\twidgets.HitPops:Clear()\n\t\tself:ShowCallout(\"TimesUp\")\n" },
	{ "\telseif phase ~= nil and IDLE_PHASES[phase] then\n\t\twidgets.Judge:Hide()\n\t\twidgets.Results:Hide()\n",
	  "\telseif phase ~= nil and IDLE_PHASES[phase] then\n\t\twidgets.Judge:Hide()\n\t\twidgets.Results:Hide()\n\t\twidgets.HitPops:Clear()\n" },
	{ "\twidgets.AllyMarkers:Clear()\n\twidgets.Judge:Hide()\n",
	  "\twidgets.AllyMarkers:Clear()\n\twidgets.HitPops:Clear()\n\twidgets.Judge:Hide()\n" },
	{ "\t\tAllyMarkers = widgets.AllyMarkers:ActiveCount(),\n",
	  "\t\tAllyMarkers = widgets.AllyMarkers:ActiveCount(),\n\t\tHitPops = widgets.HitPops:Inspect(), -- \"+Np\" damage pops and the Crit! / Kill! words\n" },
}

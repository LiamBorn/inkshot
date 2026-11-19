# Skips re-read (2026-11-13, the lead after the final playtest): client_ui_meta#37's job part. BACK schedules its close
# Missions.CloseDelay (0.05 s) later; Step doesn't run while hidden, so a hide in between kept the job, and it closed the
# NEXT show at its first step. Shown now counts shows; BACK's close runs only in the show that scheduled it. The other
# scheduled moments are cosmetic (ink, sounds) or carry data (pill / tag text, the relink flag): left as they are.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions"
HUNKS = [
    (
        "\tself._shown = true\n\tself._phase = \"waiting\"\n",
        "\tself._shown = true\n"
        "\tself._shows = (self._shows or 0) + 1 -- (2026-11-13, audit client_ui_meta#37) which show a BACK close belongs to\n"
        "\tself._phase = \"waiting\"\n",
    ),
    (
        "\t\tself:_after(Missions.CloseDelay, function()\n"
        "\t\t\tif self._shown and self._phase ~= \"closing\" then\n",
        "\t\t-- (2026-11-13, audit client_ui_meta#37) only this show's close: a hide before it runs leaves the job behind\n"
        "\t\t-- (Step doesn't run hidden), and it must not close the next show\n"
        "\t\tlocal show = self._shows\n"
        "\t\tself:_after(Missions.CloseDelay, function()\n"
        "\t\t\tif self._shown and self._shows == show and self._phase ~= \"closing\" then\n",
    ),
]

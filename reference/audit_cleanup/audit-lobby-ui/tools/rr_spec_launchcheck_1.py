# Remove Ranked (round 4): Audit/Lobby/LaunchCheck covers RankedConfig.Enabled = false: the storage rule passes, a ranked
# playlist still queueable (Studio-only too) is an error, closed ones are fine; Enabled nil keeps today's rule (the old case).
PATH = "ServerStorage.Tests.Audit.Lobby.LaunchCheck.spec"
HUNKS = [
    (
        "\t\tt.it(\"refuses outside Studio, and Report() lists it all\", function()\n",
        "\t\t-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false\n"
        "\t\tt.it(\"ranked removed (Enabled = false): no storage error; a ranked playlist still queueable is one\", function()\n"
        "\t\t\tlocal f = fakes(true)\n"
        "\t\t\tf.Opts.RankedConfig = { Enabled = false, Storage = { UseDataStores = false } }\n"
        "\t\t\tf.Opts.QueueConfig.Playlists.Ranked4v4.Queueable = false\n"
        "\t\t\tf.Opts.QueueConfig.Playlists.DevRanked.Queueable = false\n"
        "\t\t\tlocal r = LaunchCheck.Run(f.Opts)\n"
        "\t\t\tt.expect(r.Ok).toBe(true)\n"
        "\t\t\tt.expect(has(r.Errors, \"UseDataStores\")).toBe(false)\n"
        "\t\t\tf.Opts.QueueConfig.Playlists.Ranked4v4.Queueable = true\n"
        "\t\t\tf.Opts.QueueConfig.Playlists.DevRanked.Queueable = nil -- not closed: still queueable\n"
        "\t\t\tr = LaunchCheck.Run(f.Opts)\n"
        "\t\t\tt.expect(r.Ok).toBe(false)\n"
        "\t\t\tt.expect(has(r.Errors, \"RankedConfig.Enabled is false but ranked playlist Ranked4v4 is still queueable\")).toBe(true)\n"
        "\t\t\tt.expect(has(r.Errors, \"ranked playlist DevRanked is still queueable\")).toBe(true) -- Studio-only ones too\n"
        "\t\t\tt.expect(has(r.Errors, \"UseDataStores\")).toBe(false) -- the storage rule passes while ranked is removed\n"
        "\t\t\tt.expect(has(r.Errors, \"Quick\")).toBe(false) -- not ranked\n"
        "\t\t\tf.Root:Destroy()\n"
        "\t\tend)\n"
        "\n"
        "\t\tt.it(\"refuses outside Studio, and Report() lists it all\", function()\n",
    ),
]

# Round 4 (2026-11-13), item 1: audit-server's new party refusal TargetLoading (an invite to a player whose profile is
# still loading) gets a line through the existing party notice path (PartyModel.refusal -> the toast's News), in the
# table's own words; before it fell back to "Couldn't invite %s".
PATH = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyModel'
HUNKS = [
    ('\tTargetFriendsOnly = "%s only takes party invites from friends",\n})',
     '\tTargetFriendsOnly = "%s only takes party invites from friends",\n'
     '\t-- (2026-11-13, round 4) audit-server: an invite to a player whose profile is still loading (PartyCore, L6)\n'
     '\tTargetLoading = "%s is still loading in: invite again in a moment",\n})'),
]

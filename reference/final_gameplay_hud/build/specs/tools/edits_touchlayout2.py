import json
edits = [
    {
        "old_string": "-- is stepped on Touch over a round's data, and its own parts (clock, Points splats, top 10, tag counter, M MAP plate,\n"
        "-- announcement plate, coin feed, currency pill) count as touch draws them (D29); the kill feed rides to its\n"
        "-- TouchPosition (top right) as before.\n",
        "new_string": "-- is stepped on Touch over a round's data, and its own parts (clock, Points splats, top 10, tag counter, announcement\n"
        "-- plate, coin feed, currency pill) count as touch draws them (D29); the kill feed rides to its TouchPosition (top right)\n"
        "-- as before.\n",
    },
    {
        "old_string": "-- Touch step: the clock + mode, the Points splats, the top 10, the tag counter, the M MAP plate, the announcement plate /\n"
        "-- ability banner, the coin feed and the currency pill\n"
        "local FINAL_PARTS = { \"Timer\", \"PointsL\", \"PointsR\", \"Top10\", \"TagCounter\", \"MapPlate\", \"Announce\", \"CoinFeed\", \"Currency\" }\n",
        "new_string": "-- Touch step: the clock + mode, the Points splats, the top 10, the tag counter, the announcement plate / ability banner,\n"
        "-- the coin feed and the currency pill (the M MAP plate is part of the map card: Minimap.Pill)\n"
        "local FINAL_PARTS = { \"Timer\", \"PointsL\", \"PointsR\", \"Top10\", \"TagCounter\", \"Announce\", \"CoinFeed\", \"Currency\" }\n",
    },
]
json.dump(edits, open("tools/edits_touchlayout2.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)

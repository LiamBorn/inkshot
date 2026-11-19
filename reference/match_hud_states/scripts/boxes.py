# HUD boxes to paint out, in SOURCE frame coords (2000x1301 video frame; game view y 137..1189)
COMMON = {
    'roblox_topbar': (12, 148, 175, 198),
    'tutorial': (62, 168, 475, 362),
    'session_id': (0, 1162, 330, 1189),
    'commit_lines': (1495, 1138, 2000, 1189),
}
HUD_MATCH = {
    'match_bar': (648, 168, 1352, 342),
    'level': (1672, 140, 2000, 196),
    'quick_utility': (1792, 936, 1945, 990),
    'ammo': (1402, 1010, 1572, 1104),
    'slots': (1572, 978, 1948, 1152),
}
REF1 = {**COMMON, **HUD_MATCH, **{
    'health': (52, 1002, 432, 1132),
    'dmg108': (790, 578, 852, 618),
    'hitmarker': (955, 615, 1045, 705),
}}
REF2 = {**COMMON, **HUD_MATCH, **{
    'level': (1672, 140, 2000, 248),       # incl. kill feed row
    'round_won': (870, 435, 1130, 600),
    'crosshair': (950, 615, 1060, 735),
    'dmg180': (765, 578, 830, 610),
    'elim': (720, 932, 1290, 1012),
    'streak_glow_lower_right': (1440, 870, 1860, 960),  # streak glow above the slots
}}
REF3 = {**COMMON, **{
    'quest': (25, 455, 395, 600),
    'toast': (1580, 145, 1995, 348),
}}

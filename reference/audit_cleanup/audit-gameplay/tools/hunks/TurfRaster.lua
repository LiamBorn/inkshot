-- client_gameplay#2 / #3 (High): the header said EditableImage is not accessible in this place; the audit's playtests
-- logged the EditableImage path on both maps. RAW hunk (<T> = a tab): this comment block indents with a tab + spaces.
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.TurfRaster", 4268616066, {
{ [==[<T>  * "Runs": when EditableImage is not accessible (the experience's Security setting, e.g. this
<T>    place), each view is a pooled set of Frames, one per horizontal run of equal colour on a
<T>    coarse sampling grid (2-3 studs); only changed runs are touched.]==], [==[<T>  * "Runs": when EditableImage is not accessible (the experience's Security setting), each view
<T>    is a pooled set of Frames, one per horizontal run of equal colour on a coarse sampling grid
<T>    (2-3 studs); only changed runs are touched. (audit 2026-11-12) This place's playtests log the
<T>    "EditableImage" mode on both maps (MapController's mode line at each match start), so Runs is
<T>    the fallback only; a phone has not been checked.]==] },
}

-- shared#46 (Low): the Form type ("Kid" | "Squid") was declared in four places; Characters/RigContract owns it
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController", 149067462, {
{ [==[export type Form = "Kid" | "Squid"
export type CameraProfile = "Kid" | "Squid" | "Submerged"]==], [==[export type Form = SquidForm.Form -- (audit 2026-11-12, shared#46) one owner: Characters/RigContract
export type CameraProfile = "Kid" | "Squid" | "Submerged"]==] },
}

// heads.js — stand-in voter headshots for the mock-up (the game uses each voter's Roblox AvatarHeadShot thumbnail).
// Blocky cartoon heads drawn on a canvas from a seed, so every recording draws the same faces. "you" uses the avatar
// picture the Figma frame itself holds (image 8, art/av_figma.png).
import { rng } from "./kit.js";

const SKIN = ["#f5cd30", "#f2c8a0", "#e0a87a", "#a86b45", "#7a4a2e", "#ffe0b8", "#d9a066"];
const BACK = ["#3b6fd8", "#6a3ad8", "#1aa38a", "#d83a7a", "#e07a1a", "#2a8fd0", "#8a2ad0", "#3aa83a", "#c83a3a", "#264a8a"];
const HAIR = ["#2a1a12", "#5a3a1a", "#e8c040", "#c83a1a", "#1a1a1a", "#7a7a8a", "#f0f0f0", "#3a2a8a"];
const HAT = ["#e83a3a", "#3a8ae8", "#2ad07a", "#f0c020", "#a03ae8", "#1a1a2a", "#ff7ad0"];
const cache = new Map();

export function head(seed) {
  if (cache.has(seed)) return cache.get(seed);
  const n = rng(seed * 7919 + 17);
  const c = document.createElement("canvas"); c.width = 150; c.height = 150;
  const g = c.getContext("2d");
  g.fillStyle = BACK[Math.floor(n() * BACK.length)]; g.fillRect(0, 0, 150, 150);
  const grad = g.createLinearGradient(0, 0, 0, 150); grad.addColorStop(0, "rgba(255,255,255,0.18)"); grad.addColorStop(1, "rgba(0,0,0,0.25)");
  g.fillStyle = grad; g.fillRect(0, 0, 150, 150);
  const skin = SKIN[Math.floor(n() * SKIN.length)];
  // shoulders / torso
  g.fillStyle = HAT[Math.floor(n() * HAT.length)];
  rr(g, 22, 118, 106, 60, 18); g.fill();
  // head: a rounded block
  g.fillStyle = skin; rr(g, 36, 34, 78, 76, 20); g.fill();
  g.fillStyle = "rgba(0,0,0,0.10)"; rr(g, 36, 92, 78, 18, 10); g.fill();
  // eyes + smile (the classic face, some variety)
  g.fillStyle = "#1a1a1a";
  const ey = 66 + n() * 4, ew = 6 + n() * 2;
  g.beginPath(); g.ellipse(62, ey, ew * 0.55, ew, 0, 0, Math.PI * 2); g.fill();
  g.beginPath(); g.ellipse(88, ey, ew * 0.55, ew, 0, 0, Math.PI * 2); g.fill();
  g.lineWidth = 4; g.strokeStyle = "#1a1a1a"; g.lineCap = "round";
  g.beginPath(); const sm = n(); if (sm < 0.7) g.arc(75, 80, 13, 0.18 * Math.PI, 0.82 * Math.PI); else { g.moveTo(66, 90); g.lineTo(84, 88); } g.stroke();
  // hair or hat
  const kind = n();
  if (kind < 0.35) { // cap
    g.fillStyle = HAT[Math.floor(n() * HAT.length)]; rr(g, 32, 22, 86, 28, 12); g.fill(); rr(g, 70, 40, 60, 10, 5); g.fill();
  } else if (kind < 0.7) { // hair tuft
    g.fillStyle = HAIR[Math.floor(n() * HAIR.length)];
    g.beginPath(); g.moveTo(32, 54); g.quadraticCurveTo(40, 14, 76, 20); g.quadraticCurveTo(112, 16, 120, 54); g.quadraticCurveTo(104, 38, 92, 44);
    g.quadraticCurveTo(80, 30, 66, 42); g.quadraticCurveTo(50, 34, 32, 54); g.fill();
  } else if (kind < 0.85) { // beanie
    g.fillStyle = HAT[Math.floor(n() * HAT.length)]; g.beginPath(); g.ellipse(75, 40, 44, 26, 0, Math.PI, 0); g.fill(); rr(g, 30, 36, 90, 12, 6); g.fill();
    g.fillStyle = "#fff"; g.beginPath(); g.arc(75, 12, 7, 0, Math.PI * 2); g.fill();
  } // else bald classic
  const url = c.toDataURL("image/png"); cache.set(seed, url); return url;
}
function rr(g, x, y, w, h, r) { g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath(); }

"""
Renders a sound storyboard video: scenes of footage / stills with the generated sounds on the soundtrack and a pill
naming every sound as it plays.

  python3 tools/storyboard.py specs/<name>.json        (plain python3: numpy + Pillow)

Spec:
{
  "name": "guns", "title": "Guns", "badge": "1 · GUNS", "fps": 30, "size": [1280, 720],
  "scenes": [{
    "dur": 4.0, "title": "Ink AK", "sub": "full auto · 10 rounds a second",
    "bg": {"video": "../x/y.mp4", "from": 2.0, "speed": 1.0}            footage (path relative to the spec)
        | {"image": "../x/y.png", "zoom": [1.0, 1.06], "focus": [0.5, 0.5]}   still with a slow push-in
        | {"color": "#14161c"},
    "dim": 0.15,                                                        darken the background a little
    "events": [
      {"t": 0.3, "cue": "ShootShooter", "every": 0.1, "count": 12, "vol": 0.8, "pitch": 1.0, "label": "..."},
      {"t": 2.0, "cue": "SwimLoop", "len": 2.5, "vol": 0.6},             a loop held for len seconds
      {"t": 1.0, "ring": [0.62, 0.55], "color": "#ff4fd8"},             a visual pulse (no sound)
      {"t": 1.0, "text": "Hold right mouse", "pos": [0.5, 0.2]}          an on-screen note for 1.6 s
    ]
  }]
}
Sounds come from sounds/final/<cue>__t<k>.wav using picks.json ("use" takes, round-robin across repeats).
Output: videos/<name>.mp4 and videos/<name>_poster.jpg.
"""

import json
import math
import os
import shutil
import subprocess
import sys
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = os.path.join(HERE, "tools")
FINAL = os.path.join(HERE, "sounds", "final")
SR = 44100
FONT = os.path.join(TOOLS, "fonts", "FredokaOne-Regular.ttf")
STATUS_COLORS = {"Replace": (90, 200, 255), "New": (170, 255, 60), "Wire": (255, 214, 60), "Keep": (190, 190, 200)}
STATUS_WORD = {"Replace": "NEW SOUND", "New": "NEW CUE", "Wire": "WIRED UP", "Keep": "KEPT"}

catalog = {e["id"]: e for e in json.load(open(os.path.join(HERE, "catalog.json")))["entries"]}
picks = json.load(open(os.path.join(HERE, "picks.json")))
_wav_cache = {}
_rr = {}


def font(size):
    return ImageFont.truetype(FONT, size)


def load_wav(cue, take):
    key = (cue, take)
    if key not in _wav_cache:
        with wave.open(os.path.join(FINAL, f"{cue}__t{take}.wav")) as w:
            _wav_cache[key] = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768
    return _wav_cache[key]


def next_take(cue):
    use = picks[cue]["use"]
    i = _rr.get(cue, 0)
    _rr[cue] = i + 1
    return use[i % len(use)]


def repitch(x, pitch):
    if abs(pitch - 1) < 1e-3:
        return x
    n = int(len(x) / pitch)
    return np.interp(np.arange(n) * pitch, np.arange(len(x)), x)


def place(mix, x, at, vol):
    i = int(at * SR)
    if i >= len(mix):
        return
    seg = x[: len(mix) - i] * vol
    mix[i: i + len(seg)] += seg


def hold_loop(cue, length, pitch):
    out = np.zeros(int(length * SR))
    pos, xf = 0, int(0.03 * SR)
    while pos < len(out):
        x = repitch(load_wav(cue, next_take(cue)), pitch)
        seg = x[: len(out) - pos].copy()
        if pos > 0 and len(seg) > xf:
            seg[:xf] *= np.linspace(0, 1, xf)
            out[pos - xf: pos] *= np.linspace(1, 0, xf)
            pos -= xf
            seg = x[: len(out) - pos].copy()
            seg[:xf] *= np.linspace(0, 1, xf)
        out[pos: pos + len(seg)] += seg
        pos += len(seg)
    fi, fo = int(0.06 * SR), int(0.18 * SR)
    out[:fi] *= np.linspace(0, 1, fi)
    out[-fo:] *= np.linspace(1, 0, fo)
    return out


def ease_out(u):
    return 1 - (1 - u) ** 3


def back_out(u):
    c = 1.7
    return 1 + (c + 1) * (u - 1) ** 3 + c * (u - 1) ** 2


def rounded(draw, box, r, fill):
    draw.rounded_rectangle(box, radius=r, fill=fill)


class Renderer:
    def __init__(self, spec, spec_dir):
        self.spec = spec
        self.dir = spec_dir
        self.W, self.H = spec.get("size", [1280, 720])
        self.fps = spec.get("fps", 30)
        self.work = os.path.join(HERE, "frames", spec["name"])
        shutil.rmtree(self.work, ignore_errors=True)
        os.makedirs(os.path.join(self.work, "out"))
        self.f_title = font(34)
        self.f_sub = font(20)
        self.f_badge = font(18)
        self.f_pill = font(22)
        self.f_pill_sub = font(15)
        self.f_note = font(30)
        self.f_tag = font(12)

    def path(self, p):
        return os.path.normpath(os.path.join(self.dir, p))

    # ------------------------------------------------------------------ backgrounds
    def scene_frames(self, si, scene):
        bg = scene.get("bg", {"color": "#14161c"})
        n = int(round(scene["dur"] * self.fps))
        if "video" in bg:
            d = os.path.join(self.work, f"bg{si}")
            speed = bg.get("speed", 1.0)
            start = bg.get("from", 0.0)
            subprocess.run([os.path.join(TOOLS, "vframes"), self.path(bg["video"]), d, str(self.fps / speed),
                            str(start), str(start + scene["dur"] * speed), str(self.W), str(self.H)],
                           check=True, capture_output=True)
            files = sorted(os.listdir(d))
            if not files:
                raise SystemExit(f"no frames from {bg['video']}")
            return lambda i: Image.open(os.path.join(d, files[min(i, len(files) - 1)])).convert("RGB")
        if "image" in bg:
            img = Image.open(self.path(bg["image"])).convert("RGB")
            z0, z1 = bg.get("zoom", [1.0, 1.05])
            fx, fy = bg.get("focus", [0.5, 0.5])
            s = max(self.W / img.width, self.H / img.height)
            base = img.resize((math.ceil(img.width * s), math.ceil(img.height * s)), Image.LANCZOS)

            def frame(i):
                u = i / max(1, n - 1)
                z = z0 + (z1 - z0) * u
                cw, ch = self.W / z, self.H / z
                cx = fx * base.width
                cy = fy * base.height
                x0 = min(max(0, cx - cw / 2), base.width - cw)
                y0 = min(max(0, cy - ch / 2), base.height - ch)
                return base.resize((self.W, self.H), Image.BICUBIC, box=(x0, y0, x0 + cw, y0 + ch))
            return frame
        color = bg.get("color", "#14161c")
        img = Image.new("RGB", (self.W, self.H), color)
        grad = Image.linear_gradient("L").resize((self.W, self.H)).point(lambda v: v // 5)
        img = Image.composite(Image.new("RGB", (self.W, self.H), (0, 0, 0)), img, grad)
        return lambda i: img

    # ------------------------------------------------------------------ overlay
    def pill(self, layer, x, y, ev, age, stack_alpha):
        cue = ev.get("cue")
        entry = catalog.get(cue, {})
        status = entry.get("status", "Replace")
        color = STATUS_COLORS.get(status, (255, 255, 255))
        title = ev.get("label") or cue
        if ev.get("count", 1) > 1:
            title += f"  ×{ev['count']}"
        sub = ev.get("sub") or entry.get("moment", "")
        if len(sub) > 70:
            sub = sub[:67] + "..."
        appear = min(1.0, age / 0.16)
        scale = back_out(appear) if appear < 1 else 1.0
        alpha = stack_alpha * min(1.0, age / 0.08)
        d = ImageDraw.Draw(layer)
        tw = d.textlength(title, font=self.f_pill)
        sw = d.textlength(sub, font=self.f_pill_sub)
        tag = STATUS_WORD.get(status, "")
        gw = d.textlength(tag, font=self.f_tag) + 14
        w = int(max(tw + gw + 70, sw + 58))
        h = 62
        pill = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        pd = ImageDraw.Draw(pill)
        rounded(pd, (0, 0, w - 1, h - 1), 18, (12, 14, 20, 215))
        rounded(pd, (0, 0, 8, h - 1), 4, color + (255,))
        # speaker bars, bouncing while the sound is fresh
        for k in range(3):
            amp = 0.35 + 0.65 * abs(math.sin(age * 14 + k * 1.3)) if age < 1.0 else 0.35
            bh = int(6 + 16 * amp)
            pd.rounded_rectangle((20 + k * 7, 22 - bh // 2 + 2, 24 + k * 7, 22 + bh // 2 + 2), 2,
                                 fill=color + (255,))
        pd.text((48, 7), title, font=self.f_pill, fill=(255, 255, 255, 255))
        gx = 48 + tw + 10
        rounded(pd, (gx, 12, gx + gw, 30), 9, color + (60,))
        pd.text((gx + 7, 14), tag, font=self.f_tag, fill=color + (255,))
        pd.text((48, 37), sub, font=self.f_pill_sub, fill=(200, 205, 215, 255))
        if scale != 1.0:
            pill = pill.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.BICUBIC)
        if alpha < 1:
            a = pill.getchannel("A").point(lambda v: int(v * alpha))
            pill.putalpha(a)
        layer.alpha_composite(pill, (int(x), int(y + (h - pill.height) / 2)))
        return h

    def overlay(self, frame, scene, si, t, scene_t0, total, global_t):
        layer = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        # header
        badge = self.spec.get("badge", "")
        bw = d.textlength(badge, font=self.f_badge) + 24
        rounded(d, (24, 22, 24 + bw, 52), 15, (255, 255, 255, 235))
        d.text((36, 26), badge, font=self.f_badge, fill=(18, 20, 28, 255))
        title = scene.get("title", "")
        sub = scene.get("sub", "")
        intro = min(1.0, t / 0.35)
        ty = 64 - (1 - ease_out(intro)) * 20
        tw = max(d.textlength(title, font=self.f_title), d.textlength(sub, font=self.f_sub)) + 36
        rounded(d, (24, ty, 24 + tw, ty + (78 if sub else 52)), 16, (12, 14, 20, int(200 * intro)))
        d.text((40, ty + 6), title, font=self.f_title, fill=(255, 255, 255, int(255 * intro)))
        if sub:
            d.text((41, ty + 46), sub, font=self.f_sub, fill=(190, 200, 215, int(255 * intro)))
        # rings
        for ev in scene["events"]:
            if "ring" in ev and 0 <= t - ev["t"] < 0.6:
                u = (t - ev["t"]) / 0.6
                cx, cy = ev["ring"][0] * self.W, ev["ring"][1] * self.H
                r = 18 + 90 * ease_out(u)
                col = tuple(int(ev.get("color", "#ffffff")[i:i + 2], 16) for i in (1, 3, 5))
                d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=col + (int(255 * (1 - u)),), width=6)
        # notes
        for ev in scene["events"]:
            if "text" in ev and 0 <= t - ev["t"] < ev.get("hold", 1.6):
                age = t - ev["t"]
                a = min(1.0, age / 0.15) * min(1.0, (ev.get("hold", 1.6) - age) / 0.25)
                x, y = ev.get("pos", [0.5, 0.18])
                txt = ev["text"]
                w = d.textlength(txt, font=self.f_note) + 40
                cx, cy = x * self.W, y * self.H
                rounded(d, (cx - w / 2, cy - 26, cx + w / 2, cy + 26), 24, (255, 255, 255, int(230 * a)))
                d.text((cx - w / 2 + 20, cy - 20), txt, font=self.f_note, fill=(18, 20, 28, int(255 * a)))
        # sound pills, newest at the bottom
        live = []
        for ev in scene["events"]:
            if "cue" in ev and ev.get("pill", True):
                age = t - ev["t"]
                hold = ev.get("hold", max(1.8, ev.get("len", 0) + 0.6, (ev.get("count", 1) - 1) * ev.get("every", 0) + 1.2))
                if 0 <= age < hold + 0.3:
                    live.append((ev, age, 1.0 if age < hold else 1 - (age - hold) / 0.3))
        live = live[-5:]
        y = self.H - 92
        for ev, age, alpha in reversed(live):
            self.pill(layer, 24, y, ev, age, alpha)
            y -= 70
        # timeline
        bar_y = self.H - 14
        d.rectangle((0, bar_y, self.W, self.H), fill=(0, 0, 0, 140))
        d.rectangle((0, bar_y, int(self.W * global_t / total), self.H), fill=(255, 255, 255, 200))
        out = frame.convert("RGBA")
        dim = scene.get("dim", 0.12)
        if dim:
            out = Image.alpha_composite(out, Image.new("RGBA", (self.W, self.H), (0, 0, 0, int(255 * dim))))
        return Image.alpha_composite(out, layer).convert("RGB")

    # ------------------------------------------------------------------ audio
    def mix(self, total):
        mix = np.zeros(int((total + 0.5) * SR))
        t0 = 0.0
        for scene in self.spec["scenes"]:
            for ev in scene["events"]:
                cue = ev.get("cue")
                if not cue:
                    continue
                if cue not in picks or not picks[cue]["use"]:
                    print("  no sound for", cue)
                    continue
                vol = ev.get("vol", 0.8)
                pitch = ev.get("pitch", 1.0)
                if "len" in ev:
                    place(mix, hold_loop(cue, ev["len"], pitch), t0 + ev["t"], vol)
                    continue
                for k in range(ev.get("count", 1)):
                    jitter = ev.get("jitter", 0.0)
                    p = pitch * (1 + (np.random.uniform(-jitter, jitter) if jitter else 0))
                    x = repitch(load_wav(cue, next_take(cue)), p)
                    place(mix, x, t0 + ev["t"] + k * ev.get("every", 0), vol)
            t0 += scene["dur"]
        peak = np.max(np.abs(mix)) or 1
        mix = np.tanh(mix / peak * 1.4) / np.tanh(1.4) * 0.92
        wav = os.path.join(self.work, "mix.wav")
        y = np.clip(np.round(mix * 32767), -32768, 32767).astype(np.int16)
        with wave.open(wav, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(y.tobytes())
        m4a = os.path.join(self.work, "mix.m4a")
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "160000", wav, m4a], check=True)
        return m4a

    def render(self):
        np.random.seed(7)
        scenes = self.spec["scenes"]
        total = sum(s["dur"] for s in scenes)
        out_dir = os.path.join(self.work, "out")
        idx = 0
        t0 = 0.0
        poster = None
        for si, scene in enumerate(scenes):
            get = self.scene_frames(si, scene)
            n = int(round(scene["dur"] * self.fps))
            for i in range(n):
                t = i / self.fps
                img = self.overlay(get(i), scene, si, t, t0, total, t0 + t)
                img.save(os.path.join(out_dir, f"o{idx:06d}.jpg"), quality=88)
                if poster is None and si == self.spec.get("posterScene", 0) and t >= self.spec.get("posterAt", 1.2):
                    poster = img
                idx += 1
            t0 += scene["dur"]
        audio = self.mix(total)
        silent = os.path.join(self.work, "silent.mp4")
        subprocess.run([os.path.join(TOOLS, "mp4"), out_dir, silent, str(self.fps), str(self.W), str(self.H),
                        "5000000"], check=True, capture_output=True)
        os.makedirs(os.path.join(HERE, "videos"), exist_ok=True)
        final = os.path.join(HERE, "videos", self.spec["name"] + ".mp4")
        subprocess.run([os.path.join(TOOLS, "mux"), silent, audio, final], check=True)
        (poster or img).save(os.path.join(HERE, "videos", self.spec["name"] + "_poster.jpg"), quality=86)
        print(f"{self.spec['name']}: {idx} frames, {total:.1f} s -> {final}")


def main():
    path = os.path.abspath(sys.argv[1])
    spec = json.load(open(path))
    Renderer(spec, os.path.dirname(path)).render()


if __name__ == "__main__":
    main()

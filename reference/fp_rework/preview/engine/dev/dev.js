import * as E from "../engine.js";
const K = E.keys;
// mantle onto the left platform (x -72..-48, top 6), then slide + slide-jump back
E.scene("mantle", 4, {
  spawn: { pos: [-28, 0, 0], yaw: -90 },
  track: (t) => ({ move: [0, t > 0.2 && t < 2.2 ? 1 : 0], look: [-90, K(t, [[0, -5], [1.2, -8], [2, -4]])], gun: "InkAK", jump: E.press(t, 0.75) }),
});
E.scene("slide", 4, {
  spawn: { pos: [-20, 0, 60], yaw: 180 },
  track: (t) => ({ move: [0, 1], look: [180 + K(t, [[0, 0], [4, 10]]), -4], gun: "InkAK", slide: E.press(t, 1.2), jump: E.press(t, 1.75) }),
});
E.scene("third", 3, {
  spawn: { pos: [-20, 0, 60], yaw: 180 },
  track: (t) => ({ move: [t > 1.5 ? 0.8 : 0, 1], look: [180 + K(t, [[0, 0], [3, 30]]), -6], gun: "InkAK", view: t < 1 ? "Third" : t < 2 ? "First" : "Third" }),
});

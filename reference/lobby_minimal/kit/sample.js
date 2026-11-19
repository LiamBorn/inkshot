// Style guide demo: every token, type size, component and motion (K1-K10) of InkShot Minimal in one clip.
(() => {
  const { h, box } = K;
  K.demo("style_guide", 16, (S) => {
    const lobby = UI.lobby(S.stage); lobby.set(1);
    const root = h("div", "abs", S.stage); box(root, 0, 0, 1920, 1080);
    const head = h("div", "abs", root); box(head, 64, 40, 1200);
    head.innerHTML = `<div class="lm-label accent">InkShot Minimal · temp lobby style</div><div class="lm-title" style="margin-top:8px">One quiet look for every lobby frame</div>`;
    const cur = UI.currency(h("div", "abs", root), { coins: 133711, gems: 0 }); box(cur.el.parentNode, 1490, 52);
    const groups = [UI.reveal(head)];

    // column 1: colours
    const c1 = h("div", "abs", root); box(c1, 64, 190, 520, 820);
    h("div", "lm-label", c1, "Colours");
    const sw = [["--s1", "Surface 1", "#15161C"], ["--s2", "Surface 2", "#1D1F27"], ["--s3", "Selected", "#272A35"], ["--t1", "Text", "#F2F3F5"],
      ["--t2", "Text 2", "#A3A8B5"], ["--t3", "Hint", "#6B7080"], ["--accent", "Accent", "#C5F23A"], ["--coin", "Coin", "#FFC83D"], ["--gem", "Gem", "#59C8FF"], ["--danger", "Error", "#FF5A5F"]];
    const grid = h("div", "", c1); grid.style.cssText = "margin-top:14px;display:grid;grid-template-columns:repeat(2,250px);gap:10px 16px;";
    sw.forEach(([v, n, hx]) => h("div", "", grid, `<span style="width:40px;height:40px;border-radius:8px;background:var(${v});border:1px solid rgba(255,255,255,.12)"></span><span><div style="font-weight:700;font-size:16px">${n}</div><div class="lm-small" style="font-size:13px">${hx}</div></span>`).style.cssText = "display:flex;align-items:center;gap:12px;");
    const rl = h("div", "lm-label", c1, "Rarity: an edge, a dot or a label, never a fill"); rl.style.marginTop = "30px";
    const rr = h("div", "", c1); rr.style.cssText = "margin-top:14px;display:flex;flex-wrap:wrap;gap:8px;width:520px;";
    Object.keys(UI.RARITY).forEach((r) => UI.rarityChip(rr, r));
    groups.push(UI.reveal(c1));

    // column 2: type
    const c2 = h("div", "abs", root); box(c2, 640, 190, 540, 820);
    h("div", "lm-label", c2, "Type · Builder Sans (built into Roblox)");
    const ty = h("div", "", c2); ty.style.cssText = "margin-top:16px;display:flex;flex-direction:column;gap:16px;";
    [["lm-title", "Title 40", "Loadout"], ["lm-h2", "H2 28", "Ink AK"], ["lm-h3", "H3 22", "Street Paint Crate"], ["lm-body", "Body 18", "Splat 25 opponents to finish this quest."],
      ["lm-small", "Small 15", "Fire rate · Range · Ink use"], ["lm-label", "Label 13", "Legendary · Owned"]].forEach(([c, n, txt]) =>
      h("div", "", ty, `<div class="lm-small" style="font-size:13px;color:#6B7080">${n}</div><div class="${c}">${txt}</div>`));
    groups.push(UI.reveal(c2));

    // column 3: components
    const c3 = h("div", "abs", root); box(c3, 1240, 190, 616, 820);
    h("div", "lm-label", c3, "Buttons");
    const br = h("div", "", c3); br.style.cssText = "margin-top:14px;display:flex;gap:12px;align-items:center;";
    const bBuy = UI.button(br, { label: "Buy", kind: "primary", icon: null });
    bBuy.el.insertBefore(h("span", "", null, UI.coinImg(22)), bBuy.el.firstChild);
    bBuy.label(null); bBuy.el.insertAdjacentHTML("afterbegin", `${UI.coinImg(22)}<span class="lm-num">1,500</span>`);
    const bPrev = UI.button(br, { label: "Preview", kind: "secondary", icon: "eye" });
    const bGhost = UI.button(br, { label: "Cancel", kind: "ghost" });
    const bDis = UI.button(br, { label: "Locked", kind: "disabled", icon: "lock" });
    const tl = h("div", "lm-label", c3, "Tabs"); tl.style.marginTop = "28px";
    const tabs = UI.tabs(h("div", "", c3), ["Primary", "Secondary", "Utility", "Special"]);
    const cl = h("div", "lm-label", c3, "Cards"); cl.style.marginTop = "28px";
    const cw = h("div", "", c3); cw.style.cssText = "position:relative;margin-top:14px;height:150px;";
    const cards = [["Ink AK", "Common"], ["Burst Rifle", "Rare"], ["Ink Sniper", "Legendary"]].map(([n, r], i) => {
      const c = UI.card(cw, { x: i * 204, y: 0, w: 188, h: 150, rarity: r });
      c.el.insertAdjacentHTML("beforeend", `<div style="position:absolute;left:16px;top:18px" class="lm-label" ><span style="color:${UI.RARITY[r]}">${r}</span></div><div class="lm-h3" style="position:absolute;left:16px;top:44px">${n}</div><div style="position:absolute;left:16px;bottom:16px;color:#A3A8B5">${i === 2 ? UI.icon("lock", 18) : UI.icon("check", 18, "#C5F23A")}</div>`);
      return c;
    });
    const kl = h("div", "lm-label", c3, "Key hints follow the input"); kl.style.marginTop = "28px";
    const hints = UI.hints(h("div", "", c3), [["Backspace", "Back"], [["Q", "E"], "Tabs"], ["Enter", "Select"]]);
    hints.el.style.marginTop = "14px";
    const ml = h("div", "lm-label", c3, "Motion"); ml.style.marginTop = "28px";
    const mt = h("div", "lm-small", c3, "Every motion is 80–250 ms. Nothing moves unless the player did something."); mt.style.marginTop = "8px"; mt.style.width = "560px";
    groups.push(UI.reveal(c3));

    const toast = UI.toast(S.stage);
    const pop = UI.popover(S.stage, { x: 760, y: 380, w: 400, h: 248 });
    pop.el.innerHTML = `<div style="padding:24px"><div class="lm-h2">Buy Burst Rifle?</div><div class="lm-body t2" style="margin-top:8px">It goes into your guns. Pick it in your loadout when you join a match.</div></div>`;
    const pr = h("div", "", pop.el); pr.style.cssText = "position:absolute;left:24px;right:24px;bottom:24px;display:flex;gap:12px;justify-content:flex-end;";
    const pCancel = UI.button(pr, { label: "Cancel", kind: "ghost" });
    const pBuy = UI.button(pr, { label: null, kind: "primary" }); pBuy.el.insertAdjacentHTML("afterbegin", `${UI.coinImg(22)}<span class="lm-num">1,500</span>`);
    const deny = UI.deny(bDis.el);

    // script
    groups.forEach((g, i) => K.at(0.3, () => g.show(30 * i)));
    S.caption(0.4, "K1 open", "Scrim + blur, content rises 16 px and fades in, 30 ms stagger · 220 ms", 2.2);
    S.cursor.show(1.6, 1500, 700);
    S.caption(2.8, "K3 tabs", "The bar slides, labels brighten · 200 ms", 2);
    S.tap(3.0, () => tabs.items[1], () => tabs.set(1));
    S.tap(3.9, () => tabs.items[3], () => tabs.set(3));
    S.caption(5.0, "K4 hover · K5 press", "Fill steps up and lifts 2 px · press squeezes to 97 %", 2.2);
    S.hover(5.2, bPrev.el, () => bPrev.hover(true));
    K.at(5.9, () => bPrev.hover(false));
    S.hover(6.2, bBuy.el, () => bBuy.hover(true));
    S.cursor.click(6.6); K.at(6.6, () => { bBuy.press(); });
    K.at(6.75, () => { bBuy.hover(false); pop.open(); });
    S.caption(7.3, "K10 confirm", "A small dialog scales in · 160 ms", 1.8);
    S.tap(8.4, () => pBuy.el, () => { pBuy.press(); });
    K.at(8.55, () => { pop.close(); toast.show("Burst Rifle added to your guns"); cur.setCoins(133711 - 1500); });
    S.caption(8.7, "K7 toast · K8 count", "Confirmation at the bottom · the balance counts down", 2.2);
    S.caption(11.0, "K6 select", "Selected = darker card + accent ring", 1.6);
    S.tap(11.2, () => cards[0].el, () => cards[0].select(true));
    S.tap(11.9, () => cards[1].el, () => { cards[0].select(false); cards[1].select(true); });
    S.caption(12.7, "K9 deny", "A locked or unaffordable action shakes and says why", 1.8);
    S.tap(13.0, () => bDis.el, () => { deny(); toast.show("Reach level 20 to unlock", { kind: "error", hold: 1600 }); });
    S.cursor.hide(14.0);
    S.caption(14.1, "Gamepad focus", "The same accent ring shows where A will press", 1.8);
    S.key(14.1, ["▶"], "D-pad", true, 0.6);
    K.at(14.1, () => { hints.set([["B", "Back"], [["LB", "RB"], "Tabs"], ["A", "Select"]], true); bPrev.focus(true); });
    K.at(14.8, () => { bPrev.focus(false); bGhost.focus(true); });
    K.at(15.4, () => { bGhost.focus(false); bBuy.focus(true); });
  });
})();

// Shop + Pass, both "coming soon" (lead). The worked example of a kit screen: lobby -> hotbar click -> shell opens
// (K1 stagger) -> hover the one action -> Back (K2) -> lobby.
(() => {
  const { h } = K;

  // one coming-soon screen; returns handles the scripts drive
  function soonScreen(S, kind, opts = {}) {
    const lobby = UI.lobby(S.stage);
    const shop = kind === "shop";
    const sh = UI.shell(S.stage, {
      title: shop ? "Shop" : "Pass",
      hints: [["Backspace", "Back"], ["Enter", "Select"]],
    });
    const box = sh.box, phone = K.phone;
    const w = phone ? 620 : 720;
    const soon = UI.comingSoon(sh.content, shop ? {
      icon: "cart", title: "The Shop is on its way",
      line: phone ? "Skins, bundles and crates will be sold here." : "Weapon skins, bundles and crates will be sold here. You can already buy guns with coins in Loadout.",
      bullets: phone ? [] : [["gun", "Weapon skins and bundles"], ["crate", "Crates"], ["sparkle", "Gems and coin packs"]],
      x: (box.w - w) / 2, y: phone ? 8 : 70, w,
    } : {
      icon: "ticket", title: "The Pass is on its way",
      line: phone ? "Play matches to earn rewards each season." : "Play matches to level up a season of rewards: skins, titles and crates.",
      bullets: phone || opts.quests ? [] : [["trophy", "Level up by playing matches"], ["gift", "Free rewards every few levels"], ["refresh", "A new season, new rewards"]],
      x: (box.w - w) / 2, y: phone ? 8 : 70, w,
    });
    // the one action under the block
    let act = null, questBox = null;
    if (shop) {
      const row = h("div", "", soon.el); row.style.cssText = `margin-top:${phone ? 20 : 32}px;display:flex;gap:12px;`;
      act = UI.button(row, { label: "Open Loadout", kind: "secondary", iconRight: "arrow" });
    } else if (opts.quests) {
      // S3 alternative: this week's quests stay visible under the block
      questBox = h("div", "", soon.el); questBox.style.cssText = "margin-top:32px;width:620px;text-align:left;";
      h("div", "lm-label", questBox, "This week's quests · resets in 4d 11h").style.marginBottom = "12px";
      [["Splat 25 opponents", 17, 25, 250], ["Win 3 matches", 1, 3, 300], ["Ink 5,000 points of turf", 5000, 5000, 200]].forEach(([q, a, b, r]) => {
        const it = h("div", "", questBox); it.style.cssText = "position:relative;display:flex;align-items:center;gap:14px;height:64px;padding:0 18px;margin-bottom:10px;border-radius:12px;background:#15161C;border:1px solid rgba(255,255,255,.08);";
        const done = a >= b;
        it.innerHTML = `${UI.icon(done ? "check" : "target", 22, done ? UI.C.accent : UI.C.t2)}<div style="flex:1"><div style="font-weight:700;font-size:18px">${q}</div>
          <div style="margin-top:6px;height:4px;border-radius:2px;background:#272A35"><div style="width:${(a / b) * 100}%;height:4px;border-radius:2px;background:${done ? UI.C.accent : UI.C.t2}"></div></div></div>
          <div class="lm-num t2" style="font-size:15px;width:112px;text-align:right;margin-right:6px">${K.fmt(a)}/${K.fmt(b)}</div>`;
        it.appendChild(h("span", "", null, UI.price(it, r, "coin", 16).outerHTML)).remove();
      });
    } else {
      const tip = h("div", "lm-small", soon.el); tip.style.marginTop = phone ? "18px" : "28px";
      tip.innerHTML = phone ? "Weekly quests: open the board during a match." : `Weekly quests are on the board during a match (<span class="lm-key" style="vertical-align:1px">Tab</span>).`;
    }
    // open stagger order: badge, label, title, line, bullets, action
    [soon.badge, soon.label, soon.title, soon.line].forEach((el) => sh.stagger(el));
    if (soon.list) sh.stagger(soon.list);
    if (act) sh.stagger(act.el.parentNode); else if (questBox) sh.stagger(questBox); else sh.stagger(soon.el.lastChild);
    return { lobby, sh, soon, act };
  }

  // ---- Shop main video (lobby -> Shop -> Back), 7.5 s ----
  K.demo("shop_soon", 7.5, (S) => {
    const { lobby, sh, act } = soonScreen(S, "shop");
    S.cursor.show(0.2, 960, 700);
    S.tap(1.0, lobby.hotbar.Shop, () => sh.open(lobby));
    S.caption(1.3, "Shop: coming soon", "One message, what's coming, and where you can spend coins today", 3.4);
    S.hover(2.9, () => act.el, () => act.hover(true));
    S.tag(1.1, "Mouse");
    K.at(4.3, () => act.hover(false));
    S.tap(5.3, () => sh.back.el, () => { sh.back.press(); sh.close(lobby); });
    K.at(5.0, () => sh.back.hover(true));
    S.cursor.move(5.9, [960, 760], 500);
  });

  // ---- Pass main video, 7.5 s ----
  K.demo("pass_soon", 7.5, (S) => {
    const { lobby, sh } = soonScreen(S, "pass");
    S.cursor.show(0.2, 960, 700);
    S.tap(1.0, lobby.hotbar.Pass, () => sh.open(lobby));
    S.caption(1.3, "Pass: coming soon", "Weekly quests move to the match board (Tab) until the Pass exists", 3.6);
    S.cursor.move(2.6, [1500, 640], 700);
    S.key(5.2, ["Backspace"], "Back");
    K.at(5.2, () => { sh.back.press(); sh.close(lobby); });
    S.cursor.move(5.6, [960, 760], 500);
  });

  // ---- Pass with this week's quests kept (decision S3 alternative), still ----
  K.demo("pass_quests", 3, (S) => {
    const { lobby, sh } = soonScreen(S, "pass", { quests: true });
    K.at(0.1, () => sh.open(lobby));
  });

  // ---- gamepad focus still: Shop open, focus on the action ----
  K.demo("shop_pad", 3, (S) => {
    const { lobby, sh, act } = soonScreen(S, "shop");
    K.at(0.1, () => sh.open(lobby));
    K.at(0.6, () => act.focus(true));
    K.at(0.1, () => sh.hint.set([["B", "Back"], ["A", "Select"]], true));
  });

  // ---- phone stills (record.mjs phone …) ----
  K.demo("shop_phone", 2, (S) => { const { lobby, sh } = soonScreen(S, "shop"); K.at(0.05, () => sh.open(lobby)); });
  K.demo("pass_phone", 2, (S) => { const { lobby, sh } = soonScreen(S, "pass"); K.at(0.05, () => sh.open(lobby)); });
})();

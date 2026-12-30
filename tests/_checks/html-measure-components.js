// Measures of the components of an HTML page (callouts, tabsets, code, tables
// and block quotes), posted to the parent frame as JSON. Run by measure() in
// html.sh.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil
// Facts of a code window, as "key=value" words that code_window_matches in
// lib.sh compares with the look of the preset. A colour is named by every
// token it equals, joined with "+". The same function is in deck-probe.js.
const codeWindowFacts = (win) => {
  if (!win) return "missing";
  const bar = win.querySelector(".code-with-filename-file");
  const code = win.querySelector("div.sourceCode pre");
  const token = (name) => {
    const probe = document.createElement("span");
    probe.style.color = `var(--mc-${name})`;
    win.appendChild(probe);
    const colour = getComputedStyle(probe).color;
    probe.remove();
    return colour;
  };
  const named = (colour, names) => names.filter((name) => token(name) === colour).join("+") || "other";
  let behind = "none";
  for (let node = code; node && node !== win.parentElement; node = node.parentElement) {
    const colour = getComputedStyle(node).backgroundColor;
    if (colour !== "rgba(0, 0, 0, 0)" && colour !== "transparent") {
      behind = colour;
      break;
    }
  }
  const frame = getComputedStyle(win);
  const title = getComputedStyle(bar);
  const deco = getComputedStyle(bar, "::before");
  return [
    "deco=" + (deco.content !== "none" && /url\(/.test(deco.backgroundImage) ? 1 : 0),
    "icon=" + (parseFloat(deco.height) / parseFloat(title.fontSize)).toFixed(2),
    "border=" + [
      parseFloat(frame.borderTopWidth),
      parseFloat(frame.borderLeftWidth),
      frame.borderTopStyle,
      named(frame.borderTopColor, ["line", "ink", "accent"]),
    ].join("/"),
    "radius=" + parseFloat(frame.borderTopLeftRadius),
    "shadow=" + (frame.boxShadow === "none" ? 0 : 1),
    "title-edge=" + title.borderBottomStyle,
    "gilded=" + (/gradient/.test(title.backgroundImage) ? 1 : 0),
    "body=" + named(behind, ["tint", "card"]),
  ].join(" ");
};

window.addEventListener("load", () => document.fonts.ready.then(() => {
  const out = { scheme: document.body.classList.contains("quarto-dark") ? "dark" : "light" };
  const shown = (el) => el.getClientRects().length > 0 && getComputedStyle(el).visibility !== "hidden";
  const intersects = (a, b) => a.right > b.left && a.left < b.right && a.bottom > b.top && a.top < b.bottom;

  // Colours as [r, g, b, a], with r, g and b from 0 to 255.
  const parse = (text) => {
    const numbers = (text.match(/[\d.]+/g) || []).map(Number);
    if (text.startsWith("color(srgb")) {
      return [numbers[0] * 255, numbers[1] * 255, numbers[2] * 255, numbers.length > 3 ? numbers[3] : 1];
    }
    return [numbers[0], numbers[1], numbers[2], numbers.length > 3 ? numbers[3] : 1];
  };
  const over = (top, bottom) => {
    const a = top[3];
    return [0, 1, 2].map((i) => top[i] * a + bottom[i] * (1 - a)).concat([1]);
  };
  // The colour behind an element: its background over those of its ancestors.
  const background = (el) => {
    const layers = [];
    for (let node = el; node && node.nodeType === 1; node = node.parentElement) {
      const colour = parse(getComputedStyle(node).backgroundColor);
      if (colour[3] > 0) layers.push(colour);
      if (colour[3] >= 1) break;
    }
    let result = [255, 255, 255, 1];
    for (let i = layers.length - 1; i >= 0; i--) result = over(layers[i], result);
    return result;
  };
  const opacity = (el) => {
    let value = 1;
    for (let node = el; node && node.nodeType === 1; node = node.parentElement) {
      value *= Number(getComputedStyle(node).opacity);
    }
    return value;
  };
  const luminance = (c) => {
    const [r, g, b] = c.slice(0, 3).map((v) => {
      const s = v / 255;
      return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
    });
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  };
  const ratio = (a, b) => {
    const [high, low] = [luminance(a), luminance(b)].sort((x, y) => y - x);
    return (high + 0.05) / (low + 0.05);
  };
  const hex = (c) => "#" + c.slice(0, 3).map((v) => Math.round(v).toString(16).padStart(2, "0")).join("");

  // Text colours of the components, with the colour behind them.
  const SAMPLES = [
    ["callout title", ".callout .callout-title-container"],
    ["callout body", ".callout .callout-body p"],
    ["callout", ".callout"],
    ["tab", ".panel-tabset .nav-tabs .nav-link"],
    ["tab panel", ".panel-tabset .tab-content > .active"],
    ["code window title", ".code-with-filename-file pre"],
    ["code block", "div.sourceCode pre"],
    ["code token", "div.sourceCode code span[class]"],
    ["inline code", "p code"],
    ["table cell", "main table td, main table th"],
    ["table caption", "main table caption, main .table-caption"],
    ["quote", "main figure.mc-quote blockquote p"],
    ["quote attribution", "main figure.mc-quote figcaption"],
  ];
  out.colours = [];
  for (const [label, selector] of SAMPLES) {
    for (const el of document.querySelectorAll(selector)) {
      if (!shown(el)) continue;
      const bg = background(el);
      const fg = over(parse(getComputedStyle(el).color).slice(0, 3).concat([opacity(el)]), bg);
      const text = (el.textContent || "").trim().slice(0, 24);
      // An active tab may be inverted (mono): its contrast counts, not its scheme.
      const name = label === "tab" && el.classList.contains("active") ? "active tab" : label;
      out.colours.push({ label: name, text, fg: hex(fg), bg: hex(bg), ratio: ratio(fg, bg), bgLuminance: luminance(bg) });
    }
  }

  // Each callout has a visible text title. A custom title hides the type in
  // a screen reader span, so the type must show another way: that span made
  // visible, or the icon glyph.
  const glyph = (callout) => {
    const container = callout.querySelector(".callout-icon-container");
    const icon = callout.querySelector(".callout-icon");
    if (!container || !icon || !shown(container)) return "";
    const style = getComputedStyle(icon, "::before");
    if (style.display === "none" || style.content === "none" || style.content === "normal") return "";
    return style.content;
  };
  // The middle of the capital letters of a callout label against the middle
  // of its icon, in pixels (negative: the label sits higher). Canvas metrics
  // of "H" in the label font give the cap height and the ascent above the
  // baseline, and the first line box of the label gives the baseline. The
  // icon box must be the ring itself (ringGap 0), so that its middle is the
  // middle of the ring.
  const labelAlign = (callout) => {
    const icon = callout.querySelector(".callout-header .callout-icon");
    const title = callout.querySelector(".callout-header .callout-title-container");
    if (!icon || !title || !shown(icon) || !shown(title)) return null;
    const walker = document.createTreeWalker(title, NodeFilter.SHOW_TEXT);
    let node;
    while ((node = walker.nextNode()) && !(node.textContent.trim() && shown(node.parentElement) && !node.parentElement.closest(".screen-reader-only")));
    if (!node) return null;
    const range = document.createRange();
    range.selectNodeContents(node);
    const line = range.getClientRects()[0];
    if (!line) return null;
    const context = document.createElement("canvas").getContext("2d");
    context.font = getComputedStyle(node.parentElement).font;
    const metrics = context.measureText("H");
    const capMiddle = line.top + metrics.fontBoundingBoxAscent - metrics.actualBoundingBoxAscent / 2;
    const ring = icon.getBoundingClientRect();
    const ringStyle = getComputedStyle(icon, "::before");
    let ringSize = parseFloat(ringStyle.height);
    if (ringStyle.boxSizing === "content-box") {
      ringSize += parseFloat(ringStyle.borderTopWidth) + parseFloat(ringStyle.borderBottomWidth) +
        parseFloat(ringStyle.paddingTop) + parseFloat(ringStyle.paddingBottom);
    }
    return {
      offset: Math.round((capMiddle - (ring.top + ring.height / 2)) * 100) / 100,
      ringGap: Math.round(Math.abs(ring.height - ringSize) * 100) / 100,
    };
  };
  out.callouts = [...document.querySelectorAll(".callout")].map((callout) => {
    const title = callout.querySelector(".callout-header .callout-title-container");
    const hidden = title && title.querySelector(".screen-reader-only");
    const typeText = hidden && hidden.getBoundingClientRect().width > 2 ? hidden.textContent.trim() : "";
    return {
      type: callout.className.match(/callout-(note|tip|warning|important|caution)/)[1],
      title: title && shown(title) ? title.innerText.trim() : "",
      custom: Boolean(hidden),
      typeShown: !hidden || Boolean(typeText) || /[^\s"\/]/.test(glyph(callout).replace(/\/ ?""$/, "")),
      typeText,
      glyph: glyph(callout),
      align: labelAlign(callout),
    };
  });

  // Callout icons carry no text: no text node, and generated content with an
  // empty alternative text, or none.
  out.icons = [...document.querySelectorAll(".callout .callout-icon")].map((icon) => {
    const content = getComputedStyle(icon, "::before").content;
    const silent = content === "none" || content === "normal" || content === '""' || /\/ ?""$/.test(content);
    return { text: icon.textContent.trim(), content, silent };
  });

  // Text over the corner motif of a callout (its ::after box).
  out.motifOverlaps = [];
  out.motifs = 0;
  for (const callout of document.querySelectorAll(".callout")) {
    const style = getComputedStyle(callout, "::after");
    if (style.content === "none" || style.content === "normal" || style.display === "none") continue;
    out.motifs += 1;
    const box = callout.getBoundingClientRect();
    const width = parseFloat(style.width);
    const height = parseFloat(style.height);
    const top = box.top + parseFloat(style.top || 0);
    const right = box.right - parseFloat(style.right || 0);
    const rect = { left: right - width, right, top, bottom: top + height };
    const walker = document.createTreeWalker(callout, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      const node = walker.currentNode;
      if (!node.textContent.trim() || !shown(node.parentElement)) continue;
      const range = document.createRange();
      range.selectNodeContents(node);
      for (const r of range.getClientRects()) {
        if (intersects(r, rect)) out.motifOverlaps.push(node.textContent.trim().slice(0, 30));
      }
    }
  }

  // Display of each decoration: a pseudo-element with no content is hidden.
  const show = (el, pseudo) => {
    if (!el) return "missing";
    const style = getComputedStyle(el, pseudo);
    return style.content === "none" || style.content === "normal" ? "none" : style.display;
  };
  out.decorations = {};
  const DECORATIONS = [
    ["callout::after", ".callout", "::after"],
    ["callout-title::before", ".callout .callout-title-container", "::before"],
    ["callout-title::after", ".callout .callout-title-container", "::after"],
    ["tab::before", ".panel-tabset .nav-link", "::before"],
    ["tab::after", ".panel-tabset .nav-link", "::after"],
    ["quote::before", "main figure.mc-quote", "::before"],
    ["quote::after", "main figure.mc-quote", "::after"],
    ["attribution::before", "main figure.mc-quote figcaption", "::before"],
  ];
  for (const [name, selector, pseudo] of DECORATIONS) {
    for (const el of document.querySelectorAll(selector)) {
      const value = show(el, pseudo);
      if (value !== "none") out.decorations[name] = value;
    }
  }
  // The active tab: its mark in forced colours, and the cues other than
  // colour that tell it from an inactive tab.
  const active = document.querySelector(".panel-tabset .nav-link.active");
  const inactive = document.querySelector(".panel-tabset .nav-link:not(.active)");
  if (active) {
    const style = getComputedStyle(active);
    out.activeTab = { decoration: style.textDecorationLine, border: style.borderBottomStyle + " " + style.borderBottomWidth };
  }
  out.activeCues = [];
  if (active && inactive) {
    const cue = (el) => {
      const s = getComputedStyle(el);
      const before = getComputedStyle(el, "::before");
      const after = getComputedStyle(el, "::after");
      return {
        weight: s.fontWeight,
        decoration: s.textDecorationLine,
        shadow: s.boxShadow,
        border: s.borderBottomStyle + " " + s.borderBottomWidth,
        before: before.content,
        after: after.content + " " + after.backgroundImage,
      };
    };
    const a = cue(active);
    const b = cue(inactive);
    out.activeCues = Object.keys(a).filter((key) => a[key] !== b[key]);
  }
  out.codeWindow = codeWindowFacts(document.querySelector("main .code-with-filename"));
  // The height of each title bar that shows, by the kind of its name.
  out.codeBars = [...document.querySelectorAll("main .code-with-filename")].filter(shown).map((win) => ({
    auto: win.classList.contains("code-window-auto"),
    height: Number(win.querySelector(".code-with-filename-file").getBoundingClientRect().height.toFixed(2)),
  }));
  // The space above and below the active tab, inside the borders of its bar.
  out.tabBars = [...document.querySelectorAll("main .panel-tabset > .nav-tabs")].filter(shown).map((bar) => {
    const outer = bar.getBoundingClientRect();
    const item = bar.querySelector(".nav-link.active").closest(".nav-item").getBoundingClientRect();
    const style = getComputedStyle(bar);
    return {
      above: Number((item.top - outer.top - parseFloat(style.borderTopWidth)).toFixed(2)),
      below: Number((outer.bottom - item.bottom - parseFloat(style.borderBottomWidth)).toFixed(2)),
    };
  });
  // MathJax comes from the network, so an empty span stands in for the wrapper
  // that Pandoc writes around a display equation.
  const equation = document.createElement("span");
  equation.className = "math display";
  document.querySelector("main").append(equation);
  out.equation = { x: getComputedStyle(equation).overflowX, y: getComputedStyle(equation).overflowY };
  equation.remove();
  // The document script syncs each table box from a ResizeObserver, whose
  // callback runs at a later rendering step.
  setTimeout(() => {
    out.pageOverflow = document.documentElement.scrollWidth > document.documentElement.clientWidth;
    out.tables = [...document.querySelectorAll("main table")].map((table) => {
      const box = table.closest(".kit-table-scroll, .table-responsive") ?? table.parentElement;
      return {
        boxed: box.classList.contains("kit-table-scroll"),
        scrolls: box.scrollWidth > box.clientWidth + 1,
        tabindex: box.getAttribute("tabindex"),
        role: box.getAttribute("role"),
        name:
          box.getAttribute("aria-label") ??
          document.getElementById(box.getAttribute("aria-labelledby") ?? "")?.textContent.trim() ??
          null,
        case: table.closest("[data-kit-case]")?.dataset.kitCase ?? null,
        hasLinks: table.querySelector("a[href]") !== null,
        caption:
          table.querySelector(":scope > caption")?.textContent.trim() ??
          table.closest("figure.quarto-float-tbl")?.querySelector(":scope > figcaption")?.textContent.trim() ??
          null,
      };
    });
    // A focused box keeps its tab stop when it stops scrolling, and loses it
    // when focus leaves. Hide all but two columns, so the box stops scrolling.
    // The resize observer does not run in the headless frame, so a focusout
    // event while the box still has focus makes the script sync the box.
    const box = document.querySelector("main .kit-table-scroll[tabindex]");
    if (!box) {
      parent.postMessage(JSON.stringify(out), "*");
      return;
    }
    box.focus();
    box.querySelectorAll("tr > :nth-child(n+3)").forEach((cell) => {
      cell.style.display = "none";
    });
    box.dispatchEvent(new FocusEvent("focusout"));
    setTimeout(() => {
      out.tableFocus = { kept: box.getAttribute("tabindex") === "0" && box.scrollWidth - box.clientWidth <= 1 };
      box.blur();
      out.tableFocus.dropped = !box.hasAttribute("tabindex") && !box.hasAttribute("role");
      parent.postMessage(JSON.stringify(out), "*");
    }, 200);
  }, 200);
}));

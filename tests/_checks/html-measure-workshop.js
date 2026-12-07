// Measures of the workshop blocks of an HTML page (objectives, prerequisites,
// exercises, solutions and checkpoints), posted to the parent frame as JSON.
// Run by measure() in html.sh.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil
window.addEventListener("load", () => document.fonts.ready.then(() => {
  const out = { scheme: document.body.classList.contains("quarto-dark") ? "dark" : "light" };
  const shown = (el) => el.getClientRects().length > 0 && getComputedStyle(el).visibility !== "hidden";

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

  // Each block: its kind, its visible label, and the label of its group.
  out.blocks = [...document.querySelectorAll(".kit-ws")].map((block) => {
    const label = block.querySelector(":scope > .kit-ws-head, :scope > summary");
    const named = block.getAttribute("aria-labelledby");
    return {
      kind: (block.className.match(/kit-ws-(objectives|prerequisites|exercise|answer|checkpoint)/) || [null, "?"])[1],
      label: label && shown(label) ? label.innerText.trim() : "",
      group: block.getAttribute("role") || block.tagName.toLowerCase(),
      named: named ? (document.getElementById(named) || { innerText: "" }).innerText.trim() : "",
    };
  });

  // Text colours of the blocks, with the colour behind them. A closed
  // solution shows its summary only, so the samples open it first.
  out.closed = [...document.querySelectorAll("details.kit-ws-answer")].map((details) => !details.open);
  document.querySelectorAll("details.kit-ws-answer").forEach((details) => { details.open = true; });
  const SAMPLES = [
    ["label", ".kit-ws-title"],
    ["duration", ".kit-ws-time"],
    ["summary", ".kit-ws-answer > summary"],
    ["block text", ".kit-ws-body p, .kit-ws-body li"],
  ];
  out.colours = [];
  for (const [label, selector] of SAMPLES) {
    for (const el of document.querySelectorAll(selector)) {
      if (!shown(el)) continue;
      const bg = background(el);
      const fg = over(parse(getComputedStyle(el).color), bg);
      out.colours.push({ label, text: el.textContent.trim().slice(0, 24), fg: hex(fg), bg: hex(bg), ratio: ratio(fg, bg), bgLuminance: luminance(bg) });
    }
  }

  // Code: no ligatures and no contextual alternates.
  out.code = [...document.querySelectorAll("main code, main pre")].map((el) => {
    const style = getComputedStyle(el);
    return { ligatures: style.fontVariantLigatures, features: style.fontFeatureSettings };
  });

  // Decoration of the blocks: the marks before the titles that show.
  out.decorations = {};
  const marks = [...document.querySelectorAll(".kit-ws-head > .kit-ws-mark")];
  const shownMarks = marks.filter(shown);
  if (shownMarks.length > 0) out.decorations.marks = shownMarks.length;
  // A decorative mark must be silent: hidden from assistive technology.
  out.silent = marks.length > 0 && marks.every((el) => el.getAttribute("aria-hidden") === "true");
  parent.postMessage(JSON.stringify(out), "*");
}));

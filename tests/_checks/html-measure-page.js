// Measures of the furniture of an HTML page (the copy button of a code block,
// an author photo, the appendix, columns and the footer slots), posted to the
// parent frame as JSON. Run by measure() in html.sh.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil
window.addEventListener("load", () => document.fonts.ready.then(() => {
  const out = { scheme: document.body.classList.contains("quarto-dark") ? "dark" : "light" };
  const box = (el) => {
    const r = el.getBoundingClientRect();
    return { left: r.left, right: r.right, top: r.top, bottom: r.bottom, width: r.width, height: r.height };
  };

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

  // The icon of each copy button at rest: its size, whether it paints, and
  // its contrast with the colour behind the button.
  out.copy = [...document.querySelectorAll("main .code-copy-button")].map((button) => {
    const icon = getComputedStyle(button.querySelector(".bi"), "::before");
    const behind = background(button);
    const paint = parse(icon.backgroundColor);
    const painted = (icon.maskImage !== "none" && icon.maskImage !== "") || icon.backgroundImage !== "none";
    return {
      width: parseFloat(icon.width) || 0,
      height: parseFloat(icon.height) || 0,
      painted,
      contrast: painted ? ratio(over(paint, behind), behind) : 0,
    };
  });

  // A box that scrolls sideways styles its scroll bar, so that the browser
  // draws it at rest: its height is not "auto".
  const scrolling = [...document.querySelectorAll("main .kit-table-scroll, main div.sourceCode > pre")];
  out.scrollBars = scrolling.map((el) => getComputedStyle(el, "::-webkit-scrollbar").height);

  // The author photo, the name after it and the line.
  const photo = document.querySelector("main .kit-author-photo, header .kit-author-photo");
  if (photo) {
    const name = photo.parentElement.querySelector(".kit-author-name");
    const style = getComputedStyle(photo.parentElement);
    const rootSize = parseFloat(getComputedStyle(document.documentElement).fontSize);
    const lineHeight = style.lineHeight === "normal" ? parseFloat(style.fontSize) * 1.2 : parseFloat(style.lineHeight);
    out.photo = {
      gap: box(name).left - box(photo).right,
      height: box(photo).height,
      lineHeight,
      em: parseFloat(style.fontSize),
      rootSize,
    };
  }

  // The heading of the appendix section of the author, and its first
  // sub-heading.
  const appendix = document.querySelector("#quarto-appendix section.appendix");
  if (appendix) {
    const top = appendix.querySelector(":scope > .quarto-appendix-heading, :scope > h1, :scope > h2");
    const sub = appendix.querySelector("h2:not(.quarto-appendix-heading), h3");
    out.appendix = {
      top: top ? parseFloat(getComputedStyle(top).fontSize) : null,
      sub: sub ? parseFloat(getComputedStyle(sub).fontSize) : null,
    };
  }

  // Two columns: the space between them, and whether they sit side by side.
  const columns = document.querySelector("main div.columns");
  if (columns) {
    const [a, b] = [...columns.querySelectorAll(":scope > .column")].map(box);
    out.columns = { gap: b.left - a.right, sideBySide: Math.abs(a.top - b.top) < 2, widths: [a.width, b.width] };
  }

  // The centre slot of the footer, against the middle of the slot row.
  const slots = document.querySelector(".mc-page-footer .mc-slots");
  const centre = slots && slots.querySelector(".mc-slot-centre");
  if (centre) {
    const row = box(slots);
    const slot = box(centre);
    out.footer = { offset: (slot.left + slot.right) / 2 - (row.left + row.right) / 2 };
  }
  parent.postMessage(JSON.stringify(out), "*");
}));

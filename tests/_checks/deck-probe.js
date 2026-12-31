/**
 * mcanouil - deck probe for the check hooks
 * Visits the slides named in window.MC_PROBE_SLIDES, after the fonts load, and
 * writes one line per measure into a pre element with the id mc-probe:
 * - "<slide> shape x0 y0 x1 y1": the box of a motif shape, in slide pixels,
 *   from the motif image on the background of the slide.
 * - "<slide> text x0 y0 x1 y1": a line box of text, or an image, in slide pixels.
 * - "<slide> slide|number|title|body x0 y0 x1 y1": on a section slide, the box
 *   of the slide, of the number, of the title with its rule, and of each other
 *   child, in slide pixels.
 * - "<slide> colour <name> <ratio> <threshold>": the lowest contrast ratio of
 *   an element on its effective background, and the ratio it needs. A name
 *   that ends in "-ring" is the focus ring of a control, read with the control
 *   focused, against the background around the control; a control with no
 *   ring reads 0.
 * - The page is read in the print layout of a PDF export when its URL has
 *   ?print-pdf; the slides are then paged as Reveal.js pages them.
 * - "<slide> codewindow key=value ...": the facts of each code window, see
 *   code_window_matches in lib.sh.
 * - "<slide> corner <top> <right>": on a ground slide, the gap between the box
 *   of the motif and the top right corner of the window, in window pixels.
 * - "<slide> page-corner <top> <right>": the same gap to the top right corner
 *   of the page of the slide in the print layout of a PDF export.
 * - "<slide> calloutlabel <offset> <ring-gap>": for each callout title, the
 *   middle of the capital letters of the label minus the middle of the icon,
 *   and the difference between the icon box and its ring, in slide pixels.
 * - "<slide> logo <class>": each image of the title logo that shows.
 * - "<slide> slidenumber <top> <bottom>": the gap from the slide number to the
 *   top and to the bottom of the window, in window pixels.
 * - "print real|fake": once, in the print layout:
 *   "real" when Reveal.js laid out the pages and fired pdf-ready, "fake" when
 *   the probe paged the slides itself after a wait.
 * - "<slide> printpage footer=<0|1> dark=<0|1> number=<text|-> centre=<text|-> numberslot=<0|1>":
 *   in the print layout, the footer of the page of the slide, shown or not,
 *   with the dark background or not, the shown slide number of the page with
 *   no spaces, the text of the centre slot with "_" for each space, and
 *   whether the slide number sits in the right slot of the footer.
 *   Then "slotgap=<px>": the height of the right slot less that of the left
 *   slot, and "numbercolour=<0|1>": whether the slide number has the colour
 *   of the footer.
 * - "print deckfooter <0|1>": once, in the print layout, whether the fixed
 *   footer of the deck shows.
 * - "<slide> states <list|->": the kit-* classes on the Reveal.js viewport,
 *   comma separated, read on the slide.
 * - "<slide> scrollview <0|1>": whether Reveal.js shows the deck in scroll view.
 * - "<slide> pad <top>,<right>,<bottom>,<left>": the padding of the slide,
 *   in slide pixels, in the current layout.
 * - "<slide> root radius=<value> ink=<colour>": the --mc-radius of the root
 *   element, and the colour of the first paragraph of the slide.
 * - "<slide> heading ratio=<number> decor=<0|1>": the font size of the
 *   heading of the slide over that of the slide, and whether the preset
 *   draws a ::before or ::after on it.
 * - "<slide> fit <bottom> <footer-top>": the lowest bottom of the children of
 *   the slide that show, and the top of the deck footer, in slide pixels.
 * - "<slide> tablefit <right> <limit>": the right edge of the widest table, and
 *   the right edge of the content box of the slide, in slide pixels.
 * - "<slide> codewrap <split> <checked>": the widths from 300 to 1100 pixels at
 *   which a paragraph of the slide splits an inline code over two lines, out
 *   of the widths tried.
 * - "<slide> footerlogo <inside> <light|dark|single> <dark>": whether the logo of the
 *   right footer slot lies inside the content box of the slot, which variant of the logo shows (light, dark, or single for a logo with one variant),
 *   and whether Reveal.js marks the viewport as dark.
 * - "<slide> tabbar <above> <below>": the space above and below the current tab
 *   inside the borders of its tab bar, in slide pixels.
 * - "<slide> slidefocus <style>": the outline style of the slide itself when
 *   it holds the keyboard focus, as after a change of slide.
 * - "<slide> error <message>": the probe failed on the slide.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
(function () {
  "use strict";

  var lines = [];
  var printReady = false;
  if (printing() && window.Reveal) {
    Reveal.on("pdf-ready", function () { printReady = true; });
  }

  function parseColours(text) {
    var found = [];
    var pattern = /rgba?\(([^)]+)\)|color\(srgb ([^)]+)\)/g;
    var match;
    while ((match = pattern.exec(text || "")) !== null) {
      if (match[1] !== undefined) {
        var parts = match[1].split(/[\s,/]+/).filter(Boolean).map(Number);
        found.push([parts[0] / 255, parts[1] / 255, parts[2] / 255, parts.length > 3 ? parts[3] : 1]);
      } else {
        var srgb = match[2].split(/[\s/]+/).filter(Boolean).map(Number);
        found.push([srgb[0], srgb[1], srgb[2], srgb.length > 3 ? srgb[3] : 1]);
      }
    }
    return found;
  }

  function over(top, bottom) {
    var alpha = top[3];
    return [
      top[0] * alpha + bottom[0] * (1 - alpha),
      top[1] * alpha + bottom[1] * (1 - alpha),
      top[2] * alpha + bottom[2] * (1 - alpha),
      1,
    ];
  }

  function luminance(colour) {
    function channel(value) {
      return value <= 0.03928 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4);
    }
    return 0.2126 * channel(colour[0]) + 0.7152 * channel(colour[1]) + 0.0722 * channel(colour[2]);
  }

  function ratio(a, b) {
    var x = luminance(a);
    var y = luminance(b);
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
  }

  // Colours of a computed background: the gradient stops, else the colour.
  function paints(style) {
    var stops = style.backgroundImage && style.backgroundImage !== "none" ? parseColours(style.backgroundImage) : [];
    var colour = parseColours(style.backgroundColor)[0];
    if (stops.length > 0) {
      return stops.map(function (stop) { return colour && colour[3] > 0 ? over(stop, over(colour, [1, 1, 1, 1])) : stop; });
    }
    return colour && colour[3] > 0 ? [colour] : [];
  }

  // Opaque colours behind the current slide: its Reveal.js background, where
  // Reveal.js sets the gradient or the colour, or its content layer; else the
  // viewport.
  function slideBases() {
    var innermost = Reveal.getSlideBackground(Reveal.getCurrentSlide());
    var content = innermost ? innermost.querySelector(":scope > .slide-background-content") : null;
    var found = innermost ? paints(getComputedStyle(innermost)) : [];
    var image = content ? paints(getComputedStyle(content)) : [];
    if (image.length > 0) {
      found = image;
    }
    if (found.length === 0 || found.every(function (c) { return c[3] === 0; })) {
      found = paints(getComputedStyle(document.body));
    }
    return found.map(function (c) { return c[3] < 1 ? over(c, [1, 1, 1, 1]) : c; });
  }

  // Backgrounds between the slide and an element, outermost first.
  function layers(element, stop) {
    var chain = [];
    for (var node = element; node && node !== stop && node !== document.body; node = node.parentElement) {
      chain.unshift(node);
    }
    return chain;
  }

  function measureColour(slide, name, element, pseudo, kind) {
    var style = getComputedStyle(element, pseudo || null);
    if (pseudo && kind === "text" && /^(none|normal|""( \/ "")?)$/.test(style.content)) { return; }
    if (style.display === "none" || style.visibility === "hidden") { return; }
    var rect = element.getBoundingClientRect();
    if (!pseudo && (rect.width === 0 || rect.height === 0)) { return; }
    var section = element.closest(".reveal .slides section");
    var backgrounds = slideBases();
    var fill = parseColours(style.webkitTextFillColor)[0];
    var clipped = fill && fill[3] === 0;
    layers(element, section ? section.parentElement : null).forEach(function (node) {
      if (node === element && ((!pseudo && clipped) || kind === "ring")) { return; }
      var own = paints(getComputedStyle(node));
      if (own.length === 0) { return; }
      var next = [];
      backgrounds.forEach(function (base) { own.forEach(function (paint) { next.push(over(paint, base)); }); });
      backgrounds = next;
    });
    var foregrounds;
    if (kind === "ring") {
      var drawn = style.outlineStyle !== "none" && parseFloat(style.outlineWidth) > 0;
      foregrounds = drawn ? parseColours(style.outlineColor) : [[0, 0, 0, 0]];
    } else if (kind === "mark") {
      foregrounds = parseColours(style.backgroundColor);
    } else {
      if (pseudo) {
        var pseudoPaint = paints(style);
        if (pseudoPaint.length > 0) {
          var stacked = [];
          backgrounds.forEach(function (base) { pseudoPaint.forEach(function (paint) { stacked.push(over(paint, base)); }); });
          backgrounds = stacked;
        }
      }
      foregrounds = clipped ? paints(style) : parseColours(style.color);
    }
    var lowest = Infinity;
    backgrounds.forEach(function (base) {
      foregrounds.forEach(function (fg) {
        lowest = fg[3] === 0 ? 0 : Math.min(lowest, ratio(fg[3] < 1 ? over(fg, base) : fg, base));
      });
    });
    var size = parseFloat(style.fontSize);
    var bold = parseInt(style.fontWeight, 10) >= 700;
    var threshold = kind === "mark" || kind === "ring" || size >= 24 || (bold && size >= 18.66) ? 3 : 4.5;
    // No colour was parsed, so no ratio was read: "unparsed" fails the check.
    lines.push([slide, "colour", name, lowest === Infinity ? "unparsed" : lowest.toFixed(2), threshold].join(" "));
  }

  // The background of a slide: in the print layout of a PDF export, Reveal.js
  // moves it into the page of the slide.
  function slideBackground(section) {
    var page = section.closest(".pdf-page");
    return page ? page.querySelector(".slide-background") : Reveal.getSlideBackground(section);
  }

  // The box of the motif that _vendor/quarto-kit/deck.scss draws in the ::after of
  // the background of a slide with the kit-motif class, in window pixels,
  // and the motif image.
  function motifBox(section) {
    var background = slideBackground(section);
    if (!background || !background.classList.contains("kit-motif")) { return null; }
    var style = getComputedStyle(background, "::after");
    if (style.content === "none") { return null; }
    var rect = background.getBoundingClientRect();
    var size = parseFloat(style.width);
    var top = rect.top + parseFloat(style.top);
    var right = rect.right - parseFloat(style.right);
    return { top: top, right: right, left: right - size, bottom: top + size, image: style.backgroundImage };
  }

  // The boxes of the shapes of the motif, in window pixels: the SVG of the
  // motif image laid over the motif box, measured, then removed.
  function motifShapes(section) {
    var box = motifBox(section);
    var match = box && /url\("data:image\/svg\+xml,(.*)"\)/.exec(box.image);
    if (!match) { return []; }
    var holder = document.createElement("div");
    holder.style.cssText = "position:fixed;margin:0;padding:0;pointer-events:none;left:" + box.left + "px;top:" +
      box.top + "px;width:" + (box.right - box.left) + "px;height:" + (box.bottom - box.top) + "px";
    holder.innerHTML = decodeURIComponent(match[1]);
    var svg = holder.firstElementChild;
    svg.setAttribute("width", "100%");
    svg.setAttribute("height", "100%");
    document.body.appendChild(holder);
    var rects = [].map.call(svg.querySelectorAll("path, rect, circle"), function (shape) {
      return shape.getBoundingClientRect();
    });
    holder.remove();
    return rects;
  }

  function measureBoxes(slide, section) {
    var scale = printing() ? 1 : Reveal.getScale();
    var origin = section.getBoundingClientRect();
    function add(name, rect) {
      lines.push([slide, name, (rect.left - origin.left) / scale, (rect.top - origin.top) / scale,
        (rect.right - origin.left) / scale, (rect.bottom - origin.top) / scale].join(" "));
    }
    motifShapes(section).forEach(function (rect) { add("shape", rect); });
    var walker = document.createTreeWalker(section, NodeFilter.SHOW_TEXT);
    for (var node = walker.nextNode(); node; node = walker.nextNode()) {
      if (!node.textContent.trim() || node.parentElement.closest("svg")) { continue; }
      var range = document.createRange();
      range.selectNodeContents(node);
      Array.prototype.forEach.call(range.getClientRects(), function (rect) {
        if (rect.width > 0 && rect.height > 0) { add("text", rect); }
      });
    }
    section.querySelectorAll("img").forEach(function (image) { add("text", image.getBoundingClientRect()); });
    if (section.classList.contains("kit-section")) {
      add("slide", section.getBoundingClientRect());
      Array.prototype.forEach.call(section.children, function (child) {
        var role = child.classList.contains("kit-section-number") ? "number" : child.tagName === "H1" ? "title" : "body";
        add(role, child.getBoundingClientRect());
      });
    }
  }

  // Focus a control as a keyboard user would, and read its focus ring.
  function measureRing(slide, name, element) {
    element.focus({ focusVisible: true });
    if (!element.matches(":focus-visible")) {
      lines.push([slide, "error", name + "_not_focus_visible"].join(" "));
      return;
    }
    measureColour(slide, name, element, null, "ring");
    element.blur();
  }

  // Facts of a code window, as "key=value" words that code_window_matches in
  // lib.sh compares with the look of the preset. A colour is named by every
  // token it equals, joined with "+". The same function is in
  // html-measure-components.js.
  function codeWindowFacts(win) {
    var bar = win.querySelector(".code-with-filename-file");
    var code = win.querySelector("div.sourceCode pre");
    function token(name) {
      var probe = document.createElement("span");
      probe.style.color = "var(--mc-" + name + ")";
      win.appendChild(probe);
      var colour = getComputedStyle(probe).color;
      probe.remove();
      return colour;
    }
    function named(colour, names) {
      return names.filter(function (name) { return token(name) === colour; }).join("+") || "other";
    }
    var behind = "none";
    for (var node = code; node && node !== win.parentElement; node = node.parentElement) {
      var colour = getComputedStyle(node).backgroundColor;
      if (colour !== "rgba(0, 0, 0, 0)" && colour !== "transparent") {
        behind = colour;
        break;
      }
    }
    var frame = getComputedStyle(win);
    var title = getComputedStyle(bar);
    var deco = getComputedStyle(bar, "::before");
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
  }

  function measureCorner(slide, section) {
    var rect = motifBox(section);
    if (!rect) { return; }
    var box = (section.closest(".pdf-page") || section).getBoundingClientRect();
    lines.push([slide, "corner", rect.top, window.innerWidth - rect.right].join(" "));
    lines.push([slide, "page-corner", rect.top - box.top, box.right - rect.right].join(" "));
  }

  // Canvas metrics of "H" in the label font give the cap height and the
  // ascent above the baseline; the first line box of the label gives the
  // baseline. The icon box is the ring only when the ring gap is 0.
  function measureCalloutLabels(slide, section) {
    var scale = printing() ? 1 : Reveal.getScale();
    section.querySelectorAll(".callout .callout-title").forEach(function (title) {
      var icon = title.querySelector(".callout-icon");
      var label = title.querySelector("p");
      if (!icon || !label) { return; }
      var walker = document.createTreeWalker(label, NodeFilter.SHOW_TEXT);
      var node = walker.nextNode();
      while (node && !(node.textContent.trim() && !node.parentElement.closest(".screen-reader-only"))) {
        node = walker.nextNode();
      }
      if (!node) { return; }
      var range = document.createRange();
      range.selectNodeContents(node);
      var line = range.getClientRects()[0];
      if (!line) { return; }
      var context = document.createElement("canvas").getContext("2d");
      context.font = getComputedStyle(node.parentElement).font;
      var metrics = context.measureText("H");
      var ring = icon.getBoundingClientRect();
      var ringStyle = getComputedStyle(icon, "::before");
      var ringSize = parseFloat(ringStyle.height);
      if (ringStyle.boxSizing === "content-box") {
        ringSize += parseFloat(ringStyle.borderTopWidth) + parseFloat(ringStyle.borderBottomWidth) +
          parseFloat(ringStyle.paddingTop) + parseFloat(ringStyle.paddingBottom);
      }
      var capMiddle = line.top / scale + metrics.fontBoundingBoxAscent - metrics.actualBoundingBoxAscent / 2;
      var ringMiddle = (ring.top + ring.height / 2) / scale;
      lines.push([slide, "calloutlabel", (capMiddle - ringMiddle).toFixed(2),
        Math.abs(ring.height / scale - ringSize).toFixed(2)].join(" "));
    });
  }

  function shown(element) {
    return getComputedStyle(element).display !== "none" && element.getClientRects().length > 0;
  }

  function measureChrome(slide, section) {
    var viewport = document.querySelector(".reveal-viewport");
    var states = viewport ? [].slice.call(viewport.classList).filter(function (name) { return name.indexOf("kit-") === 0; }) : [];
    lines.push([slide, "states", states.length ? states.join(",") : "-"].join(" "));
    lines.push([slide, "scrollview", Reveal.isScrollView() ? 1 : 0].join(" "));
    var sectionStyle = getComputedStyle(section);
    lines.push([slide, "pad", ["Top", "Right", "Bottom", "Left"].map(function (side) {
      return Math.round(parseFloat(sectionStyle["padding" + side]));
    }).join(",")].join(" "));
    var background = slideBackground(section);
    lines.push([slide, "ground", background ? getComputedStyle(background).backgroundImage.replace(/\s+/g, "") : "-"].join(" "));
    var paragraph = section.querySelector("p");
    lines.push([
      slide, "root",
      "radius=" + getComputedStyle(document.documentElement).getPropertyValue("--mc-radius").trim(),
      "ink=" + (paragraph ? getComputedStyle(paragraph).color.replace(/\s+/g, "") : "-"),
    ].join(" "));
    var heading = section.querySelector(":scope > :is(h1, h2)");
    if (heading) {
      var decorated = ["::before", "::after"].some(function (pseudo) {
        var content = getComputedStyle(heading, pseudo).content;
        return content !== "none" && content !== "normal";
      });
      lines.push([
        slide, "heading",
        "ratio=" + (parseFloat(getComputedStyle(heading).fontSize) / parseFloat(getComputedStyle(section).fontSize)).toFixed(2),
        "decor=" + (decorated ? 1 : 0),
      ].join(" "));
    }
    section.querySelectorAll(".kit-title-logo img").forEach(function (image) {
      if (shown(image)) { lines.push([slide, "logo", image.className].join(" ")); }
    });
    if (printing()) {
      measurePrintPage(slide, section);
      return;
    }
    var number = document.querySelector(".reveal .slide-number");
    if (number && shown(number)) {
      var rect = number.getBoundingClientRect();
      lines.push([slide, "slidenumber", rect.top, window.innerHeight - rect.bottom].join(" "));
    }
  }

  // The footer slots: for each slot, whether its text shows whole (1) or is
  // cut (0), and its number of lines; then whether every slot lies inside the
  // footer row (1) or not (0), and whether two slots with text overlap (1)
  // or not (0).
  function footerSlots(footer) {
    var inRow = 1;
    var boxes = [];
    var fields = ["left", "centre", "right"].map(function (name) {
      var slot = footer.querySelector(".kit-slot-" + name);
      if (!slot) { return name + "=-"; }
      var text = slot.querySelector(".kit-slot-text") || slot;
      var whole = text.scrollWidth <= text.clientWidth + 1 && text.scrollHeight <= text.clientHeight + 1;
      var box = slot.getBoundingClientRect();
      if (box.width > 0) {
        if (!insideBox(slot, footer)) { inRow = 0; }
        if (slot.textContent.trim() !== "") { boxes.push(box); }
      }
      var height = parseFloat(getComputedStyle(text).lineHeight) || 1;
      var lines = text.textContent.trim() === "" ? 0 : Math.round(text.getBoundingClientRect().height / height);
      return name + "=" + (whole ? 1 : 0) + "/" + lines;
    });
    var overlap = 0;
    for (var i = 1; i < boxes.length; i++) {
      if (boxes[i].left < boxes[i - 1].right - 0.5) { overlap = 1; }
    }
    return fields.concat("inrow=" + inRow, "overlap=" + overlap);
  }

  // Fit of the deck chrome and content: children above the footer, a table
  // inside the content box, an inline code that stays on one line, and the
  // footer logo that shows whole, in the ink for the background.
  function measureFit(slide, section) {
    var scale = printing() ? 1 : Reveal.getScale();
    var origin = section.getBoundingClientRect();
    var footer = document.querySelector(".reveal > .footer.kit-footer");
    var bottom = 0;
    Array.prototype.forEach.call(section.children, function (child) {
      if (shown(child)) { bottom = Math.max(bottom, child.getBoundingClientRect().bottom); }
    });
    if (footer && shown(footer)) {
      lines.push([slide, "fit", ((bottom - origin.top) / scale).toFixed(1),
        ((footer.getBoundingClientRect().top - origin.top) / scale).toFixed(1)].join(" "));
      var slot = footer.querySelector(".kit-slot-right");
      var logos = Array.prototype.filter.call(footer.querySelectorAll(".kit-footer-logo img"), shown);
      if (slot && logos.length > 0) {
        var box = slot.getBoundingClientRect();
        var image = logos[0].getBoundingClientRect();
        var inside = image.width > 0 && image.left >= box.left - 0.5 && image.right <= box.right - (parseFloat(getComputedStyle(slot).paddingRight) || 0) + 2;
        lines.push([slide, "footerlogo", inside ? 1 : 0, logos[0].classList.contains("kit-logo-dark") ? "dark" : logos[0].classList.contains("kit-logo-light") ? "light" : "single",
          document.querySelector(".reveal").classList.contains("has-dark-background") ? 1 : 0].join(" "));
      }
      lines.push([slide, "footerslots"].concat(footerSlots(footer)).join(" "));
    }
    var right = null;
    section.querySelectorAll("table").forEach(function (table) {
      var edge = table.getBoundingClientRect().right;
      right = right === null ? edge : Math.max(right, edge);
    });
    if (right !== null) {
      var padding = parseFloat(getComputedStyle(section).paddingRight) || 0;
      lines.push([slide, "tablefit", ((right - origin.left) / scale).toFixed(1),
        ((origin.right - origin.left) / scale - padding).toFixed(1)].join(" "));
    }
    var split = 0;
    var checked = 0;
    section.querySelectorAll("p").forEach(function (paragraph) {
      var codes = paragraph.querySelectorAll("code");
      if (codes.length === 0) { return; }
      var saved = paragraph.style.width;
      for (var width = 300; width <= 1100; width += 3) {
        paragraph.style.width = width + "px";
        checked += 1;
        if (Array.prototype.some.call(codes, function (code) { return code.getClientRects().length > 1; })) { split += 1; }
      }
      paragraph.style.width = saved;
    });
    if (checked > 0) { lines.push([slide, "codewrap", split, checked].join(" ")); }
  }

  function measureTabs(slide, section) {
    var scale = printing() ? 1 : Reveal.getScale();
    section.querySelectorAll('[role="tablist"]').forEach(function (list) {
      var tab = list.querySelector('[role="tab"][aria-selected="true"]');
      if (!tab) { return; }
      var bar = list.getBoundingClientRect();
      var box = tab.getBoundingClientRect();
      var style = getComputedStyle(list);
      lines.push([slide, "tabbar",
        ((box.top - bar.top) / scale - parseFloat(style.borderTopWidth)).toFixed(1),
        ((bar.bottom - box.bottom) / scale - parseFloat(style.borderBottomWidth)).toFixed(1)].join(" "));
    });
  }

  // Focus the slide as revealjs-a11y does on a change of slide.
  function measureSlideFocus(slide, section) {
    var tabindex = section.getAttribute("tabindex");
    section.setAttribute("tabindex", "-1");
    section.focus({ focusVisible: true, preventScroll: true });
    lines.push([slide, "slidefocus", section.matches(":focus-visible") ? getComputedStyle(section).outlineStyle : "not-focused"].join(" "));
    section.blur();
    if (tabindex === null) { section.removeAttribute("tabindex"); } else { section.setAttribute("tabindex", tabindex); }
  }

  function squash(text, joiner) {
    var value = (text || "").trim().replace(/\s+/g, joiner);
    return value === "" ? "-" : value;
  }

  function slotGap(footer) {
    var left = footer.querySelector(".kit-slot-left");
    var right = footer.querySelector(".kit-slot-right");
    if (!left || !right) { return "-"; }
    return Math.round(right.getBoundingClientRect().height - left.getBoundingClientRect().height);
  }

  // Whether the box of an element lies inside the box of another, within 0.5 pixel.
  function insideBox(inner, outer) {
    var a = inner.getBoundingClientRect();
    var b = outer.getBoundingClientRect();
    return a.width > 0 && a.left >= b.left - 0.5 && a.right <= b.right + 0.5 && a.top >= b.top - 0.5 && a.bottom <= b.bottom + 0.5;
  }

  function measurePrintPage(slide, section) {
    var page = section.closest(".pdf-page");
    if (!page) { return; }
    var footer = page.querySelector(":scope > .footer");
    var footerShown = footer !== null && shown(footer);
    var number = page.querySelector(".slide-number");
    var centre = footerShown ? footer.querySelector(".kit-slot-centre") : null;
    var numberSlot = number ? number.closest(".kit-slot-right") : null;
    lines.push([
      slide, "printpage",
      "footer=" + (footerShown ? 1 : 0),
      "dark=" + (footerShown && footer.classList.contains("has-dark-background") ? 1 : 0),
      "number=" + (number && shown(number) ? squash(number.textContent, "") : "-"),
      "centre=" + (centre ? squash(centre.textContent, "_") : "-"),
      "numberslot=" + (numberSlot ? 1 : 0),
      "numbervisible=" + (numberSlot && insideBox(number, numberSlot) ? 1 : 0),
      "slotgap=" + (footerShown ? slotGap(footer) : "-"),
      "numbercolour=" + (footerShown && number && shown(number) && getComputedStyle(number).color === getComputedStyle(footer).color ? 1 : 0)
    ].join(" "));
  }

  function measureSlide(slide) {
    var section = document.getElementById(slide);
    measureBoxes(slide, section);
    measureCorner(slide, section);
    measureChrome(slide, section);
    measureCalloutLabels(slide, section);
    measureFit(slide, section);
    measureTabs(slide, section);
    if (!printing()) { measureSlideFocus(slide, section); }
    var targets = [
      [".kit-kicker", null, "text"],
      [".kit-section-number", null, "text"],
      ["figure.mc-quote", "::before", "text"],
      ["figcaption.mc-quote-attribution", "::before", "text"],
      ["figcaption.mc-quote-attribution", null, "text"],
      [".kit-ws-head", null, "text"],
      [".code-with-filename-file>pre", null, "text"],
      ["code.sourceCode>span,code.sourceCode>span>span", null, "text"],
    ];
    targets.forEach(function (target) {
      section.querySelectorAll(target[0]).forEach(function (element) {
        measureColour(slide, target[0] + (target[1] || ""), element, target[1], target[2]);
      });
    });
    var footer = document.querySelector(".reveal > .footer.kit-footer");
    if (footer && getComputedStyle(footer).display !== "none") {
      footer.querySelectorAll(".kit-slot").forEach(function (slot) {
        var position = (slot.className.match(/kit-slot-(left|centre|right)/) || [null, "slot"])[1];
        if (slot.textContent.trim()) { measureColour(slide, "footer-" + position, slot, null, "text"); }
      });
    }
    var number = document.querySelector(".reveal .slide-number");
    if (number && getComputedStyle(number).display !== "none" && number.textContent.trim()) {
      measureColour(slide, "slide-number", number, null, "text");
    }
    var menu = document.querySelector(".reveal .slide-menu-button .fa-bars");
    if (menu && getComputedStyle(menu.closest(".slide-menu-button")).display !== "none") {
      measureColour(slide, "menu-button", menu, "::before", "mark");
      measureRing(slide, "menu-button-ring", menu.closest("a"));
    }
    var numberLink = document.querySelector(".reveal .slide-number a");
    if (numberLink && getComputedStyle(number).display !== "none") {
      measureRing(slide, "slide-number-ring", numberLink);
    }
    // The space between two workshop blocks side by side.
    var cards = Array.prototype.slice.call(section.querySelectorAll(".kit-ws-label"));
    if (cards.length >= 2) {
      var first = cards[0].getBoundingClientRect();
      var second = cards[1].getBoundingClientRect();
      if (Math.abs(first.top - second.top) < 2) {
        lines.push([slide, "cardgap", (second.left - first.right).toFixed(1)].join(" "));
      }
    }
    section.querySelectorAll(".code-with-filename").forEach(function (win) {
      lines.push([slide, "codewindow", codeWindowFacts(win)].join(" "));
    });
    section.querySelectorAll("a[href]").forEach(function (link) {
      measureRing(slide, "link-ring", link);
    });
  }

  function next(slides) {
    if (slides.length === 0) {
      var out = document.createElement("pre");
      out.id = "mc-probe";
      out.textContent = lines.join("\n");
      document.body.appendChild(out);
      return;
    }
    var slide = slides[0];
    // The print layout shows every slide at once, so it is measured with no
    // timer; a slide in the presentation layout is measured once Reveal.js has
    // moved to it.
    if (printing()) {
      measure(slide);
      next(slides.slice(1));
      return;
    }
    var indices = Reveal.getIndices(document.getElementById(slide));
    Reveal.slide(indices.h, indices.v);
    // Scroll view moves to a slide by scrolling, which takes longer than a
    // jump between slides.
    setTimeout(function () {
      measure(slide);
      next(slides.slice(1));
    }, Reveal.isScrollView() ? 1000 : 300);
  }

  function measure(slide) {
    try {
      measureSlide(slide);
    } catch (error) {
      lines.push([slide, "error", String(error).replace(/\s+/g, "_")].join(" "));
    }
  }

  function printing() {
    return /[?&]print-pdf/.test(location.search);
  }

  // Reveal.js lays out a PDF export in animation frames, and a headless browser
  // run on virtual time never draws them. Do what it does to each slide: put it
  // in a page of the slide height, with the slide width and no offset.
  function paginate() {
    var width = Reveal.getConfig().width;
    var height = Reveal.getConfig().height;
    if (document.querySelector(".pdf-page")) { return; }
    document.querySelectorAll(".reveal .slides section:not(.stack)").forEach(function (slide) {
      var page = document.createElement("div");
      page.className = "pdf-page";
      page.style.height = height + "px";
      slide.parentNode.insertBefore(page, slide);
      page.appendChild(slide);
      slide.style.left = "0px";
      slide.style.top = "0px";
      slide.style.width = width + "px";
    });
    void document.body.offsetHeight;
  }

  // Reveal.js lays out the print view in animation frames, then fires
  // pdf-ready; a run in real time sees it. A run that never sees it pages the
  // slides itself after the wait.
  function waitPrint() {
    var deadline = Date.now() + 15000;
    return new Promise(function (resolve) {
      (function poll() {
        if (printReady || Date.now() > deadline) {
          resolve();
        } else {
          setTimeout(poll, 100);
        }
      })();
    });
  }

  function wait() {
    if (window.Reveal && Reveal.isReady()) {
      document.fonts.ready.then(function () {
        if (printing()) {
          return waitPrint();
        }
      }).then(function () {
        if (printing()) {
          lines.push(["print", printReady ? "real" : "fake"].join(" "));
          if (!printReady) { paginate(); }
          var deckFooter = document.querySelector(".reveal > .footer");
          lines.push(["print", "deckfooter", deckFooter && shown(deckFooter) ? 1 : 0].join(" "));
          // The print layout shows every slide at once, so fonts of the
          // slides load only after the first layout.
          return document.fonts.ready;
        }
      }).then(function () { next(window.MC_PROBE_SLIDES.slice()); });
    } else {
      setTimeout(wait, 50);
    }
  }
  wait();
})();

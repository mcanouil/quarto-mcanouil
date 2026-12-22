/**
 * Deck script of the Reveal.js format: footer of each PDF page, slide states
 * in scroll view, and tables that fit their slide.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
(() => {
  "use strict";

  const statesOf = (element) => (element.dataset.state || "").split(" ").filter(Boolean);

  // A PDF export puts each slide on its own page, but Quarto draws one fixed
  // footer for the whole deck, and Reveal.js draws the slide number of each
  // page outside it. This gives each page a copy of the footer of its slide,
  // or else of the deck, with the slide number of the page at the end of the
  // right slot. A slide with `data-footer="false"` gets no footer. In print,
  // Reveal.js drops `has-dark-background` from some slides, so the `kit-dark`
  // state of the slide also gives the dark colours of the footer.
  // Remove when: never.
  const paginate = () => {
    const deckFooter = document.querySelector(".reveal > .footer.footer-default");
    document.querySelectorAll(".reveal .slides .pdf-page").forEach((page) => {
      const slide = page.querySelector(":scope > section");
      if (!slide || page.querySelector(":scope > .footer") || slide.dataset.footer === "false") return;
      const source = slide.querySelector(".footer") || deckFooter;
      if (!source) return;
      const footer = source.cloneNode(true);
      const dark = statesOf(slide).includes("kit-dark") || slide.classList.contains("has-dark-background");
      footer.classList.toggle("has-dark-background", dark);
      const number = page.querySelector(":scope > .slide-number, :scope > .slide-number-pdf");
      const place = footer.querySelector(".kit-slot-page");
      if (number && place) place.appendChild(number);
      page.appendChild(footer);
    });
  };

  // Reveal.js 5.1.0 to 6.0.2 never puts the `data-state` of the current
  // slide on the viewport in scroll view, so the states of the slide shown
  // before scroll view stay on every slide. This puts the states of the
  // current slide on the viewport. It reads the states of the deck at each
  // change, because a slide can join the deck later.
  // Upstream: https://github.com/hakimel/reveal.js/issues/3965
  // Remove when: the minimum Quarto version bundles a Reveal.js with the fix.
  const watchStates = () => {
    const sync = () => {
      if (!Reveal.isScrollView()) return;
      const slide = Reveal.getCurrentSlide();
      if (!slide) return;
      const all = new Set([...Reveal.getSlidesElement().querySelectorAll("section[data-state]")].flatMap(statesOf));
      const viewport = Reveal.getViewportElement();
      const current = statesOf(slide);
      all.forEach((state) => viewport.classList.toggle(state, current.includes(state)));
    };
    let frame = 0;
    sync();
    Reveal.on("slidechanged", sync);
    window.addEventListener("resize", () => {
      if (frame) return;
      frame = requestAnimationFrame(() => {
        frame = 0;
        sync();
      });
    });
  };

  // A slide has no scroll bar, so a table wider than the content box of its
  // slide is cut at the edge. This shrinks the text of such a table, a step at
  // a time because the cell padding does not scale, until the table fits or
  // the text is at 45 % of its size. A slide that is not shown has no layout,
  // so each slide is fitted when it is shown, and each page in a PDF export.
  const fitTables = (root) => {
    root.querySelectorAll("table").forEach((table) => {
      const slide = table.closest("section");
      if (!slide || table.offsetWidth === 0) return;
      const style = getComputedStyle(slide);
      const limit = slide.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
      let size = 100;
      table.style.fontSize = "";
      for (let step = 0; step < 4 && table.offsetWidth > limit && size > 45; step++) {
        size = Math.max(45, (size * limit) / table.offsetWidth - 0.5);
        table.style.fontSize = `${size}%`;
      }
    });
  };

  if (!window.Reveal) return;
  // This script loads after Reveal.initialize, so pdf-ready can fire before
  // the listener exists. paginate skips a page that has a footer.
  const printPages = () => {
    paginate();
    fitTables(document);
  };
  Reveal.on("pdf-ready", printPages);
  if (Reveal.isPrintView()) printPages();
  const run = () => {
    watchStates();
    const fitCurrent = () => {
      const slide = Reveal.getCurrentSlide();
      if (slide) fitTables(slide);
    };
    Reveal.on("slidechanged", fitCurrent);
    document.fonts.ready.then(fitCurrent);
  };
  const start = () => {
    if (Reveal.isReady()) run();
    else Reveal.on("ready", run);
  };

  if (document.readyState === "complete") start();
  else window.addEventListener("load", start);
})();

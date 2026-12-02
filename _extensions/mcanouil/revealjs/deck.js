/**
 * mcanouil - deck script of the Reveal.js format
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
(() => {
  "use strict";

  // A PDF export puts each slide on its own page, but Quarto draws one fixed
  // footer for the whole deck, and Reveal.js draws the slide number of each
  // page outside it. This gives each page a copy of the footer of its slide,
  // or else of the deck, with the slide number of the page at the end of the
  // right slot. A slide with `data-footer="false"` gets no footer.
  // Remove when: never.
  const paginate = () => {
    const deckFooter = document.querySelector(".reveal > .footer.footer-default");
    document.querySelectorAll(".reveal .slides .pdf-page").forEach((page) => {
      const slide = page.querySelector(":scope > section");
      if (!slide || page.querySelector(":scope > .footer") || slide.dataset.footer === "false") return;
      const source = slide.querySelector(".footer") || deckFooter;
      if (!source) return;
      const footer = source.cloneNode(true);
      footer.classList.toggle("has-dark-background", slide.classList.contains("has-dark-background"));
      const number = page.querySelector(":scope > .slide-number");
      const place = footer.querySelector(".mc-slot-page");
      if (number && place) place.appendChild(number);
      page.appendChild(footer);
    });
  };

  const start = () => {
    if (!window.Reveal) return;
    Reveal.on("pdf-ready", paginate);
    if (Reveal.isPrintView() && document.querySelector(".reveal .slides .pdf-page")) paginate();
  };

  if (document.readyState === "complete") start();
  else window.addEventListener("load", start);
})();

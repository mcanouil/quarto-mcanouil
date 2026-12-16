// The back-to-top scroll handling of Quarto 1.12, from quarto-nav.js of
// quarto-cli v1.12.3, for the "link" mode of measure() in html.sh. That mode
// gives the link a temporary id, so the Quarto 1.13 script adds no handlers to
// it; this script gives the id back before the document script patches it.
// Remove when: the minimum Quarto version includes quarto-cli#15494.
//
// @license MIT
// @copyright 2020-2024 Posit Software, PBC (the scroll handling, from quarto-cli)
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil
document.addEventListener("DOMContentLoaded", () => {
  const link = document.getElementById("kit-quarto-1-12-back-to-top");
  if (!link) return;
  link.id = "quarto-back-to-top";
  let lastScrollTop = window.scrollY;
  document.addEventListener("scroll", () => {
    const scrollTop = window.scrollY;
    if (scrollTop - 5 > lastScrollTop) {
      link.style.display = "none";
      lastScrollTop = Math.max(scrollTop, 0);
    } else if (scrollTop < lastScrollTop - 35) {
      link.style.display = "inline-block";
      lastScrollTop = Math.max(scrollTop, 0);
    }
    if (scrollTop <= 0) {
      link.style.display = "none";
    } else if (window.innerHeight + scrollTop >= document.documentElement.scrollHeight - 1) {
      link.style.display = "inline-block";
    }
  });
});

// The back-to-top handling of Quarto 1.12, for the "link" mode of measure() in
// html.sh. That mode writes the link of Quarto 1.12 in place of the button of
// Quarto 1.13, with a temporary id, so that the Quarto 1.13 script finds no
// button and adds none of its own handlers. This script runs after it, gives
// the link its id back, and hides and shows it on scroll as Quarto 1.12 does,
// before the document script patches it.
//
// @license MIT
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

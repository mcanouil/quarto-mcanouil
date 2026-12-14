// Measures of the ARIA roles that the document script repairs, posted to the
// parent frame as JSON. Run by measure() in html.sh.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil
window.addEventListener("load", () => {
  const out = {
    marginEntries: document.querySelectorAll(".column-margin .csl-entry").length,
    listedEntry: document.getElementById("listed-entry")?.getAttribute("role") ?? null,
    citeAsEntries: document.querySelectorAll(".quarto-appendix-citeas.csl-entry").length,
    // Every orphan listitem but the one that the author writes on purpose.
    orphans: [...document.querySelectorAll('[role="listitem"]:not(#author-orphan)')].filter(
      (el) => el.parentElement?.getAttribute("role") !== "list",
    ).length,
    authorItem: document.getElementById("author-item")?.getAttribute("role") ?? null,
    authorOrphan: document.getElementById("author-orphan")?.getAttribute("role") ?? null,
  };
  parent.postMessage(JSON.stringify(out), "*");
});

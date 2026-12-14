// Measures of the ARIA roles that the document script repairs, posted to the
// parent frame as JSON. Run by measure() in html.sh.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil
window.addEventListener("load", () => {
  const orphan = (el) => el.parentElement?.getAttribute("role") !== "list";
  const out = {
    cslEntries: document.querySelectorAll(".csl-entry").length,
    cslOrphans: [...document.querySelectorAll('.csl-entry[role="listitem"]')].filter(orphan).length,
    authorItem: document.getElementById("author-item")?.getAttribute("role") ?? null,
    authorOrphan: document.getElementById("author-orphan")?.getAttribute("role") ?? null,
  };
  parent.postMessage(JSON.stringify(out), "*");
});

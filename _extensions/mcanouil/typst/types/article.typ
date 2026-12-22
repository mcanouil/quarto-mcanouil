// mcanouil - article
// The article document type: a single text column with a wide outer margin for
// margin notes, the title block and the abstract box on page 1 under the corner
// motif, and numbered references. The Lua glue adds the end matter after the
// references: the funding, the CRediT table and the citation.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Side of the corner motif on page 1 of an article. It is narrower than the
// outer margin (58 mm with its gap to the text and to the page edge), so the
// text column never meets it; only a margin note can, see motif-keep-out().
#let mc-article-motif-size = 52mm

// Answer a reservation in the margin column of page 1: an invisible note, at the
// top of the text area, as tall as the shapes of the corner motif and their gap.
// Margin notes shift down to keep clear of it, so no note sits on the motif.
#let motif-keep-out() = {
  let height = mc-motif-clearance(mc-article-motif-size)
  if height > 0pt {
    marginalia.note(counter: none, alignment: "top", shift: false, keep-order: true, pdf.artifact(block(height: height)))
  }
}

// Answer an article.
// - meta: the document, see mcanouil-document().
// - body: the content of the document.
#let mc-article(meta, body) = {
  set heading(numbering: "1.1")
  set footnote.entry(separator: none)
  // The margin note column widens the page margins; the header and the footer keep the document margins.
  let frame = (left: mc-page-margin.left, right: mc-page-margin.right)
  show: mc-page.with(meta, corner: mc-corner(top + right, mc-article-motif-size), margin: auto, frame: frame)
  motif-keep-out()
  mc-title-block(meta)
  body
}

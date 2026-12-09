// mcanouil - report
// The report document type. Compact layout: no cover, the title block, the
// abstract and the body start on page 1, and level 1 headings run inline.
// Full layout: a cover, the table of contents, a divider page and a contents
// page for each chapter, the body, and a closing page, from the common
// partials in the mcanouil look.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Side of the corner motif on page 1 of a compact report.
#let mc-first-page-motif-size = 80mm

// Side of the corner motif of the cover: 80% of the page width.
#let mc-cover-motif-size = 168mm

// Side of the corner motif of a chapter divider: the page width.
#let mc-divider-motif-size = 210mm

// Size of the chapter number of a divider page.
#let mc-chapter-number-size = 7em

// Answer a compact report.
// - meta: the document, see mcanouil-document().
// - body: the content of the document.
#let mc-report-compact(meta, body) = {
  show: mc-page.with(meta, corner: mc-corner(top + right, mc-first-page-motif-size))
  mc-title-block(meta, kicker: kit-label("mcanouil-report"), room: mc-motif-room(mc-first-page-motif-size))
  body
}

// Answer a level 1 heading that kit-chapter() leaves as it is: an unnumbered
// heading, such as the references, the contents title or the closing title,
// shows its title in large type. A nested heading stays as it is.
// - it: the heading.
#let mc-unnumbered-chapter(it) = {
  if it.numbering == none and it.bookmarked != true {
    block(below: 1em, text(size: 1.9em, weight: "bold", it.body))
  } else {
    it
  }
}

// Answer a full report.
// - meta: the document, see mcanouil-document().
// - body: the content of the document.
#let mc-report-full(meta, body) = {
  let rights = meta.at("rights", default: none)
  let title-meta = mc-title-meta(meta)
  let divider = (
    ground: "ground",
    rule: "gilded",
    clearance: mc-motif-clearance(mc-divider-motif-size),
    motif: mc-corner(top + right, mc-divider-motif-size, dark: true),
  )
  set heading(numbering: "1.1")
  show heading.where(level: 1): mc-unnumbered-chapter
  show: mc-page.with(meta)
  show: kit-chapters.with(settings: (
    dividers: true,
    chapter-contents: true,
    depth: meta.chapter-toc-depth,
    rule: "gilded",
    divider: divider + (number-size: mc-chapter-number-size),
    part: divider + (kicker: none),
  ))
  v(mc-motif-clearance(mc-cover-motif-size))
  kit-cover(
    title-meta + (rights: rights),
    settings: (motif: mc-corner(top + right, mc-cover-motif-size), bottom: 1fr, terminal: mc-terminal),
    title-settings: mc-title-settings + mc-photo-settings(meta) + (kicker: kit-label("mcanouil-report"), title-size: 2.6em),
  )
  if title-meta.abstract != none {
    kit-abstract(title-meta, settings: mc-title-settings)
    pagebreak()
  }
  kit-contents(depth: meta.at("toc-depth", default: 2), title: kit-label("mcanouil-contents"))
  body
  pagebreak(weak: true)
  kit-page-surface("closing", footer: if rights != none { align(center, rights) }, background: none)
  let fonts = meta.fonts
  let labels = (:)
  for key in ("contact", "licence", "colophon", "typeset", "fonts") {
    labels.insert(key, kit-label("kit-closing-" + key))
  }
  let document-rights = (meta.at("copyright", default: none), meta.at("licence", default: none)).filter(it => it != none)
  context kit-closing-page(kit-closing-data.final(), settings: (
    rule: "gilded",
    fonts: (fonts.base.first(), fonts.headings.first(), fonts.monospace.first()),
    labels: labels,
    authors: meta.at("authors", default: ()),
    document-rights: if document-rights.len() > 0 { document-rights.join(linebreak()) },
  ))
}

// Answer a report in its layout, compact or full.
// - meta: the document, see mcanouil-document().
// - body: the content of the document.
#let mc-report(meta, body) = {
  if meta.layout == "full" { mc-report-full(meta, body) } else { mc-report-compact(meta, body) }
}

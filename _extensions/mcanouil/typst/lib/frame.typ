// mcanouil - Typst page frame
// The page margins, the corner motif of the preset and the room the title
// block keeps beside it, the title block of the report, article and workshop
// types, and their page set-up on the common kit-page(): the header and
// footer slots, the page number line and the gilded left edge.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Page margins of every document type.
#let mc-page-margin = (top: 25mm, bottom: 25mm, left: 20mm, right: 20mm)

// Space kept between the shapes of a corner motif and the text.
#let mc-motif-gap = 3mm

// Answer the corner motif of the preset, placed in its page corner so that
// it bleeds to both edges, as an artefact. Place it in the page background.
// - corner: page corner, for example top + right.
// - size: side of the square motif.
// - dark: true on a dark surface; auto follows the render scheme.
// - dx, dy: offset from the corner.
// - paint: one colour for every shape, or auto for the accent colours.
// - strength: factor of the shape opacities, or auto for the scheme.
#let mc-corner(corner, size, dark: auto, dx: 0pt, dy: 0pt, paint: auto, strength: auto) = kit-motif(
  mc-motif.name,
  mc-motif.shapes,
  paint,
  size,
  corner: corner,
  dx: dx,
  dy: dy,
  dark: dark,
  strength: strength,
)

// Answer the extent of the shapes of the motif of the preset, in the units
// of its 100 by 100 view box: `left` is the least x and `bottom` the greatest
// y of any shape.
#let mc-motif-extent() = {
  let xs = ()
  let ys = ()
  for shape in mc-motif.shapes {
    if shape.kind == "polygon" {
      xs += shape.points.chunks(2).map(it => it.at(0))
      ys += shape.points.chunks(2).map(it => it.at(1))
    } else if shape.kind == "rect" {
      xs += (shape.x, shape.x + shape.size)
      ys += (shape.y, shape.y + shape.size)
    } else if shape.kind == "quarter" {
      xs += (shape.x, shape.x + shape.r)
      ys += (shape.y - shape.r, shape.y)
    } else {
      xs += (shape.x - shape.r, shape.x + shape.r)
      ys += (shape.y - shape.r, shape.y + shape.r)
    }
  }
  (left: calc.min(..xs), bottom: calc.max(..ys))
}

// Answer the room that the title block keeps for a corner motif in the top
// right corner of page 1, see kit-beside-motif(): `width`, the width that
// the shapes take beside the text, and `bottom`, the distance from the top of
// the page to below the shapes.
// - size: side of the motif.
#let mc-motif-room(size) = {
  let extent = mc-motif-extent()
  (
    width: calc.max(0pt, size * (100 - extent.left) / 100 + mc-motif-gap - mc-page-margin.right),
    bottom: size * extent.bottom / 100 + mc-motif-gap,
  )
}

// Answer the space from the top margin to below the shapes of a corner motif
// in the top right corner of a page.
// - size: side of the motif.
#let mc-motif-clearance(size) = calc.max(0pt, size * mc-motif-extent().bottom / 100 + mc-motif-gap - mc-page-margin.top)

// Answer the space that moves the text below the corner motif, when the title
// block ends above the bottom of the shapes of the motif. The space is a block
// and not a `v`: a `v` after the context moves the position that the context
// reads, so the layout never settles.
// - room: room of the motif, from mc-motif-room(), or none.
#let mc-clear-motif(room) = context {
  let position = here().position()
  if room != none and position.page == 1 and position.y < room.bottom {
    block(width: 100%, height: room.bottom - position.y, above: 0pt, below: 0pt)
  }
}

// Settings of kit-title-block() in the mcanouil look: the kicker, the title,
// a gilded rule, one line for each author with numbered affiliations below
// and an ORCID badge named for the author, the mark legends, the abstract on
// the tint and the keywords on one line.
#let mc-title-settings = (
  photos: false,
  grid: false,
  lines: true,
  orcid-alt: kit-label("kit-author-orcid-profile"),
  doi: false,
  keywords: "line",
  abstract: "plain",
  rule: "gilded",
  title-size: 1.9em,
)

// Answer the document as the title block reads it, see kit-title-block().
// - meta: the document, see mcanouil-document().
#let mc-title-meta(meta) = (
  title: meta.at("title", default: none),
  subtitle: meta.at("subtitle", default: none),
  date: meta.at("date", default: none),
  abstract: meta.at("abstract", default: none),
  keywords: meta.at("keywords", default: ()),
  authors: meta.at("authors", default: ()),
  logo: mc-logo(height: 2.4em),
  font: meta.fonts.headings,
)

// Answer the title block of page 1, kept clear of the corner motif, and the
// space that moves the text below the motif.
// - meta: the document, see mcanouil-document().
// - kicker: text above the title, or none.
// - room: room of the corner motif, from mc-motif-room(), or none.
#let mc-title-block(meta, kicker: none, room: none) = {
  kit-title-block(mc-title-meta(meta), settings: mc-title-settings + (kicker: kicker, motif-room: room))
  mc-clear-motif(room)
}

// Set up the pages of a report, an article or a workshop: the header and
// footer slots, the page number on a line of its own when no slot names it,
// and the gilded left edge of body pages. Page 1 can show a corner motif in
// place of the header and the edge.
// - meta: the document, see mcanouil-document().
// - corner: corner motif of page 1, from mc-corner(), or none.
// - margin: page margins, or auto to keep the margins that the page has, for
//   example those of the margin notes of an article.
// - body: the content of the document.
#let mc-page(meta, corner: none, margin: mc-page-margin, body) = {
  let footer = if meta.page-line { stack(spacing: 7pt, meta.footer, align(center, kit-page-number())) } else { meta.footer }
  show: kit-page.with(margin: margin, header: meta.header, footer: footer, edge: "gilded")
  if corner != none { kit-page-surface("first", background: corner) }
  body
}

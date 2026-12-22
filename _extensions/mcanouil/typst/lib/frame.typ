// mcanouil - Typst page frame
// The page margins, the corner motif of the preset and the room the title
// block keeps beside it, the title block of the report, article and workshop
// types, and their page set-up on the common kit-page(): the header and
// footer slots, the page number line and the gilded left edge.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Paper size of the report, article, workshop and memo types: the Quarto
// `papersize` option, A4 by default.
#let mc-paper = "$if(papersize)$$papersize$$else$a4$endif$"

// Page margins of the report, article, workshop and memo types: 25 mm at the
// top and bottom and 20 mm at the sides, which the Quarto `margin` option
// changes. Its keys are those of the Typst page margin: `x`, `y`, `top`,
// `bottom`, `left`, `right` and `rest`; a side key wins over `x`, `y` and
// `rest`.
#let mc-page-margin = {
  let given = (:)
$for(margin/pairs)$
  given.insert("$margin.key$", $margin.value$)
$endfor$
  let margin = (top: 25mm, bottom: 25mm, left: 20mm, right: 20mm)
  let sides-of = (
    rest: ("top", "bottom", "left", "right"),
    x: ("left", "right"),
    y: ("top", "bottom"),
    top: ("top",),
    bottom: ("bottom",),
    left: ("left",),
    right: ("right",),
  )
  for key in ("rest", "x", "y", "top", "bottom", "left", "right") {
    if key in given { for side in sides-of.at(key) { margin.insert(side, given.at(key)) } }
  }
  margin
}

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
  let bottom(shape) = if shape.kind == "polygon" {
    calc.max(..shape.points.chunks(2).map(it => it.at(1)))
  } else if shape.kind == "rect" {
    shape.y + shape.size
  } else if shape.kind == "quarter" {
    shape.y
  } else {
    shape.y + shape.r
  }
  (
    left: kit-motif-clearance(mc-motif.shapes, ((0, 100),)).first(),
    bottom: calc.max(..mc-motif.shapes.map(bottom)),
  )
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
#let mc-motif-clearance(size) = calc.max(0pt, mc-motif-room(size).bottom - mc-page-margin.top)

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

// Whether the title shows the terminal prompt and cursor: always for the
// terminal preset.
#let mc-terminal = kit-preset == "terminal"

// Settings of kit-title-block() in the mcanouil look: the kicker, the title,
// a gilded rule, one line for each author with numbered affiliations below
// and an ORCID badge named for the author, the mark legends, the abstract on
// the tint, the keywords on one line, and the terminal decoration.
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
  terminal: mc-terminal,
)

// Answer the title block settings of the `photos` option: the common title
// block shows photos only in its author grid, so photos turn the grid on.
// - meta: the document, see mcanouil-document().
#let mc-photo-settings(meta) = if meta.photos { (photos: true, grid: true) } else { (:) }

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
  kit-title-block(mc-title-meta(meta), settings: mc-title-settings + mc-photo-settings(meta) + (kicker: kicker, motif-room: room))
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
// - frame: header and footer frame, see kit-page-frame().
// - body: the content of the document.
#let mc-page(meta, corner: none, margin: mc-page-margin, frame: auto, body) = {
  let footer = if meta.page-line { stack(spacing: 7pt, meta.footer, align(center, kit-page-number())) } else { meta.footer }
  show: kit-page.with(paper: mc-paper, margin: margin, frame: frame, header: meta.header, footer: footer, edge: "gilded")
  if corner != none { kit-page-surface("first", background: corner) }
  body
}

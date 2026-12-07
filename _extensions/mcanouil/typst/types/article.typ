// mcanouil - article
// The article document type: a single text column with a wide outer margin for
// margin notes, the title block and the abstract box on page 1 under the corner
// motif, numbered references, and the author contributions as a CRediT table
// at the end.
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

// Marks of the degrees of contribution, and the mark of a role with no degree.
#let mc-credit-marks = (lead: "L", equal: "E", supporting: "S")
#let mc-credit-contributed = "•"

// Answer the initials of a name, for example "AA" for "Ana Author".
// - name: the name.
#let initials(name) = name.split(" ").filter(part => part != "").map(part => upper(part.first())).join()

// Answer the roles of the authors, each once, in order of first appearance.
// - authors: array of author dictionaries with a `roles` array of `term` and `degree`.
#let credit-roles(authors) = authors.map(author => author.at("roles", default: ())).flatten().map(it => it.term).dedup()

// Answer the degree of contribution of a role, or "" for a role with none.
// - role: dictionary with `term` and `degree`.
#let credit-degree(role) = if role.degree == none { "" } else { role.degree }

// Answer the mark of an author for a role: L, E or S, a bullet for a role with
// no degree, or an empty cell.
// - author: author dictionary.
// - role: role name.
#let credit-mark(author, role) = {
  let found = author.at("roles", default: ()).filter(it => it.term == role)
  if found.len() == 0 { return [] }
  mc-credit-marks.at(credit-degree(found.first()), default: mc-credit-contributed)
}

// Answer the legend of the marks that the table uses.
// - authors: array of author dictionaries.
#let credit-legend(authors) = {
  let degrees = authors.map(author => author.at("roles", default: ())).flatten().map(credit-degree)
  let entries = ()
  for (degree, mark) in mc-credit-marks {
    if degrees.contains(degree) { entries.push(mark + " " + kit-label("kit-credit-" + degree)) }
  }
  if degrees.any(degree => degree not in mc-credit-marks) {
    entries.push(mc-credit-contributed + " " + kit-label("kit-credit-contributed"))
  }
  entries.join([ #sym.dot.c ])
}

// Answer the CRediT table: the roles as rows, the authors as columns, the mark
// of each degree of contribution in the cells, and a legend line. The header
// cells are tagged. It answers nothing when no author has a role.
// - authors: array of author dictionaries from `authors.typst`, with `roles`.
#let credit-table(authors) = {
  let colours = kit-tokens
  let roles = credit-roles(authors)
  if roles.len() == 0 { return }
  let cell(content) = table.cell(align: center, content)
  block(breakable: false, width: 100%, above: 2em, fill: colours.tint, stroke: 0.5pt + colours.line, inset: 0.8em, {
    text(weight: "bold", kit-label("kit-credit-title"))
    v(0.4em)
    set text(size: 0.9em)
    // Typst 0.15.1 cannot tag the first column as row headers (table.cell has no kind), so only the author columns are header cells.
    table(
      columns: (1fr,) + authors.map(_ => auto),
      stroke: (x: none, y: 0.5pt + colours.line),
      inset: (x: 0.6em, y: 0.4em),
      table.header(
        table.cell(align: left, kit-label("kit-credit-role")),
        ..authors.map(author => cell(strong(initials(author.name)))),
      ),
      ..roles.map(role => (
        table.cell(align: left, upper(role.first()) + role.slice(role.first().len())),
        ..authors.map(author => cell(credit-mark(author, role))),
      )).flatten(),
    )
    v(0.2em)
    text(size: 0.85em, fill: colours.muted, credit-legend(authors))
  })
}

// Answer an article.
// - meta: the document, see mcanouil-document().
// - body: the content of the document.
#let mc-article(meta, body) = {
  let authors = meta.at("authors", default: ())
  set heading(numbering: "1.1")
  set footnote.entry(separator: none)
  show: mc-page.with(meta, corner: mc-corner(top + right, mc-article-motif-size), margin: auto)
  motif-keep-out()
  mc-title-block(meta)
  body
  credit-table(authors)
}

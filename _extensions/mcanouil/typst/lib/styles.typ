// mcanouil - Typst structured elements
// Quarto's structured elements in the style of the preset, all colours from
// the tokens: callouts, code, tables, highlights, rules, footnotes, term
// lists, theorems and proofs, keys and details. Quarto's own
// definitions come before the template, so a function here with the same
// name, such as callout or a highlighting token, takes the place of Quarto's.
// lua/typst-elements.lua writes the calls to the mc- functions. Glyphs,
// motifs and markers are tagged as artefacts.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Corner radius of the boxes of the preset, as --mc-radius in HTML.
#let mc-radius = (gold: 5pt, mono: 0pt, quarto: 6pt, terminal: 0pt).at(kit-preset)

// Corner radius of the small boxes in a line of text: inline code and keys.
#let mc-small-radius = calc.min(mc-radius, 3pt)

// Size and corner radius of the task boxes of common/typst/elements.typ: the
// radius is 2 units of a 16-unit box in gold and 3 units in quarto.
#let mc-task-box = (size: 0.85em, radius: (gold: 0.10625em, mono: 0pt, quarto: 0.159375em, terminal: 0pt).at(kit-preset))

// Highlighting: the colour of each token class from the tokens, as in the HTML
// style sheet, so that every token reads on the tint of the code blocks in
// every scheme.
#let mc-tok(name, s, ..style) = text(fill: kit-tokens.at(name), ..style, raw(s))
#let AlertTok(s) = mc-tok("important-text", s)
#let AnnotationTok(s) = mc-tok("muted", s)
#let AttributeTok(s) = mc-tok("note-text", s)
#let BaseNTok(s) = mc-tok("warning-text", s)
#let BuiltInTok(s) = mc-tok("link", s)
#let CharTok(s) = mc-tok("warning-text", s)
#let CommentTok(s) = mc-tok("muted", s)
#let CommentVarTok(s) = mc-tok("muted", s, style: "italic")
#let ConstantTok(s) = mc-tok("caution-text", s)
#let ControlFlowTok(s) = mc-tok("accent-text", s, weight: "bold")
#let DataTypeTok(s) = mc-tok("caution-text", s)
#let DecValTok(s) = mc-tok("caution-text", s)
#let DocumentationTok(s) = mc-tok("muted", s, style: "italic")
#let ErrorTok(s) = mc-tok("important-text", s)
#let ExtensionTok(s) = mc-tok("link", s)
#let FloatTok(s) = mc-tok("caution-text", s)
#let FunctionTok(s) = mc-tok("link", s)
#let ImportTok(s) = mc-tok("accent-text", s)
#let InformationTok(s) = mc-tok("muted", s)
#let KeywordTok(s) = mc-tok("accent-text", s, weight: "bold")
#let NormalTok(s) = mc-tok("ink", s)
#let OperatorTok(s) = mc-tok("note-text", s)
#let OtherTok(s) = mc-tok("note-text", s)
#let PreprocessorTok(s) = mc-tok("accent-text", s)
#let RegionMarkerTok(s) = mc-tok("ink", s)
#let SpecialCharTok(s) = mc-tok("warning-text", s)
#let SpecialStringTok(s) = mc-tok("warning-text", s)
#let StringTok(s) = mc-tok("warning-text", s)
#let VariableTok(s) = mc-tok("note-text", s)
#let VerbatimStringTok(s) = mc-tok("warning-text", s)
#let WarningTok(s) = mc-tok("muted", s, style: "italic")

// Inline code on the tint, in the ink colour.
// - body: the code.
#let mc-inline-code(body) = box(
  fill: kit-tokens.tint,
  inset: (x: 3pt, y: 0pt),
  outset: (y: 3pt),
  radius: mc-small-radius,
  text(fill: kit-tokens.ink, body),
)

// Callouts

// Glyph of the icon of each callout type, as mc-callout-glyphs in HTML. The
// check of tip is drawn, as some preset fonts have no check mark.
#let mc-callout-glyphs = (note: "i", tip: none, warning: "!", important: "!!", caution: "?")

// Answer the drawn check mark of the tip icon.
// - size: side of the icon.
// - paint: colour of the mark.
#let mc-callout-check(size, paint) = curve(
  stroke: (paint: paint, thickness: size * 0.12, cap: "round", join: "round"),
  curve.move((size * 0.27, size * 0.52)),
  curve.line((size * 0.43, size * 0.68)),
  curve.line((size * 0.74, size * 0.34)),
)

// Answer the icon of a callout type: a disc (gold) or a square (mono) in the
// type colour with the glyph on it in the paper colour, or a circle drawn in
// the label ink with the glyph in it (quarto, terminal). It is an artefact:
// the title names the type.
// - type: callout type.
// - colours: the tokens.
// - size: side of the icon.
// - cap: height of a capital letter of the label, as the label draws it.
#let mc-callout-icon(type, colours, size, cap) = {
  let filled = kit-preset in ("gold", "mono")
  let ink = colours.at(type + "-text")
  let paint = if filled { colours.paper } else { ink }
  let glyph = mc-callout-glyphs.at(type)
  let mark = if glyph == none {
    mc-callout-check(size, paint)
  } else {
    text(
      fill: paint,
      size: size * 0.6,
      weight: "black",
      tracking: -0.05em,
      top-edge: "cap-height",
      bottom-edge: "baseline",
      glyph,
    )
  }
  let shape = box(
    width: size,
    height: size,
    radius: if kit-preset == "mono" { 0pt } else { 50% },
    fill: if filled { colours.at(type) } else { none },
    stroke: if filled { none } else { 1pt + ink },
    place(center + horizon, mark),
  )
  // The glyph is placed, so the shape has no text baseline and its bottom
  // sits on the line: the shift puts its middle on the middle of the capital
  // letters of the label.
  box(baseline: (size - cap) / 2, pdf.artifact(shape))
}

// Answer the label of a callout: the icon, then the title in the style of
// the preset, in the label ink of the type.
// - type: callout type.
// - title: title of the callout.
// - icon: true to show the icon.
// - colours: the tokens.
#let mc-callout-label(type, title, icon, colours) = {
  let style = (
    gold: (size: 1em, icon: 1.15em),
    mono: (size: 0.8em, icon: 1.4em),
    quarto: (size: 0.76em, icon: 1.3em),
    terminal: (size: 0.76em, icon: 1.3em),
  ).at(kit-preset)
  set text(size: style.size, fill: colours.at(type + "-text"), weight: "bold")
  set par(first-line-indent: 0pt, hanging-indent: 0pt)
  let styled(it) = if kit-preset == "gold" {
    text(tracking: 0.04em, smallcaps(all: true, it))
  } else {
    text(tracking: if kit-preset == "mono" { 0.1em } else { 0.06em }, upper(it))
  }
  if icon {
    // The ink of "H" in the label style: small capitals in gold, capitals
    // elsewhere.
    context {
      let cap = measure(text(top-edge: "bounds", bottom-edge: "baseline", styled("H"))).height
      mc-callout-icon(type, colours, style.icon, cap)
    }
    h(0.5em)
  }
  styled(title)
}

// Answer a callout in the style of the preset.
// - spec: type, appearance, titled, title, body and icon (true to show it).
// - colours: the tokens.
#let mc-callout-box(spec, colours) = {
  let type = spec.type
  let edge = colours.at(type)
  let minimal = spec.appearance == "minimal"
  let label = if minimal and not spec.titled { none } else {
    mc-callout-label(type, spec.title, spec.icon and not minimal, colours)
  }
  let body = if spec.body != none {
    set text(fill: colours.ink)
    spec.body
  }
  if kit-preset in ("quarto", "terminal") {
    // atelier: an outline in the type colour, the label set into the top
    // border on the paper, so the border breaks behind it.
    // Terminal: the frame dashed, square, and its start side a solid bar one
    // character wide, drawn as the first column so it stays in the text column.
    let terminal = kit-preset == "terminal"
    let room = 1.15em
    let line-stroke = (paint: edge, thickness: 1.5pt, dash: if minimal or terminal { "dashed" } else { none })
    let frame = block(
      width: 100%,
      inset: (top: if label == none { 0.8em } else { room }, x: 1em, bottom: 0.8em),
      radius: if terminal { 0pt } else { mc-radius },
      stroke: if terminal { (top: line-stroke, right: line-stroke, bottom: line-stroke) } else { line-stroke },
      {
        if label != none {
          let tag = box(fill: colours.paper, inset: (x: 0.45em), label)
          context {
            let height = measure(tag).height
            place(top + left, dx: -0.65em, dy: -room - height / 2, tag)
          }
        }
        body
      },
    )
    // The label rises above the frame by half its height: the top padding
    // keeps it clear of the block above.
    pad(top: 0.45em, if terminal {
      grid(columns: (0.6em, 1fr), fill: (x, y) => if x == 0 { edge }, pdf.artifact[], frame)
    } else {
      frame
    })
  } else {
    let gold = kit-preset == "gold"
    let room = if gold { 2.5em } else { 1.5em }
    let inset = (left: if gold { 0.9em } else { 0.7em }, right: room, top: 0.75em, bottom: 0.8em)
    block(
      width: 100%,
      above: 1.2em,
      below: 1.2em,
      inset: inset,
      radius: if gold { mc-radius } else { 0pt },
      fill: if gold { color.mix((edge, 7%), (colours.paper, 93%)) } else { none },
      stroke: if gold { (left: 3pt + edge) } else { (top: 3pt + edge) },
      {
        mc-corner(top + right, room, dx: inset.right, dy: -inset.top, paint: edge, strength: if gold { 0.6 } else { 0.9 })
        if label != none {
          block(above: 0pt, below: 0.6em, label)
        }
        body
      },
    )
  }
}

// Quarto's callout call, in the style of the preset, from the specification
// that the common callout reader takes from the marker in the body.
#let callout = kit-callout-with(spec => mc-callout-box(spec, kit-tokens))

// Answer a cross-referenced callout: the callout with the supplement and the
// number before its title, as Quarto's own show rule does.
// - it: the figure of the callout.
#let mc-callout-figure(it) = {
  let spec = kit-find-callout(it.body)
  if spec == none { return it }
  let number = it.counter.display(it.numbering)
  let title = if spec.titled and spec.title != none { [#it.supplement #number: #spec.title] } else { [#it.supplement #number] }
  align(left, mc-callout-box(spec + (title: title, titled: true), kit-tokens))
}

// Keys and details

// A key, as the HTML kbd element: on the tint, in a frame with a heavier
// bottom edge. The monospace font comes from mc-elements() by the label.
// - body: the key.
#let mc-kbd(body) = {
  let colours = kit-tokens
  let edge = color.mix((colours.line, 50%), (colours.muted, 50%))
  [#box(
    fill: colours.tint,
    stroke: (x: 1pt + edge, top: 1pt + edge, bottom: 2pt + edge),
    radius: mc-small-radius,
    inset: (x: 0.35em, y: 0pt),
    outset: (top: 0.25em, bottom: 0.3em),
    text(size: 0.78em, fill: colours.ink, body),
  )<mc-kbd>]
}

// A details element, open as on paper: the summary after a marker in the
// accent text colour, then the content, in a frame in the line colour.
// - summary: the summary.
// - body: the content.
#let mc-details(summary, body) = {
  let colours = kit-tokens
  let marker = pdf.artifact(box(
    baseline: -0.05em,
    polygon(fill: colours.at("accent-text"), stroke: none, (0pt, 0pt), (0.6em, 0pt), (0.3em, 0.5em)),
  ))
  block(
    width: 100%,
    above: 1em,
    below: 1em,
    inset: (x: 0.9em, y: 0.7em),
    radius: mc-radius,
    stroke: (paint: colours.line, thickness: 1pt, dash: if kit-preset == "terminal" { "dashed" } else { none }),
    {
      block(above: 0pt, below: 0.6em, text(fill: colours.ink, [#marker#h(0.45em)#summary]))
      body
    },
  )
}

// Theorems and proofs: the label of a theorem in the accent text colour, the
// label of a proof in the muted colour. Quarto renders both with theorion,
// as figures of the kind of the environment.
#let mc-theorem-kinds = ("theorem", "lemma", "corollary", "proposition", "conjecture", "definition", "example", "exercise", "algorithm")
#let mc-proof-kinds = ("proof", "remark", "solution")

// Answer content without its trailing spaces and paragraph breaks, also at the
// end of its last child, so that what follows it stays on its last line.
// - it: content.
#let mc-trim-end(it) = {
  if type(it) != content or not it.has("children") { return it }
  let blank = ([ ].func(), parbreak)
  let children = it.children
  while children.len() > 0 and children.last().func() in blank {
    children = children.slice(0, -1)
  }
  if children.len() == 0 { return [] }
  (..children.slice(0, -1), mc-trim-end(children.last())).join()
}

// Answer a proof with its end mark, a square in the muted colour at the end
// of its last line, as in HTML. The mark is an artefact.
// - it: the figure of the proof.
// - colours: the tokens.
#let mc-proof(it, colours) = {
  let mark = pdf.artifact(box(width: 0.6em, height: 0.6em, stroke: 0.75pt + colours.muted))
  align(start, block(width: 100%, breakable: true, mc-trim-end(it.body) + h(1fr) + mark))
}

// Horizontal padding of a table cell, and the smaller padding of a table that
// is too wide for the text column at full size.
#let mc-table-inset-x = 0.7em
#let mc-table-compact-inset-x = 0.35em

// Answer the words of a cell as a list: each word of its text as a string, and
// each other element, such as an image or an equation, as it is, because it
// does not break across lines.
// - it: the body of a cell.
#let mc-cell-words(it) = {
  if type(it) == str { return it.split(regex("\s+")).filter(w => w != "") }
  if type(it) != content { return () }
  if it.func() == text { return mc-cell-words(it.text) }
  if it.func() in (space, linebreak, parbreak) { return () }
  if it.has("children") { return it.children.map(mc-cell-words).flatten() }
  if it.has("body") and type(it.body) == content { return mc-cell-words(it.body) }
  (it,)
}

// Answer the narrowest and the widest width of the body of a cell: the
// widest word, in bold so that a header cell is not underestimated, and the
// whole body on one line.
// - body: the body of a cell.
#let mc-cell-widths(body) = {
  let words = mc-cell-words(body).map(w => measure(text(weight: "bold", w)).width)
  (min: calc.max(0pt, ..words), max: measure(text(weight: "bold", body)).width)
}

// Answer the narrowest and the widest width of each column of a table, from
// the cells that span one column, or none when a cell spans rows or sets its
// own position, which this measure does not follow.
// - it: the table.
// - count: the number of columns.
#let mc-column-widths(it, count) = {
  let lines = (table.hline, table.vline)
  let cells = it
    .children
    .map(c => if c.func() in (table.header, table.footer) { c.children } else { (c,) })
    .flatten()
    .filter(c => c.func() not in lines)
  let widths = range(count).map(_ => (min: 0pt, max: 0pt))
  let column = 0
  for cell in cells {
    let span = 1
    let body = cell
    if cell.func() == table.cell {
      let at = cell.fields()
      if at.at("rowspan", default: 1) != 1 or at.at("x", default: auto) != auto or at.at("y", default: auto) != auto {
        return none
      }
      span = at.at("colspan", default: 1)
      body = cell.body
    }
    if span == 1 {
      let w = mc-cell-widths(body)
      widths.at(column) = (
        min: calc.max(widths.at(column).min, w.min),
        max: calc.max(widths.at(column).max, w.max),
      )
    }
    column = calc.rem(column + span, count)
  }
  widths
}

// Lay out a table whose columns are fractions of the text width so that no
// cell spills into the next one or into the margin. Pandoc gives these widths
// to a grid table, and to a pipe table with a source line longer than 72
// characters. The table stays as it is when each column has room for its
// widest word. Else each column gets its widest word, then a share of the
// room left up to its content on one line, as in an HTML table, and the
// columns still fill the text width. When the widest words do not fit, the
// cells take the smaller padding, and the text shrinks until they fit.
// - it: the table, before layout, so the result is one table.
#let mc-fit-table-element(it) = layout(size => {
  let given = it.at("columns", default: auto)
  if type(given) != array or given.len() == 0 { return it }
  if given.any(c => not (type(c) == ratio or type(c) == relative and c.length == 0pt)) { return it }
  given = given.map(c => (if type(c) == relative { c.ratio } else { c }) / 100%)
  let count = given.len()
  let widths = mc-column-widths(it, count)
  if widths == none { return it }
  let available = size.width
  let pad = 2 * mc-table-inset-x.to-absolute()
  if range(count).all(i => widths.at(i).min + pad <= given.at(i) * available) { return it }
  let narrowest = widths.map(w => w.min).sum()
  let widest = widths.map(w => w.max).sum()
  let scale = 1
  if narrowest + count * pad > available {
    pad = 2 * mc-table-compact-inset-x.to-absolute()
    scale = calc.min(1, available / (narrowest + count * pad))
  }
  let room = available / scale - narrowest - count * pad
  let wanted = widest - narrowest
  let filled = if wanted > 0pt { calc.min(1, room / wanted) } else { 1 }
  let extra = calc.max(0pt, room - wanted)
  let total = given.sum()
  let columns = range(count).map(i => {
    let w = widths.at(i)
    (w.min + filled * (w.max - w.min) + extra * given.at(i) / total + pad) * scale
  })
  let fields = it.fields()
  let children = fields.remove("children")
  fields.columns = columns
  fields.inset = (x: pad / 2 * scale, y: 0.5em)
  set text(size: scale * 1em)
  table(..fields, ..children)
})

// Answer the table of a block with its columns fitted to the text width, see
// mc-fit-table-element(). lua/typst-elements.lua puts each table that has
// column widths in this call.
// - body: a block that holds one table.
#let mc-fit-table(body) = {
  let found = if body.func() == table { body } else if body.has("children") {
    body.children.find(c => c.func() == table)
  }
  if found == none { body } else { mc-fit-table-element(found) }
}

// Answer whether a content holds an element of a kind, at any depth.
// - it: the content.
// - kind: the element function, for example figure.caption.
#let mc-holds(it, kind) = {
  if type(it) != content { return false }
  if it.func() == kind { return true }
  if it.has("children") { return it.children.any(c => mc-holds(c, kind)) }
  if it.has("child") { return mc-holds(it.child, kind) }
  if it.has("body") { return mc-holds(it.body, kind) }
  false
}

// Answer a margin note as a small block in the text, for a type with no margin
// column. A figure caption that Quarto sends to the margin
// (`cap-location: margin`) stays a plain caption.
// - body: the content of the note.
#let mc-flow-note(body) = {
  if mc-holds(body, figure.caption) { return body }
  block(
    width: 100%,
    above: 0.8em,
    below: 0.8em,
    inset: (left: 0.8em, y: 0.1em),
    stroke: (left: 1.5pt + kit-tokens.line),
    text(size: 0.85em, fill: kit-tokens.muted, body),
  )
}

// Answer a margin figure as a figure in the text, for a type with no margin
// column. The arguments are those of marginalia's notefigure().
// - args: the placement of the note, which the text has no use for, and the
//   kind, supplement and caption of the figure.
// - body: the content of the figure.
#let mc-flow-figure(..args, body) = {
  let named = args.named()
  figure(
    body,
    kind: named.at("kind", default: image),
    supplement: named.at("supplement", default: auto),
    caption: named.at("caption", default: none),
  )
}

// Answer a footnote that Quarto sends to the margin (`reference-location:
// margin`), for a type with no margin column: its number, then its text in
// brackets, small, in the line. Quarto hides the footnote entries for margin
// notes, and a float at the foot of the page would split the PDF/UA tag of
// the footnote, so the note stays in its paragraph.
// - body: the content of the footnote.
#let mc-flow-sidenote(body) = context {
  super(counter(footnote).display("1"))
  text(size: 0.85em, fill: kit-tokens.muted, [ (#body)])
}

// Style the structured elements of a document with the tokens of the preset.
// - meta: the document, see mcanouil-document().
// - body: the content of the document.
#let mc-elements(meta, body) = {
  let colours = meta.tokens
  let theme = mc-code-window-theme(kit-preset, colours)
  show raw.where(block: true): set block(
    fill: theme.fill,
    stroke: theme.stroke-thickness + theme.border,
    radius: theme.radius,
    inset: 8pt,
    width: 100%,
  )
  show <mc-kbd>: set text(font: meta.fonts.monospace)
  show figure: it => {
    if type(it.kind) != str {
      it
    } else if it.kind.starts-with("quarto-callout-") {
      mc-callout-figure(it)
    } else if it.kind in mc-theorem-kinds {
      show strong: set text(fill: colours.at("accent-text"))
      it
    } else if it.kind == "proof" {
      show emph: set text(fill: colours.muted)
      mc-proof(it, colours)
    } else if it.kind in mc-proof-kinds {
      show emph: set text(fill: colours.muted)
      it
    } else {
      it
    }
  }
  show figure.caption: set text(fill: colours.muted)
  set table(
    stroke: (x, y) => (top: if y == 0 { 0.75pt + colours.line }, bottom: 0.75pt + colours.line),
    inset: (x: mc-table-inset-x, y: 0.5em),
  )
  set table.hline(stroke: 1.25pt + color.mix((colours.ink, 55%), (colours.line, 45%)))
  show table.cell.where(y: 0): set text(weight: "bold")
  set highlight(fill: color.mix((colours.accent, 28%), (colours.paper, 72%)))
  show highlight: set text(fill: colours.ink)
  show divider: set line(stroke: 0.75pt + colours.line)
  set footnote.entry(separator: line(length: 30%, stroke: 0.75pt + colours.line))
  show footnote.entry: set text(fill: colours.ink)
  // The show rule is on the item, so the list keeps its tag structure.
  show terms.item: it => {
    block(above: 0.9em, below: 0.35em, sticky: true, text(weight: "bold", fill: colours.ink, it.term))
    block(above: 0.35em, below: 0.9em, inset: (left: 0.9em, y: 0.1em), stroke: (left: 2pt + colours.line), it.description)
  }
  kit-task-stack.update(((mc-task-box),))
  body
}

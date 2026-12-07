// mcanouil - workshop
// The workshop type: the handout of one session. Page 1 has the corner motif
// and the title block, with the session as the kicker and the duration beside
// the date. The blocks of the session (objectives, prerequisites, exercises,
// solutions and checkpoints) are the common `kit-ws-block` boxes, in the look
// of `mc-ws-theme`, with a text label, so none relies on colour alone.
// Solutions sit in their exercise, are left out, or are collected at the end
// behind a "Solution: page n" link, as the Lua filter writes them. Code has
// no ligatures (see mcanouil-document()).
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Side of the corner motif on page 1 of a handout.
#let mc-workshop-motif-size = 60mm

// The look of the workshop blocks, which `lua/workshop.lua` names in each
// `kit-ws-block` and `kit-ws-objectives` call: tinted objectives,
// prerequisites and checkpoints, exercises on the paper with an accent edge,
// square corners in the mono preset, square duration pills in the mono and
// terminal presets, and dashed edges in the terminal preset.
#let mc-ws-theme = {
  let colours = kit-tokens
  (
    style: (
      objectives: (fill: colours.tint, ink: colours.at("accent-text"), edge: colours.line),
      prerequisites: (fill: colours.tint, ink: colours.at("accent-text"), edge: colours.line),
      exercise: (fill: none, ink: colours.at("accent-text"), edge: colours.accent),
      checkpoint: (fill: colours.tint, ink: colours.at("tip-text"), edge: colours.tip),
    ),
    time: (time, ink) => box(
      inset: (x: 0.45em, y: 0.2em),
      radius: if kit-preset in ("mono", "terminal") { 0pt } else { 99pt },
      stroke: 0.75pt + ink,
      text(fill: ink, size: 0.85em, time),
    ),
    radius: if kit-preset == "mono" { 0pt } else { 2pt },
    dashed: kit-preset == "terminal",
    objective-radius: if kit-preset == "mono" { 0pt } else { 2pt },
  )
}

// Answer a workshop handout.
// - meta: the document, see mcanouil-document(); `session` is the session
//   text and `duration` the duration of the session, each when it is set.
// - body: the content of the document.
#let mc-workshop(meta, body) = {
  let date = meta.at("date", default: none)
  let duration = meta.at("duration", default: none)
  let when = if duration != none {
    let length = [#kit-label("kit-ws-duration"): #duration]
    if date != none { [#date #sym.dot.c #length] } else { length }
  } else {
    date
  }
  set heading(numbering: none)
  show: mc-page.with(meta, corner: mc-corner(top + right, mc-workshop-motif-size))
  mc-title-block(
    meta + (date: when, abstract: none, keywords: ()),
    kicker: meta.at("session", default: none),
    room: mc-motif-room(mc-workshop-motif-size),
  )
  body
}

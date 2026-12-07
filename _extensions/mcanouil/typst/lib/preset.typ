// mcanouil - Typst preset
// Colour tokens, scheme, preset and corner motif of the document, under the
// names of the extension. The colours come from `common/typst/tokens.typ`,
// which reads the `kit-tokens` metadata that the Lua glue writes; the motif
// is its name and its shapes, from `common/lua/motifs.lua`.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

#let mc-mode = kit-scheme
#let mc-motif = $mcanouil-motif$
#let mc-preset = kit-preset

// Answer the colour tokens of the render mode.
#let tokens() = kit-tokens

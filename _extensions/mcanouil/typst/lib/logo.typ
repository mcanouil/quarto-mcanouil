// mcanouil - Typst logo
// The logo of the document: the front matter logo, the user brand logo, or
// else the logo of the preset, as the function that the common `logo.typst`
// writes in Lua.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Answer the logo as an image, or none when the document has no logo. A logo
// with no alt text is an artefact. Arguments are those of image(), for
// example height.
#let mc-logo = $if(mcanouil-logo)$$mcanouil-logo$$else$(..args) => none$endif$

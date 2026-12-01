// mcanouil - Typst logo
// The logo of the document: the user brand logo, or else the logo of the
// preset, with its alternative text.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Answer the logo as an image, or none when the document has no logo. A logo
// with no alt text only decorates, so it is an artefact: PDF/UA-1 forbids a
// figure with no alternative text. Arguments are those of image(), for
// example height.
#let mc-logo(..args) = $if(mcanouil-logo)${
  let alt = $mcanouil-logo.alt$
  let picture = image(
    bytes($mcanouil-logo.bytes$),
    format: $mcanouil-logo.format$,
    alt: if alt == "" { none } else { alt },
    ..args,
  )
  if alt == "" { pdf.artifact(picture) } else { picture }
}$else$none$endif$

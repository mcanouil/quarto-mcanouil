#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output, typ and tap_n are set by lib.sh
set -euo pipefail

# Check hook: a typst block follows the preset.
#
# Usage: typst-render.sh preset|language
#
# HTML and Reveal.js: the block is an SVG whose text takes the ink colour of
# the preset, in both schemes for HTML, and a block with its own colour keeps
# it. Typst: the block is native Typst, not an image, and the equation of the
# block has an alt text in the PDF.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# Answer the SVG files that typst-render wrote for the output, with a suffix.
# $1 suffix of the file name, such as `-light.svg`.
block_svgs() {
	find "$(dirname "${output}")/assets/typst-render" -name "*$1" 2>/dev/null | sort
}

# Succeed when a file paints text in the colour, whatever the case of the hex digits.
# $1 file. $2 hex colour.
paints_any() {
	grep -qiF "fill=\"$2\"" "$1"
}

# Succeed when any SVG of the output paints text in a colour.
# $1 hex colour.
some_svg_paints() {
	local file
	while IFS= read -r file; do
		paints_any "${file}" "$1" && return 0
	done < <(block_svgs .svg)
	return 1
}

# Succeed when the PDF text holds a fixed string.
# $1 string.
pdf_has() {
	grep -qF -- "$1" <<<"$(pdf_text "${output}")"
}

# Succeed when the PDF holds an alt text.
# $1 alt text.
pdf_alt() {
	grep -qxF -- "$1" <<<"$(pdf_alt_texts "${output}")"
}

case "${format}" in
html)
	light_ink="$(preset_value gold light ink)"
	dark_ink="$(preset_value gold dark ink)"
	first_light="$(block_svgs -light.svg | head -n 1)"
	first_dark="$(block_svgs -dark.svg | head -n 1)"
	expect "typst-render-html-light" "the light image of the first block painted in ${light_ink}" paints_any "${first_light:-/dev/null}" "${light_ink}"
	expect "typst-render-html-dark" "the dark image of the first block painted in ${dark_ink}" paints_any "${first_dark:-/dev/null}" "${dark_ink}"
	expect "typst-render-html-own-colour" "the block with its own foreground painted in #cc0000" some_svg_paints "#cc0000"
	;;
revealjs)
	dark_ink="$(preset_value gold dark ink)"
	light_ink="$(preset_value gold light ink)"
	first="$(block_svgs typst-block-1-light.svg | head -n 1)"
	expect "typst-render-deck-ink" "the first block painted in ${light_ink}" paints_any "${first:-/dev/null}" "${light_ink}"
	# The block of the dark slide is the second, and the block of the section slide the third.
	for n in 2 3; do
		dark="$(block_svgs "typst-block-${n}-dark.svg" | head -n 1)"
		expect "typst-render-deck-ground-${n}" "the dark image of block ${n} painted in ${dark_ink}" paints_any "${dark:-/dev/null}" "${dark_ink}"
	done
	expect "typst-render-deck-ground-rule" "a rule that shows the dark image on the dark and ground slides" has "${output}" 'section.kit-ground div.dark-content { display: block !important; }'
	;;
typst)
	if [ "${1:-}" = language ]; then
		need pdftotext
		expect "typst-render-language-alt" "the alt text 'Équation' in the PDF" pdf_alt Équation
		tap_done
		exit
	fi
	need pdftotext
	expect "typst-render-typst-native" "no image for the typst blocks in the Typst source" lacks "${typ}" 'image("./assets/typst-render'
	expect "typst-render-typst-text" "'Rendered by Typst' in the PDF text" pdf_has "Rendered by Typst"
	expect "typst-render-typst-alt" "an alt text 'Equation' in the PDF" pdf_alt Equation
	;;
esac
tap_done

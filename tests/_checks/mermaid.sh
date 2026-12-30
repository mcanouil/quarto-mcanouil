#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output, typ and tap_n are set by lib.sh
set -euo pipefail

# Check hook: a Mermaid diagram takes its colours from the tokens of the
# preset in an HTML page and in a Reveal.js deck, and a Typst source holds the
# diagram as an image.
#
# Usage: mermaid.sh
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# Answer the stylesheet of the output that holds the Mermaid rule.
find_css() {
	local candidate
	for candidate in "${output%.html}_files"/libs/bootstrap/bootstrap-*.min.css "${output%.html}_files"/libs/revealjs/dist/theme/quarto-*.css; do
		if [ -f "${candidate}" ] && grep -qF -- '--mermaid-node-fg-color' "${candidate}"; then
			printf '%s' "${candidate}"
			return 0
		fi
	done
	return 1
}

# Succeed when a declaration is in the Mermaid rule of the stylesheet.
# $1 extended regular expression, with the spaces of the minified or the expanded form.
css_has() {
	grep -qE -- "$1" "${css}"
}

case "${format}" in
html | revealjs)
	if ! css="$(find_css)"; then
		printf 'Bail out! no stylesheet with the Mermaid rule beside %s\n' "${output}"
		exit 1
	fi
	expect 'mermaid-node-stroke' 'the node outline in the accent of the preset' \
		css_has '--mermaid-node-fg-color: ?var\(--kit-accent\)'
	expect 'mermaid-node-fill' 'the node fill in the tint of the preset' \
		css_has '--mermaid-node-bg-color: ?var\(--kit-tint\)'
	expect 'mermaid-text' 'the label text in the ink of the preset' \
		css_has '--mermaid-label-fg-color: ?var\(--kit-ink\)'
	expect 'mermaid-subgraph' 'the subgraph painted from the surface' \
		css_has '--mermaid-fg-color--lightest: ?color-mix\(in srgb, ?var\(--kit-paper\)'
	expect 'mermaid-font' 'the labels in the font that Mermaid measures' \
		css_has '--mermaid-font-family: ?"trebuchet ms"'
	if [ "${format}" = revealjs ]; then
		expect 'mermaid-deck-fit' 'the diagram as wide as the slide body, with a height cap' \
			css_has 'svg\.mermaid-js ?\{[^}]*width: ?100%[^}]*max-height: ?440px'
	fi
	;;
typst)
	expect 'mermaid-image' 'the diagram as an image in the Typst source' \
		has "${typ}" 'mermaid-figure'
	;;
*) skip_format 'mermaid' ;;
esac
tap_done

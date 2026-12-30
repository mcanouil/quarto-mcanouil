#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output and tap_n are set by lib.sh
set -euo pipefail

# Check hook: accessibility rules of the HTML theme.
#
# Usage: a11y-scss.sh
#
# Exits 77 for a format other than HTML.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ "${format}" = html ] || skip_format a11y-scss.sh

css=""
for candidate in "${output%.html}_files"/libs/bootstrap/bootstrap-*.min.css; do
	if [ -f "${candidate}" ] && grep -qF 'quarto-skip-link' "${candidate}"; then
		css="${candidate}"
		break
	fi
done
if [ -z "${css}" ]; then
	printf 'Bail out! no Bootstrap stylesheet with the theme rules beside %s\n' "${output}"
	exit 1
fi

# Succeed when the stylesheet matches an extended regular expression.
# $1 pattern.
css_matches() {
	grep -qE -- "$1" "${css}"
}

expect "a11y-focus-ring" "the 3px focus ring in the link colour" \
	css_matches 'outline:3px solid var\(--kit-focus, ?var\(--kit-link\)\)'
expect "a11y-focus-forced" "the Highlight focus ring in forced colours" \
	css_matches 'forced-colors: *active\)\{[^}]*focus-visible[^}]*\{outline-color:Highlight'
expect "a11y-skip-link-look" "the skip link in the corners and the font of the preset" \
	css_matches '#quarto-skip-link:focus\{border-radius:var\(--mc-radius\);font-family:var\(--mc-font-ui\)\}'
expect "a11y-common-rules" "the common accessibility rules in the theme" \
	css_matches '\.footnote-back\{[^}]*min-width:24px'

tap_done

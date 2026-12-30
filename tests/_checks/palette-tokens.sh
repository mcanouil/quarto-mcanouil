#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output, typ, ext_dir, html_dark and deck_dark are set by lib.sh
set -euo pipefail

# Check hook: every kit colour token has a hex colour in each scheme rule of
# an HTML page or a Reveal.js deck, and in the token dictionary of a Typst
# source.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# The token names of the common palette, from `palette.TOKENS`.
mapfile -t tokens < <(awk '/^M\.TOKENS = \{/ { on = 1; next } on && /^\}/ { exit } on' "${ext_dir}/_vendor/quarto-kit/palette.lua" | grep -oE "'[a-z0-9-]+'" | tr -d "'")

# Succeed when the one-line rule of a selector declares every token.
# $1 selector, as written before the opening brace.
rule_has_tokens() {
	local rule token
	rule="$(css_rule "${output}" "$1")"
	[ -n "${rule}" ] || return 1
	[ "${#tokens[@]}" -gt 0 ] || return 1
	for token in "${tokens[@]}"; do
		grep -qE -- "--kit-${token}: #[0-9a-f]{6};" <<<"${rule}" || {
			printf '# %s has no --kit-%s\n' "$1" "${token}"
			return 1
		}
	done
}

# Succeed when the Typst source declares every token.
typst_has_tokens() {
	local token
	[ "${#tokens[@]}" -gt 0 ] || return 1
	for token in "${tokens[@]}"; do
		grep -qE -- "^  ${token}: rgb\(\"#[0-9a-f]{6}\"\),$" "${typ}" || {
			printf '# the Typst tokens have no %s\n' "${token}"
			return 1
		}
	done
}

case "${format}" in
html)
	expect 'light rule has every token' 'every --kit- token in :root' rule_has_tokens ':root'
	expect 'dark rule has every token' "every --kit- token in ${html_dark}" rule_has_tokens "${html_dark}"
	;;
revealjs)
	expect 'deck root has every token' 'every --kit- token in :root:root' rule_has_tokens ':root:root'
	expect 'dark slides have every token' 'every --kit- token in the dark and ground slides' \
		rule_has_tokens "${deck_dark}"
	;;
typst)
	expect 'Typst tokens are complete' 'every token in kit-tokens' typst_has_tokens
	;;
*) skip_format 'palette-tokens' ;;
esac
tap_done

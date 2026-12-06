#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output, typ and html_dark are set by lib.sh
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

tokens=(
	paper ink muted tint card line
	accent accent-high accent-low accent-text link on-accent
	ground-1 ground-2 on-ground-accent on-ground-text on-ground-title
	chrome chrome-fg chrome-accent code-bg code-ink
	note tip warning important caution
	note-text tip-text warning-text important-text caution-text
)

# Succeed when the one-line rule of a selector declares every token.
# $1 selector, as written before the opening brace.
rule_has_tokens() {
	local rule token
	rule="$(grep -F -- "$1 { --kit-" "${output}" | head -n 1)"
	[ -n "${rule}" ] || return 1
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
		rule_has_tokens '.reveal .slides section.dark, .reveal .slides section.mc-ground'
	;;
typst)
	expect 'Typst tokens are complete' 'every token in kit-tokens' typst_has_tokens
	;;
*) skip_format 'palette-tokens' ;;
esac
tap_done

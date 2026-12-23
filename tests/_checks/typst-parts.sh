#!/usr/bin/env bash
# shellcheck disable=SC2154 # format and output are set by lib.sh
set -euo pipefail

# Check hook: the PDF text of the typst-parts cases.
#
# Usage: typst-parts.sh <case>
#   <case> end-matter, end-matter-no-refs, end-matter-csl, end-matter-full, nested-heading, running-header or closing.
#
# Exits 77 for a format other than Typst.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ "${format}" = typst ] || skip_format typst-parts.sh
need pdftotext

# The text of the PDF, read once. pdftotext ends each page with a form feed.
text="$(pdf_text "${output}")"
pages="$(printf '%s' "${text}" | awk -v RS='\f' 'END { print NR }')"

# Answer the lines of a page that hold text.
# $1 page number.
page_lines() {
	printf '%s' "${text}" | awk -v RS='\f' -v page="$1" 'NR == page' | grep -v '^[[:space:]]*$' || true
}

# Answer the first page with a line that holds a text and nothing else, after
# an optional heading number, or nothing.
# $1 text.
first_page_with_line() {
	printf '%s' "${text}" | awk -v RS='\f' -v pattern="^[[:space:]]*([0-9]+ )?$1[[:space:]]*\$" '{
		n = split($0, lines, "\n")
		for (i = 1; i <= n; i++) if (lines[i] ~ pattern) { print NR; exit }
	}'
}

# Succeed when the header of a page ends with a text.
# $1 page number. $2 text.
header_ends_with() {
	grep -qE -- "[[:space:]]$2[[:space:]]*\$" <<<"$(page_lines "$1" | head -n 1)"
}

# Succeed when no page header names a text.
# $1 text.
no_header_names() {
	local page
	for ((page = 2; page <= pages; page++)); do
		if grep -qF -- "$1" <<<"$(page_lines "${page}" | head -n 1)"; then
			return 1
		fi
	done
}

# Succeed when the text of the whole PDF has a line that matches a pattern.
# $1 extended regular expression.
pdf_matches() {
	grep -qE -- "$1" <<<"${text}"
}

# Succeed when a heading has no number and no contents entry: no line starts
# with a number before the text, and no line follows the text with the dot
# leader of a contents entry.
# $1 heading text.
unnumbered_unlisted() {
	! pdf_matches "^[[:space:]]*[0-9A-Z]+ $1" && ! pdf_matches "$1 \\. \\."
}

# Succeed when the contents page of the first chapter lists the section after
# the nested heading.
nested_contents_span() {
	local page
	page="$(first_page_with_line 'In this chapter')"
	[ -n "${page}" ] && grep -qF 'Second section' <<<"$(page_lines "${page}")"
}

# Succeed when the page where Beta starts below the top shows Alpha, and the
# next page shows Beta.
running_beta() {
	local page
	page="$(first_page_with_line Beta)"
	[ -n "${page}" ] &&
		[ "$(page_lines "${page}" | grep -nE '^[[:space:]]*([0-9]+ )?Beta[[:space:]]*$' | head -n 1 | cut -d: -f1)" -gt 3 ] &&
		header_ends_with "${page}" Alpha &&
		header_ends_with $((page + 1)) Beta
}

# Succeed when the page after the closing heading still shows Beta.
running_closing() {
	local page
	page="$(first_page_with_line 'Closing')"
	[ -n "${page}" ] && header_ends_with $((page + 1)) Beta
}

# Succeed when the page where Gamma starts at the top shows Gamma.
running_gamma() {
	local page
	page="$(first_page_with_line Gamma)"
	[ -n "${page}" ] && header_ends_with "${page}" Gamma
}

# Succeed when the last page holds the closing title, its text and its link,
# then the contact and the licence.
closing_parts() {
	local last
	last="$(page_lines "${pages}")"
	grep -qF 'Thank you' <<<"${last}" &&
		grep -qF 'Questions are welcome.' <<<"${last}" &&
		grep -qF 'example.org/report' <<<"${last}" &&
		grep -qF 'ana@example.org' <<<"${last}" &&
		grep -qF 'CC BY 4.0' <<<"${last}"
}

# Succeed when each text first shows on a later line of the PDF text than the
# text before it.
# $@ texts, in reading order.
in_order() {
	local previous=0 line item
	for item in "$@"; do
		line="$(printf '%s' "${text}" | grep -nF -- "${item}" | head -n 1 | cut -d: -f1)"
		[ -n "${line}" ] && [ "${line}" -gt "${previous}" ] || return 1
		previous="${line}"
	done
}

# Succeed when a text shows on exactly a number of lines of the PDF text.
# $1 text. $2 number of lines.
lines_with() {
	[ "$(printf '%s' "${text}" | grep -cF -- "$1")" -eq "$2" ]
}

# Succeed when the last page holds every text.
# $@ texts.
last_page_has() {
	local last item
	last="$(page_lines "${pages}")"
	for item in "$@"; do
		grep -qF -- "${item}" <<<"${last}" || return 1
	done
}

case "${1:-}" in
end-matter)
	expect "end-matter-order" "the references, then the funding, the CRediT table and the citation, then the closing section" \
		in_order 'A cohort study' 'Funding' 'Funded by the Agency.' 'Author contributions (CRediT)' \
		'For attribution, please cite this work as:' 'Thank you' 'Questions are welcome.'
	expect "end-matter-credit-once" "one CRediT table" lines_with 'Author contributions (CRediT)' 1
	;;
end-matter-no-refs)
	expect "end-matter-no-refs-order" "the references, then the funding, then the closing section" \
		in_order 'References' 'A cohort study' 'Funded by the Agency.' 'Thank you'
	;;
end-matter-csl)
	expect "end-matter-csl" "the citation in the style of the csl option" \
		pdf_matches 'SHORT: Author & Builder, End matter'
	;;
end-matter-full)
	expect "end-matter-order" "the references, then the funding, the CRediT table and the citation, then the closing page" \
		in_order 'A cohort study' 'Funded by the Agency.' 'Author contributions (CRediT)' \
		'For attribution, please cite this work as:' 'Thank you'
	expect "end-matter-closing-once" "the closing title on the closing page only" lines_with 'Thank you' 1
	expect "end-matter-closing-last" "the closing on the last page" \
		last_page_has 'Thank you' 'Questions are welcome.'
	;;
nested-heading)
	expect "nested-callout-kept" "the level-1 heading of the callout in the body" \
		pdf_matches 'A level-1 heading in a callout\.'
	expect "nested-contents-span" "the chapter contents to list the section after the nested heading" \
		nested_contents_span
	expect "nested-not-running" "no running header that names a nested heading" \
		no_header_names 'Inside a'
	expect "nested-unnumbered" "the nested headings without a chapter number or a contents entry" \
		unnumbered_unlisted 'Inside a'
	expect "nested-numbering-kept" "Beta numbered 2 in the contents" \
		pdf_matches '^[[:space:]]*2 Beta \. \.'
	;;
running-header)
	expect "running-lower-start" "Alpha on the page where Beta starts below the top, Beta on the next page" \
		running_beta
	expect "running-skips-nested-and-unlisted" "Beta after the nested and the unlisted headings" \
		running_closing
	expect "running-top-margin" "Gamma on its own page, under a 40 mm top margin" \
		running_gamma
	;;
closing)
	expect "closing-parts" "the closing title, text and link, the contact and the licence on the last page" \
		closing_parts
	expect "closing-heading-unnumbered" "the heading of the closing text without a chapter number or a contents entry" \
		unnumbered_unlisted 'Last words'
	;;
*)
	printf 'Bail out! unknown case %s\n' "${1:-}"
	exit 1
	;;
esac
tap_done

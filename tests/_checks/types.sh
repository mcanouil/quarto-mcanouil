#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output, typ, ext_dir, tests_dir and tap_n are set by lib.sh
set -euo pipefail

# Check hook: the layout of each document type, read from the text of the PDF.
#
# Usage: types.sh compact <preset>
#        types.sh compact-short <preset>
#        types.sh full <preset>
#        types.sh full-depth
#        types.sh full-flows
#        types.sh long-title <preset>
#        types.sh book
#        types.sh references-last
#
# Exits 77 for a format other than Typst.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ "${format}" = typst ] || skip_format types.sh
need pdftotext

# Succeed when page 1 holds the title, the abstract and the first level 1 heading, so there is no cover.
compact_first_page() {
	local text
	text="$(pdf_page_text "${output}" 1)"
	grep -qF 'Compact report' <<<"${text}" &&
		grep -qF 'Abstract' <<<"${text}" &&
		grep -qF 'This abstract opens page 1.' <<<"${text}" &&
		grep -qE 'Introduction' <<<"${text}"
}

# Succeed when two level 1 headings both sit on page 1.
compact_headings_inline() {
	local text
	text="$(pdf_page_text "${output}" 1)"
	grep -qE 'Introduction' <<<"${text}" && grep -qE 'Study design' <<<"${text}"
}

# Answer the words of page 1 as "xMin yMin xMax yMax word" in points.
page1_words() {
	pdf_page_words "${output}" 1
}

# Succeed when the abstract label starts less than 15 mm below the author line.
compact_no_gap() {
	local author_bottom abstract_top
	author_bottom="$(page1_words | awk '$5 == "Author" { print $4; exit }')"
	abstract_top="$(page1_words | awk '$5 == "Abstract" { print $2; exit }')"
	[ -n "${author_bottom}" ] && [ -n "${abstract_top}" ] &&
		awk -v top="${abstract_top}" -v bottom="${author_bottom}" 'BEGIN { exit !((top - bottom) / 72 * 25.4 < 15) }'
}

# Succeed when no word that starts above the bottom of the shapes of the corner motif reaches into them.
# The motif is 80 mm wide, as in typst/types/report.typ.
clear_of_motif() {
	local width extent
	width="$(pdftotext -bbox -f 1 -l 1 "${output}" - | sed -nE 's/.*<page width="([0-9.]+)".*/\1/p')"
	extent="$(motif_extent)"
	[ -n "${width}" ] && [ -n "${extent}" ] &&
		page1_words | awk -v width="${width}" -v extent="${extent}" '
			BEGIN {
				split(extent, e, " ")
				size = 80 / 25.4 * 72
				left = width - (100 - e[1]) / 100 * size
				bottom = e[2] / 100 * size
			}
			$2 < bottom && $3 > left { bad = 1 }
			END { exit bad }'
}

# Succeed when page 1 holds the title, the footer and at least three lines of paragraph.
first_paragraph_long() {
	[ "$(pdf_page_text "${output}" 1 | grep -c .)" -ge 5 ]
}

# Answer the number of the first page of the PDF whose text matches an extended regular expression, or nothing.
# $1 regular expression.
page_matching() {
	local page total
	total="$(pdf_page_count "${output}")"
	for ((page = 1; page <= total; page++)); do
		if grep -qE -- "$1" <<<"$(pdf_page_text "${output}" "${page}")"; then
			printf '%d' "${page}"
			return 0
		fi
	done
}

# Answer the lines of a page that are entries of a contents list: a title, dot leaders, spaced or
# not, and a page number. A few characters may sit between the leaders and the number: the outline
# of Typst puts a word joiner there.
# $1 page number.
contents_entries() {
	pdf_page_text "${output}" "$1" | grep -E '[^.[:space:]][[:space:]]*(\.[[:space:]]?){3,}[^.0-9]{0,6}[0-9]+[[:space:]]*$' || true
}

# Succeed when the pages come in the order cover, contents, divider, chapter contents, body, and the
# last page is the closing page.
full_structure() {
	local total
	total="$(pdf_page_count "${output}")"
	grep -qF 'Clinical study report' <<<"$(pdf_page_text "${output}" 1)" &&
		! grep -qF 'In this chapter' <<<"$(pdf_page_text "${output}" 1)" &&
		grep -qF 'Contents' <<<"$(pdf_page_text "${output}" 2)" &&
		[ "$(contents_entries 2 | grep -c 'Introduction')" -eq 1 ] &&
		grep -qE '^[[:space:]]*1[[:space:]]*$' <<<"$(pdf_page_text "${output}" 3)" &&
		grep -qF 'Introduction' <<<"$(pdf_page_text "${output}" 3)" &&
		grep -qF 'Why the study was run' <<<"$(pdf_page_text "${output}" 3)" &&
		grep -qF 'In this chapter' <<<"$(pdf_page_text "${output}" 4)" &&
		[ "$(contents_entries 4 | grep -c 'Background')" -eq 1 ] &&
		grep -qF 'The study followed a cohort' <<<"$(pdf_page_text "${output}" 5)" &&
		grep -qiF 'Colophon' <<<"$(pdf_page_text "${output}" "${total}")"
}

# Succeed when the divider of the second chapter takes its introduction from the first paragraph.
divider_intro_paragraph() {
	local page
	page="$(page_matching '^[[:space:]]*2[[:space:]]*$')"
	[ -n "${page}" ] && grep -qF 'How the study was set up' <<<"$(pdf_page_text "${output}" "${page}")"
}

# Succeed when the divider of the second chapter shows the first sentence of its first paragraph,
# with its citation, and the second sentence stays in the body.
divider_intro_first_sentence() {
	local page
	page="$(page_matching '^[[:space:]]*2[[:space:]]*$')"
	[ -n "${page}" ] &&
		grep -qE 'as in earlier work \[1\]\.' <<<"$(pdf_page_text "${output}" "${page}" | tr -s '[:space:]' ' ')" &&
		! grep -qF 'The second sentence' <<<"$(pdf_page_text "${output}" "${page}")" &&
		grep -qF 'The second sentence of the opening paragraph' <<<"$(pdf_text "${output}" | tr -s '[:space:]' ' ')"
}

# Succeed when the references heading and the first reference are on the same page.
references_same_page() {
	local page
	page="$(page_matching '^[[:space:]]*References[[:space:]]*$')"
	[ -n "${page}" ] && grep -qF '[1] J. Doe' <<<"$(pdf_page_text "${output}" "${page}")"
}

# Succeed when the closing page holds the contact, the ORCID, the licence and the colophon, and no
# running header.
closing_page() {
	local text squashed
	text="$(pdf_page_text "${output}" "$(pdf_page_count "${output}")")"
	squashed="$(tr -d '[:space:]' <<<"${text}")"
	grep -qiF 'Contact' <<<"${squashed}" && grep -qF 'ana@example.org' <<<"${text}" &&
		grep -qF '0000-0002-0724-1961' <<<"${text}" &&
		grep -qiF 'Licence' <<<"${squashed}" && grep -qF 'CC BY 4.0' <<<"${text}" &&
		grep -qiF 'Colophon' <<<"${squashed}" &&
		! grep -qF 'Clinical study report' <<<"${text}"
}

# Answer the number of text lines of a page that are links to a page of the document, and the number
# of text lines that hold a link and also text outside the link.
# $1 page number.
page_link_lines() {
	pdftohtml -xml -i -stdout -f "$1" -l "$1" "${output}" 2>/dev/null | awk '
		/<text / {
			match($0, /top="[0-9]+"/)
			top = substr($0, RSTART + 5, RLENGTH - 6)
			if ($0 ~ /<a href="[^"]*#[0-9]+">/) { linked[top] = 1 } else { plain[top] = 1 }
		}
		END {
			for (top in linked) { n++; if (top in plain) { mixed++ } }
			printf "%d %d\n", n, mixed
		}'
}

# Succeed when every entry of a chapter contents page is a link to a page of the document.
# $1 page number of the chapter contents page.
chapter_toc_links() {
	local entries links mixed
	entries="$(contents_entries "$1" | grep -c .)"
	read -r links mixed <<<"$(page_link_lines "$1")"
	[ "${entries}" -ge 3 ] && [ "${links}" -eq "${entries}" ] && [ "${mixed}" -eq 0 ]
}

# Succeed when the references are unnumbered and come first, then the appendix, lettered by typst-extras
# (A, A.1), then the supplementary section, numbered S1. The appendix divider and the contents show the
# letter, the chapter contents page the kicker Appendix A, and the running header Appendix A: Listings.
appendix_numbering() {
	local text squashed order
	text="$(pdf_text "${output}")"
	squashed="$(tr -d '[:space:]' <<<"${text}")"
	grep -qE '(^|[[:space:]])A\.1[[:space:]]+Subject listings' <<<"${text}" &&
		grep -qE '(^|[[:space:]])S1\.1[[:space:]]+Extra table' <<<"${text}" &&
		! grep -qE '[0-9A-Z][[:space:]]+References' <<<"${text}" &&
		grep -qF 'APPENDIXAInthischapter' <<<"${squashed}" &&
		grep -qF 'SUPPLEMENTARYS1Inthischapter' <<<"${squashed}" &&
		grep -qE '^[[:space:]]*A[[:space:]]*$' <<<"${text}" &&
		grep -qF 'Appendix A: Listings' <<<"${text}" &&
		order="$(contents_entries 2 | grep -oE '(References|A[[:space:]]+Listings|S1[[:space:]]+Extra tables)' | tr -s ' ' | tr '\n' '|')" &&
		[ "${order}" = 'References|A Listings|S1 Extra tables|' ]
}

# Succeed when the first chapter contents page lists the sections and hides the subsections.
chapter_toc_depth_one() {
	local entries
	entries="$(contents_entries 4)"
	grep -qF 'Background' <<<"${entries}" && grep -qF 'Objectives' <<<"${entries}" && ! grep -qF 'History' <<<"${entries}"
}

# Succeed when both pages of the chapter contents have the running header.
chapter_toc_flows_header() {
	local page
	page="$(page_matching 'In this chapter')"
	[ -n "${page}" ] &&
		grep -qF 'Clinical study report' <<<"$(pdf_header "${output}" "${page}")" &&
		grep -qF 'Clinical study report' <<<"$(pdf_header "${output}" $((page + 1)))"
}

# Succeed when the 40 entries of the chapter contents run over two pages.
chapter_toc_flows() {
	local page first second
	page="$(page_matching 'In this chapter')"
	[ -n "${page}" ] || return 1
	first="$(contents_entries "${page}" | grep -c 'Section')"
	second="$(contents_entries $((page + 1)) | grep -c 'Section')"
	[ "${first}" -gt 0 ] && [ "${second}" -gt 0 ] && [ $((first + second)) -eq 40 ]
}

# Succeed when no word of the cover reaches into the shapes of the cover motif or into the footer band.
long_title_clear() {
	local size width height extent
	size="$(typst_value "${typ}" mc-cover-motif-size 'mc-cover-motif-size.pt()')"
	width="$(pdftotext -bbox -f 1 -l 1 "${output}" - | sed -nE 's/.*<page width="([0-9.]+)" height="([0-9.]+)".*/\1/p')"
	height="$(pdftotext -bbox -f 1 -l 1 "${output}" - | sed -nE 's/.*<page width="([0-9.]+)" height="([0-9.]+)".*/\2/p')"
	extent="$(motif_extent)"
	[ -n "${size}" ] && [ -n "${width}" ] && [ -n "${extent}" ] &&
		grep -q ' clinical$' <<<"$(page1_words)" &&
		page1_words | awk -v width="${width}" -v height="${height}" -v size="${size}" -v extent="${extent}" '
			BEGIN {
				split(extent, e, " ")
				left = width - (100 - e[1]) / 100 * size
				bottom = e[2] / 100 * size
				band = height - 25 / 25.4 * 72
			}
			$2 < bottom && $3 > left { bad = 1 }
			$4 > band && !($2 in lines) { lines[$2] = 1; count++ }
			$2 < band && $4 > band { bad = 1 }
			END { exit (bad || count > 1) }'
}

# Succeed when the book has its cover, its contents, the divider and the contents page of its first
# chapter, and the closing page last.
book_structure() {
	local page
	page="$(page_matching 'In this chapter')"
	[ -n "${page}" ] &&
		grep -qF 'Clinical study report' <<<"$(pdf_page_text "${output}" 1)" &&
		! grep -qF 'Contents' <<<"$(pdf_page_text "${output}" 1)" &&
		[ "$(contents_entries 2 | grep -c 'Study objectives and design')" -eq 1 ] &&
		grep -qE '^[[:space:]]*1[[:space:]]*$' <<<"$(pdf_page_text "${output}" $((page - 1)))" &&
		grep -qF 'Study objectives and design' <<<"$(pdf_page_text "${output}" $((page - 1)))" &&
		grep -qiF 'Colophon' <<<"$(pdf_page_text "${output}" "$(pdf_page_count "${output}")")"
}

# Succeed when the divider of a book chapter shows the description of its front matter.
book_description() {
	local page
	page="$(page_matching '^[[:space:]]*2[[:space:]]*$')"
	[ -n "${page}" ] && grep -qF 'The statistical methods, from the analysis sets' <<<"$(pdf_page_text "${output}" "${page}")"
}

# Succeed when the book "Appendices" part has a page of its own with no header and no page number.
book_appendices_divider() {
	local page text
	page="$(page_matching '^[[:space:]]*Appendices[[:space:]]*$')"
	[ -n "${page}" ] || return 1
	text="$(pdf_page_text "${output}" "${page}")"
	! grep -qF 'Clinical study report' <<<"${text}" && ! grep -qE '[0-9]+ / [0-9]+' <<<"${text}"
}

# Succeed when no page shows the front matter block of a chapter as a code window.
book_no_title_block() {
	local text
	text="$(pdf_text "${output}")" || return 1
	[ -n "${text}" ] && ! grep -qi 'quarto-title-block' <<<"${text}"
}

# Succeed when the book appendices are lettered, A.1 for their sections, and the references are unnumbered.
book_appendix_numbering() {
	grep -qE '(^|[[:space:]])A\.1[[:space:]]+Individual subject data listings' <<<"$(pdf_text "${output}")" &&
		grep -qE '^[[:space:]]*A[[:space:]]+Listings' <<<"$(contents_entries 2)" &&
		grep -qE '^[[:space:]]*References' <<<"$(contents_entries 2)" &&
		! grep -qE '[0-9A-Z][[:space:]]+References' <<<"$(pdf_text "${output}")"
}

# Succeed when the references heading is unnumbered and comes after the body and before the appendix,
# and the first reference follows it.
references_last() {
	local order
	! grep -qE '[0-9A-Z][[:space:]]+References' <<<"$(pdf_text "${output}")" &&
		order="$(pdf_text "${output}" | grep -oE '^[[:space:]]*([0-9]+[[:space:]]+)?(Introduction|References|\[1\] J\. Doe|Appendix A)' |
			sed -E 's/^[[:space:]]+//; s/^[0-9]+[[:space:]]+//' | tr '\n' '|')" &&
		{
			printf '# order: %s\n' "${order}"
			[ "${order}" = 'Introduction|References|[1] J. Doe|Appendix A|' ]
		}
}

# Succeed when page 1 shows the terminal prompt and cursor round the title
# for the terminal preset, and neither for another preset.
# $1 preset.
terminal_marks() {
	local text
	text="$(pdf_page_text "${output}" 1)"
	if [ "$1" = terminal ]; then
		grep -qF '█' <<<"${text}" && grep -qE '^[[:space:]]*\$' <<<"${text}"
	elif grep -qF '█' <<<"${text}"; then
		return 1
	fi
}

# Succeed when the PDF holds no "Bibliography" heading and the Typst source has no bibliography call.
no_bibliography() {
	! grep -qF Bibliography <<<"$(pdf_text "${output}")" && ! grep -qF '#bibliography(' "${typ}"
}

# Succeed when the Typst source keeps its bibliography call.
keeps_bibliography() {
	grep -qF '#bibliography(' "${typ}"
}

case "${1:-}" in
no-bibliography)
	expect "no-bibliography" "no Bibliography heading and no bibliography call when nothing is cited" no_bibliography
	;;
nocite-bibliography)
	expect "nocite-bibliography" "the bibliography call stays when a nocite entry lists a source" keeps_bibliography
	;;
references-last)
	expect "references-last" "Introduction, then the unnumbered References and the first reference, then Appendix A" references_last
	;;
compact)
	expect "compact-first-page" "the title, the abstract and the first heading on page 1" compact_first_page
	expect "compact-headings-inline" "two level 1 headings on page 1" compact_headings_inline
	expect "compact-no-gap" "the abstract less than 15 mm below the author line" compact_no_gap
	expect "compact-clear-of-motif" "no text inside the shapes of the ${2:?compact needs a preset} motif" clear_of_motif
	expect "compact-terminal-marks" "the terminal prompt and cursor round the title for the terminal preset only" terminal_marks "$2"
	;;
compact-short)
	expect "compact-clear-of-motif" "no text inside the shapes of the ${2:?compact-short needs a preset} motif" clear_of_motif
	expect "compact-short-paragraph" "a first paragraph of several lines, so a line can reach the motif" first_paragraph_long
	;;
full)
	expect "full-structure" "pages in the order cover, contents, divider, chapter contents, body, and the closing page last" full_structure
	expect "full-divider-intro" "the first paragraph of a chapter with no description on its divider" divider_intro_paragraph
	expect "full-divider-first-sentence" "only the first sentence, with its citation, on the divider" divider_intro_first_sentence
	expect "references-same-page" "the references heading and the first reference on the same page" references_same_page
	expect "full-closing-page" "the contact, the ORCID, the licence and the colophon on the last page" closing_page
	expect "chapter-toc-links" "one link annotation for each entry of the chapter contents page" chapter_toc_links 4
	expect "full-terminal-marks" "the terminal prompt and cursor round the cover title for the terminal preset only" terminal_marks "${2:?full needs a preset}"
	expect "appendix-numbering" "unnumbered references, then Appendix A with A.1 sections, then S1 with S1.1 sections, in that order" appendix_numbering
	;;
full-depth)
	expect "chapter-toc-depth" "the sections and not the subsections on the chapter contents page" chapter_toc_depth_one
	;;
full-flows)
	expect "chapter-toc-flows" "the 40 entries of the chapter contents over two pages" chapter_toc_flows
	expect "chapter-toc-flows-header" "the running header on both chapter contents pages" chapter_toc_flows_header
	;;
long-title)
	expect "long-title-no-overlap" "no cover word inside the shapes of the ${2:?long-title needs a preset} motif or in the footer band" long_title_clear
	;;
book)
	expect "book-structure" "cover, contents, the divider and the contents page of chapter 1, and the closing page last" book_structure
	expect "book-description" "the description of the chapter front matter on its divider" book_description
	expect "book-chapter-toc-links" "one link annotation for each entry of the first chapter contents page" \
		chapter_toc_links "$(page_matching 'In this chapter')"
	expect "book-appendices-divider" "the Appendices part on a divider page with no header and no page number" book_appendices_divider
	expect "book-no-title-block" "no QUARTO-TITLE-BLOCK code window from a chapter front matter" book_no_title_block
	expect "book-appendix-numbering" "lettered appendices, A.1 sections and unnumbered references" book_appendix_numbering
	;;
*)
	printf 'Bail out! unknown case %s\n' "${1:-}"
	exit 1
	;;
esac
tap_done

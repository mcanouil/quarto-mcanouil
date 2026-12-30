#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output, typ, ext_dir, tests_dir and tap_n are set by lib.sh
set -euo pipefail

# Check hook: the layout of a Typst PDF, read from its text, its pixels and its tag tree.
#
# Usage: pdf.sh report <preset>
#        pdf.sh code-window <preset>
#        pdf.sh callout-label <preset>
#        pdf.sh report-no-author
#        pdf.sh center-alias
#        pdf.sh subdir
#        pdf.sh footer-et-al
#        pdf.sh rights-forms
#        pdf.sh footer-link
#        pdf.sh running-header
#        pdf.sh photo <shown|hidden>
#        pdf.sh paper-margin
#        pdf.sh article-margin
#        pdf.sh article-frame
#        pdf.sh wide-table [margin]
#        pdf.sh margin-notes
#        pdf.sh footer-logo-gap
#        pdf.sh title-descender
#
# Exits 77 for a format other than Typst.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ "${format}" = typst ] || skip_format pdf.sh
need pdftotext
need pdfinfo
need pdffonts
need pdftoppm
need python3

# Succeed when the motif colour shows at every sample point of page 1.
# $1 preset.
motif_corner() {
	local preset="$1" image side mode=light paper colour point
	image="$(page1_image)"
	side="$(motif_side_px)"
	[ "${preset}" != terminal ] || mode=dark
	paper="$(hex_rgb "$(preset_value "${preset}" "${mode}" paper)")"
	colour="$(hex_rgb "$(preset_value "${preset}" "${mode}" "$(motif_token "${preset}")")")"
	[ "${side}" -gt 50 ] || return 1
	for point in $(motif_points "${preset}"); do
		shows_motif "$(motif_pixel "${image}" "${side}" "${point%,*}" "${point#*,}")" "${paper}" "${colour}" || return 1
	done
}

# Succeed when the tag tree has a Document and no decoration, and the text has
# no motif glyph.
decoration_is_artefact() {
	local struct="${output%.pdf}.struct"
	pdfinfo -struct-text "${output}" >"${struct}"
	[ -s "${struct}" ] && grep -qE '^Document' "${struct}" &&
		! grep -qE 'Figure|Artifact|Shape' "${struct}" &&
		! grep -qE '[■□▲△●○◆◇]' <<<"$(pdf_page_text "${output}" 1)"
}

# Succeed when every slots( call of the Typst source has left:, centre: and right: only.
slots_three_only() {
	local calls line
	calls="$(grep -E '^[[:space:]]*[^/[:space:]].*slots\(' "${typ}" || true)"
	[ "$(grep -c . <<<"${calls}")" -ge 2 ] || return 1
	while IFS= read -r line; do
		[ -n "${line}" ] || continue
		# A slot holds content in brackets, such as #mc-logo(height: 9pt), whose
		# own arguments are not arguments of slots().
		[ "$(sed -E 's/\[[^]]*\]//g' <<<"${line#*slots(}" | grep -oE '[a-z-]+: ' | tr -d ' ' | tr '\n' ' ')" = "left: centre: right: " ] || return 1
	done <<<"${calls}"
}

# Answer the last two lines of a page of a PDF that hold text: the footer
# line of slots, then the page number line.
# $1 PDF file. $2 page number.
pdf_footer_lines() {
	pdf_page_text "$1" "$2" | grep -v '^[[:space:]]*$' | tail -n 2
}

# Succeed when the page 2 footer reads 'Test Author | Version 1.2' on one
# line, and the page number '2 / <total>' alone on the line below.
page_number_format() {
	local total lines
	total="$(pdf_page_count "${output}")"
	lines="$(pdf_footer_lines "${output}" 2)"
	# The layout mode of pdftotext drops the narrow spaces around the slash,
	# so the number is read from the text in content stream order.
	[ "${total}" -ge 3 ] &&
		grep -qE "^[[:space:]]*Test Author[[:space:]]+Version 1\.2[[:space:]]*$" <<<"$(head -n 1 <<<"${lines}")" &&
		grep -qE "^[[:space:]]*2 ?/ ?${total}[[:space:]]*$" <<<"$(tail -n 1 <<<"${lines}")" &&
		grep -qE "(^| )2 / ${total}$" <<<"$(pdftotext -raw -f 2 -l 2 "${output}" - | tr -d '\f')"
}

# Succeed when the page 3 header has the title and a chapter, and page 1 has no header.
report_header() {
	grep -qE '^[[:space:]]*Survival analysis[[:space:]]+(Study design|Results)[[:space:]]*$' <<<"$(pdf_header "${output}" 3)" &&
		! grep -qE 'Survival analysis[[:space:]]+[A-Z]' <<<"$(pdf_header "${output}" 1)"
}

# Succeed when the PDF identifies as PDF/UA-1 and veraPDF finds no failure.
pdfua_default() {
	grep -qE 'pdfuaid:part(>|=")1' <<<"$(pdfinfo -meta "${output}")" && verapdf_ua1 "${output}"
}

# Check the report document of one preset.
# $1 preset.
check_report() {
	local preset="$1"
	find_verapdf
	expect "decoration-artefact-${preset}" "a tag tree without decoration, no motif glyph, and veraPDF ua1 compliance" \
		decoration_is_artefact
	expect "decoration-artefact-ua1-${preset}" "veraPDF ua1 compliance" verapdf_ua1 "${output}"
	expect "motif-corner-${preset}" "the ${preset} motif colour at the motif points $(motif_points "${preset}") of page 1" \
		motif_corner "${preset}"
	if [ "${preset}" = gold ]; then
		expect "page-number-format" "the page 2 footer 'Test Author | Version 1.2', and '2 / <total>' on the line below" page_number_format
		expect "report-header" "the page 3 header 'Survival analysis | | <chapter>', and no header on page 1" report_header
		expect "pdfua-default" "a PDF/UA-1 identification and no veraPDF ua1 failure" pdfua_default
		expect "slots-three-only" "every slots( call of the Typst output with left:, centre: and right: only" slots_three_only
	fi
}

# Succeed when the footer has the version, with no leading separator, and
# the page numbers on the line below.
furniture_missing_metadata() {
	local lines
	lines="$(pdf_footer_lines "${output}" 1)"
	grep -qE '^[[:space:]]*Version 1\.2[[:space:]]*$' <<<"$(head -n 1 <<<"${lines}")" &&
		grep -qE '^[[:space:]]*1 ?/ ?1[[:space:]]*$' <<<"$(tail -n 1 <<<"${lines}")"
}

# Succeed when the page 2 header holds the centre slot text.
centre_in_header() {
	grep -qF 'Middle slot' <<<"$(pdf_header "${output}" 2)"
}

# Succeed when the document in a subdirectory has its fonts and its motif.
subdir_assets() {
	local image side paper colour
	grep -q 'SourceSerif4' <<<"$(pdffonts "${output}")" || return 1
	image="$(page1_image)"
	side="$(motif_side_px)"
	paper="$(hex_rgb "$(preset_value gold light paper)")"
	colour="$(hex_rgb "$(preset_value gold light accent)")"
	shows_motif "$(motif_pixel "${image}" "${side}" 99.5 0.5)" "${paper}" "${colour}"
}

# Succeed when the page 1 footer reads 'First Author et al. | Version 1.2' on
# one line, and the page number '1 / <total>' alone on the line below.
footer_et_al() {
	local lines
	lines="$(pdf_footer_lines "${output}" 1)"
	grep -qE '^[[:space:]]*First Author et al\.[[:space:]]+Version 1\.2[[:space:]]*$' <<<"$(head -n 1 <<<"${lines}")" &&
		grep -qE '^[[:space:]]*1 ?/ ?[0-9]+[[:space:]]*$' <<<"$(tail -n 1 <<<"${lines}")"
}

# Succeed when the footer shows the copyright statement and the licence type.
rights_forms() {
	grep -qF 'All rights reserved. · MIT' <<<"$(pdf_footer_lines "${output}" 1 | head -n 1)"
}

# Succeed when the page on which chapter Beta starts below the top has Alpha in its header, and the
# next page has Beta.
running_header_in_force() {
	local page total lines
	total="$(pdf_page_count "${output}")"
	for ((page = 1; page <= total; page++)); do
		lines="$(pdf_page_text "${output}" "${page}" | grep -v '^[[:space:]]*$')"
		if grep -qE '^[[:space:]]*Beta[[:space:]]*$' <<<"${lines}"; then
			[ "$(grep -nE '^[[:space:]]*Beta[[:space:]]*$' <<<"${lines}" | head -n 1 | cut -d: -f1)" -gt 3 ] &&
				grep -qE 'Survival analysis[[:space:]]+Alpha[[:space:]]*$' <<<"$(pdf_header "${output}" "${page}")" &&
				grep -qE 'Survival analysis[[:space:]]+Beta[[:space:]]*$' <<<"$(pdf_header "${output}" $((page + 1)))"
			return
		fi
	done
	return 1
}

# Answer the Typst test that the code-window theme of a preset must pass, in
# terms of t, the theme, and c, the tokens: the traffic lights at 0.7em, as in
# HTML and Reveal.js, the file name in the muted colour, and the frame and the
# title bar of the preset, and the tint behind the code, all from the tokens.
# $1 preset.
code_window_theme_test() {
	printf 't.traffic-light-size == 0.7em and t.traffic-light-gap == 0.35em and t.label == c.muted and t.muted == c.muted and t.fill == c.tint and t.stroke-thickness == 0.75pt and '
	case "$1" in
	gold) printf 'type(t.stroke.top.paint) == gradient and t.stroke.top.paint.stops().map(s => s.at(0)) == (c.at("accent-low"), c.at("accent-high"), c.at("accent-low")) and t.stroke.top.thickness == 1.5pt and t.stroke.rest == 0.75pt + c.line and t.surface == c.tint and t.radius == 5pt' ;;
	mono) printf 't.stroke.top == 1.5pt + c.ink and t.stroke.rest == none and t.surface == c.tint and t.radius == 0pt' ;;
	quarto) printf 't.border == c.line and t.surface == color.mix((c.ink, 6%%), (c.tint, 94%%)) and t.radius == 6pt' ;;
	terminal) printf 't.border == c.line and t.at("stroke-dash", default: none) == none and t.surface == color.mix((c.ink, 6%%), (c.tint, 94%%)) and t.radius == 0pt' ;;
	esac
}

# Answer the value of a Typst expression evaluated in the laid-out document of
# the kept Typst file, so it can read a state at the location of an element.
# Fails on an error or a warning.
# $1 expression.
typst_in_document() {
	local value
	value="$(QUARTO_LOG_LEVEL=INFO quarto typst eval --in "${typ}" --root / --font-path "${ext_dir}/fonts" "$1" 2>&1)" || {
		printf '# %s\n' "${value}"
		return 1
	}
	value="$(drop_typst_downloads <<<"${value}")"
	if grep -qE '^(error|warning)' <<<"${value}"; then
		printf '# %s\n' "${value}"
		return 1
	fi
	printf '%s\n' "${value}"
}

# Succeed when both code windows of the document read a code-window theme
# that passes the test of the preset, at their own location in the laid-out
# document: the window with "coxph" and the window with "print". A theme set
# after a window, or not at all, fails. Prints the theme each window reads
# when the test fails.
# $1 preset.
code_window_theme() {
	local at result
	at='state("code-window-theme", (:)).at(query(raw.where(text: word)).first().location())'
	result="$(typst_in_document "{ import \"${typ}\": kit-tokens; let c = kit-tokens; (\"coxph\", \"print\").map(word => { let t = ${at}; t.len() > 0 and $(code_window_theme_test "$1") }) }")" || {
		printf '%s\n' "${result}"
		return 1
	}
	[ "${result}" = '[true,true]' ] || {
		typst_in_document "{ (\"coxph\", \"print\").map(word => repr(${at})) }" | sed 's/^/# theme at the windows: /'
		return 1
	}
}

# Succeed when the code of both windows sits inside a window for code-window,
# and the code of the block with no window does not: the highlighted code
# drops its own frame only inside a window, so the window frame is the only
# edge there.
code_window_body_frame() {
	local result
	result="$(typst_in_document '("coxph", "print", "nrow").map(word => state("cw-in-window", false).at(query(raw.where(text: word)).first().location()))')" || {
		printf '%s\n' "${result}"
		return 1
	}
	[ "${result}" = '[true,true,false]' ] || {
		printf '# inside a window, for coxph, print and nrow: %s\n' "${result}"
		return 1
	}
}

# Succeed when the capital letters of the callout label sit in the middle of
# its icon on page 1, within 0.4 pt. The page is read at 600 dpi in the 40 pt
# above the first word of the callout body ("Hazard"): the icon is the first
# group of columns in the icon colour, the label the pixels in the label colour
# to its right, and rows that a frame edge crosses are left out.
# $1 preset.
callout_label_centred() {
	local scheme=light body top dir
	[ "$1" != terminal ] || scheme=dark
	body="$(pdftotext -bbox -f 1 -l 1 "${output}" - | sed -n 's/.*yMin="\([0-9.]*\)".*>Hazard<.*/\1/p' | head -n 1)"
	[ -n "${body}" ] || {
		printf '# no callout body found\n'
		return 1
	}
	# Only the band above the body, 40 pt high and 4 in wide from the left edge.
	top="$(awk -v y="${body}" 'BEGIN { printf "%d", y * 600 / 72 - 333 }')"
	dir="$(mktemp -d)"
	pdftoppm -r 600 -f 1 -l 1 -x 0 -y "${top}" -W 2400 -H 333 -singlefile "${output}" "${dir}/band"
	python3 -I - "${dir}/band.ppm" \
		"$(preset_value "$1" "${scheme}" "$(case "$1" in gold | mono) echo note ;; *) echo note-text ;; esac)")" \
		"$(preset_value "$1" "${scheme}" note-text)" <<'PY'
import sys

path, ring_hex, text_hex = sys.argv[1:4]
with open(path, "rb") as handle:
    data = handle.read()
parts = data.split(b"\n", 3)
width, height = map(int, parts[1].split())
pixels = parts[3]

def rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))

def matcher(colour):
    def near(x, y):
        i = (y * width + x) * 3
        return sum(abs(pixels[i + k] - colour[k]) for k in range(3)) < 80
    return near

ring_near, text_near = matcher(rgb(ring_hex)), matcher(rgb(text_hex))

def edge_row(y):
    return sum(ring_near(x, y) for x in range(0, width, 8)) > width / 8 * 0.3

band = [y for y in range(0, height, 2) if not edge_row(y)]
# Every third row is enough to find the columns of the icon and the label.
columns = sorted({x for x in range(width) for y in band[::3] if ring_near(x, y)})
if not columns:
    sys.exit("# no icon found")
groups = []
for x in columns:
    if groups and x - groups[-1][1] <= 6:
        groups[-1][1] = x
    else:
        groups.append([x, x])
# A frame edge or a start bar runs down to the body; the icon stops above it.
# The last three rows of the band touch the body, and only edges reach them.
low = band[-3:]
icon = next((g for g in groups if not any(ring_near(x, y) for x in range(g[0], g[1] + 1) for y in low)), None)
if icon is None:
    sys.exit("# no icon found")
left, right = icon
ring_rows = [y for y in band if any(ring_near(x, y) for x in range(left, right + 1))]
text_rows = [y for y in band if any(text_near(x, y) for x in range(right + 8, min(width, right + 1200), 2))]
if not ring_rows or not text_rows:
    sys.exit("# no icon or no label rows")
offset = ((text_rows[0] + text_rows[-1]) - (ring_rows[0] + ring_rows[-1])) / 2 * 72 / 600
print("# label middle minus icon middle: %.2f pt" % offset)
sys.exit(0 if abs(offset) <= 0.4 else 1)
PY
	local status=$?
	rm -rf "${dir}"
	return "${status}"
}

# Succeed when the title in the metadata of the PDF is a given text.
# $1 title.
doc_title() {
	local title
	title="$(pdfinfo "${output}" | sed -n 's/^Title:[[:space:]]*//p')"
	[ "${title}" = "$1" ] || {
		printf '# title: %s\n' "${title}"
		return 1
	}
}

# Succeed when the PDF holds the alt text of the author photo, for "shown",
# or does not, for "hidden".
# $1 shown or hidden.
photo_alt() {
	if grep -qF 'Portrait of Ana Author' <<<"$(pdf_alt_texts "${output}")"; then
		[ "$1" = shown ]
	else
		[ "$1" = hidden ]
	fi
}

# Succeed when every page is US Letter (612 by 792 points).
us_letter_pages() {
	local sizes
	sizes="$(pdfinfo -f 1 -l "$(pdf_page_count "${output}")" "${output}" | grep -E '^Page +[0-9]+ size:')"
	[ -n "${sizes}" ] && ! grep -vqE 'size: +612 x 792 pts' <<<"${sizes}"
}

# Succeed when the text of page 2 starts at the 30 mm left margin (85 pt,
# with 2 pt of tolerance), the header starts at 68 pt in the 40 mm top margin
# (113 pt), the body starts at that margin, and the footer ends at 783 pt in
# the 10 mm bottom margin.
margin_respected() {
	pdf_page_words "${output}" 2 | awk '{ print $2, $1, $4 }' | sort -n | awk '
		NR == 1 { left = $2; top = $1 }
		{ if ($2 < left) left = $2; if ($3 > bottom) bottom = $3 }
		body == "" && $1 > top + 5 { body = $1 }
		END {
			printf "# left %.1f, top %.1f, body %.1f, bottom %.1f\n", left, top, body, bottom
			exit !(left > 83 && left < 87 && top > 60 && top < 76 && body > 105 && body < 118 && bottom > 776 && bottom < 791)
		}'
}

# Succeed when page 2 of an article keeps the 25 mm top and bottom margins:
# the first body line starts above 80 pt and the footer starts below 786 pt.
# With a 1.25 in margin (90 pt) the body starts at 86 pt and the footer at
# 779 pt. The header is the first line of the page and the footer is the last
# two lines.
article_margin() {
	pdf_page_words "${output}" 2 | awk '{ print $2 }' | sort -n -u | awk '
		{ top[++n] = $1 }
		END {
			printf "# body top %.1f, footer top %.1f\n", top[2], top[n - 1]
			exit !(n > 4 && top[2] > 62 && top[2] < 72 && top[n - 1] > 788 && top[n - 1] < 797)
		}'
}

# Succeed when the header and the page number line of a page span a frame:
# the first word of the header starts at the left edge, the last word of the
# header ends at the right edge, and the page number line ("2 / 5") is centred
# on the middle, all within 0.5 mm. The header is the first line of the page.
# $1 page. $2 left edge, $3 right edge, $4 middle, in millimetres from the left edge of the page.
frame_spans() {
	pdf_page_words "${output}" "$1" | python3 -c '
import sys
left, right, middle = (float(v) for v in sys.argv[1:4])
mm = 25.4 / 72
words = [line.split(None, 4) for line in sys.stdin.read().splitlines()]
words = [(float(a) * mm, float(b) * mm, float(c) * mm, float(d) * mm, w) for a, b, c, d, w in words]
top = min(w[1] for w in words)
header = sorted((w for w in words if abs(w[1] - top) < 1), key=lambda w: w[0])
slash = [w for w in words if w[4] == "/"]
if not header or not slash:
    sys.exit("# no header or no page number line")
line = sorted((w for w in words if abs(w[1] - slash[-1][1]) < 1), key=lambda w: w[0])
start, end = header[0][0], header[-1][2]
centre = (line[0][0] + line[-1][2]) / 2
print("# header %.1f to %.1f mm, page number centre %.1f mm" % (start, end, centre))
sys.exit(0 if abs(start - left) <= 0.5 and abs(end - right) <= 0.5 and abs(centre - middle) <= 0.5 else 1)
' "$2" "$3" "$4"
}

# Succeed when the 12-column table sits in its column, with text of at least
# 8 pt: no word of the table reaches the next word on its line, no word is
# longer than the longest header label (pdftotext joins the words that touch),
# and no word leaves the text column, between the left edge of the other
# words of the page and the same distance from the right page edge, or the
# margin column with "margin". The table runs from the header line, with "Visit", to
# the line below the "Week 24" row. The text size is read from the height of
# the words, against the 11 pt body text.
# $1 "margin" when the table may spread into the outer margin column, which
# ends 8 mm from the page edge.
wide_table_fits() {
	local page width
	page="$(pdf_page_of_word "${output}" Visit)" || {
		printf '# no table found\n'
		return 1
	}
	width="$(pdfinfo -f "${page}" -l "${page}" "${output}" | awk '/^Page +[0-9]+ size:/ { print $4; exit }')"
	pdf_page_words "${output}" "${page}" | awk -v margin="${1:-}" -v width="${width}" '
		{ x0[NR] = $1; y0[NR] = $2; x1[NR] = $3; y1[NR] = $4; w[NR] = $5 }
		$5 == "Visit" && !top { top = $2 }
		$5 == "Baseline" { row = $4 - $2 }
		$5 == "Week" { week = $2; bottom = $4 + ($4 - $2) }
		$5 == "Lorem" { body = $4 - $2 }
		END {
			if (!top || !week || !body) { print "# no table rows or body text found"; exit 1 }
			left = 1e9
			for (i = 1; i <= NR; i++) {
				if (y0[i] >= top - 1 && y0[i] <= bottom) { table[++n] = i; continue }
				if (x0[i] < left) left = x0[i]
			}
			right = margin == "margin" ? width - 8 * 72 / 25.4 : width - left
			size = 11 * row / body
			printf "# table text %.1f pt, table words %d\n", size, n
			if (size < 7.95) { print "# table text below 8 pt"; bad = 1 }
			for (j = 1; j <= n; j++) {
				i = table[j]
				if (length(w[i]) > 11) { printf "# %s is more than one word\n", w[i]; bad = 1 }
				if (x0[i] < left - 0.5 || x1[i] > right + 0.5) {
					printf "# %s at %.1f to %.1f, out of %.1f to %.1f\n", w[i], x0[i], x1[i], left, right; bad = 1
				}
				for (m = 1; m <= n; m++) {
					o = table[m]
					if (o != i && y0[o] < y1[i] - 1 && y0[i] < y1[o] - 1 && x0[o] >= x0[i] && x0[o] < x1[i] + 1) {
						printf "# %s touches %s\n", w[i], w[o]; bad = 1
					}
				}
			}
			exit bad
		}'
}

# Succeed when the margin note, the aside and the margin footnote of page 1
# show in the text: the note and the aside start at the left of the text
# column, within 20 pt, and no word of the page reaches another.
margin_notes_in_text() {
	pdf_page_words "${output}" 1 | awk '
		{ x0[NR] = $1; y0[NR] = $2; x1[NR] = $3; y1[NR] = $4; w[NR] = $5 }
		NR == 1 || $1 < left { left = $1 }
		$5 == "Zebra" { zebra = $1 }
		$5 == "Yak" { yak = $1 }
		$5 ~ /Xerus/ { xerus = 1 }
		END {
			if (!zebra || !yak || !xerus) { print "# a note is missing from page 1"; exit 1 }
			if (zebra > left + 20) { printf "# the margin note starts at %.1f, the text at %.1f\n", zebra, left; bad = 1 }
			if (yak > left + 20) { printf "# the aside starts at %.1f, the text at %.1f\n", yak, left; bad = 1 }
			for (i = 1; i <= NR; i++) for (j = i + 1; j <= NR; j++) {
				if (y0[j] < y1[i] - 3 && y0[i] < y1[j] - 3 && x0[j] < x1[i] - 0.5 && x0[i] < x1[j] - 0.5) {
					printf "# %s reaches %s\n", w[i], w[j]; bad = 1
				}
			}
			exit bad
		}'
}

# Succeed when the logo of the page 1 footer starts at least 8 pt to the
# right of the page number. The page is read at 144 dpi, 2 pixels to the
# point, in the band of the last word of the footer line, the total of the
# page number: the logo is the first column of pixels right of that word, past
# the antialiased edge of its last glyph, with a pixel that differs from the
# paper.
footer_logo_gap() {
	local word y0 x1 y1 dir image width height paper x y
	word="$(pdf_page_words "${output}" 1 | awk '$2 > y + 1 { y = $2; x = 0 } $2 >= y - 1 && $1 >= x { x = $1; line = $0 } END { print line }')"
	[ -n "${word}" ] || {
		printf '# no footer found\n'
		return 1
	}
	read -r _ y0 x1 y1 _ <<<"${word}"
	dir="$(mktemp -d)"
	# shellcheck disable=SC2064 # the trap removes this call's directory, so it expands now
	trap "rm -rf '${dir}'" RETURN
	pdftoppm -r 144 -f 1 -l 1 -x "$(awk -v v="${x1}" 'BEGIN { printf "%d", v * 2 }')" -y "$(awk -v v="${y0}" 'BEGIN { printf "%d", v * 2 - 8 }')" \
		-W 60 -H "$(awk -v a="${y0}" -v b="${y1}" 'BEGIN { printf "%d", (b - a) * 2 + 16 }')" -singlefile "${output}" "${dir}/band"
	image="${dir}/band.ppm"
	read -r width height <<<"$(ppm_size "${image}")"
	paper="$(hex_rgb "$(preset_value gold light paper)")"
	for ((x = 2; x < width; x++)); do
		for ((y = 0; y < height; y += 2)); do
			if [ "$(colour_distance "$(pixel "${image}" "${x}" "${y}")" "${paper}")" -gt 60 ]; then
				printf '# gap between the page number and the logo: %s pt\n' "$((x / 2))"
				[ "${x}" -ge 16 ]
				return
			fi
		done
	done
	printf '# no logo found right of the page number\n'
	return 1
}

# Succeed when the rule under the title of page 1 starts below the descenders
# of the title. The title is short, so the rule reaches past its text: the
# rule is read from the column 10 mm after the end of the title, as the first
# row from the top of the title that differs from the paper.
title_rule_below_descenders() {
	local image="${output%.pdf}-title"
	pdftoppm -r 144 -f 1 -l 1 -singlefile "${output}" "${image}"
	pdf_page_words "${output}" 1 | python3 -c '
import sys
words = [line.split(None, 4) for line in sys.stdin.read().splitlines()]
title = [w for w in words if w[4] in ("Quarterly", "yg")]
if len(title) != 2:
    sys.exit("# no title words")
top = min(float(w[1]) for w in title)
bottom = max(float(w[3]) for w in title)
right = max(float(w[2]) for w in title)
scale = 144 / 72
with open(sys.argv[1], "rb") as f:
    data = f.read()
parts = data.split(b"\n", 3)
width, height = (int(v) for v in parts[1].split())
pixels = parts[3]
def at(x, y):
    i = (y * width + x) * 3
    return pixels[i:i + 3]
x = int((right + 10 * 72 / 25.4) * scale)
paper = at(x, int(top * scale) - 4)
for y in range(int(top * scale), int((bottom + 40) * scale)):
    if sum(abs(a - b) for a, b in zip(at(x, y), paper)) > 60:
        rule = y / scale
        print("# title bottom %.1f pt, rule top %.1f pt" % (bottom, rule))
        sys.exit(0 if rule >= bottom + 1 else 1)
sys.exit("# no rule found")
' "${image}.ppm"
}

case "${1:-}" in
title-descender)
	expect "title-rule-below-descenders" "the rule under the title below the descenders of the title" title_rule_below_descenders
	;;
footer-logo-gap)
	expect "footer-logo-gap" "at least 8 pt between the page number and the logo of the page 1 footer" footer_logo_gap
	;;
margin-notes)
	expect "margin-notes-in-text" "the margin note, the aside and the margin footnote in the text, with no word over another" margin_notes_in_text
	;;
wide-table)
	expect "wide-table-fits" "the 12 columns of the table in the ${2:-text} column, at 8 pt or more, with no word over the next one" wide_table_fits "${2:-}"
	;;
article-margin)
	expect "article-margin-text" "page 2 text from the 25 mm top margin and the footer in the 25 mm bottom margin" article_margin
	expect "article-margin-frame" "the header and the page number of page 2 within the 30 mm margins" frame_spans 2 30 180 105
	;;
article-frame)
	expect "article-frame" "the header and the page number of page 2 within the 20 mm margins, over the margin note column" frame_spans 2 20 190 105
	;;
photo)
	expect "photo-${2:?photo needs shown or hidden}" "the author photo ${2} in the title block" photo_alt "$2"
	;;
paper-margin)
	expect "paper-us-letter" "every page in US Letter" us_letter_pages
	expect "paper-margin-text" "page 2 text from the 30 mm left margin, with the header in the top margin and the footer in the bottom margin" margin_respected
	;;
doc-title)
	find_verapdf
	expect "doc-title" "the PDF title '${2:?doc-title needs a title}'" doc_title "$2"
	expect "doc-title-ua1" "veraPDF ua1 compliance" verapdf_ua1 "${output}"
	;;
code-window)
	find_verapdf
	expect "typst-code-window-theme-${2:?code-window needs a preset}" "the traffic lights and the ${2} frame and title bar from the tokens, see code_window_theme_test" \
		code_window_theme "$2"
	expect "typst-code-window-body-frame-${2}" "the code drops its own frame inside a window, and keeps it outside" code_window_body_frame
	expect "typst-code-window-ua1-${2}" "veraPDF ua1 compliance" verapdf_ua1 "${output}"
	;;
callout-label)
	expect "typst-callout-label-align-${2:?callout-label needs a preset}" "the capital letters of the callout label in the middle of its icon" \
		callout_label_centred "$2"
	;;
report) check_report "${2:?report needs a preset}" ;;
report-no-author)
	expect "furniture-missing-metadata" "the footer 'Version 1.2' with no leading separator, and '1 / 1' on the line below" furniture_missing_metadata
	;;
center-alias)
	expect "center-alias" "header.center 'Middle slot' in the centre slot of the page 2 header" centre_in_header
	;;
subdir)
	expect "subdir-assets" "Source Serif 4 and the motif on page 1 of a document in a subdirectory" subdir_assets
	;;
rights-forms)
	expect "rights-forms" "the footer 'All rights reserved. · MIT' from copyright.statement and license.type" rights_forms
	;;
footer-link)
	find_verapdf
	expect "footer-link-ua1" "a link in a footer slot keeps veraPDF ua1 compliance" verapdf_ua1 "${output}"
	;;
footer-et-al)
	expect "footer-et-al" "the page 1 footer 'First Author et al. | Version 1.2', with the page number on the line below" footer_et_al
	;;
running-header)
	expect "running-header-in-force" "Alpha in the header of the page where Beta starts below the top, and Beta on the next page" \
		running_header_in_force
	;;
*)
	printf 'Bail out! unknown case %s\n' "${1:-}"
	exit 1
	;;
esac
tap_done

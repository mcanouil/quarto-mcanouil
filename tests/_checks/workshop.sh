#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output, typ and verapdf_bin are set by lib.sh
set -euo pipefail

# Check hook: the workshop type in its three formats, from one session file.
#
# Usage: workshop.sh <preset>    HTML page, PDF handout (solutions at the end) and deck of one preset
#        workshop.sh exercise-break   PDF handout with an exercise at a page break
#        workshop.sh exercise-tall    PDF handout with an exercise taller than a page
#        workshop.sh inline      PDF handout with each solution in its exercise
#        workshop.sh hide        PDF handout without the solutions
#        workshop.sh solution-attrs   a solution keeps its heading, name, identifier, class and data attribute
#
# The HTML page goes to "html.sh workshop" and the deck to "deck.sh workshop".
# This hook checks the PDF handout: the block labels, the session kicker and
# footer, where the solutions are, the page links to them, the code without
# ligatures, and PDF/UA-1 with veraPDF.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# Succeed when the HTML solution keeps its identifier, its extra class, its
# data attribute and its leading heading, and its name joins its title. On
# the page, the extra class and the data attribute sit on a division around
# the disclosure.
# $1 the element of the solution: details (page) or div (deck).
attrs_kept_html() {
	python3 -I - "${output}" "$1" <<'PY'
import re
import sys

html = open(sys.argv[1], encoding="utf-8").read()
tag = sys.argv[2]
wrapper = r"(?:<div\b([^>]*)>\s*)?" if tag == "details" else "()"
found = re.search(wrapper + r"<%s\b([^>]*\bkit-ws-answer\b[^>]*)>(.*?)</%s>" % (tag, tag), html, re.S)
problems = []
if not found:
    sys.exit("# no %s.kit-ws-answer" % tag)
outer, attrs, body = found.groups()
attrs = attrs + " " + (outer or "")
for want in ('id="workedanswer"', 'data-level="easy"'):
    if want not in attrs:
        problems.append("missing %s in <%s%s>" % (want, tag, attrs))
classes = " ".join(re.findall(r'class="([^"]*)"', attrs)).split()
if "worked" not in classes or "kit-ws-answer" not in classes:
    problems.append("classes %r, expected worked and kit-ws-answer" % classes)
if re.search(r"\bname=", attrs):
    problems.append("the name attribute is still on the element")
label = re.search(r"<summary><span>(.*?)</span></summary>|<span class=\"kit-ws-title\">(.*?)</span>", body, re.S)
title = label and (label.group(1) or label.group(2)).strip()
if title != "Solution 2.1 · Worked answer":
    problems.append("title %r, expected 'Solution 2.1 · Worked answer'" % title)
if not re.search(r"<h3\b[^>]*>.*?Step by step.*?</h3>", body, re.S):
    problems.append("no h3 Step by step in the solution")
if "The worked answer wraps the text" not in body:
    problems.append("the solution text is missing")
second = re.search(r'<%s\b([^>]*\bid="sol-a"[^>]*)>(.*?)</%s>' % (tag, tag), html, re.S)
if not second or "kit-ws-answer" not in second.group(1):
    problems.append("no %s.kit-ws-answer with id sol-a" % tag)
elif "The second answer keeps the id" not in second.group(2):
    problems.append("the text of the sol-a solution is missing")
if not re.search(r'<a href="#/?sol-a" class="quarto-xref"[^>]*>Solution 2\.2</a>', html):
    problems.append("no link to #sol-a (#/sol-a in a deck) with the text Solution 2.2")
if re.search(r'class="[^"]*\bproof\b', html):
    problems.append("a solution was rendered as a Quarto proof")
if "kit-answer-" in html:
    problems.append("the private id prefix leaked into the output")
for problem in problems:
    print("# " + problem)
sys.exit(1 if problems else 0)
PY
}

# Succeed when the solution with the id sol-a is at the end of the handout,
# and its heading carries the label <sol-a>, as the author wrote the id.
# $1 text of the PDF.
solution_sol_id() {
	grep -qF 'Solution 2.2 The second answer keeps the id' <<<"$1" && grep -qE '<sol-a>' "${typ}" &&
		! grep -qF 'kit-answer-' "${typ}"
}

# Answer the first page of the PDF whose text holds a string, or nothing.
# $1 string.
page_of() {
	local page pages
	pages="$(pdf_page_count "${output}")"
	for ((page = 1; page <= pages; page++)); do
		if grep -qF -- "$1" <<<"$(pdftotext -f "${page}" -l "${page}" "${output}" - | tr -s '[:space:]' ' ')"; then
			printf '%s' "${page}"
			return 0
		fi
	done
}

# Succeed when the reference to sol-a reads "Solution 2.2", the PDF has a
# named destination sol-a on the page of that solution, and two link
# annotations (the reference and the "Solution: page n" link) go to it.
# $1 text of the PDF.
solution_links_to_dest() {
	local page dest_page links
	page="$(page_of 'The second answer keeps the id')"
	dest_page="$(pdfinfo -dests "${output}" | awk '$NF == "\"sol-a\"" { print $1 }')"
	links="$(pdf_links_to sol-a)"
	if grep -qF 'compare with Solution 2.2' <<<"$1" && [ -n "${page}" ] && [ "${dest_page}" = "${page}" ] && [ "${links}" -ge 2 ]; then
		return 0
	fi
	printf '# solution page %s, destination page %s, links to sol-a %s\n' "${page}" "${dest_page}" "${links}"
	return 1
}

# Answer the number of link annotations of the PDF that go to a named
# destination, read from its objects and inflated streams.
# $1 destination name.
pdf_links_to() {
	python3 -I - "${output}" "$1" <<'PY'
import re
import sys
import zlib

data = open(sys.argv[1], "rb").read()
chunks = [data]
for match in re.finditer(rb"stream\r?\n", data):
    end = data.find(b"endstream", match.end())
    try:
        chunks.append(zlib.decompress(data[match.end():end]))
    except zlib.error:
        continue
name = re.escape(sys.argv[2].encode())
count = 0
for chunk in chunks:
    for annot in re.findall(rb"<<(?:[^<>]|<<(?:[^<>]|<<[^<>]*>>)*>>)*/Subtype\s*/Link(?:[^<>]|<<(?:[^<>]|<<[^<>]*>>)*>>)*>>", chunk):
        if re.search(rb"/(?:D|Dest)\s*(?:\(" + name + rb"\)|/" + name + rb"\b)", annot):
            count += 1
print(count)
PY
}

if [ "${1:-}" = solution-attrs ]; then
	case "${format}" in
	html) expect "workshop-solution-attrs-html" "the details keeps id, class, data attribute and heading, label with the name" attrs_kept_html details ;;
	revealjs) expect "workshop-solution-attrs-deck" "the veil block keeps id, class, data attribute and heading, label with the name" attrs_kept_html div ;;
	typst)
		need pdftotext
		attrs_text="$(pdftotext "${output}" - | tr -s '[:space:]' ' ')"
		expect "workshop-solution-attrs-pdf" "the end heading with the name, then the solution heading and text" \
			grep -qE 'Solution 2\.1 · Worked answer Step by step The worked answer wraps the text' <<<"${attrs_text}"
		expect "workshop-solution-sol-id-pdf" "the sol-a solution at the end, with its id as a Typst label" \
			solution_sol_id "${attrs_text}"
		expect "workshop-solution-ref-pdf" "the reference reads Solution 2.2, and it and the page link both go to the sol-a destination on the page of the solution" \
			solution_links_to_dest "${attrs_text}"
		find_verapdf
		expect "workshop-solution-attrs-ua1" "veraPDF ua1 compliance" verapdf_ua1 "${output}"
		;;
	*) skip_format workshop.sh ;;
	esac
	tap_done
	exit
fi

case "${format}" in
html) exec bash "$(dirname "${BASH_SOURCE[0]}")/html.sh" workshop "$@" ;;
revealjs) exec bash "$(dirname "${BASH_SOURCE[0]}")/deck.sh" workshop "$@" ;;
typst) ;;
*) skip_format workshop.sh ;;
esac
need pdftotext

readonly SOLUTION_1='The first solution sets two formats in the front matter.'
readonly SOLUTION_2='The second solution labels the figure'
readonly EXERCISE_1='Exercise 2.1 · solo'
readonly EXERCISE_2='Exercise 2.2 · pairs'
readonly CHECKPOINT='Your document renders to HTML and to Typst'

text="$(pdftotext "${output}" - | tr -s '[:space:]' ' ')"

# Answer the position of a string in the text of the PDF, or -1.
# $1 string.
position_of() {
	python3 -I -c 'import sys; print(sys.argv[1].find(sys.argv[2]))' "${text}" "$1"
}

# Succeed when the labels of the blocks and the durations of the exercises
# show as text.
labels_shown() {
	local label status=0
	for label in Objectives Prerequisites "${EXERCISE_1}" "${EXERCISE_2}" Checkpoint; do
		grep -qF -- "${label}" <<<"${text}" || {
			printf '# missing label: %s\n' "${label}"
			status=1
		}
	done
	for label in '15.{1,3}min' '20.{1,3}min'; do
		grep -qE -- "${label}" <<<"${text}" || {
			printf '# missing duration: %s\n' "${label}"
			status=1
		}
	done
	return "${status}"
}

# Succeed when page 1 shows the session as the kicker, the duration, and the
# event and the session in the footer.
session_shown() {
	local first footer
	first="$(pdf_page_text "${output}" 1 | tr -s '[:space:]' ' ')"
	footer="$(pdf_footer "${output}" 1)"
	if grep -qiF 'Session 2 of 7' <<<"${first}" && grep -qF '90 min' <<<"${first}" &&
		grep -qF 'Mastering Quarto CLI' <<<"${footer}" && grep -qF 'Session 2' <<<"${footer}"; then
		return 0
	fi
	printf '# page 1 footer: %s\n' "${footer}"
	return 1
}

# Succeed when each exercise page has the link "Solution: page n", n is the
# page of its solution, and every solution comes after the last block of the
# session (the checkpoint).
# $1 solution sentence. $2 exercise label.
solution_at_end() {
	local solution_page exercise_page
	solution_page="$(page_of "$1")"
	exercise_page="$(page_of "$2")"
	[ -n "${solution_page}" ] && [ -n "${exercise_page}" ] || {
		printf '# solution page "%s", exercise page "%s"\n' "${solution_page}" "${exercise_page}"
		return 1
	}
	grep -qF "Solution: page ${solution_page}" <<<"$(pdftotext -f "${exercise_page}" -l "${exercise_page}" "${output}" - | tr -s '[:space:]' ' ')" || {
		printf '# no "Solution: page %s" on page %s\n' "${solution_page}" "${exercise_page}"
		return 1
	}
	local checkpoint
	checkpoint="$(position_of "${CHECKPOINT}")"
	[ "${checkpoint}" -ge 0 ] || {
		printf '# no checkpoint sentence in the text\n'
		return 1
	}
	[ "$(position_of "$1")" -gt "${checkpoint}" ] || {
		printf '# the solution comes before the checkpoint\n'
		return 1
	}
}

# Succeed when the solution links are links to the solution headings in the
# Typst source.
solution_links() {
	grep -qE 'kit-ws-answer-link\(<kit-answer-1>' "${typ}" &&
		grep -qE '\) <kit-answer-1>' "${typ}" && grep -qE 'kit-ws-answer-link\(<kit-answer-2>' "${typ}"
}

# Succeed when each solution is printed in its exercise, before the next one,
# with no page link.
solutions_inline() {
	local one two
	one="$(position_of "${SOLUTION_1}")"
	two="$(position_of "${SOLUTION_2}")"
	[ "${one}" -gt "$(position_of "${EXERCISE_1}")" ] && [ "${one}" -lt "$(position_of "${EXERCISE_2}")" ] &&
		[ "${two}" -gt "$(position_of "${EXERCISE_2}")" ] && [ "${two}" -lt "$(position_of "${CHECKPOINT}")" ] &&
		! grep -qF 'Solution: page' <<<"${text}"
}

# Succeed when no solution and no page link is in the PDF.
solutions_hidden() {
	! grep -qF -- "${SOLUTION_1}" <<<"${text}" && ! grep -qF -- "${SOLUTION_2}" <<<"${text}" &&
		! grep -qF 'Solution' <<<"${text}"
}

# Succeed when no page starts with a "Solution: page n" link, so a link is never alone at the top of a page
# after its exercise box.
solution_links_follow_boxes() {
	local page pages first status=0
	grep -qF 'Solution: page' <<<"$(pdftotext "${output}" -)" || {
		printf '# no solution link in the PDF\n'
		return 1
	}
	pages="$(pdf_page_count "${output}")"
	for ((page = 1; page <= pages; page++)); do
		first="$(pdftotext -f "${page}" -l "${page}" "${output}" - | awk 'NF { print; exit }')"
		case "${first}" in
		"Solution: page"*)
			printf '# page %s starts with "%s"\n' "${page}" "${first}"
			status=1
			;;
		esac
	done
	return "${status}"
}

# Succeed when every marker is in the text of the PDF.
# $@ markers.
markers_present() {
	local marker status=0 flat
	flat="$(pdftotext "${output}" - | tr -s '[:space:]' ' ')"
	for marker in "$@"; do
		grep -qF -- "${marker}" <<<"${flat}" || {
			printf '# missing: %s\n' "${marker}"
			status=1
		}
	done
	return "${status}"
}

# Succeed when the header band of page 2 is blank: a header with no text draws no rule either.
header_band_blank() {
	local prefix="${output%.pdf}-header"
	pdftoppm -r 50 -f 2 -l 2 -singlefile "${output}" "${prefix}"
	python3 -I - "${prefix}.ppm" <<'PY'
import sys

data = open(sys.argv[1], "rb").read()
magic, size, _depth, pixels = data.split(b"\n", 3)
width, height = map(int, size.split())
paper = pixels[(3 * width + 40) * 3:(3 * width + 40) * 3 + 3]
dpmm = 50 / 25.4
inked = 0
for y in range(int(8 * dpmm), int(22 * dpmm)):
    for x in range(int(10 * dpmm), width - int(10 * dpmm)):
        at = (y * width + x) * 3
        if sum(abs(a - b) for a, b in zip(pixels[at:at + 3], paper)) > 40:
            inked += 1
if inked:
    sys.exit("# %d inked pixels in the header band of page 2" % inked)
PY
}

# Succeed when the Typst raw show rule turns ligatures and contextual
# alternates off.
no_ligatures() {
	grep -qE 'show raw: set text\(.*ligatures: false' "${typ}" && grep -qE 'show raw: set text\(.*"calt": 0' "${typ}"
}

case "${1:-}" in
gold | mono | quarto | terminal)
	expect "workshop-pdf-labels-${1}" "the block labels as text, with the exercise number, duration and format" labels_shown
	expect "workshop-pdf-session-${1}" "the session kicker and duration on page 1, the event and the session in the footer" session_shown
	expect "workshop-pdf-end-${1}" "the first solution after the checkpoint, behind a \"Solution: page n\" link on its exercise page" \
		solution_at_end "${SOLUTION_1}" "${EXERCISE_1}"
	expect "workshop-pdf-end-second-${1}" "the second solution after the checkpoint, behind its page link" \
		solution_at_end "${SOLUTION_2}" "${EXERCISE_2}"
	expect "workshop-pdf-link-with-box-${1}" "the solution link stays on the page of its exercise box" solution_links_follow_boxes
	expect "workshop-pdf-no-header-rule-${1}" "no header rule on page 2, where every header slot is empty" header_band_blank
	expect "workshop-pdf-end-links-${1}" "the page links point at the solution headings" solution_links
	expect "no-ligatures-pdf-${1}" "ligatures: false and calt off in the Typst raw show rule" no_ligatures
	find_verapdf
	expect "workshop-pdf-ua1-${1}" "veraPDF ua1 compliance" verapdf_ua1 "${output}"
	;;
exercise-tall)
	expect "workshop-pdf-tall-text" "the whole text of an exercise taller than a page" markers_present TALL-START TALL-MIDDLE TALL-END
	expect "workshop-pdf-tall-link" "the solution link not alone at the top of a page" solution_links_follow_boxes
	expect "workshop-pdf-tall-link-shown" "the solution link present" markers_present "Solution: page"
	;;
exercise-break)
	expect "workshop-pdf-break-link-with-box" "the solution link stays on the page of its exercise box" solution_links_follow_boxes
	expect "workshop-pdf-break-no-header-rule" "no header rule on page 2, where every header slot is empty" header_band_blank
	;;
inline)
	expect "workshop-pdf-inline" "each solution inside its exercise, and no page link" solutions_inline
	find_verapdf
	expect "workshop-pdf-inline-ua1" "veraPDF ua1 compliance" verapdf_ua1 "${output}"
	;;
hide)
	expect "workshop-pdf-hide" "no solution text and no solution link" solutions_hidden
	expect "workshop-pdf-hide-labels" "the block labels still shown" labels_shown
	;;
*)
	printf 'Bail out! unknown case %s\n' "${1:-}"
	exit 1
	;;
esac
tap_done

#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output, ext_dir, tests_dir and tap_n are set by lib.sh
set -euo pipefail

# Check hook: the slide types of a Reveal.js deck, read from the HTML, from a
# headless browser and from axe-core.
#
# Usage: deck.sh <preset>              slide types, footer, motif, closing slide, axe and painted contrast
#        deck.sh long-title <preset>   title, section and closing text clear of the motif
#        deck.sh dark <preset>         axe on a brand-mode: dark deck
#        deck.sh closing-refs          the bibliography on a references slide, and not on the closing slide
#        deck.sh references <title>    the bibliography of the section slide with this title on a slide of its own
#        deck.sh references-last-slide   a references slide after the last content slide
#        deck.sh references-subheading   the same, after a heading below the slide level
#        deck.sh references-bare-slide   the bibliography on the empty references slide of the author
#        deck.sh chrome <preset>       five callouts above the footer, the footer logo kept, the logo ink on a dark author background, an inline arrow on one line, a wide table inside the slide, tabs centred in their bar (mono and quarto), no focus ring around a slide
#        deck.sh logo-brand            no Quarto slide logo, slide number kept at the bottom with a brand logo
#        deck.sh logo-off              no title slide logo with logo: false
#        deck.sh footer-own            the author's footer in the centre, rights on closing and title slides
#        deck.sh print-chrome          footer and slide number of each page in the print layout of a PDF export
#        deck.sh print-number-off      the footer of each page with slide-number: false
#        deck.sh scroll-state          the states of the current slide on the viewport in scroll view
#        deck.sh author-attributes     the author's background colour and state kept on a dark slide
#        deck.sh slide-level-one       level-1 headings as content slides with slide-level: 1
#        deck.sh root-scope            deck tokens win over a later :root rule
#        deck.sh ground-schemes        ground slides take the dark ground of a brand with one ground per scheme
#        deck.sh workshop <preset>     workshop blocks, solutions in a hidden veil group, no ligatures, guarded motion, axe
#        deck.sh footer-wrap           a long left footer slot on two lines, the right slot whole, every slot inside the row
#        deck.sh footer-wrap-url       a long address in the left footer slot clear of the centre slot
#        deck.sh print-no-logo         the slide number inside the right footer slot of a print page with no logo
#
# Exits 77 for a format other than Reveal.js.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ "${format}" = revealjs ] || skip_format deck.sh
need python3
need node

readonly SPEAKER_EVENT='Mickaël Canouil · useR! 2026 · Warwick'
readonly TALK_TITLE='Quarto extensions'
readonly CLOSING_LINKS=('mickael.canouil.fr' '@mickael.canouil.fr' 'github.com/mcanouil')
readonly LICENCE='Slides: m.canouil.dev/user2026 · CC BY 4.0'
readonly CORNER_SLIDES=(title-slide brand-presets kit-closing)

# Answer one line per slide of the deck, tab separated: id, classes,
# data-background-gradient, data-background-color, data-footer, data-state,
# 1 for a slide with the kit-motif class else 0, link count, text.
slide_table() {
	python3 -I - "${output}" <<'PY'
import sys
from html.parser import HTMLParser

VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}


class Slides(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.stack = []
        self.slides = []
        self.in_slides = 0
        self.depth = 0
        self.skip = 0

    def current(self):
        for item in reversed(self.stack):
            if item is not None:
                return item
        return None

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        classes = (attrs.get("class") or "").split()
        if tag in VOID:
            return
        self.depth += 1
        if tag == "div" and "slides" in classes and not self.in_slides:
            self.in_slides = self.depth
        if tag in ("script", "style", "aside"):
            self.skip += 1
        slide = None
        if self.in_slides and tag == "section" and (attrs.get("id") or "slide" in classes or "quarto-title-block" in classes):
            slide = {
                "id": attrs.get("id") or "",
                "classes": " ".join(classes),
                "gradient": attrs.get("data-background-gradient") or "",
                "colour": attrs.get("data-background-color") or "",
                "footer": attrs.get("data-footer") or "",
                "state": attrs.get("data-state") or "",
                "motifs": 1 if "kit-motif" in classes else 0,
                "links": 0,
                "text": [],
            }
            self.slides.append(slide)
        self.stack.append(slide)
        owner = self.current()
        if owner is not None:
            if tag == "a":
                owner["links"] += 1

    def handle_endtag(self, tag):
        if tag in VOID:
            return
        if tag in ("script", "style", "aside"):
            self.skip = max(0, self.skip - 1)
        if self.stack:
            self.stack.pop()
        if self.in_slides == self.depth:
            self.in_slides = 0
        self.depth -= 1

    def handle_data(self, data):
        owner = self.current()
        if owner is not None and not self.skip:
            owner["text"].append(data)


parser = Slides()
with open(sys.argv[1], encoding="utf-8") as handle:
    parser.feed(handle.read())
for slide in parser.slides:
    text = " ".join(" ".join(slide["text"]).split())
    print("\t".join([slide["id"], slide["classes"], slide["gradient"], slide["colour"], slide["footer"],
                     slide["state"], str(slide["motifs"]), str(slide["links"]), text]))
PY
}

# Answer the row of one slide.
# $1 slide id.
slide_row() {
	awk -F '\t' -v id="$1" '$1 == id' <<<"${slides}"
}

# Answer one field of the row of a slide.
# $1 slide id. $2 field number.
slide_field() {
	slide_row "$1" | awk -F '\t' -v n="$2" '{ print $n }'
}

# Succeed when a slide carries a class.
# $1 slide id. $2 class.
slide_has_class() {
	[[ " $(slide_field "$1" 2) " == *" $2 "* ]]
}

# Succeed when a slide is a content slide: no section class and no ground.
# $1 slide id.
content_slide() {
	slide_lacks_class "$1" kit-section && ! slide_has_class "$1" kit-ground
}

# Succeed when a slide is a dark content slide.
# $1 slide id.
dark_content_slide() {
	content_slide "$1" && slide_has_class "$1" has-dark-background
}

# Succeed when a slide is on the ground: the ground and motif classes, the
# dark background class and the dark state. `_vendor/quarto-kit/deck.scss` paints the
# ground gradient of the preset on the background of these slides.
# $1 slide id.
on_ground() {
	slide_has_class "$1" kit-ground && slide_has_class "$1" kit-motif && slide_has_class "$1" has-dark-background &&
		[[ " $(slide_field "$1" 6) " == *" kit-dark "* ]] && [ -z "$(slide_field "$1" 3)" ]
}

# Succeed when the title slide, both section slides and the closing slide are
# on the ground, and no other slide is.
# $1 preset.
ground_slides() {
	local id
	for id in title-slide brand-presets checks kit-closing; do
		on_ground "${id}" || return 1
	done
	[ "$(awk -F '\t' '$2 ~ /(^| )kit-ground( |$)/' <<<"${slides}" | wc -l | tr -d ' ')" = 4 ]
}

# Succeed when the title and closing slides hide the footer, the slide number
# and the menu button, and a section slide keeps them.
bare_slides() {
	local id
	for id in title-slide kit-closing; do
		[ "$(slide_field "${id}" 5)" = false ] && [[ " $(slide_field "${id}" 6) " == *" kit-bare "* ]] || return 1
	done
	[ -n "$(slide_field brand-presets 1)" ] && [ -z "$(slide_field brand-presets 5)" ]
}

# Succeed when a slide with the dark class has the dark paper of the preset as its background colour.
# $1 preset.
dark_slide() {
	slide_has_class why-presets-after-dark dark &&
		[ "$(slide_field why-presets-after-dark 4)" = "$(preset_value "$1" dark paper)" ] &&
		! slide_has_class why-presets-after-dark kit-ground
}

# Succeed when the section slides carry their number, hidden from assistive
# technology as the heading reads the section, two digits for terminal.
# $1 preset.
section_numbers() {
	local first=1 second=2
	if [ "$1" = terminal ]; then
		first=01
		second=02
	fi
	local numbers
	numbers="$(tr -d '\n' <"${output}" | grep -oE '<div class="kit-section-number" aria-hidden="true">[0-9]+</div>' | sed -E 's/<[^>]+>//g' | tr '\n' ' ')"
	[ "${numbers}" = "${first} ${second} " ]
}

# Answer the text of a footer slot of the deck.
# $1 slot: left, centre or right.
footer_slot() {
	grep -oE "<span class=\"kit-slot kit-slot-$1[^\"]*\">[^<]*</span>" "${output}" | head -n 1 | sed -E 's/<[^>]+>//g'
}

# Succeed when the footer holds the three slots: talk title, speaker and
# event, then the logo before the slide number as "n / total".
footer_slots() {
	[ "$(grep -o 'class="kit-slot kit-slot-' "${output}" | wc -l | tr -d ' ')" = 3 ] &&
		[ "$(footer_slot left)" = "${TALK_TITLE}" ] &&
		[ "$(footer_slot centre)" = "${SPEAKER_EVENT}" ] &&
		grep -qE 'class="kit-slot kit-slot-right kit-slot-page"><span class="kit-footer-logo"><img class="kit-logo' "${output}" &&
		has "${output}" "slideNumber: 'c/t'"
}

# Succeed when the author's own footer, and a slide's own footer, sit in the
# centre slot, and the closing slide and the title slide show the rights.
footer_own() {
	local centres
	centres="$(grep -oE '<span class="kit-slot kit-slot-centre">[^<]*</span>' "${output}")"
	[ "$(footer_slot left)" = 'Own footer' ] &&
		grep -qF '>My own footer<' <<<"${centres}" && grep -qF '>Slide footer<' <<<"${centres}" &&
		grep -qE 'class="kit-closing-licence"[^>]*>(<[^>]+>)*CC0' <<<"$(tr -d '\n' <"${output}")" &&
		grep -qE 'class="kit-title-rights">CC0<' "${output}"
}

# Succeed when only the four ground slides carry the motif, and the motif is
# no element of the page: `_vendor/quarto-kit/deck.scss` draws it on the slide
# background, out of the accessibility tree.
motif_hidden() {
	[ "$(awk -F '\t' '{ n += $7 } END { print n + 0 }' <<<"${slides}")" = 4 ] &&
		[ -z "$(awk -F '\t' '$7 > 0 && $2 !~ /(^| )kit-ground( |$)/' <<<"${slides}")" ] &&
		lacks "${output}" 'class="kit-motif kit-motif-'
}

# Succeed when the closing slide shows each link and the licence as text, with no link element.
closing_links_text() {
	local text link
	text="$(slide_field kit-closing 9)"
	for link in "${CLOSING_LINKS[@]}"; do
		[[ "${text}" == *"${link}"* ]] || return 1
	done
	[[ "${text}" == *"${LICENCE}"* ]] && [ "$(slide_field kit-closing 8)" = 0 ]
}

# Succeed when the title slide shows the event, the subtitle and the speaker.
title_slide() {
	local text
	text="$(slide_field title-slide 9)"
	[[ "${text}" == *'useR! 2026 · Warwick'* ]] && [[ "${text}" == *'Build, share and maintain your own formats'* ]] &&
		[[ "${text}" == *'Mickaël Canouil'* ]] && grep -qE 'class="kit-author-photo" src="data:image/svg\+xml;base64,[^"]+" alt="Portrait of Mickaël Canouil"' "${output}"
}

# Succeed when the title slide shows one logo image, as a data URI, and the
# probe sees it.
title_logo_shown() {
	grep -qE '<div class="kit-title-logo"><img class="mc-logo" src="data:image/[^"]+" alt="[^"]+"></div>' "${output}" &&
		[ "$(awk '$1 == "title-slide" && $2 == "logo" { print $3 }' <<<"${probe_lines}")" = mc-logo ]
}

# Succeed when the slide number of a slide sits in the bottom band of the
# window, not at the top.
# $1 slide id.
slide_number_at_bottom() {
	awk -v id="$1" '$1 == id && $2 == "slidenumber" { found = 1; if ($4 > 60 || $3 < 100) { print "# slide number off the bottom band: " $0; bad = 1 } }
		END { exit (bad || !found) }' <<<"${probe_lines}"
}

# Succeed when the last paragraph of the quote, without its dash, is the caption of the quote figure.
quote_attribution() {
	grep -qE '<figcaption class="mc-quote-attribution"[^>]*> ?Mickaël Canouil, 2026 ?</figcaption> ?</figure>' <<<"$(tr -s '\n' ' ' <"${output}")" &&
		lacks "${output}" '– Mickaël Canouil, 2026' && lacks "${output}" '-- Mickaël Canouil, 2026'
}

# Succeed when a section slide has no class that shrinks it, and holds its
# title and its number only.
# $1 slide id. $2 text of the slide.
section_slide_alone() {
	slide_has_class "$1" kit-section && ! slide_has_class "$1" smaller && ! slide_has_class "$1" scrollable &&
		[ "$(slide_field "$1" 9)" = "$2" ]
}

# Succeed when a content slide starts with a text.
# $1 slide id. $2 start of the text.
bibliography_slide() {
	content_slide "$1" && [[ "$(slide_field "$1" 9)" == "$2"* ]]
}

# Set browser_bin to a Chromium-based browser: CHROME_PATH, QUARTO_CHROMIUM,
# then the browsers installed on macOS and Linux. A hook that cannot find one stops.
find_browser() {
	local candidate
	for candidate in "${CHROME_PATH:-}" "${QUARTO_CHROMIUM:-}" \
		"/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" \
		"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
		"/Applications/Chromium.app/Contents/MacOS/Chromium" \
		"$(command -v google-chrome || true)" "$(command -v chromium || true)" \
		"$(command -v chromium-browser || true)" "$(command -v brave-browser || true)"; do
		if [ -n "${candidate}" ] && [ -x "${candidate}" ]; then
			browser_bin="${candidate}"
			return 0
		fi
	done
	printf 'Bail out! no Chromium-based browser found; set CHROME_PATH to one.\n'
	exit 1
}

# Run the probe of deck-probe.js on slides of the deck in a headless browser,
# and answer its lines: "<slide> shape x0 y0 x1 y1" for each motif shape,
# "<slide> text x0 y0 x1 y1" for each line box of text and each image, in slide
# pixels, and "<slide> colour <name> <ratio> <threshold>" for each text and
# mark that the probe reads.
# $@ slide ids.
probe_slides() {
	local probe="${output%.html}-probe.html"
	python3 -I - "${output}" "${probe}" "$(dirname "${BASH_SOURCE[0]}")/deck-probe.js" "$@" <<'PY'
import json
import sys

source, probe, script = sys.argv[1:4]
with open(script, encoding="utf-8") as handle:
    code = handle.read()
inject = "<script>window.MC_PROBE_SLIDES = %s;</script><script>%s</script>" % (json.dumps(sys.argv[4:]), code)
with open(source, encoding="utf-8") as handle:
    html = handle.read()
with open(probe, "w", encoding="utf-8") as handle:
    handle.write(html.replace("</body>", inject + "</body>"))
PY
	node "$(dirname "${BASH_SOURCE[0]}")/deck-probe-run.mjs" "${browser_bin}" "${probe}" "${PROBE_QUERY:-}" || true
	rm -f "${probe}"
}

# Set probe_lines to the lines of probe_slides, and say so in the TAP output
# when the probe wrote nothing before its timeout.
# $@ slide ids.
probe() {
	probe_lines="$(probe_slides "$@")"
	[ -n "${probe_lines}" ] || printf '# probe: no output (budget expired?)\n'
}

# Answer one field of the printpage line of a slide, with "_" read as a space.
# $1 slide id. $2 any key of the printpage line, such as footer or number.
print_page() {
	awk -v id="$1" -v key="$2" '$1 == id && $2 == "printpage" {
		for (i = 3; i <= NF; i++) { if (index($i, key "=") == 1) { value = substr($i, length(key) + 2); gsub(/_/, " ", value); print value; exit } }
	}' <<<"${probe_lines}"
}

# Answer the padding of a slide in the last probe: top, right, bottom and
# left, comma separated, in slide pixels.
# $1 slide id.
slide_padding() {
	awk -v id="$1" '$1 == id && $2 == "pad" { print $3; exit }' <<<"${probe_lines}"
}

# Check the padding of the content, title, section and closing slides in the
# last probe.
# $1 layout name for the check names: print or screen.
expect_padding() {
	expect "deck-${1}-pad-content" "the padding of a content slide in the ${1} layout" test "$(slide_padding content)" = 36,56,56,56
	expect "deck-${1}-pad-title" "the padding of the title slide in the ${1} layout" test "$(slide_padding title-slide)" = 0,56,0,56
	expect "deck-${1}-pad-section" "the padding of a section slide in the ${1} layout" test "$(slide_padding section)" = 0,56,0,56
	expect "deck-${1}-pad-closing" "the padding of the closing slide in the ${1} layout, with the top below the motif" test "$(slide_padding kit-closing)" = 369,56,0,56
}

# Succeed when a page of the print layout shows a slide number.
# $1 slide id.
print_number_shown() {
	[[ "$(print_page "$1" number)" =~ ^[0-9]+(/[0-9]+)?$ ]]
}

# Succeed when the slide number of a page sits in the right slot of the page footer.
# $1 slide id.
print_number_in_slot() {
	[ "$(print_page "$1" numberslot)" = 1 ]
}

# Succeed when the fixed footer of the deck does not show over the pages of the print layout.
lacks_shown_deck_footer() {
	grep -q '^print deckfooter 0$' <<<"${probe_lines}"
}

# Succeed when no line of the probe holds a text.
# $1 text.
lacks_line() {
	! grep -qF "$1" <<<"${probe_lines}"
}

# Succeed when the probe met no error on any slide.
probe_clean() {
	[ -n "${probe_lines}" ] && ! grep -q ' error ' <<<"${probe_lines}"
}

# Succeed when the title and closing pages of the print layout show no slide number.
print_bare() {
	[ "$(print_page title-slide number)" = - ] && [ "$(print_page kit-closing number)" = - ]
}

# Succeed when the text of a slide is clear of its motif: every line box and
# image is below or left of the bounding box of every motif shape. A slide with
# no motif or no text fails.
# $1 slide id.
text_clear_of_motif() {
	local boxes
	boxes="$(awk -v id="$1" '$1 == id' <<<"${probe_lines}")"
	grep -q ' shape ' <<<"${boxes}" && grep -q ' text ' <<<"${boxes}" &&
		awk '
			$2 == "shape" { n++; sx0[n] = $3; sy1[n] = $6 }
			$2 == "text" { for (i = 1; i <= n; i++) if (!($4 >= sy1[i] || $5 <= sx0[i])) { print "# overlap: " $0; bad = 1 } }
			END { exit bad }
		' <<<"${boxes}"
}

# Succeed when the motif of each slide touches the top right corner of the
# window, within one pixel, so it does not float in the band that Reveal.js
# leaves around a slide in a window of another aspect ratio. In the print
# layout the band is gone, and the motif touches the corner of the page.
# $1 corner, for the window, or page-corner, for the print page. Then slide ids.
motif_in_corner() {
	local slide kind="$1"
	shift
	for slide in "$@"; do
		awk -v id="${slide}" -v kind="${kind}" '
			$1 == id && $2 == kind { found = 1; if ($3 > 1 || $3 < -1 || $4 > 1 || $4 < -1) { print "# off corner: " $0; bad = 1 } }
			END { exit (bad || !found) }
		' <<<"${probe_lines}" || return 1
	done
}

# Succeed when a section slide reads number, title with its rule, then the
# body, from the top: the number ends above the title, the body starts below
# the title and its rule, and ends above the footer band. The number ends and
# the title starts on the middle line of the slide. With "body" the slide must
# have body content, with "bare" it must have none.
# $1 slide id. $2 body or bare.
section_body_after_title() {
	local boxes has_body=bare
	boxes="$(awk -v id="$1" '$1 == id' <<<"${probe_lines}")"
	grep -q ' body ' <<<"${boxes}" && has_body=body
	[ "${has_body}" = "$2" ] && grep -q ' number ' <<<"${boxes}" && grep -q ' title ' <<<"${boxes}" &&
		awk '
			$2 == "slide" { height = $6 - $4; middle = $4 + height / 2 }
			$2 == "number" { number_bottom = $6 }
			$2 == "number" { number_left = $3 }
			$2 == "title" { title_top = $4; title_bottom = $6; title_left = $3 }
			$2 == "body" { n++; top[n] = $4; bottom[n] = $6; left[n] = $3 }
			function distance(a, b) { return a > b ? a - b : b - a }
			END {
				if (number_left < 40 || title_left < 40) { print "# number or title touches the left edge: " number_left " " title_left; bad = 1 }
				for (i = 1; i <= n; i++) if (left[i] < 40) { print "# body touches the left edge: " left[i]; bad = 1 }
				if (distance(number_bottom, middle) > 2 || distance(title_top, middle) > 2) { print "# number bottom " number_bottom " and title top " title_top " are off the middle line " middle; bad = 1 }
				for (i = 1; i <= n; i++) {
					if (top[i] < title_bottom) { print "# body starts above the title rule: " top[i] " < " title_bottom; bad = 1 }
					if (bottom[i] > height - 56) { print "# body reaches the footer: " bottom[i]; bad = 1 }
				}
				exit bad
			}
		' <<<"${boxes}"
}

# Answer the colour readings that the deck fixture must give for a preset, one
# "<slide> <name>" per line: the kicker, the section number, the quote label or
# icon of the preset, the attribution, the footer slots, the slide number and
# the menu button, the focus rings of the slide number and the menu button,
# and the focus ring of the link on the checks section slide.
# $1 preset.
expected_colours() {
	local slide
	printf 'title-slide .kit-kicker\n'
	printf 'brand-presets .kit-section-number\n'
	case "$1" in
	mono) printf 'one-rule figcaption.mc-quote-attribution::before\n' ;;
	quarto | terminal) printf 'one-rule figure.mc-quote::before\n' ;;
	esac
	printf 'one-rule figcaption.mc-quote-attribution\n'
	printf 'checks link-ring\n'
	printf 'pick-a-preset .code-with-filename-file>pre\npick-a-preset code.sourceCode>span,code.sourceCode>span>span\n'
	for slide in brand-presets why-presets one-rule why-presets-after-dark; do
		printf '%s footer-left\n%s footer-centre\n%s slide-number\n%s menu-button\n' "${slide}" "${slide}" "${slide}" "${slide}"
		printf '%s slide-number-ring\n%s menu-button-ring\n' "${slide}" "${slide}"
	done
}

# Succeed when the probe read a callout label on the slide, each with its
# capital letters within 0.75 px of the middle of its icon, and an icon box
# that is the ring.
# $1 slide.
callout_label_centred() {
	awk -v slide="$1" '
		$1 == slide && $2 == "calloutlabel" {
			n++
			offset = $3 < 0 ? -$3 : $3
			if (offset > 0.75 || $4 > 0.5) { bad = 1; printf "# %s offset %s ring gap %s\n", slide, $3, $4 }
		}
		END { if (n == 0) print "# no callout label on " slide; exit (n == 0 || bad) }
	' <<<"${probe_lines}"
}

# Succeed when the probe read every expected text and mark, and each meets its
# contrast ratio (4.5:1 for text, 3:1 for large text and marks). Names each
# missing reading and each low ratio.
# $1 preset.
colours_readable() {
	local colours slide name missing=0
	colours="$(awk '$2 == "colour"' <<<"${probe_lines}")"
	while read -r slide name; do
		if ! awk -v s="${slide}" -v n="${name}" '$1 == s && $3 == n { found = 1 } END { exit !found }' <<<"${colours}"; then
			printf '# missing: %s %s\n' "${slide}" "${name}"
			missing=1
		fi
	done < <(expected_colours "$1")
	awk '$4 + 0 < $5 + 0 { print "# low contrast: " $0; bad = 1 } END { exit bad }' <<<"${colours}" && [ "${missing}" = 0 ]
}

# Succeed when axe-core finds no violation on any slide of the deck. `quarto
# call axe` sees only the slide that a deck opens on, so it scans one copy of
# the deck for each slide, which moves to that slide, and the check fails when
# a slide has no copy of its own. The copies are in a scratch directory, so the
# artefacts stay out of the tests directory, with the accepted findings of
# _axe-baseline.json.
axe_clean() {
	local scratch name copies expected status=0
	scratch="$(mktemp -d)"
	name="$(basename "${output%.html}")"
	command cp -R "${output%.html}_files" "${scratch}/"
	command cp "${tests_dir}/_axe-baseline.json" "${scratch}/"
	python3 -I - "${output}" "${scratch}/${name}" "${slides}" <<'PY' || status=$?
import json
import sys

source, prefix, slides = sys.argv[1:4]
with open(source, encoding="utf-8") as handle:
    head, tag, tail = handle.read().rpartition("</body>")
without_id = 0
for row in slides.split("\n"):
    name = row.split("\t")[0]
    if name:
        slide = "document.getElementById(%s)" % json.dumps(name)
    else:
        name = "no-id-%d" % without_id
        slide = "document.querySelectorAll('.reveal .slides section:is(.slide, .quarto-title-block):not([id])')[%d]" % without_id
        without_id += 1
    move = """<script>(function wait() {
  if (!(window.Reveal && Reveal.isReady())) { return setTimeout(wait, 20); }
  var indices = Reveal.getIndices(%s);
  Reveal.slide(indices.h, indices.v);
})();</script>""" % slide
    with open("%s-%s.html" % (prefix, name), "w", encoding="utf-8") as handle:
        handle.write(head + move + tag + tail)
PY
	copies="$(find "${scratch}" -maxdepth 1 -name "${name}-*.html" | wc -l | tr -d ' ')"
	expected="$(grep -c . <<<"${slides}")"
	if [ "${status}" -eq 0 ] && [ "${copies}" -eq "${expected}" ]; then
		(cd "${scratch}" && axe_scan "${scratch}/report.md" . --pages "${name}-*.html" --settle 50) || status=$?
	else
		printf '# %s copies of the deck for %s slides\n' "${copies}" "${expected}"
		status=1
	fi
	rm -rf "${scratch}"
	return "${status}"
}

# Answer the path of the Reveal.js theme stylesheet that the deck links.
theme_css() {
	local href
	href="$(grep -oE 'href="[^"]*/revealjs/dist/theme/quarto[^"]*\.css"' "${output}" | head -n 1 | sed -E 's/^href="(.*)"$/\1/')"
	[ -n "${href}" ] && printf '%s/%s' "$(dirname "${output}")" "${href}"
}

# Succeed when both solutions are in the veil group "solutions", hidden
# until the presenter shows the group, with a visible numbered "Solution"
# title, and
# the group is declared hidden.
workshop_veil() {
	python3 -I - "${output}" <<'PY'
import json
import re
import sys

html = open(sys.argv[1], encoding="utf-8").read()
problems = []
solutions = re.findall(r"<div\b([^>]*\bkit-ws-answer\b[^>]*)>(.*?)</div>", html, re.S)
if len(solutions) != 2:
    problems.append("%d div.kit-ws-answer, expected 2" % len(solutions))
for (attrs, body), title in zip(solutions, ["Solution 2.1", "Solution 2.2"]):
    if 'data-veil-group="solutions"' not in attrs or "veil" not in re.search(r'class="([^"]*)"', attrs).group(1).split():
        problems.append("a solution outside the veil group solutions: %s" % attrs)
    if "data-veil-hidden" not in attrs:
        problems.append("a solution shown by default: %s" % attrs)
    if '<span class="kit-ws-title">%s</span>' % title not in body:
        problems.append("a solution without its title %s" % title)
config = re.search(r'<script type="application/json" id="veil-config">(.*?)</script>', html, re.S)
config = json.loads(config.group(1)) if config else {}
names = [g.get("name") for g in config.get("groups", [])]
if "solutions" not in names or config.get("state", {}).get("independent", {}).get("solutions") is not False:
    problems.append("no hidden group solutions in the veil configuration: %r" % config)
for problem in problems:
    print("# " + problem)
sys.exit(1 if problems else 0)
PY
}

# Succeed when the blocks show their labels, the title slide the session as
# its kicker, and the footer the event, the session and the slide number.
workshop_deck_labels() {
	local label text
	for label in Objectives Prerequisites 'Exercise 2.1 · solo' 'Exercise 2.2 · pairs' Checkpoint '15&nbsp;min' '20&nbsp;min'; do
		grep -qE "<span class=\"kit-ws-(title|time)\">${label}</span>" "${output}" || {
			printf '# missing label: %s\n' "${label}"
			return 1
		}
	done
	text="$(slide_field title-slide 9)"
	[[ "${text}" == *'Session 2 of 7'* ]] && [[ "${text}" == *'90 min'* ]] &&
		[ "$(footer_slot left)" = 'Mastering Quarto CLI' ] && [ "$(footer_slot centre)" = 'Session 2' ] &&
		has "${output}" 'class="kit-slot kit-slot-right kit-slot-page"'
}

# Succeed when the theme turns ligatures and contextual alternates off in code.
deck_no_ligatures() {
	local css
	css="$(theme_css)"
	[ -f "${css}" ] && grep -qE 'font-variant-ligatures: ?none' "${css}" && grep -qE '"calt" 0' "${css}"
}

# Succeed when the probe read the label of the blocks on the workshop slides,
# each at its contrast ratio.
workshop_colours() {
	local colours slide missing=0
	colours="$(awk '$2 == "colour"' <<<"${probe_lines}")"
	for slide in before-we-start exercise-front-matter checkpoint; do
		awk -v s="${slide}" '$1 == s && $3 == ".kit-ws-head" { found = 1 } END { exit !found }' <<<"${colours}" || {
			printf '# missing: %s .kit-ws-head\n' "${slide}"
			missing=1
		}
	done
	awk '$4 + 0 < $5 + 0 { print "# low contrast: " $0; bad = 1 } END { exit bad }' <<<"${colours}" && [ "${missing}" = 0 ]
}

# Succeed when the probe read a line, and the line passes an awk test.
# $1 slide. $2 line kind. $3 awk condition on the fields, from $3 on.
probe_line_holds() {
	local found
	found="$(awk -v id="$1" -v kind="$2" '$1 == id && $2 == kind' <<<"${probe_lines}")"
	[ -n "${found}" ] || {
		printf '# no %s line for %s\n' "$2" "$1"; return 1
	}
	awk "${3}"' { print "# " $0; bad = 1 } END { exit bad }' <<<"${found}"
}

# Succeed when the probe measured the space between the first two workshop
# blocks side by side on a slide, and it is 12 pixels or more.
# $1 slide id.
workshop_card_gap() {
	awk -v s="$1" '$1 == s && $2 == "cardgap" { found = 1; if ($3 + 0 < 12) { print "# gap: " $3; bad = 1 } } END { if (!found) print "# no side by side blocks on " s; exit (bad || !found) }' <<<"${probe_lines}"
}

# Succeed when the slide exists and lacks the class.
# $1 slide id. $2 class.
slide_lacks_class() {
	[ -n "$(slide_field "$1" 1)" ] && ! slide_has_class "$1" "$2"
}

# Succeed when the right footer slot of the page of a slide is as tall as the
# left slot, within 4 pixels either way.
# $1 slide id.
slots_level() {
	local gap
	gap="$(print_page "$1" slotgap)"
	[[ "${gap}" =~ ^-?[0-9]+$ ]] && [ "${gap#-}" -le 4 ] || {
		printf '# slot gap %s\n' "${gap:-unread}"
		return 1
	}
}

slides="$(slide_table)"

case "${1:-}" in
gold | mono | quarto | terminal)
	expect "deck-ground-slides-${1}" "title, section and closing slides, and only them, on the ${1} ground" ground_slides "$1"
	expect "deck-bare-slides-${1}" "no footer and no slide number on the title and closing slides" bare_slides
	expect "deck-dark-class-${1}" "the .dark slide on the ${1} dark paper" dark_slide "$1"
	expect "deck-section-number-${1}" "the number of each section slide" section_numbers "$1"
	expect "deck-title-slide-${1}" "event, subtitle, speaker and photo on the title slide" title_slide
	expect "deck-footer-slots-${1}" "talk title | speaker · event | logo and slide n / total" footer_slots
	expect "deck-motif-hidden-${1}" "four motifs, on the ground slides only, drawn on the slide background with no element" motif_hidden
	expect "deck-closing-links-text-${1}" "closing links and licence as text, no link element" closing_links_text
	expect "deck-quote-attribution-${1}" "the attribution of the quote without its dash" quote_attribution
	expect "deck-axe-light-${1}" "no axe-core violation in the ${1} deck" axe_clean
	find_browser
	probe title-slide brand-presets why-presets pick-a-preset checks one-rule why-presets-after-dark kit-closing
	expect "deck-title-logo-${1}" "one logo image on the title slide, as a data URI" title_logo_shown
	expect "deck-section-body-order-${1}" "section slide body below the number, the title and its rule" section_body_after_title checks body
	expect "deck-section-bare-${1}" "section slide with no body: the number ends and the title starts on the middle line" section_body_after_title brand-presets bare
	expect "deck-code-window-${1}" "the traffic lights and the ${1} frame, title bar and body on the code window, see code_window_look in lib.sh" \
		code_window_matches "$(awk '$1 == "pick-a-preset" && $2 == "codewindow" { $1 = ""; $2 = ""; print; exit }' <<<"${probe_lines}")" "$1"
	case "$1" in
	quarto | terminal)
		expect "deck-callout-label-align-${1}" "the capital letters of the callout label centred on its icon" callout_label_centred one-rule
		;;
	esac
	expect "deck-computed-contrast-${1}" "all expected readings, at 4.5:1 for text and 3:1 for large text and marks, as the browser paints them" colours_readable "$1"
	expect "deck-motif-corner-matching-${1}" "motif in the top right corner of a window with the aspect ratio of the slide" motif_in_corner corner "${CORNER_SLIDES[@]}"
	# The motif box and its bleed do not depend on the preset, so one preset
	# checks the other aspect ratios.
	if [ "$1" = gold ]; then
		for window in 800,900:taller 1600,700:wider; do
			PROBE_WINDOW="${window%:*}" probe "${CORNER_SLIDES[@]}"
			expect "deck-motif-corner-${window#*:}" "motif in the top right corner of a window ${window#*:} than the slide" motif_in_corner corner "${CORNER_SLIDES[@]}"
		done
	fi
	PROBE_QUERY='?print-pdf' probe title-slide brand-presets checks kit-closing
	expect "deck-print-bare-${1}" "no slide number on the title and closing pages of a PDF export" print_bare
	expect "deck-motif-corner-print-${1}" "motif in the top right corner of the page in the print layout of a PDF export" motif_in_corner page-corner brand-presets
	expect "deck-section-body-order-print-${1}" "the same order and middle line in the print layout of a PDF export" section_body_after_title checks body
	expect "deck-section-bare-print-${1}" "the same middle line in print, with no body" section_body_after_title brand-presets bare
	;;
chrome)
	preset="${2:?chrome needs a preset}"
	find_browser
	# The footer is not scaled with the slide, so a window of the size of the
	# slide shows it as it fits on a screen of that size.
	chrome_slides=(callouts wide-table inline-code author-dark)
	case "${preset}" in
	mono | quarto) chrome_slides+=(tabs) ;;
	esac
	PROBE_WINDOW=1280,720 probe "${chrome_slides[@]}"
	# The conditions are awk code, expanded by awk and not by the shell.
	# shellcheck disable=SC2016
	{
		expect "deck-chrome-callouts-fit-${preset}" "the five callouts end above the footer" probe_line_holds callouts fit '$3 + 0 > $4 + 0'
		expect "deck-chrome-footer-logo-${preset}" "the logo of the right footer slot inside the slot, with the long rights text" probe_line_holds callouts footerlogo '$3 != 1'
		expect "deck-chrome-logo-ink-light-${preset}" "no logo for a dark background on a light slide" probe_line_holds callouts footerlogo '$4 == "dark" || $5 != 0'
		expect "deck-chrome-logo-ink-dark-${preset}" "no logo for a light background on a slide with a dark author background" probe_line_holds author-dark footerlogo '$4 == "light" || $5 != 1'
		expect "deck-chrome-footer-whole-${preset}" "the text of each footer slot shown whole, inside the footer row" probe_line_holds callouts footerslots '$3 !~ /=1\// || $4 !~ /=1\// || $5 !~ /=1\// || $6 != "inrow=1"'
		expect "deck-chrome-inline-code-${preset}" "an inline code stays on one line at every width of the paragraph" probe_line_holds inline-code codewrap '$3 + 0 > 0 || $4 + 0 == 0'
		expect "deck-chrome-table-fit-${preset}" "the wide table inside the content box of the slide" probe_line_holds wide-table tablefit '$3 + 0 > $4 + 0.5'
		expect "deck-chrome-slide-focus-${preset}" "no focus ring around a slide that holds the keyboard focus" probe_line_holds callouts slidefocus '$3 != "none"'
		case "${preset}" in
		mono | quarto)
			expect "deck-chrome-tab-bar-${preset}" "the same space above and below the current tab in its bar" probe_line_holds tabs tabbar '$3 - $4 > 0.5 || $4 - $3 > 0.5'
			;;
		esac
	}
	expect "deck-chrome-clean-${preset}" "no probe error" probe_clean
	expect "deck-chrome-axe-${preset}" "no axe-core violation in the ${preset} chrome deck" axe_clean
	;;
footer-wrap)
	find_browser
	PROBE_WINDOW=1280,720 probe content
	# shellcheck disable=SC2016
	{
		expect "deck-footer-wrap-left" "the long title in the left footer slot on two lines, shown whole" probe_line_holds content footerslots '$3 != "left=1/2"'
		expect "deck-footer-wrap-right" "the rights text of the right footer slot shown whole" probe_line_holds content footerslots '$5 !~ /=1\//'
		expect "deck-footer-wrap-row" "every footer slot inside the footer row" probe_line_holds content footerslots '$6 != "inrow=1"'
	}
	PROBE_WINDOW=1024,576 probe content
	# shellcheck disable=SC2016
	expect "deck-footer-wrap-narrow-row" "every footer slot inside the footer row at 1024 by 576" probe_line_holds content footerslots '$6 != "inrow=1"'
	expect "deck-footer-wrap-clean" "no probe error" probe_clean
	;;
footer-wrap-url)
	find_browser
	PROBE_WINDOW=1280,720 probe content
	# shellcheck disable=SC2016
	{
		expect "deck-footer-wrap-url-whole" "the long address in the left slot shown whole, broken across two lines" probe_line_holds content footerslots '$3 !~ /^left=1\//'
		expect "deck-footer-wrap-url-apart" "the long address in the left slot clear of the centre slot" probe_line_holds content footerslots '$7 != "overlap=0"'
		expect "deck-footer-wrap-url-row" "every footer slot inside the footer row" probe_line_holds content footerslots '$6 != "inrow=1"'
	}
	expect "deck-footer-wrap-url-clean" "no probe error" probe_clean
	;;
print-no-logo)
	find_browser
	PROBE_QUERY='?print-pdf' probe content
	expect deck-print-no-logo-number "the slide number shown inside the right slot of a page with no logo" test "$(print_page content numbervisible)" = 1
	expect deck-print-no-logo-clean "no probe error" probe_clean
	;;
logo-brand)
	find_browser
	probe title-slide content
	expect "deck-no-slide-logo" "no Quarto slide logo, as the title slide carries the logo" lacks "${output}" 'class="slide-logo"'
	expect "deck-slide-number-bottom" "a brand logo leaves the slide number in the bottom band" slide_number_at_bottom content
	;;
print-chrome)
	find_browser
	PROBE_QUERY='?print-pdf' probe title-slide content own-footer dark author-dark section after-section kit-closing
	expect deck-print-real "Reveal.js laid out the PDF pages itself" grep -q '^print real$' <<<"${probe_lines}"
	expect deck-print-bare "no slide number on the title and closing pages" print_bare
	expect deck-print-number-content "the slide number on a content page" print_number_shown content
	expect deck-print-footer-content "the deck footer on a content page" test "$(print_page content footer)" = 1
	expect deck-print-footer-title "no footer on the title page" test "$(print_page title-slide footer)" = 0
	expect deck-print-footer-closing "no footer on the closing page" test "$(print_page kit-closing footer)" = 0
	expect deck-print-footer-own "the slide's own footer on its page" test "$(print_page own-footer centre)" = 'Slide footer'
	expect deck-print-footer-dark "the dark slide's own footer, in dark colours" test "$(print_page dark centre)/$(print_page dark dark)" = 'Dark footer/1'
	expect deck-print-footer-section-dark "the footer of a section page in dark colours" test "$(print_page section dark)" = 1
	expect deck-print-footer-author-dark "the footer of a page with a dark author background in dark colours" test "$(print_page author-dark dark)" = 1
	expect deck-print-number-in-footer "the page number inside the right slot" print_number_in_slot content
	expect deck-print-one-footer "no fixed deck footer over the pages" lacks_shown_deck_footer
	expect deck-print-clean "no probe error" probe_clean
	expect deck-print-slots-level "the right slot, with the logo and the number, as tall as the left slot" slots_level content
	expect deck-print-number-colour-dark "the slide number in the colour of the footer on a dark page" test "$(print_page dark numbercolour)" = 1
	expect_padding print
	probe title-slide content section kit-closing
	expect_padding screen
	;;
root-scope)
	find_browser
	probe content
	expect deck-root-scope "a later plugin :root rule does not change the deck ink" lacks_line 'ink=rgb(255,0,0)'
	expect deck-root-scope-preset "the gold preset radius still wins over the theme default" grep -q '^content root radius=5px ' <<<"${probe_lines}"
	expect deck-root-scope-clean "no probe error" probe_clean
	;;
ground-schemes)
	find_browser
	probe title-slide section kit-closing
	for slide in title-slide section kit-closing; do
		expect "deck-ground-schemes-${slide}" "the dark ground colours of the brand under the dark text of ${slide}" \
			grep -q "^${slide} ground linear-gradient(135deg,rgb(16,32,48),rgb(32,48,64))$" <<<"${probe_lines}"
	done
	expect deck-ground-schemes-clean "no probe error" probe_clean
	;;
slide-level-one)
	expect deck-slide-level-content "a level-1 heading as a content slide, with no ground and no section number" content_slide intro
	expect deck-slide-level-no-number "no section number in the deck" lacks "${output}" 'class="kit-section-number"'
	expect deck-slide-level-dark "a dark level-1 heading as a dark content slide" dark_content_slide dark
	find_browser
	probe intro
	expect deck-slide-level-heading "the content slide heading style on a level-1 heading" \
		grep -q '^intro heading ratio=1.50 decor=1$' <<<"${probe_lines}"
	expect deck-slide-level-clean "no probe error" probe_clean
	;;
author-attributes)
	expect deck-author-background "the author's background colour on the dark slide" test "$(slide_field dark 4)" = '#123456'
	expect deck-author-state "the author's state, then the dark state, on the dark slide" test "$(slide_field dark 6)" = 'custom kit-dark'
	expect deck-author-section-background "the author's background colour on the section slide, with no ground gradient over it" \
		test "$(slide_field own 4)/$(slide_has_class own mc-own-background && echo own)" = '#654321/own'
	;;
scroll-state)
	find_browser
	probe content title-slide content
	expect deck-scroll-view "the deck in scroll view" grep -q '^content scrollview 1$' <<<"${probe_lines}"
	expect deck-scroll-state-content "no title-slide state on a content slide in scroll view, before and after the title slide" \
		test "$(awk '$1 == "content" && $2 == "states" { print $3 }' <<<"${probe_lines}" | sort -u)" = -
	expect deck-scroll-state-title "the title slide's states in scroll view" grep -qE '^title-slide states .*kit-bare' <<<"${probe_lines}"
	;;
print-number-off)
	find_browser
	PROBE_QUERY='?print-pdf' probe title-slide content
	expect deck-print-number-off-footer "the footer and no slide number on a content page with slide-number: false" \
		test "$(print_page content footer)/$(print_page content number)" = '1/-'
	expect deck-print-number-off-clean "no probe error with slide-number: false" probe_clean
	;;
footer-own)
	expect "deck-footer-own" "the author's footer in the centre slot, and the rights on the closing and title slides" footer_own
	;;
logo-off)
	expect "deck-logo-off" "logo: false leaves the title slide with no logo" lacks "${output}" 'class="kit-title-logo"'
	;;
long-title)
	find_browser
	probe title-slide a-section-title-long-enough-to-wrap-over-several-lines-of-the-slide kit-closing
	expect "long-title-no-overlap-title-${2:?long-title needs a preset}" "title slide text clear of the ${2} motif" text_clear_of_motif title-slide
	expect "long-title-no-overlap-section-${2}" "section slide text clear of the ${2} motif" text_clear_of_motif a-section-title-long-enough-to-wrap-over-several-lines-of-the-slide
	expect "long-title-no-overlap-closing-${2}" "closing slide text clear of the ${2} motif" text_clear_of_motif kit-closing
	;;
closing-refs)
	expect "deck-closing-no-refs" "no bibliography on the closing slide" test "$(slide_field kit-closing 9)" = 'Thank you mickael.canouil.fr'
	expect "deck-closing-references" "the bibliography on a references slide" bibliography_slide kit-references 'References Doe, Jane'
	;;
references-last-slide | references-subheading)
	expect "deck-references-last-slide" "the bibliography on a references slide" bibliography_slide kit-references 'References Doe, Jane'
	expect "deck-references-content-size" "the last content slide at its own size" slide_lacks_class cohort smaller
	;;
references-bare-slide)
	expect "deck-references-bare-slide" "the bibliography on the references slide of the author" bibliography_slide references 'References Doe, Jane'
	expect "deck-references-one-slide" "no second references slide" lacks "${output}" 'id="kit-references"'
	;;
references)
	expect "deck-references-section" "the references section slide at the size of the other section slides, with no content" section_slide_alone "${2,,}" "$2 2"
	expect "deck-references-slide" "the bibliography on a content slide after its section slide, with the title of the section" \
		bibliography_slide "${2,,}-list" "$2 Doe, Jane"
	expect "deck-references-ids" "one element for each slide id" test -z "$(cut -f 1 <<<"${slides}" | sort | uniq -d)"
	;;
workshop)
	preset="${2:?workshop needs a preset}"
	expect "workshop-deck-veil-${preset}" "both solutions in the hidden veil group solutions, with their label" workshop_veil
	expect "workshop-deck-labels-${preset}" "block labels, the session kicker and duration, event | session | slide number in the footer" workshop_deck_labels
	expect "no-ligatures-deck-${preset}" "font-variant-ligatures: none and calt off in the deck code" deck_no_ligatures
	expect "workshop-reduced-motion-deck-${preset}" "workshop motion only inside prefers-reduced-motion: no-preference" motion_guarded "$(theme_css)"
	expect "workshop-deck-axe-${preset}" "no axe-core violation in the ${preset} workshop deck" axe_clean
	find_browser
	probe before-we-start exercise-front-matter checkpoint
	expect "workshop-deck-contrast-${preset}" "block labels at 4.5:1 or more, as the browser paints them" workshop_colours
	expect "workshop-deck-card-gap-${preset}" "the objectives and the prerequisites side by side with 12 pixels or more between them" workshop_card_gap before-we-start
	;;
dark)
	expect "deck-axe-dark-${2:?dark needs a preset}" "no axe-core violation in the ${2} brand-mode: dark deck" axe_clean
	;;
*)
	printf 'Bail out! unknown case %s\n' "${1:-}"
	exit 1
	;;
esac
tap_done

# shellcheck shell=bash
# Shared functions of the check hooks.
#
# A check hook is a script that quarto-extension-test runs after the assertions
# of a document pass. It reads the render from the EXTENSION_TEST_* variables,
# prints one TAP line for each check on standard output, and exits non-zero when
# a check failed. The working directory is the tests directory.
#
# Requires: pdftotext, pdfinfo, pdffonts and pdftoppm from poppler for the PDF
# checks, and `quarto install verapdf` for the tag tree checks.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

tests_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
repo_dir="$(dirname "${tests_dir}")"
ext_dir="${repo_dir}/_extensions/mcanouil"
# The selector of the dark `--kit-*` tokens of an HTML page.
# shellcheck disable=SC2034 # read by the check scripts that source lib.sh
html_dark=':root:has(> body.quarto-dark)'
# The selector of the dark `--kit-*` tokens of a Reveal.js deck: the dark and the ground slides.
# shellcheck disable=SC2034 # read by the check scripts that source lib.sh
deck_dark='.reveal .slides section.dark, .reveal .slides section.kit-ground'

# The format name without the extension prefix: html, revealjs or typst.
format="${EXTENSION_TEST_FORMAT##*-}"
output="${EXTENSION_TEST_OUTPUT:-}"
# The Typst source that a keep-typ render leaves beside the input, or beside
# the index.qmd of a project case, whose input is the project directory.
typ="${EXTENSION_TEST_INPUT:-}"
if [ -d "${typ}" ]; then
	typ="${typ}/index.typ"
else
	typ="${typ%.qmd}.typ"
fi

tap_n=0
tap_failed=0

# Report a passing check.
# $1 name.
tap_ok() {
	tap_n=$((tap_n + 1))
	printf 'ok %d - %s\n' "${tap_n}" "$1"
}

# Report a failing check, and what it expected.
# $1 name. $2 what the check expected.
tap_not_ok() {
	tap_n=$((tap_n + 1))
	tap_failed=$((tap_failed + 1))
	printf 'not ok %d - %s\n' "${tap_n}" "$1"
	printf '# expected %s\n' "$2"
}

# Run a command, and report its outcome as one check.
# $1 name. $2 what the check expects. The rest is the command.
expect() {
	local name="$1" what="$2"
	shift 2
	if "$@"; then
		tap_ok "${name}"
	else
		tap_not_ok "${name}" "${what}"
	fi
}

# Print the plan, and answer whether every check passed.
tap_done() {
	printf '1..%d\n' "${tap_n}"
	[ "${tap_failed}" -eq 0 ]
}

# Stop with the skip code, for a format that the hook does not check.
skip_format() {
	printf '# %s does not apply to the %s format\n' "$1" "${format}"
	exit 77
}

# Stop when a tool is missing: a hook that cannot run must not pass.
# $1 command name.
need() {
	if ! command -v "$1" >/dev/null 2>&1; then
		printf 'Bail out! %s is not installed\n' "$1"
		exit 1
	fi
}

# Succeed when a file holds a fixed string.
# $1 file. $2 string.
has() {
	grep -qF -- "$2" "$1"
}

# Succeed when a file lacks a fixed string.
# $1 file. $2 string.
lacks() {
	[ -f "$1" ] && ! grep -qF -- "$2" "$1"
}

# Count the lines of a file that hold a fixed string.
# $1 file. $2 string.
count() {
	grep -cF -- "$2" "$1" || true
}

# Run quarto call axe, and answer its exit status. If the scan fails, print the
# start of its report. quarto call axe writes no report when the scan stops
# before the end, for example when Chrome does not start, and its --quiet flag
# hides the error line that gives the cause. So the output goes to a log file,
# and the end of that log is printed when there is no report.
# $1 report file, in a directory that the caller removes. The rest are the
# arguments of quarto call axe.
axe_scan() {
	local report="$1" log status=0
	shift
	log="$(dirname "${report}")/scan.log"
	quarto call axe "$@" --fail-on minor --report "${report}" >"${log}" 2>&1 || status=$?
	if [ "${status}" -ne 0 ]; then
		if [ -f "${report}" ]; then
			sed 's/^/# /' "${report}" | head -n 40
		else
			printf '# quarto call axe exited %s and wrote no report:\n' "${status}"
			tail -n 20 "${log}" | sed -e $'s/\033\\[[0-9;]*m//g' -e 's/^/# /'
		fi
	fi
	return "${status}"
}

# Succeed when every @font-face URL of the fonts.css linked from the HTML
# output names a file that exists, and the output makes no request to a font
# service.
html_fonts_local() {
	local css url found=0
	css="$(grep -oE 'href="[^"]*fonts\.css"' "${output}" | head -n 1 | sed -E 's/^href="(.*)"$/\1/')"
	[ -n "${css}" ] || return 1
	css="$(dirname "${output}")/${css}"
	[ -f "${css}" ] || return 1
	while IFS= read -r url; do
		[ -f "$(dirname "${css}")/${url}" ] || return 1
		found=1
	done < <(grep -oE 'url\("[^"]+"\)' "${css}" | sed -E 's/^url\("(.*)"\)$/\1/')
	[ "${found}" = 1 ] && lacks "${output}" 'fonts.googleapis' && lacks "${output}" 'fonts.gstatic'
}

# Answer the text of a PDF, with the layout kept.
# Status 141 is SIGPIPE: the reader of a pipe, such as `grep -q`, stopped
# reading after its match, which is not a failure of pdftotext.
# $1 PDF file.
pdf_text() {
	pdftotext -layout "$1" - || [ $? -eq 141 ]
}

# Answer the page count of a PDF.
# $1 PDF file.
pdf_page_count() {
	pdfinfo "$1" | awk '/^Pages:/ { print $2 }'
}

# Answer the words of a page of a PDF as "xMin yMin xMax yMax word" in points.
# Status 141 is SIGPIPE, as for pdf_text.
# $1 PDF file. $2 page number.
pdf_page_words() {
	{ pdftotext -bbox -f "$2" -l "$2" "$1" - || [ $? -eq 141 ]; } |
		sed -nE 's/.*<word xMin="([0-9.]+)" yMin="([0-9.]+)" xMax="([0-9.]+)" yMax="([0-9.]+)">(.*)<\/word>.*/\1 \2 \3 \4 \5/p' || [ $? -eq 141 ]
}

# Answer the first page of a PDF that holds a word, from one pdftotext run.
# $1 PDF file. $2 word.
pdf_page_of_word() {
	{ pdftotext -bbox "$1" - || [ $? -eq 141 ]; } |
		awk -v word="$2" '/<page / { page++ } index($0, ">" word "</word>") { print page; found = 1; exit } END { exit !found }'
}

# Answer the text of one page of a PDF, with the layout kept.
# $1 PDF file. $2 page number.
pdf_page_text() {
	pdftotext -layout -f "$2" -l "$2" "$1" - || [ $? -eq 141 ]
}

# Answer the last line of a page of a PDF that holds text: the footer.
# $1 PDF file. $2 page number.
pdf_footer() {
	pdf_page_text "$1" "$2" | grep -v '^[[:space:]]*$' | tail -n 1
}

# Answer the first line of a page of a PDF that holds text: the header.
# $1 PDF file. $2 page number.
pdf_header() {
	pdf_page_text "$1" "$2" | awk 'NF && !seen { print; seen = 1 }'
}

# Answer the value of a token in a common preset file of the extension.
# A dark only preset (`scheme: dark`) answers its dark value for both schemes.
# $1 preset name. $2 scheme, light or dark. $3 token.
preset_value() {
	local file="${ext_dir}/_vendor/quarto-kit/$1.yml" mode="$2"
	grep -q '^scheme: dark' "${file}" && mode=dark
	awk -v mode="${mode}:" -v token="  $3:" '
		/^[^ #]/ { in_mode = ($1 == mode) }
		in_mode && index($0, token) == 1 { gsub(/[" ]/, "", $2); print $2; exit }
	' "${file}"
}

# Answer the one-line rule of a selector that starts a line of an HTML file,
# and whose first declaration sets a custom property with a prefix.
# $1 file. $2 selector, as written before the opening brace. $3 prefix, `--kit-` by default.
css_rule() {
	awk -v start="$2 { ${3:---kit-}" 'index($0, start) == 1' "$1" | head -n 1
}

# Succeed when a Typst source holds a token with a colour.
# $1 token. $2 hex colour.
typ_token() {
	has "${typ}" "$1: rgb(\"$2\")"
}

# Succeed when a CSS rule of the output holds a token with a colour.
# $1 selector. $2 token. $3 hex colour.
css_token() {
	grep -qF -- "--kit-$2: $3;" <<<"$(css_rule "${output}" "$1")"
}

# Succeed when the light rules of an HTML document, the :root:root rule of a
# Reveal.js deck, or the token dictionary of a Typst file hold a token with
# a colour.
# $1 token. $2 hex colour.
reaches() {
	case "${format}" in
	html) css_token ':root' "$1" "$2" ;;
	revealjs) css_token ':root:root' "$1" "$2" ;;
	typst) typ_token "$1" "$2" ;;
	esac
}

# Render page 1 of the PDF to a PPM image at 50 dpi, again when the PDF is newer, and answer its path.
page1_image() {
	local image="${output%.pdf}-page1"
	if [ ! -f "${image}.ppm" ] || [ "${output}" -nt "${image}.ppm" ]; then
		pdftoppm -r 50 -f 1 -l 1 -singlefile "${output}" "${image}"
	fi
	printf '%s.ppm' "${image}"
}

# Answer the width and height of a binary PPM image.
# $1 PPM file.
ppm_size() {
	LC_ALL=C sed -n 2p "$1"
}

# Answer the red, green and blue values of one pixel of a binary PPM image,
# whose header is "P6", the size and "255" on three lines.
# $1 PPM file. $2 x. $3 y.
pixel() {
	local width height header
	read -r width height <<<"$(ppm_size "$1")"
	header=$((3 + ${#width} + 1 + ${#height} + 1 + 4))
	od -An -tu1 -j $((header + ($3 * width + $2) * 3)) -N 3 "$1" | awk 'NF { print $1, $2, $3 }'
}

# Answer the red, green and blue values of a hex colour.
# $1 colour, "#rrggbb".
hex_rgb() {
	printf '%d %d %d' "0x${1:1:2}" "0x${1:3:2}" "0x${1:5:2}"
}

# Answer the distance of two colours, as the sum of the channel differences.
# $1 and $2 colours, "r g b".
colour_distance() {
	awk -v a="$1" -v b="$2" 'BEGIN {
		split(a, x, " "); split(b, y, " "); d = 0
		for (i = 1; i <= 3; i++) { v = x[i] - y[i]; d += (v < 0 ? -v : v) }
		print d
	}'
}

# Succeed when a pixel shows the motif: it differs from the paper, and it is
# closer to the motif colour than the paper is.
# $1 pixel, "r g b". $2 paper, "r g b". $3 motif colour, "r g b".
shows_motif() {
	local from_paper to_colour paper_to_colour
	from_paper="$(colour_distance "$1" "$2")"
	to_colour="$(colour_distance "$1" "$3")"
	paper_to_colour="$(colour_distance "$2" "$3")"
	[ "${from_paper}" -gt 8 ] && [ "${to_colour}" -lt "${paper_to_colour}" ]
}

# Drop the download report of a Typst package from the output of quarto typst:
# the "downloading" line, the blank lines and the progress lines.
drop_typst_downloads() {
	grep -vE '^downloading |^[[:space:]]*$| / .*%\), .*ETA: ' || true
}

# Answer the value of a Typst expression that uses a top-level binding of a
# kept Typst file. `typst eval --in` does not give the scope of the file, so the
# expression imports the binding. `quarto typst` writes the value to stderr, so
# both streams are read, and any diagnostic fails. Quarto logs the commands it
# runs at DEBUG when a GitHub Actions run has debug logging on, so the log level
# is INFO: WARNING would hide the value too.
# $1 kept Typst file, absolute. $2 binding name. $3 expression.
typst_value() {
	local value
	value="$(QUARTO_LOG_LEVEL=INFO quarto typst eval "{ import \"$1\": $2; $3 }" --root / --font-path "${ext_dir}/fonts" 2>&1)" || return 1
	value="$(drop_typst_downloads <<<"${value}")"
	if grep -qE '^(error|warning)' <<<"${value}"; then
		printf '%s\n' "${value}" >&2
		return 1
	fi
	printf '%s\n' "${value}"
}

# Answer the extent of the shapes of the motif of the document, as "left bottom" in view box units
# (0 to 100), from the kept Typst file.
motif_extent() {
	typst_value "${typ}" mc-motif-extent 'mc-motif-extent().values().map(str).join(" ")' | tr -d '"'
}

# Motif sample points of each preset, in motif units: "x,y" pairs inside a
# shape. The first pair is the shape nearest the corner, the last one is on the
# right edge at mid motif height or the nearest shape to it.
motif_points() {
	case "$1" in
	gold) printf '99.5,0.5 99.5,50' ;;
	mono) printf '99.5,0.5 81,0.5 99.5,32 99.5,50' ;;
	quarto) printf '46,0.5 99.5,54' ;;
	terminal) printf '96,4 96,53' ;;
	esac
}

# Answer the token of the colour that a preset motif uses on its page: a light
# page uses accent, a dark page accent-high.
motif_token() {
	case "$1" in
	terminal) printf 'accent-high' ;;
	*) printf 'accent' ;;
	esac
}

# Answer the side of the page 1 motif, in pixels at 50 dpi, from the motif size
# that the kept Typst file uses.
# $1 name of the size binding, mc-first-page-motif-size when omitted.
motif_side_px() {
	local points constant="${1:-mc-first-page-motif-size}"
	points="$(typst_value "${typ}" "${constant}" "${constant}.pt()" || printf 0)"
	awk -v p="${points}" 'BEGIN { printf "%d", p * 50 / 72 }'
}

# Answer the pixel of a page 1 image at a point of the top right motif, given
# in motif units (the 100 by 100 view box). The last column and the first row
# of the image are only partly on the page, so the point is kept off them.
# $1 PPM file. $2 motif side in pixels. $3 motif x. $4 motif y.
motif_pixel() {
	local width height x y
	read -r width height <<<"$(ppm_size "$1")"
	x="$(awk -v w="${width}" -v s="$2" -v m="$3" 'BEGIN { x = int(w - (100 - m) / 100 * s); if (x > w - 2) x = w - 2; print x }')"
	y="$(awk -v s="$2" -v m="$4" 'BEGIN { y = int(m / 100 * s); if (y < 1) y = 1; print y }')"
	pixel "$1" "${x}" "${y}"
}

# Set verapdf_bin to the veraPDF command line: VERAPDF, then the copy that
# Quarto installs on macOS and on Linux. A hook that cannot find it stops.
find_verapdf() {
	local candidate
	for candidate in "${VERAPDF:-}" \
		"${HOME}/Library/Application Support/quarto/verapdf/verapdf" \
		"${XDG_DATA_HOME:-${HOME}/.local/share}/quarto/verapdf/verapdf"; do
		if [ -n "${candidate}" ] && [ -x "${candidate}" ]; then
			verapdf_bin="${candidate}"
			return 0
		fi
	done
	printf 'Bail out! veraPDF is not installed; run "quarto install verapdf", or set VERAPDF to its command line.\n'
	exit 1
}

# Succeed when the PDF complies with the PDF/UA-1 profile of veraPDF.
# Needs find_verapdf first.
# $1 PDF file.
verapdf_ua1() {
	local report
	report="$("${verapdf_bin}" --flavour ua1 "$1")"
	grep -q '<validationReport ' <<<"${report}" && grep -q 'isCompliant="true"' <<<"${report}"
}

# Answer the alternative texts of a PDF, one per line, from the /Alt entries of
# its objects (inflating the compressed streams that hold them).
# $1 PDF file.
pdf_alt_texts() {
	python3 -I - "$1" <<'PY'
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
for chunk in chunks:
    for literal in re.findall(rb"/Alt\s*\(((?:[^()\\]|\\.)*)\)", chunk):
        print(literal.decode("latin-1"))
    for hexed in re.findall(rb"/Alt\s*<([0-9A-Fa-f\s]*)>", chunk):
        raw = bytes.fromhex(re.sub(rb"\s", b"", hexed).decode())
        print(raw[2:].decode("utf-16-be") if raw[:2] == b"\xfe\xff" else raw.decode("latin-1"))
PY
}

# Answer the link targets (/URI entries) of a PDF, one per line, read from its
# objects and inflated streams.
# $1 PDF file.
pdf_uris() {
	python3 -I - "$1" <<'PY'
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
for chunk in chunks:
    for uri in re.findall(rb"/URI\s*\(((?:[^()\\]|\\.)*)\)", chunk):
        print(uri.decode("latin-1"))
PY
}

# Succeed when a stylesheet animates the workshop blocks (selectors with
# "kit-ws") only inside @media (prefers-reduced-motion: no-preference), and
# has at least one such rule. A declaration of animation or transition with
# the value none does not count.
# $1 CSS file.
motion_guarded() {
	python3 -I - "$1" <<'PY'
import re
import sys

css = re.sub(r"/\*.*?\*/", "", open(sys.argv[1], encoding="utf-8").read(), flags=re.S)
stack, guarded, problems, start = [], 0, [], 0
for index, char in enumerate(css):
    if char == "{":
        stack.append(css[start:index].strip())
        start = index + 1
    elif char == "}":
        body = css[start:index]
        selector = stack.pop() if stack else ""
        start = index + 1
        if "kit-ws" not in selector or selector.startswith("@"):
            continue
        for name, value in re.findall(r"(?:^|;)\s*(animation|transition)(?:-[a-z-]+)?\s*:\s*([^;]+)", body):
            if value.strip().startswith("none"):
                continue
            if any("prefers-reduced-motion" in s and "no-preference" in s for s in stack):
                guarded += 1
            else:
                problems.append("%s { %s: %s } outside prefers-reduced-motion: no-preference" % (selector, name, value.strip()))
for problem in problems:
    print("# " + problem)
if guarded == 0:
    print("# no guarded workshop motion rule in " + sys.argv[1])
sys.exit(1 if problems or guarded == 0 else 0)
PY
}

# Answer the look that the code window of a preset must have, as "key=value"
# words, in HTML and in Reveal.js alike. Every window keeps the traffic
# lights (deco), at 0.7 times the size of the title bar text (icon).
# - border: top width/side width/style/colour token of the frame.
# - radius: corner radius in pixels.
# - shadow: 1 when the window has a shadow.
# - title-edge: style of the rule under the title bar.
# - gilded: 1 when the title bar has the gilded edge.
# - body: colour token behind the code.
# $1 preset.
code_window_look() {
	printf 'deco=1 icon=0.70 '
	case "$1" in
	gold) printf 'border=1/1/solid/line radius=5 shadow=0 title-edge=solid gilded=1 body=tint\n' ;;
	mono) printf 'border=2/0/solid/ink radius=0 shadow=0 title-edge=solid gilded=0 body=tint\n' ;;
	quarto) printf 'border=1/1/solid/line radius=6 shadow=0 title-edge=solid gilded=0 body=tint\n' ;;
	terminal) printf 'border=1/1/solid/line radius=0 shadow=0 title-edge=solid gilded=0 body=tint\n' ;;
	esac
}

# Succeed when the measured facts of a code window match the look of the
# preset. A measured colour lists every token it equals, joined with "+", so
# "body=tint+card" matches "body=card". Prints each key that differs.
# $1 measured facts, "key=value" words. $2 preset.
code_window_matches() {
	python3 -I -c '
import sys
measured = dict(word.split("=", 1) for word in sys.argv[1].split() if "=" in word)
expected = dict(word.split("=", 1) for word in sys.argv[2].split())
bad = []
for key, value in expected.items():
    got = measured.get(key, "missing")
    if value not in got.split("+") and value != got:
        bad.append("%s=%s, expected %s" % (key, got, value))
for line in bad:
    print("# code window " + line)
sys.exit(1 if bad else 0)
' "$1" "$(code_window_look "$2")"
}

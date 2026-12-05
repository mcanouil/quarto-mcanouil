#!/usr/bin/env bash
#
# Documentation Sample Render
# Renders the sample project and stages its output for the website.
#
# @license MIT License
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil
#
# _samples/ is a Quarto project of its own: one file per variant of the
# extension (a memo kind, a report layout, the slide types), each rendered to
# the formats that its screenshots need. capture.sh captures the shots that
# docs/shashin.yml lists, and the documentation pages show them.
#
# The output is moved to samples/, which _quarto.yml lists under
# `project.resources`, so the website publishes it as it is. samples/ is ignored
# by Git and replaced on every run.
#
# The slides sample shows the GitHub avatar of the author as the speaker photo.
# The extension reads the photo from a local file, so this script downloads it
# to _samples/speaker.png, which Git ignores.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOCS_DIR="$(dirname "${SCRIPT_DIR}")"
SAMPLES_DIR="${DOCS_DIR}/_samples"
OUTPUT_DIR="${DOCS_DIR}/samples"
SHOTS="${DOCS_DIR}/shashin.yml"
SPEAKER_PHOTO_URL="https://github.com/mcanouil.png"
# LOG_PREFIX is read by the helpers in _render.sh.
# shellcheck disable=SC2034
LOG_PREFIX="render-samples"

# shellcheck source-path=SCRIPTDIR source=_render.sh disable=SC1091
source "${SCRIPT_DIR}/_render.sh"

skip_partial_render "${OUTPUT_DIR}"
require_extension_copy "${SAMPLES_DIR}"

# The shots of docs/shashin.yml are the one list of screenshots. Every sample
# must have a shot, and every shot a sample, so that no sample is rendered for
# nothing and no shot points at a missing file. A shot of a sample has a source
# under samples/ (the render) or _samples/ (the Typst source).
sample_names="$(for source in "${SAMPLES_DIR}"/[!_]*.qmd; do basename "${source}" .qmd; done | sort)"
shot_sources="$(sed -nE 's#^ *source: _?samples/(.*)\.(html|typ)$#\1#p' "${SHOTS}" |
	sed 's|-revealjs$||' | sort -u)"
if [[ "${sample_names}" != "${shot_sources}" ]]; then
	printf '[render-samples] The samples in docs/_samples/ and the shots of docs/shashin.yml differ:\n' >&2
	diff <(printf '%s\n' "${sample_names}") <(printf '%s\n' "${shot_sources}") |
		sed -n 's/^< /  sample without a shot: /p; s/^> /  shot of a missing sample: /p' >&2
	exit 1
fi

if ! curl -fsSL --max-time 30 "${SPEAKER_PHOTO_URL}" -o "${SAMPLES_DIR}/speaker.png"; then
	printf '[render-samples] Could not download the speaker photo from %s; check the network and render again\n' \
		"${SPEAKER_PHOTO_URL}" >&2
	exit 1
fi

render_project "${SAMPLES_DIR}" "${OUTPUT_DIR}"

# Checks that need the render. The pages show each shot as
# assets/gallery/<name>.png and link some full renders. Every reference must
# name a shot, every shot must be shown on a page, every linked render must
# exist, and every slide id of a shot must exist in its deck. Reveal.js shows
# the first slide for a hash that matches no slide, so a renamed heading would
# give the title slide with no error.
shot_names="$(sed -n 's|^ *- name: ||p' "${SHOTS}" | sort)"
duplicate_names="$(uniq -d <<<"${shot_names}")"
if [[ -n "${duplicate_names}" ]]; then
	printf '[render-samples] Each shot name must be unique in docs/shashin.yml; repeated: %s\n' \
		"$(paste -sd ' ' - <<<"${duplicate_names}")" >&2
	exit 1
fi
references="$(
	cd "${DOCS_DIR}" || exit 1
	# grep exits 1 when no page shows a shot. The check below then reports each
	# shot as used by no page.
	{ grep -rHo --include='*.qmd' --exclude-dir='_samples' --exclude-dir='_demos' --exclude-dir='_extensions' \
		'assets/gallery/[A-Za-z0-9_-]*\.png' . || true; } |
		sed 's|^\./||; s|assets/gallery/||; s|\.png$||' | sort -u
)"
referenced_names="$(cut -d: -f2 <<<"${references}" | sort -u)"
reference_errors=0
while IFS=: read -r page name; do
	[[ -z "${name}" ]] && continue
	if ! grep -qxF "${name}" <<<"${shot_names}"; then
		printf '[render-samples] %s: no shot named %s\n' "${page}" "${name}" >&2
		reference_errors=1
	fi
done <<<"${references}"
while read -r name; do
	# capture.sh sets CAPTURING, because it renders to make the missing images.
	if [[ -z "${CAPTURING:-}" && ! -s "${DOCS_DIR}/assets/gallery/${name}.png" ]]; then
		printf '[render-samples] shot %s has no image in docs/assets/gallery/; run docs/_scripts/capture.sh and commit the result\n' "${name}" >&2
		reference_errors=1
	fi
	if ! grep -qxF "${name}" <<<"${referenced_names}"; then
		printf '[render-samples] shot %s is used by no page\n' "${name}" >&2
		reference_errors=1
	fi
done <<<"${shot_names}"
while IFS=: read -r page target; do
	[[ -z "${target}" ]] && continue
	if [[ ! -f "${OUTPUT_DIR}/${target}" ]]; then
		printf '[render-samples] %s: the link to samples/%s points at no rendered file\n' "${page}" "${target}" >&2
		reference_errors=1
	fi
done < <(
	cd "${DOCS_DIR}" || exit 1
	# grep exits 1 when no page links a render.
	{ grep -rHoE --include='*.qmd' --exclude-dir='_samples' --exclude-dir='_demos' --exclude-dir='_extensions' \
		'\.\./samples/[A-Za-z0-9_-]+\.(pdf|html)' . || true; } |
		sed 's|^\./||; s|\.\./samples/||' | sort -u
)
# Every shot reads a rendered file, which must exist: a sample that no longer
# lists the format of its shot has no such file. A slide id is a hash such as
# #/title-slide. A number or a pair of numbers (#/0, #/1/1) needs no id.
while IFS=$'\t' read -r name source kind target; do
	if [[ ! -f "${DOCS_DIR}/${source}" ]]; then
		printf '[render-samples] %s: the render has no %s file (%s); add the format to the sample or correct docs/shashin.yml\n' \
			"${name}" "${kind}" "${source}" >&2
		reference_errors=1
		continue
	fi
	[[ "${kind}" == revealjs && "${target}" =~ ^\#/[A-Za-z][A-Za-z0-9_-]*$ ]] || continue
	if ! grep -qF "id=\"${target#\#/}\"" "${DOCS_DIR}/${source}"; then
		printf '[render-samples] %s: no slide with the id %s in %s; correct docs/shashin.yml\n' \
			"${name}" "${target#\#/}" "${source}" >&2
		reference_errors=1
	fi
done < <(awk '
	function flush() { if (name != "") printf "%s\t%s\t%s\t%s\n", name, source, kind, (target == "" ? "-" : target) }
	/^ *- name: / { flush(); name = $3; source = ""; kind = ""; target = ""; next }
	/^ *source: / { source = $2 }
	/^ *kind: / { kind = $2 }
	/^ *target: / { target = $2; gsub(/"/, "", target) }
	END { flush() }
' "${SHOTS}")
if ((reference_errors)); then
	printf '[render-samples] Fix the pages or docs/shashin.yml and render again\n' >&2
	exit 1
fi

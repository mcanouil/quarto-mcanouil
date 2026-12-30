#!/usr/bin/env bash
# shellcheck disable=SC2154 # format, output, typ, ext_dir, tests_dir and tap_n are set by lib.sh
set -euo pipefail

# Check hook: rules about the source of the extension, not about its output.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

# shellcheck source=/dev/null # lib.sh is checked on its own
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# Succeed when no Sass colour function takes a preset token.
no_sass_colour_fns() {
	local found
	# shellcheck disable=SC2016 # the $ in the pattern is a literal Sass variable prefix
	found="$(grep -rEn '(^|[^-[:alnum:]])(mix|lighten|darken|shade-color|tint-color)\([^;]*(\$mc-|var\(--mc-)' \
		"${ext_dir}/html" "${ext_dir}/revealjs" || true)"
	[ -z "${found}" ] || printf '# found: %s\n' "${found}"
	[ -z "${found}" ]
}

# Succeed when no hex colour sits in the local source of the extension.
no_hex_outside_presets() {
	local dir found=""
	for dir in lua typst html revealjs; do
		found+="$(grep -rEn '#[0-9a-fA-F]{3,8}\b' "${ext_dir}/${dir}" || true)"
	done
	[ -z "${found}" ] || printf '# found: %s\n' "${found}"
	[ -z "${found}" ]
}

# Succeed when no en dash or em dash sits in the source of the extension.
no_dashes_in_source() {
	local dir found=""
	for dir in lua typst html revealjs _vendor/quarto-kit; do
		found+="$(grep -rnF -e $'\xe2\x80\x93' -e $'\xe2\x80\x94' "${ext_dir}/${dir}" || true)"
	done
	[ -z "${found}" ] || printf '# found: %s\n' "${found}"
	[ -z "${found}" ]
}

# Succeed when no label text sits outside the language files.
no_label_text_outside_language_files() {
	local found
	found="$(grep -rEn 'In this chapter|Dans ce chapitre|Invoice number|Postscript' \
		"${ext_dir}/lua" "${ext_dir}/typst" || true)"
	[ -z "${found}" ] || printf '# found: %s\n' "${found}"
	[ -z "${found}" ]
}

# Succeed when no Typst file chooses a document type with a comparison.
type_dispatch_no_flags() {
	[ "$(grep -rc 'if type ==' "${ext_dir}/typst" | awk -F: '{ total += $NF } END { print total + 0 }')" -eq 0 ]
}

# Succeed when every filter of the embedded tools runs through a wrapper that
# a format names, at the position that the tool manifest gives.
bundled_filters_run() {
	local report status=0
	report="$(quarto pandoc lua "${tests_dir}/_checks/bundled-filters.lua" "${ext_dir}" 2>&1)" || status=$?
	printf '%s\n' "${report}" | sed -n 's/^fail /# found: /p'
	[ "${status}" -eq 0 ]
}

# Succeed when no local Typst partial has the base name of a Quarto Typst
# partial or of a common partial: a partial of the same name replaces the
# other one. typst-template.typ and typst-show.typ replace the Quarto ones on
# purpose.
partials_own_names() {
	local quarto_dir partial name found=""
	quarto_dir="$(quarto --paths | tail -n 1)/formats/typst/pandoc/quarto"
	[ -d "${quarto_dir}" ] || {
		printf '# found: no Quarto Typst partials in %s\n' "${quarto_dir}"
		return 1
	}
	while read -r partial; do
		name="$(basename "${partial}")"
		case "${partial}" in _vendor/quarto-kit/* | typst-template.typ | typst-show.typ | */typst-template.typ | */typst-show.typ) continue ;; esac
		if [ -e "${quarto_dir}/${name}" ] || [ -e "${ext_dir}/_vendor/quarto-kit/${name}" ]; then
			found+="${partial} "
		fi
	done < <(sed -nE 's/^[[:space:]]+- (.+\.typ)$/\1/p' "${ext_dir}/_extension.yml" | sort -u)
	[ -z "${found}" ] || printf '# found: %s\n' "${found}"
	[ -z "${found}" ]
}

expect "no-sass-colour-fns" "no Sass colour function on a preset token" no_sass_colour_fns
expect "no-hex-outside-presets" "no hex colour in lua/, typst/, html/ or revealjs/" no_hex_outside_presets
expect "no-label-text-outside-language-files" "no label text in lua/ or typst/" no_label_text_outside_language_files
expect "no-dashes-in-source" "no U+2013 or U+2014 in lua/, typst/, html/, revealjs/ or _vendor/quarto-kit/" no_dashes_in_source
expect "bundled-filters-run" "every filter of the embedded tools runs from a format, at its own position" bundled_filters_run
expect "type-dispatch-no-flags" "no 'if type ==' in typst/" type_dispatch_no_flags
expect "partials-own-names" "no local Typst partial named as a Quarto or a common partial" partials_own_names
tap_done

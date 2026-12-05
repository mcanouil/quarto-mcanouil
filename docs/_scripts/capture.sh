#!/usr/bin/env bash
#
# Documentation Capture
# Renders the demos and the samples, then captures their screenshots with shashin.
#
# @license MIT License
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil
#
# Usage: CHROME_PATH=<browser> capture.sh [<shashin-capture-option>...]
#
# Run this script by hand when a demo, a sample or the extension changes, and
# commit docs/assets/gallery/ with its inputs.sha256. The site render never
# captures: it shows the committed images.
#
# The script always renders every demo and sample, so it captures every shot.
# To capture one shot from an existing render, run `shashin capture --only <name>`
# yourself.
#
# The shashin revision below is the one that made the committed images, so a
# change to it changes the digest in docs/assets/gallery/inputs.sha256.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST="${SCRIPT_DIR}/../shashin.yml"

SHASHIN_REVISION="d7f0bfe814c18b58f9b22c18cd3c1ee4d0b87c31"

if ! command -v uvx >/dev/null; then
	printf '[capture] failed: uvx is missing. Install uv from https://docs.astral.sh/uv/ and run again.\n' >&2
	exit 1
fi
shashin() {
	uvx --from "git+https://github.com/mcanouil/shashin@${SHASHIN_REVISION}" shashin "$@"
}
shashin check "${MANIFEST}"

# Without this, _render.sh skips a render when its output exists, and the
# capture reads stale files.
export QUARTO_PROJECT_RENDER_ALL=1
# Tells render-samples.sh that a shot with no image yet is expected.
export CAPTURING=1
"${SCRIPT_DIR}/sync-extension.sh"
"${SCRIPT_DIR}/render-demos.sh"
"${SCRIPT_DIR}/render-samples.sh"
shashin capture "${MANIFEST}" "$@"

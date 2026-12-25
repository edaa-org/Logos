#!/usr/bin/env bash
# shellcheck shell=bash
#
# Generate the EDA² logos and project banners:
#   1. Python scripts draw SVG files             -> work/generated/
#   2. download the banner font Teko             -> work/fonts/
#   3. Inkscape converts texts to paths and fits the canvas to the drawing
#                                                -> work/inkscaped/
#   4. svgo optimizes the SVG files              -> work/optimized/

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${ROOT}/work"
GENERATED_DIR="${WORK_DIR}/generated"
FONTS_DIR="${WORK_DIR}/fonts"
INKSCAPED_DIR="${WORK_DIR}/inkscaped"
OPTIMIZED_DIR="${WORK_DIR}/optimized"

TEKO_FILE="${FONTS_DIR}/Teko.ttf"
TEKO_URL="https://github.com/google/fonts/raw/main/ofl/teko/Teko%5Bwght%5D.ttf"

ANSI_RED=$'\x1b[31m'
ANSI_GREEN=$'\x1b[32m'
ANSI_CYAN=$'\x1b[36m'
ANSI_NOCOLOR=$'\x1b[0m'

Error() {
	printf -- '%s[ERROR] %s%s\n' "${ANSI_RED}" "$1" "${ANSI_NOCOLOR}" 1>&2
}

Help() {
	printf -- 'Usage: %s [--generate] [--font] [--inkscape] [--optimize] [--help]\n' "$(basename "$0")"
	printf -- '\n'
	printf -- 'Without options, all steps run in this order:\n'
	printf -- '  --generate   Run main.py and edaa.py (svgwrite)            -> work/generated/\n'
	printf -- '  --font       Download the font Teko from google/fonts      -> work/fonts/\n'
	printf -- '  --inkscape   Convert texts to paths, fit canvas            -> work/inkscaped/\n'
	printf -- '  --optimize   Optimize the SVG files with svgo              -> work/optimized/\n'
}

Generate() {
	printf -- '%sGenerating SVG files ...%s\n' "${ANSI_CYAN}" "${ANSI_NOCOLOR}"
	if ! mkdir -p "${GENERATED_DIR}"; then
		Error "Cannot create directory '${GENERATED_DIR}'."
		return 1
	fi

	# main.py writes relative to the working directory.
	if ! cd "${ROOT}"; then
		Error "Cannot change into directory '${ROOT}'."
		return 1
	fi

	local script
	for script in main.py edaa.py; do
		printf -- '  %s\n' "${script}"
		if ! python3 "${script}" > /dev/null; then
			Error "'python3 ${script}' failed."
			return 1
		fi
	done
}

Font() {
	if [[ -f "${TEKO_FILE}" ]]; then
		printf -- '%sFont Teko already downloaded: %s%s\n' "${ANSI_CYAN}" "${TEKO_FILE}" "${ANSI_NOCOLOR}"
		return 0
	fi

	printf -- '%sDownloading font Teko ...%s\n' "${ANSI_CYAN}" "${ANSI_NOCOLOR}"
	if ! mkdir -p "${FONTS_DIR}"; then
		Error "Cannot create directory '${FONTS_DIR}'."
		return 1
	fi
	if ! curl -fsSL -o "${TEKO_FILE}" "${TEKO_URL}"; then
		Error "Cannot download font Teko from '${TEKO_URL}'."
		rm -f "${TEKO_FILE}"
		return 1
	fi
}

Inkscape() {
	printf -- '%sConverting SVG files with Inkscape ...%s\n' "${ANSI_CYAN}" "${ANSI_NOCOLOR}"
	if ! command -v inkscape > /dev/null; then
		Error "Inkscape not found."
		return 1
	fi
	printf -- '  %s\n' "$(inkscape --version 2> /dev/null)"

	# Fontconfig finds the font Teko in '${XDG_DATA_HOME}/fonts' = 'work/fonts/'.
	if [[ ! -f "${TEKO_FILE}" ]]; then
		Error "Font Teko not found at '${TEKO_FILE}'. Run '$(basename "$0") --font' first."
		return 1
	fi
	if ! mkdir -p "${INKSCAPED_DIR}"; then
		Error "Cannot create directory '${INKSCAPED_DIR}'."
		return 1
	fi

	local files=("${GENERATED_DIR}"/*.svg)
	if [[ ! -f "${files[0]}" ]]; then
		Error "No SVG files in '${GENERATED_DIR}'. Run '$(basename "$0") --generate' first."
		return 1
	fi

	local file output log
	for file in "${files[@]}"; do
		output="${INKSCAPED_DIR}/$(basename "${file}")"
		printf -- '  %s\n' "$(basename "${file}")"

		# Inkscape prints the embedded font as a warning; show its messages only on failure.
		if ! log="$(
			XDG_DATA_HOME="${WORK_DIR}" inkscape \
				--export-text-to-path --export-plain-svg --export-area-drawing \
				--export-filename="${output}" "${file}" 2>&1
		)"; then
			printf -- '%s\n' "${log}" | cut -c 1-200 1>&2
			Error "Inkscape failed on '${file}'."
			return 1
		fi
		if [[ ! -f "${output}" ]]; then
			Error "Inkscape wrote no file '${output}'."
			return 1
		fi
		if grep -q "<text" "${output}"; then
			Error "Inkscape left text elements in '${output}'."
			return 1
		fi
	done
}

Optimize() {
	printf -- '%sOptimizing SVG files with svgo ...%s\n' "${ANSI_CYAN}" "${ANSI_NOCOLOR}"
	if ! command -v svgo > /dev/null; then
		Error "svgo not found."
		return 1
	fi
	printf -- '  svgo %s\n' "$(svgo --version)"

	if ! mkdir -p "${OPTIMIZED_DIR}"; then
		Error "Cannot create directory '${OPTIMIZED_DIR}'."
		return 1
	fi

	local files=("${INKSCAPED_DIR}"/*.svg)
	if [[ ! -f "${files[0]}" ]]; then
		Error "No SVG files in '${INKSCAPED_DIR}'. Run '$(basename "$0") --inkscape' first."
		return 1
	fi

	local file
	for file in "${files[@]}"; do
		printf -- '  %s\n' "$(basename "${file}")"
		if ! svgo --quiet --config "${ROOT}/svgo.config.mjs" "${file}" -o "${OPTIMIZED_DIR}/$(basename "${file}")"; then
			Error "svgo failed on '${file}'."
			return 1
		fi
	done
}

steps=()
while [[ $# -gt 0 ]]; do
	case "$1" in
		--generate) steps+=(Generate) ;;
		--font)     steps+=(Font)     ;;
		--inkscape) steps+=(Inkscape) ;;
		--optimize) steps+=(Optimize) ;;
		-h|--help)
			Help
			exit 0
			;;
		*)
			Error "Unknown command line option '$1'."
			Help 1>&2
			exit 1
			;;
	esac
	shift
done

if [[ ${#steps[@]} -eq 0 ]]; then
	steps=(Generate Font Inkscape Optimize)
fi

for step in "${steps[@]}"; do
	if ! "${step}"; then
		Error "Step '${step}' failed."
		exit 1
	fi
done

printf -- '%sDone.%s\n' "${ANSI_GREEN}" "${ANSI_NOCOLOR}"

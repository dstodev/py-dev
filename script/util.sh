# This file is meant to be sourced, not executed.
# shellcheck shell=bash

timestamp() {
	# Format based on ISO 8601:
	# - https://en.wikipedia.org/wiki/ISO_8601
	# - https://www.gnu.org/software/coreutils/manual/html_node/Options-for-date.html#index-_002dI_005btimespec_005d
	#
	# with some characters replaced for portability with other operating systems
	# which do not support, among others, the ':' character in paths (e.g. Windows).
	#
	# Try commands:
	#   date --iso-8601=seconds
	#   date +'%Y-%m-%dT%H:%M:%S%:z' # can use %z instead of %:z
	#   date +'%Y-%m-%dT%H:%M:%SZ' --utc
	#
	date +"%Y-%m-%dT%H+%M+%S%z"
}

# Print '-q' if VERBOSE is unset or 0.
# Useful to "forward" non-verbosity to commands supporting -q.
flag_quiet() {
	if ! is_verbose; then
		echo '-q'
	fi
}

is_verbose() {
	[ "${VERBOSE:-0}" -gt 0 ]
}

# Print '-v' if VERBOSE is greater than 0.
# Useful to "forward" verbosity to commands supporting -v.
flag_verbose() {
	verbose '-v'
}

# Print a message if VERBOSE is set & greater than 0.
verbose() {
	verbosef '%s\n' "$*"
}

# Print a formatted message if VERBOSE is set & greater than 0.
verbosef() {
	verbosec printf "$@"
}

# Run a command. If VERBOSE is greater than 0, print its stdout.
verbosec() {
	if is_verbose; then
		"$@"
	else
		"$@" >/dev/null
	fi
}

# Find and print the path of the highest-version Python interpreter
# with at least the given version.
#
# Usage: py_interpreter <min_version>
#
# Example:
#   > py="$(py_interpreter 3.9)"
#   > "$py" --version
#   Python 3.10.12
py_interpreter() {
	verbose "-- Searching for Python interpreter >= $1" >&2

	local major minor patch
	local version="${1-3.0.0}"
	IFS=. read -r major minor patch <<<"$version"

	major="${major:-0}"
	minor="${minor:-0}"
	patch="${patch:-0}"

	version="${major}.${minor}.${patch}"

	local command_candidates=(
		python3
		python
	)

	local prefix_paths=(
		''
		/bin/
		/usr/bin/
		/usr/local/bin/
	)

	local command_candidate
	local prefix_path

	local current_highest_version="$version"
	local highest_candidate

	for command_candidate in "${command_candidates[@]}"; do
		for prefix_path in "${prefix_paths[@]}"; do
			local candidate="$prefix_path$command_candidate"
			local candidate_path="$(command -v "$candidate")" || true

			if [ -z "$candidate_path" ]; then
				verbose " - not found: $candidate" >&2
				continue
			fi

			local candidate_version="$(_interpreter_version "$candidate_path")"

			if version_gt "$candidate_version" "$current_highest_version"; then
				verbose " - accepted: $candidate_path ($candidate_version > $current_highest_version)" >&2
				current_highest_version="$candidate_version"
				highest_candidate="$candidate_path"
				# Continue searching for a higher version
			else
				verbose " - rejected: $candidate_path ($candidate_version <= $current_highest_version)" >&2
			fi
		done
	done

	if [ -n "${highest_candidate-}" ]; then
		echo "$highest_candidate"
		return 0
	fi

	echo "Error: No suitable Python interpreter!" >&2
	echo "       Please install Python $version or higher." >&2
	return 1
}

# _interpreter_version() {
# 	case "$1" in
# 	"/bin/python3")
# 		echo "3.0.2"
# 		;;
# 	"/usr/bin/python3")
# 		echo "3.0.1"
# 		;;
# 	esac
# }

_interpreter_version() {
	local path="$1"
	if [ ! -x "$path" ]; then
		return
	fi
	"$path" --version 2>&1 | grep -Eo '[0-9]+(\.[0-9]+)+'
}

version_gt() {
	version_ge "$1" "$2" && [ "$1" != "$2" ]
}

# True if version $1 >= $2
version_ge() {
	# Sorts in ascending order, so the first line is the lowest
	# If $2 is the lowest version, then $1 >= $2
	[ "$(printf '%s\n' "$1" "$2" | sort --version-sort | head --lines 1)" = "$2" ]
}

# True if $1 is a path to a shell.
#
# The path is considered a shell if:
# - The path is executable
# - File /etc/shells exists and the path is listed in it
# - File /etc/shells does not exist and the path ends with 'sh'
is_shell() {
	local shell_maybe="$1"
	[ -x "$shell_maybe" ] || return 1
	if [ -r /etc/shells ]; then
		grep --quiet --fixed-strings --line-regexp "$shell_maybe" /etc/shells
	else
		case "$shell_maybe" in
		*sh) return 0 ;;
		*)   return 1 ;;
		esac
	fi
}

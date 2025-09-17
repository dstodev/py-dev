#!/bin/bash
set -euo pipefail

PYTHON_VERSION="${PYTHON_VERSION:-3.10}"

VERBOSE="${VERBOSE:-0}"
export VERBOSE

this_file="$(readlink -f -- "$0")"
this_dir="$(dirname -- "$this_file")"
venv_stem='.venv'
venv_dir="$this_dir/$venv_stem"

PYTHONPYCACHEPREFIX="$venv_dir/.pycache"
export PYTHONPYCACHEPREFIX

PYTEST_ADDOPTS="${PYTEST_ADDOPTS-} -o cache_dir=$venv_dir/.pytest_cache"
export PYTEST_ADDOPTS

source_dir="$(readlink -f -- "$this_dir/..")"
app_dir="$source_dir/app"

this_name="$(basename -- "$this_file")"
relative_path="$(realpath --relative-to="$(pwd -P)" -- "$this_dir")"

help() {
	cat <<-EOF
		$this_name sets up and provides access to a Python virtual environment.

		Usage: $this_name [OPTION...] [-- [COMMAND] [ARG...]]

		Options:
		  -h, --help      Print this message.
		  -v, --verbose   Print verbose messages.

		  -C DIR, --directory DIR   Change directory to DIR before starting shell.

		  -r, --refresh   Reinitialize the Python virtual environment.
		                  Repeat to fully rebuild it instead.
		  -s, --shell     Start a Bash shell in the virtual environment.

		  -- [COMMAND] [ARG]...   Run a command in the environment
		                          instead of starting a shell.

		Examples:
		  $relative_path/$this_name -- -m cli
		  $relative_path/$this_name -s -- pytest
		  $relative_path/$this_name -vrrs --
		EOF
}

args=$(
	# Requires util-linux getopt(1) to support long options like GNU getopt_long(3)
	getopt --name "$this_name" \
		--options hvC:rs \
		--longoptions help,verbose,directory:,refresh,shell \
		-- "$@"
) || status=$?

if [ "${status-0}" -ne 0 ]; then
	help
	exit 1
fi

eval set -- "$args"

refresh=0

while :; do
	case "$1" in
	-h | --help)
		help
		exit 0
		;;
	-v | --verbose)
		VERBOSE=$((VERBOSE + 1))
		;;

	-C | --directory)
		if [ -d "$2" ]; then
			directory="$(readlink -f -- "$2")"
		else
			echo "error: directory does not exist: '$2'" >&2
			exit 1
		fi
		shift # past argument
		;;

	-r | --refresh)
		refresh=$((refresh + 1))
		;;
	-s | --shell)
		shell=true
		;;

	--)
		shift # past --
		break
		;;
	esac
	shift # past $1
done

shell="${shell-false}"
directory="${directory-"$this_dir"}"

umask 0002

# shellcheck source=script/util.sh
source "$source_dir/script/util.sh"

source_dir="$(readlink -f -- "$this_dir/..")"
date_file="$venv_dir/init-date.txt"

# If any project metadata file is newer than $date_file, refresh
if [ "$refresh" -eq 0 ] && [ -f "$venv_dir/bin/activate" ]; then
	while read -r reqfile; do
		if [ "$reqfile" -nt "$venv_dir/bin/activate" ]; then
			verbose "-- Detected requirements update: $reqfile"
			refresh=1
		fi
	done < <(
		find "$source_dir" -type f -name 'pyproject.toml'
		find "$source_dir" -type f -name 'requirements*.txt'
	)
fi

fv="$(flag_verbose)" # flag_verbose() from util.sh
fq="$(flag_quiet)"   # flag_quiet() from util.sh

venv_init() {
	echo "-- Initializing Python virtual environment: $venv_dir"

	# Remove venv_dir from PATH before searching for Python
	# Important if running with -rr from an already-activated environment
	PATH="$(echo "$PATH" | tr ':' '\0' | grep --text --invert-match --null "$venv_dir" | tr '\0' ':')"

	local py

	py="$(py_interpreter "$PYTHON_VERSION")" # py_interpreter() from util.sh
	verbose "-- System interpreter: $py"

	"$py" -m venv "$venv_dir"
	venv_activate

	verbose "-- Activated interpreter: $(which python)"

	# After venv activate, `python` and `pip` are available as commands
	pip ${fq:+"$fq"} install --upgrade pip

	local dir
	local pyproject

	while read -r pyproject; do
		verbose "-- Installing project: $pyproject"
		dir="$(dirname -- "$pyproject")"
		pip ${fq:+"$fq"} install --editable "$dir"'[dev]'
	done < <(find "$source_dir" -type f -name pyproject.toml)

	cat <<-EOF >"$date_file"
		Last initialized:
		$(date --utc)
		EOF
}

venv_activate() {
	# shellcheck disable=SC1091
	source "$venv_dir/bin/activate"
}

clean() {
	if [ $# -gt 0 ]; then
		find "$this_dir" "$@" | while read -r file; do
			pretty_rm "$file"
		done
	fi
}

pretty_rm() {
	rm ${fv:+"$fv"} --force --recursive "$1" | tail --lines 1 | sed 's/^/-- /'
}

if [ "$refresh" -gt 1 ]; then
	pretty_rm "$venv_dir"
fi

if [ -d "$venv_dir/bin" ] && [ "$refresh" -eq 0 ]; then
	venv_activate
else
	clean -type d -name '*.egg-info'
	venv_init # calls venv_activate
fi

verbosec pushd "$directory"

if [ ! -d "$venv_stem" ]; then
	ln ${fv:+"$fv"} --symbolic --force --no-dereference "$venv_dir" "$venv_stem"
fi

if "$shell"; then
	shell_bin='/bin/bash'

	if ! is_shell "$shell_bin"; then
		# This can happen if /etc/shells exists but /bin/bash is not in it
		echo "error: not a shell: '$shell_bin'" >&2
		exit 1
	fi

	rcfile_ps1='export PS1="('"$venv_stem"') $(basename "$(pwd)")$ "'

	if [ "$#" -eq 0 ]; then
		$shell_bin --rcfile <(echo "$rcfile_ps1") -i
	else
		$shell_bin -c -- "$(printf '%q ' "$@")"
	fi
else
	python "$@"
fi

verbosec popd

#!/usr/bin/env bash
# Point Rocky repo files to the vault of one minor release.
# Usage: vault-repos.sh <minor> [repo-dir]
# Rocky repo files keep the layout of every repo in a commented "#baseurl=" line.
# This script turns that line into the real baseurl and disables the mirrorlist.
set -euo pipefail

minor="${1:?usage: vault-repos.sh <minor> [repo-dir]}"
dir="${2:-/etc/yum.repos.d}"
vault="https://dl.rockylinux.org/vault/rocky/${minor}"

shopt -s nullglob
files=("${dir}"/rocky*.repo)
if [ "${#files[@]}" -eq 0 ]; then
	echo "no rocky repo files in ${dir}" >&2
	exit 1
fi

sed -i -E \
	-e 's|^(mirrorlist=)|#\1|' \
	-e 's|^(metalink=)|#\1|' \
	-e "s|^#baseurl=https?://dl\.rockylinux\.org/\\\$contentdir/\\\$releasever/(.*)\$|baseurl=${vault}/\\1|" \
	"${files[@]}"

# Every repo section needs a vault baseurl. A repo without one would break dnf.
awk -v vault="${vault}/" '
function check() {
	if (section != "" && !found) {
		print FILENAME ": [" section "] has no vault baseurl" > "/dev/stderr"
		bad = 1
	}
}
FNR == 1 { check(); section = ""; found = 0 }
/^\[/ { check(); section = substr($0, 2, length($0) - 2); found = 0; next }
index($0, "baseurl=" vault) == 1 { found = 1 }
END { check(); exit bad }
' "${files[@]}"

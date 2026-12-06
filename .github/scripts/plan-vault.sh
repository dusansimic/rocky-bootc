#!/usr/bin/env bash
# Plan the vault builds: write the build matrix to $GITHUB_OUTPUT.
# Inputs (environment): EVENT_NAME (GitHub event), INPUT_MINORS (dispatch only:
# comma list of minors; empty = all supported). Reads vault.json from the cwd.
set -euo pipefail

PUB_URL="https://dl.rockylinux.org/pub/rocky/"
VAULT_URL="https://dl.rockylinux.org/vault/rocky/"
EVENT_NAME="${EVENT_NAME:-schedule}"
INPUT_MINORS="${INPUT_MINORS:-}"
GITHUB_OUTPUT="${GITHUB_OUTPUT:-/dev/stdout}"
GITHUB_STEP_SUMMARY="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

# Print the "<major>.<minor>" directories of an index page, sorted by version
list_minors() {
	curl -fsS --retry 5 --retry-delay 5 --retry-all-errors "$1" |
		grep -oE 'href="[0-9]+\.[0-9]+/"' |
		sed -E 's|href="([^/]+)/"|\1|' |
		sort -Vu
}

# True if version $1 is lower than version $2 (numeric compare)
version_lt() {
	[ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n1)" = "$1" ]
}

pub_list="$(list_minors "$PUB_URL")"
vault_list="$(list_minors "$VAULT_URL")"

# One line per vault minor: "<minor> <status>". Status "build" means supported.
rows=()
supported=()
latest_rows=()
for major in $(jq -r '.min | keys[]' vault.json | sort -n); do
	latest="$(grep -E "^${major}\." <<<"$pub_list" | tail -n1 || true)"
	if [ -z "$latest" ]; then
		echo "No latest minor found for major ${major} in ${PUB_URL}" >&2
		exit 1
	fi
	min="$(jq -r --arg m "$major" '.min[$m]' vault.json)"
	latest_rows+=("| ${major} | ${latest} | ${min} |")
	for minor in $(grep -E "^${major}\." <<<"$vault_list" || true); do
		if ! version_lt "$minor" "$latest"; then
			rows+=("${minor} newer or equal to latest (${latest})")
		elif version_lt "$minor" "$min"; then
			rows+=("${minor} below minimum (${min})")
		elif jq -e --arg v "$minor" '.exclude | index($v)' vault.json >/dev/null; then
			rows+=("${minor} excluded")
		else
			rows+=("${minor} build")
			supported+=("$minor")
		fi
	done
done

# Dispatch: restrict to the requested minors
selected=("${supported[@]}")
if [ "$EVENT_NAME" = "workflow_dispatch" ] && [ -n "${INPUT_MINORS// /}" ]; then
	selected=()
	IFS=',' read -r -a wanted <<<"${INPUT_MINORS// /}"
	for want in "${wanted[@]}"; do
		found=0
		for minor in "${supported[@]}"; do
			if [ "$minor" = "$want" ]; then
				found=1
				selected+=("$minor")
			fi
		done
		if [ "$found" = 0 ]; then
			echo "Requested minor ${want} is not a supported vault minor" >&2
			exit 1
		fi
	done
fi

# Pull request: build only the newest and the oldest vault minor of each major,
# on amd64 only. The full matrix is 2 arches x all minors, too costly for every PR.
arches='[{"arch":"amd64","runner":"ubuntu-26.04"},{"arch":"arm64","runner":"ubuntu-26.04-arm"}]'
if [ "$EVENT_NAME" = "pull_request" ]; then
	arches='[{"arch":"amd64","runner":"ubuntu-26.04"}]'
	subset=()
	for major in $(jq -r '.min | keys[]' vault.json | sort -n); do
		mine=()
		for minor in "${selected[@]}"; do
			if [ "${minor%%.*}" = "$major" ]; then mine+=("$minor"); fi
		done
		if [ "${#mine[@]}" -gt 0 ]; then
			subset+=("${mine[0]}")
			if [ "${#mine[@]}" -gt 1 ]; then subset+=("${mine[-1]}"); fi
		fi
	done
	selected=("${subset[@]}")
fi

if [ "${#selected[@]}" -eq 0 ]; then
	echo "The vault build matrix is empty" >&2
	exit 1
fi

matrix="$(printf '%s\n' "${selected[@]}" | jq -R . | jq -sc --argjson arches "$arches" '
  [ .[] as $minor | $arches[] |
    {major: ($minor | split(".")[0]), minor: $minor, arch: .arch, runner: .runner} ]')"

{
	echo "matrix=${matrix}"
} >>"$GITHUB_OUTPUT"

{
	echo "### Vault plan (${EVENT_NAME})"
	echo
	echo "| Major | Latest (normal build) | Minimum |"
	echo "| --- | --- | --- |"
	printf '%s\n' "${latest_rows[@]}"
	echo
	echo "| Vault minor | Status |"
	echo "| --- | --- |"
	for row in "${rows[@]}"; do
		minor="${row%% *}"
		status="${row#* }"
		if [ "$status" = "build" ]; then
			in_matrix=no
			for s in "${selected[@]}"; do
				if [ "$s" = "$minor" ]; then in_matrix=yes; fi
			done
			if [ "$in_matrix" = yes ]; then status="build"; else status="supported, not selected"; fi
		fi
		echo "| ${minor} | ${status} |"
	done
	echo
	echo "Matrix: $(jq 'length' <<<"$matrix") jobs"
	echo
	echo '```json'
	jq . <<<"$matrix"
	echo '```'
} >>"$GITHUB_STEP_SUMMARY"

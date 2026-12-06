#!/usr/bin/env bash
# Image customisation that is not a package. Packages belong in the manifest.
# Needs MAJOR (Rocky major version) in the environment.
# MINOR is set only for vault builds (for example 9.8).
set -euxo pipefail

# Files for all majors
if [ -d /ctx/system_files ]; then
	cp -a --no-preserve=ownership /ctx/system_files/. /
fi
# Files that differ by major (for example the default policy.json)
if [ -d "/ctx/system_files_by_major/${MAJOR}" ]; then
	cp -a --no-preserve=ownership "/ctx/system_files_by_major/${MAJOR}/." /
fi

# Older minor: the image repos must stay on the vault of that minor
if [ -n "${MINOR:-}" ]; then
	bash /ctx/build_files/vault-repos.sh "${MINOR}"
fi

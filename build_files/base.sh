#!/usr/bin/env bash
# Image customisation that is not a package. Packages belong in the manifest.
# Needs MAJOR (Rocky major version) in the environment.
set -euxo pipefail

# Files for all majors
if [ -d /ctx/system_files ]; then
	cp -a --no-preserve=ownership /ctx/system_files/. /
fi
# Files that differ by major (for example the default policy.json)
if [ -d "/ctx/system_files_by_major/${MAJOR}" ]; then
	cp -a --no-preserve=ownership "/ctx/system_files_by_major/${MAJOR}/." /
fi

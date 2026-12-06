#!/usr/bin/env bash
# Image customisation that is not a package. Packages belong in the manifest.
set -euxo pipefail

if [ -d /ctx/system_files ]; then
	cp -a --no-preserve=ownership /ctx/system_files/. /
fi

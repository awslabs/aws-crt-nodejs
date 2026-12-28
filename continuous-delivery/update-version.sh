#!/usr/bin/env bash
# Usage: update-version.sh [version]
#
# With a version, writes it into package.json. The release workflow (.github/workflows/release.yml) runs this
# before it uploads the source, with <release version>-<12-char commit sha>, for example 1.33.7-0123456789ab.
# Every pipeline stage then reads the version from package.json.
#
# Without a version (the pipeline stages), package.json is left as uploaded.
set -ex

if [ -n "$1" ]; then
    sed --in-place -E "s/\"version\": \".+\"/\"version\": \"$1\"/" package.json
fi
node -p "require('./package.json').version"

exit 0

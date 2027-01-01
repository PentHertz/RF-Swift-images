#!/usr/bin/env bash
# latest_release_version must not take a GitHub release younger than the minimum age.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
RFSWIFT_BUILD_REPORT=$(mktemp); export RFSWIFT_BUILD_REPORT
trap 'rm -f "$RFSWIFT_BUILD_REPORT"' EXIT
source scripts/common.sh

ago() { date -u -d "$1 days ago" +%Y-%m-%dT%H:%M:%SZ; }
TAG=v2.0.0 PUBLISHED="" UPLOADED="" COMMIT="2020-01-01 00:00:00 UTC" ASSETS_OK=1
# Offline stand-in for github.com
curl() {
    local url="${*: -1}"
    case "$url" in
        */releases/latest)            printf 'https://github.com/o/r/releases/tag/%s' "$TAG" ;;
        */releases/tag/*)             echo "<relative-time datetime=\"$COMMIT\"><relative-time datetime=\"$PUBLISHED\">" ;;
        */releases/expanded_assets/*) [ "$ASSETS_OK" = 1 ] || return 22; echo "<relative-time datetime=\"$UPLOADED\">" ;;
        *) return 22 ;;
    esac
}
expect() {
    local got; got=$(latest_release_version o/r "${3:-1.0.0}" 2>/dev/null)
    [ "$got" = "$1" ] || { echo "$2: expected $1, got $got" >&2; exit 1; }
}
PUBLISHED=$(ago 8) UPLOADED=$(ago 8);  expect 2.0.0 "old release"
PUBLISHED=$(ago 6) UPLOADED=$(ago 6);  expect 1.0.0 "new release"
PUBLISHED=$(ago 90) UPLOADED=$(ago 1); expect 1.0.0 "file replaced in an old release"
PUBLISHED="" UPLOADED=$(ago 90);       expect 1.0.0 "no publication date"
PUBLISHED=$(ago 90) ASSETS_OK=0;       expect 1.0.0 "asset page unavailable"
ASSETS_OK=1 PUBLISHED=$(ago 1) UPLOADED=$(ago 1)
expect 2.0.0 "already known-good" 2.0.0
RFSWIFT_MIN_RELEASE_AGE_DAYS=0;        expect 2.0.0 "wait turned off"
RFSWIFT_MIN_RELEASE_AGE_DAYS=7 TAG=""; expect 1.0.0 "lookup failed"

# PyPI and npm limits set for the installers
limits() { env -u UV_EXCLUDE_NEWER -u PIP_UPLOADED_PRIOR_TO -u npm_config_before RFSWIFT_MIN_RELEASE_AGE_DAYS="$1" \
    bash -c 'source scripts/common.sh; echo "${UV_EXCLUDE_NEWER:-none}|${PIP_UPLOADED_PRIOR_TO:-none}|${npm_config_before:+set}"'; }
[ "$(limits 7)" = "7 days|P7D|set" ]
[ "$(limits junk)" = "7 days|P7D|set" ]
[ "$(limits 0)" = "none|none|" ]

# A pip wheel that does not match the pinned SHA256 is never run
RFSWIFT_PIP_DIR=$(mktemp -d)
installfromnet() { echo tampered > "$RFSWIFT_PIP_DIR/pip-${RFSWIFT_PIP_VERSION}-py3-none-any.whl"; }
if pip3 install x > /dev/null 2>&1; then echo "tampered pip was accepted" >&2; exit 1; fi
[ -z "$(ls -A "$RFSWIFT_PIP_DIR")" ]
rmdir "$RFSWIFT_PIP_DIR"

# Installers must not call a virtualenv's own pip: it may ignore the wait
if grep -nE '/bin/pip3? install|python3?"? -m pip install' scripts/*.sh; then
    echo "use rfswift_pip <venv>/bin/python install" >&2; exit 1
fi
echo 'release age tests: ok'

#!/usr/bin/env bash
# Point Formula/fisk.rb at a fisk release.
#
#   scripts/bump.sh 5.0.26
#
# The release needs both the git tag v<version> on GitHub and the npm package
# @andersbakken/fisk@<version> published, since the formula builds fiskc from
# the tag and takes the daemon/monitor bundles from the npm package.
set -euo pipefail

version="${1:?usage: $0 <version>}"
version="${version#v}"
repo="https://github.com/Andersbakken/fisk.git"
tarball="https://registry.npmjs.org/@andersbakken/fisk/-/fisk-${version}.tgz"
formula="$(cd "$(dirname "$0")/.." && pwd)/Formula/fisk.rb"

# For an annotated tag the peeled ref (^{}) is the commit; for a lightweight
# tag there is only the tag ref itself.
refs="$(git ls-remote "$repo" "refs/tags/v${version}" "refs/tags/v${version}^{}")"
revision="$(printf '%s\n' "$refs" | awk '/\^\{\}$/ { print $1 }')"
if [ -z "$revision" ]; then
    revision="$(printf '%s\n' "$refs" | awk '{ print $1 }')"
fi
if [ -z "$revision" ]; then
    echo "No tag v${version} in ${repo}" >&2
    exit 1
fi

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
if ! curl -fsSL "$tarball" -o "$tmp"; then
    echo "Can't download ${tarball}; is ${version} published to npm?" >&2
    exit 1
fi
if command -v sha256sum >/dev/null; then
    sha256="$(sha256sum "$tmp" | awk '{ print $1 }')"
else
    sha256="$(shasum -a 256 "$tmp" | awk '{ print $1 }')"
fi

perl -pi -e "
    s{tag:(\s+)\"v[^\"]+\"}{tag:\${1}\"v${version}\"};
    s{revision: \"[0-9a-f]+\"}{revision: \"${revision}\"};
    s{/fisk-[0-9][^/\"]*\.tgz\"}{/fisk-${version}.tgz\"};
    s{sha256 \"[0-9a-f]+\"}{sha256 \"${sha256}\"};
" "$formula"

echo "Formula/fisk.rb -> v${version} (${revision}), npm sha256 ${sha256}"

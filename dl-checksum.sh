#!/usr/bin/env sh
set -e
MIRROR=https://github.com/gohugoio/hugo/releases/download
APP=hugo
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT

lookup()
{
    awk -v f="$1" '$2 == f || $2 == "*" f { print $1 }' "$2"
}

dl()
{
    local ver="$1"
    local lchecksums="$2"
    local os="$3"
    local arch="$4"
    local archive_type="$5"
    local platform="${os}-${arch}"
    local file="${APP}_${ver}_${platform}.${archive_type}"
    local url="$MIRROR/v$ver/$file"
    local hash
    hash=$(lookup "$file" "$lchecksums")
    if ! printf '%s\n' "$hash" | grep -Eqx '[0-9a-f]{64}'; then
        echo "ERROR: no valid sha256 for $file in checksums of $ver (got '$hash')" >&2
        exit 1
    fi
    printf "    # %s\n" "$url"
    printf "    %s: sha256:%s\n" "$platform" "$hash"
}

# for assets upstream stopped publishing: skip (noisily) when the release does
# not list the file at all, but still fail on a malformed hash
dl_if_published()
{
    if [ -z "$(lookup "${APP}_${1}_${3}-${4}.${5}" "$2")" ]; then
        echo "NOTE: ${APP}_${1}_${3}-${4}.${5} not published for $1, skipping" >&2
        return 0
    fi
    dl "$@"
}

dl_ver() {
    local ver="$1"
    local checksums="${APP}_${ver}_checksums.txt"
    local lchecksums="$DIR/$checksums"
    local rchecksums="$MIRROR/v$ver/$checksums"
    curl -fsSL --proto '=https' --tlsv1.2 -o "$lchecksums" "$rchecksums"
    printf "  # %s\n" "$rchecksums"
    printf "  '%s':\n" "$ver"

    dl "$ver" "$lchecksums" windows amd64 zip
    dl "$ver" "$lchecksums" freebsd amd64 tar.gz
    dl "$ver" "$lchecksums" openbsd amd64 tar.gz
    dl "$ver" "$lchecksums" netbsd amd64 tar.gz
    # darwin-universal is only shipped as a .pkg from 0.153.0 on
    dl_if_published "$ver" "$lchecksums" darwin universal tar.gz
    dl "$ver" "$lchecksums" linux amd64 tar.gz
    dl "$ver" "$lchecksums" linux arm tar.gz
    dl "$ver" "$lchecksums" linux arm64 tar.gz
}

for v in "${@:-0.171.0}"; do
    dl_ver "$v"
done

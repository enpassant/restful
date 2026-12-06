#!/usr/bin/env bash
set -euo pipefail

example_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
vendor_dir="$example_dir/vendor"
package_dir="$vendor_dir/roxum-postgres"
release_url='https://github.com/KouYuume/roxum/releases/download/v0.5.0/8dptkdB7enXEtkKEij2qD7oKQ4QfqRYRkKrpMnwg2i33.tar.zst'
sha256='429259d36d8d1e47d4782910f77d1e90a3e47effa248ec44004946eb621d62e7'

if [[ -f "$package_dir/main.roc" ]]; then
    exit 0
fi

mkdir -p "$vendor_dir"
staging="$(mktemp -d "$vendor_dir/.postgres.XXXXXX")"
trap 'rm -rf -- "$staging"' EXIT
curl -fsSL "$release_url" -o "$staging/package.tar.zst"
printf '%s  %s\n' "$sha256" "$staging/package.tar.zst" | sha256sum -c -
mkdir "$staging/package"
tar --zstd -xf "$staging/package.tar.zst" -C "$staging/package"
test -f "$staging/package/main.roc"
mv -T -- "$staging/package" "$package_dir"

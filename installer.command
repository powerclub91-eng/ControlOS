#!/usr/bin/env bash
# Optional install into a new directory. Never replace an existing installation.
set -eu
umask 077
unset CDPATH
root=$(cd -P -- "$(dirname -- "$0")" && pwd)
src=${1:-$root}
dest=${2:-"$HOME/ControlOS"}
mountpoint=''
stage=''
cleanup() {
    if [[ -n $mountpoint ]]; then
        hdiutil detach "$mountpoint" >/dev/null 2>&1 || :
        rmdir "$mountpoint" 2>/dev/null || :
    fi
    if [[ -n $stage && -d $stage ]]; then
        rm -rf -- "$stage"
    fi
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
if [[ -e $dest || -L $dest ]]; then
    echo "Destination already exists. Choose a new directory: $dest" >&2
    exit 1
fi
if [[ -f $src ]]; then
    command -v hdiutil >/dev/null || { echo "Mount this image first and pass its folder." >&2; exit 1; }
    mountpoint=$(mktemp -d)
    hdiutil attach -nobrowse -readonly -mountpoint "$mountpoint" "$src" >/dev/null
    src=$mountpoint
fi
[[ -d $src && ! -L $src/lib ]] || { echo "Expected a ControlOS 2.0 folder." >&2; exit 1; }
stage=$(mktemp -d "$(dirname -- "$dest")/.controlos-install.XXXXXXXX")
mkdir "$stage/lib"
# Only copy the distribution, never user profiles or arbitrary extra scripts.
while IFS= read -r file; do
    if [[ ! -f $src/$file || ! -s $src/$file || -L $src/$file ]]; then
        echo "Missing or invalid: $file" >&2
        exit 1
    fi
    cp "$src/$file" "$stage/$file"
done < "$root/package.files"
chmod 700 "$stage"/*.sh "$stage"/*.command "$stage/boot.check"
# Use our own preflight script to check the staged files without running them.
"$BASH" "$root/boot.check" "$stage"
mv -n "$stage" "$dest"
[[ ! -d $stage ]] || exit 1
stage=''
printf 'Installed. Run "%s/boot.command"\n' "$dest"

#!/bin/sh
# Makes the NuGet package in dist/ from the archives of a release of MuCraft:
# ./pack.sh ARCHIVE...
#
# Without archives, it has the libraries that are in runtimes/ already, as
# runtimes/linux-x64/native/libmucraft_native.so.
set -e
T=$(mktemp -d)
trap 'rm -r "$T"' EXIT
here=$(cd "$(dirname "$0")" && pwd)
all="linux-x64 linux-arm64 linux-musl-x64 linux-musl-arm64 win-x64 win-arm64 osx"
for a; do
    for r in $all; do
        case $a in
            *-"$r".zip) unzip -q "$a" -d "$T/$r" ;;
            *-"$r".tar.gz) mkdir "$T/$r" && tar -xzf "$a" -C "$T/$r" ;;
            *) continue ;;
        esac
        mkdir -p "$here/runtimes/$r/native"
        # In one folder with MuCraft.dll, mucraft.dll would be the same file.
        for f in libmucraft.so libmucraft.dylib mucraft.dll; do
            find "$T/$r" -name $f -exec cp {} "$here/runtimes/$r/native/${f%.*}_native.${f##*.}" \;
        done
    done
done
for r in $all; do
    [ -d "$here/runtimes/$r" ] || echo "without $r"
done
dotnet pack "$here/MuCraft" -c Release -o "$here/dist"

#!/bin/sh
# The smoke test: ./test.sh [FOLDER]
#
# Opens, draws, merges, signs and converts documents with the library that
# MUCRAFT_LIB names, or the one built in ../MuCraft; or, given a folder with
# the NuGet package, with that. This is done for each version of .NET, or for
# the one that FRAMEWORK names (net10.0). The key that it signs with is made
# here and gone afterwards.
set -e
cd "$(dirname "$0")"
case "$(uname -s)" in
    Darwin) name=libmucraft.dylib ;;
    MINGW* | MSYS*) name=mucraft.dll ;;
    *) name=libmucraft.so ;;
esac
T=$(mktemp -d)
trap 'rm -r "$T"' EXIT
# Programs of Windows do not know the folders of its shell.
export MSYS_NO_PATHCONV=1
command -v cygpath >/dev/null && T=$(cygpath -m "$T")
packages=$1
set -- Smoke -c Release ${FRAMEWORK:+-p:TargetFrameworks=$FRAMEWORK}
if [ -n "$packages" ]; then
    unset MUCRAFT_LIB
    # A cache of its own: the version stays the same while the package changes.
    version=$(sed -n 's/.*<Version>\(.*\)<.*/\1/p' MuCraft/MuCraft.csproj)
    set -- "$@" "-p:MuCraftPackage=$version" "-p:RestoreAdditionalProjectSources=$packages" "-p:RestorePackagesPath=$T/nuget"
    # What was downloaded before is taken from there; a new computer has none.
    known=${NUGET_PACKAGES:-$HOME/.nuget/packages}
    [ ! -d "$known" ] || set -- "$@" "-p:RestoreFallbackFolders=$known"
else
    export MUCRAFT_LIB="${MUCRAFT_LIB:-$PWD/../MuCraft/target/release/$name}"
    [ -f "$MUCRAFT_LIB" ] || { echo "no $MUCRAFT_LIB: cargo build --release -p mucraft-capi, in MuCraft"; exit 1; }
fi
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$T/key" -out "$T/crt" -days 2 -subj "/CN=MuCraft Smoke Test" 2>/dev/null
openssl pkcs12 -export -inkey "$T/key" -in "$T/crt" -out "$T/me.p12" -passout pass:secret
# Without the servers that dotnet leaves behind.
export MSBUILDDISABLENODEREUSE=1 UseSharedCompilation=false DOTNET_CLI_TELEMETRY_OPTOUT=1
dotnet build -v q -nologo "$@"
# As programs are given to others: with .NET and all libraries in one folder.
case "$packages$(uname -s)" in
    ?*MINGW* | ?*MSYS*)
        dotnet publish -v q -nologo "$@" -f net10.0 --use-current-runtime --self-contained -o "$T/app"
        "$T/app/Smoke.exe" "$T/me.p12" secret
        ;;
esac
# Each on its own version of .NET, or on the next one that is there.
for f in Smoke/bin/Release/${FRAMEWORK:-net*}/Smoke.dll; do
    dotnet "$f" "$T/me.p12" secret
done

#!/bin/bash
# Downloads the official 1CatRT 2.1.0 into a new folder and adds the patches.
# Usage: ./apply.sh NEW-FOLDER
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); folder=${1:?give the name of a new folder}
base=256a7a2551543575971487356e2a0712a6cbb35b # tag v2.1.0
[ ! -e "$folder" ] || { echo "$folder already exists, nothing changed"; exit 1; }
git -c advice.detachedHead=false clone --depth 1 --branch v2.1.0 https://github.com/1CatAI/1CatRT.git "$folder"
[ "$(git -C "$folder" rev-parse HEAD)" = "$base" ] || { echo "v2.1.0 is not the version these patches were made for"; exit 1; }
for patch in "$here"/patches/*.patch; do
  git -C "$folder" apply "$patch"; echo "added $(basename "$patch")"
done
echo "All patches added. Next: ./build.sh $folder"

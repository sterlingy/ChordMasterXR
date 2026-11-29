#!/bin/sh
# Gives a web export's files per-build names (index.pck -> index-b3.pck, ...)
# and points index.html at them, so browsers never mix a cached older game
# file into a new page. GitHub Pages lets browsers reuse files for 10 minutes
# (max-age=600), and the names were the same in every build.
#
#   sh tools/web/version_files.sh <publish dir> <build number>
#
# Run it on the copy being published (see docs/HANDOFF.md section 5), after
# copying build/web/* there. index.html keeps its name (it's the entry page);
# index.service.worker.js keeps its name (old builds registered it).
set -e
dir="$1"
tag="index-b$2"
[ -f "$dir/index.html" ] || { echo "no index.html in $dir"; exit 1; }
cd "$dir"
for f in index.*; do
	case "$f" in
		index.html|index.service.worker.js) ;;
		*) mv "$f" "$tag.${f#index.}" ;;
	esac
done
sed -i -E \
	-e "s/(^|[^-a-zA-Z0-9_])index\.(png|js|pck|wasm|icon\.png|apple-touch-icon\.png)/\1$tag.\2/g" \
	-e "s/\"executable\":\"index\"/\"executable\":\"$tag\"/" \
	index.html
echo "renamed to $tag.*"

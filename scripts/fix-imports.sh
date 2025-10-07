#!/bin/sh
set -e

# Find all .js files and rename them to .mjs
find dist -type f -name "*.js" | while read -r file; do
  mv "$file" "${file%.js}.mjs"
done

# Update import specifiers that still reference .js files
find dist -type f -name "*.mjs" -exec sed -i.bak \
  -e "s/\(from ['\"]\([^'\"]\+\)\)\.js\(['\"]\)/\1.mjs\3/g" \
  -e "s/^\(import ['\"]\([^'\"]\+\)\)\.js\(['\"]\)/\1.mjs\3/g" {} \;

# Fix any remaining .ts imports in .mjs files
find dist -type f -name "*.mjs" -exec sed -i.bak -E "s/\.ts(['\"])/.mjs\\1/g" {} \;
find dist -name "*.mjs.bak" -delete

echo "✅ Fixed file extensions and imports"

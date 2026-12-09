#!/usr/bin/env bash
# Re-point the DevHub shortcut (Finder alias) at the freshly built app.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/dist/真实地址生成器.app"
TARGET_DIR="${1:-$HOME/Personal/DevHub/开发工具}"
ALIAS="$TARGET_DIR/真实地址生成器.app"

if [ ! -d "$APP" ]; then
  echo "app not found: $APP (run scripts/build.sh first)" >&2
  exit 1
fi

mkdir -p "$TARGET_DIR"
rm -f "$ALIAS"

TMP_SWIFT="$(mktemp /tmp/rag-alias-XXXXXX.swift)"
trap 'rm -f "$TMP_SWIFT"' EXIT

cat > "$TMP_SWIFT" <<'SWIFT'
import Foundation

let args = CommandLine.arguments
guard args.count == 3 else { exit(2) }
let target = URL(fileURLWithPath: args[1])
let alias = URL(fileURLWithPath: args[2])
let data = try target.bookmarkData(
    options: [.suitableForBookmarkFile],
    includingResourceValuesForKeys: nil,
    relativeTo: nil
)
try URL.writeBookmarkData(data, to: alias)
SWIFT

swift "$TMP_SWIFT" "$APP" "$ALIAS"

echo "==> Alias created: $ALIAS"
echo "    -> $APP"

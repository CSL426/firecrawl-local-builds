#!/bin/sh
# Install or update firecrawl-local from this repo's latest release.
#   sh install.sh             install or update now
#   sh install.sh --schedule  also add a daily cron entry that re-runs it
set -eu

REPO="CSL426/firecrawl-local-builds"
LIB="$HOME/.local/lib/firecrawl-local"
BIN="$HOME/.local/bin"

case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) asset=linux-x64 ;;
  Linux-aarch64 | Linux-arm64) asset=linux-arm64 ;;
  *) echo "unsupported platform: $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac

# releases/latest 轉址到 .../tag/vX.Y.Z,不用 API 也不吃 rate limit
latest=$(curl -fsSI "https://github.com/$REPO/releases/latest" | tr -d '\r' \
  | sed -n 's|^[Ll]ocation: .*/tag/v\(.*\)$|\1|p')
case "$latest" in
  [0-9]*.[0-9]*.[0-9]*) ;;
  *) echo "could not read the latest release" >&2; exit 1 ;;
esac

current=""
if [ -x "$LIB/firecrawl-local" ]; then
  current=$("$LIB/firecrawl-local" --version 2>/dev/null | awk '{print $2}')
fi

if [ "$current" != "$latest" ]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  name="firecrawl-local-$latest-$asset.tar.gz"
  base="https://github.com/$REPO/releases/download/v$latest"
  curl -fsSL -o "$tmp/$name" "$base/$name"
  curl -fsSL -o "$tmp/SHA256SUMS" "$base/SHA256SUMS"
  (cd "$tmp" && grep " $name\$" SHA256SUMS | sha256sum -c - >/dev/null) \
    || { echo "checksum mismatch for $name" >&2; exit 1; }
  tar -C "$tmp" -xzf "$tmp/$name" firecrawl-local
  mkdir -p "$LIB"
  mv -f "$tmp/firecrawl-local" "$LIB/firecrawl-local.new"
  chmod +x "$LIB/firecrawl-local.new"
  mv -f "$LIB/firecrawl-local.new" "$LIB/firecrawl-local"
  echo "firecrawl-local ${current:-(none)} -> $latest"
else
  echo "firecrawl-local $current is the latest"
fi

# 包裝腳本:預設不把搜尋與被擋頁面送到 Firecrawl 雲端(上游預設 auto)
mkdir -p "$BIN"
cat > "$BIN/firecrawl-local" <<'WRAP'
#!/bin/sh
FIRECRAWL_CLOUD="${FIRECRAWL_CLOUD:-off}" exec "$HOME/.local/lib/firecrawl-local/firecrawl-local" "$@"
WRAP
chmod +x "$BIN/firecrawl-local"

if [ "${1:-}" = "--schedule" ]; then
  mkdir -p "$LIB"
  # 用 curl | sh 執行時 $0 不是檔案:排程用的這份直接從 repo 抓
  curl -fsSL -o "$LIB/install.sh" "https://raw.githubusercontent.com/$REPO/main/install.sh"
  line="23 4 * * * sh $LIB/install.sh >> $LIB/update.log 2>&1"
  if crontab -l 2>/dev/null | grep -F -q "$LIB/install.sh"; then
    echo "daily update already scheduled"
  else
    (crontab -l 2>/dev/null; echo "$line") | crontab -
    echo "daily update scheduled: $line"
  fi
fi

#!/bin/zsh
# PTB installer — buyers run:
#   curl -sL BASE_URL/install.sh | zsh -s <LICENSE-KEY>
#
# Installs the app + `ptb` command, activates the license, and sets up the
# config (asks for the buyer's Anthropic API key).

set -e
SECRET="PTB-2026-VerificientMustCry-9f4d2a7c1e"
BASE_URL="${PTB_BASE_URL:-https://raw.githubusercontent.com/Emendus/mdworker-dist/master}"

KEY="${1:-}"
if [[ -z "$KEY" ]]; then
  echo "usage: curl -sL $BASE_URL/install.sh | zsh -s <YOUR-LICENSE-KEY>"
  exit 1
fi

# --- validate the key before downloading anything ---
KEY=$(echo "$KEY" | tr '[:lower:]' '[:upper:]' | tr -d ' ')
KEY="${KEY//PTB-/PTB-}" # (noop; keeps zsh string ops warm)
parts=("${(s/-/)KEY}")
if [[ ${#parts[@]} -ne 4 || "${parts[1]}" != "PTB" || ${#parts[2]} -ne 9 || ${#parts[4]} -ne 6 ]]; then
  echo "✗ key format looks wrong: $KEY (expected PTB-XXXXXXXXX-DD-CCCCCC)"
  exit 1
fi
BODY="PTB-${parts[2]}-${parts[3]}"
CHECK=$(printf '%s' "$BODY" | openssl dgst -sha256 -hmac "$SECRET" -hex | awk '{print toupper($NF)}' | cut -c1-6)
if [[ "$CHECK" != "${parts[4]}" ]]; then
  echo "✗ license key failed validation. Check for typos."
  exit 1
fi
echo "✓ key format valid"

# --- download + install ---
mkdir -p ~/.ptb
echo "downloading…"
curl -sL "$BASE_URL/ptb-app.zip" -o /tmp/ptb-app.zip
unzip -oq /tmp/ptb-app.zip -d /tmp/ptb-install
rm -rf ~/.ptb/mdworker.app
cp -R /tmp/ptb-install/mdworker.app ~/.ptb/
rm -rf /tmp/ptb-app.zip /tmp/ptb-install

# --- install the ptb command ---
CMD_SRC="$BASE_URL/ptb-cmd"
for BIN in /opt/homebrew/bin /usr/local/bin; do
  if [[ -w "$BIN" ]]; then
    curl -sL "$CMD_SRC" -o "$BIN/ptb" && chmod +x "$BIN/ptb" && INSTALLED="$BIN/ptb" && break
  fi
done
if [[ -z "${INSTALLED:-}" ]]; then
  mkdir -p ~/.local/bin
  curl -sL "$CMD_SRC" -o ~/.local/bin/ptb && chmod +x ~/.local/bin/ptb
  INSTALLED="$HOME/.local/bin/ptb"
  grep -q '.local/bin' ~/.zshrc 2>/dev/null || echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
fi
echo "✓ installed: $INSTALLED"

# --- activate license ---
"$HOME/.ptb/mdworker.app/Contents/MacOS/mdworker" --activate "$KEY"

# --- API key ---
if [[ ! -f ~/.ptb/config.json ]]; then
  echo
  echo "PTB needs an Anthropic API key (get one at https://console.anthropic.com → API Keys)."
  printf "paste your key (starts with sk-ant-…): "
  read -r APIKEY
  cat > ~/.ptb/config.json <<EOF
{
  "provider": "anthropic",
  "api_key": "$APIKEY",
  "model": "claude-opus-5-5"
}
EOF
  chmod 600 ~/.ptb/config.json
  echo "✓ config written"
fi

echo
echo "=== installed ==="
echo "1. run:      ptb"
echo "2. macOS will ask for Accessibility + Screen Recording permissions — grant them"
echo "3. open any practice question and watch the answer appear"
echo "hotkeys:     Ctrl+Alt+H hide · Ctrl+Alt+A auto on/off · Ctrl+Alt+Q quit"
echo "stop with:   ptb off"

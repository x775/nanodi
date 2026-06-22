#!/usr/bin/env bash
#
# Ensures Sources/nanodi/Secrets.swift exists and is filled in.
# - If it already has real credentials, this is a silent no-op.
# - If run interactively, prompts for the Last.fm API key + shared secret.
# - If run non-interactively (e.g. CI) without valid secrets, fails with guidance
#   so a release build never silently ships placeholder credentials.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SECRETS="$ROOT/Sources/nanodi/Secrets.swift"
EXAMPLE="$ROOT/Sources/nanodi/Secrets.swift.example"

PLACEHOLDER_KEY="YOUR_API_KEY"
PLACEHOLDER_SECRET="YOUR_SHARED_SECRET"

# Extract the string literal assigned to a property in a Secrets file.
read_value() { grep -oE "$1 = \"[^\"]*\"" "$2" 2>/dev/null | sed -E 's/.*"(.*)"/\1/' || true; }

key=""; secret=""
if [ -f "$SECRETS" ]; then
    key="$(read_value lastFMAPIKey "$SECRETS")"
    secret="$(read_value lastFMSecret "$SECRETS")"
fi

# Already fully configured? Nothing to do.
if [ -n "$key" ] && [ "$key" != "$PLACEHOLDER_KEY" ] \
   && [ -n "$secret" ] && [ "$secret" != "$PLACEHOLDER_SECRET" ]; then
    exit 0
fi

if [ ! -t 0 ]; then
    echo "error: $SECRETS is missing or incomplete." >&2
    echo "       Copy Sources/nanodi/Secrets.swift.example to Secrets.swift and fill it in," >&2
    echo "       or run 'make setup' in an interactive terminal." >&2
    exit 1
fi

echo "── nanodi: Last.fm API setup ──"
echo "Register an app at https://www.last.fm/api/account/create to get these."
echo

# Offer any existing real values as defaults...
def_key="$key";       [ "$def_key" = "$PLACEHOLDER_KEY" ] && def_key=""
def_secret="$secret"; [ "$def_secret" = "$PLACEHOLDER_SECRET" ] && def_secret=""

ask() {
    local __var="$1" __msg="$2" __def="$3" __in
    if [ -n "$__def" ]; then
        read -r -p "$__msg [$__def]: " __in; __in="${__in:-$__def}"
    else
        read -r -p "$__msg: " __in
    fi
    printf -v "$__var" '%s' "$__in"
}

ask api_key    "API key"       "$def_key"
ask api_secret "Shared secret" "$def_secret"

if [ -z "$api_key" ] || [ -z "$api_secret" ]; then
    echo "warning: empty value entered — writing placeholders. Scrobbling stays disabled" >&2
    echo "         until you fill them in (run 'make setup' again)." >&2
    api_key="${api_key:-$PLACEHOLDER_KEY}"
    api_secret="${api_secret:-$PLACEHOLDER_SECRET}"
fi

# Generate Secrets.swift from the template so the struct lives in one place.
# Last.fm keys/secrets are hex, so '|' is a safe sed delimiter here.
sed -e "s|$PLACEHOLDER_KEY|$api_key|" \
    -e "s|$PLACEHOLDER_SECRET|$api_secret|" \
    "$EXAMPLE" > "$SECRETS"

echo "Wrote ${SECRETS#"$ROOT"/} ✓"

#!/usr/bin/env bash
set -euo pipefail
export CODEX_SKIN_PLATFORM_TEST=1

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
bash -n "$REPO_ROOT/install.sh"
bash -n "$REPO_ROOT/macos/codex-skin"

for required in \
  'EXPECTED_BUNDLE_ID="com.openai.codex"' \
  'EXPECTED_TEAM_ID="2DC432GLL2"' \
  'ELECTRON_RUN_AS_NODE=1' \
  '--remote-debugging-address=127.0.0.1' \
  '/usr/bin/codesign --verify --deep --strict' \
  '/Applications/ChatGPT.app' \
  'lsof -nP -a -iTCP:' \
  '-d txt -Fn' \
  'session_may_be_applied' \
  'acquire_lifecycle_lock'; do
  grep -F -- "$required" "$REPO_ROOT/macos/codex-skin" >/dev/null
done

TEST_BASE="${CODEX_SKIN_SCRATCH_ROOT:-${TMPDIR:-/tmp}}"
TEST_PORT="$((49152 + ($$ % 10000)))"
mkdir -p "$TEST_BASE"
TEST_ROOT="$(mktemp -d "$TEST_BASE/codex-skin-platform.XXXXXX")"
mkdir -p "$TEST_ROOT/tmp"
export TMPDIR="$TEST_ROOT/tmp"
STATE_ROOT="$TEST_ROOT/CodexQQSkin"
ENGINE_ROOT="$TEST_ROOT/codex-qq-skin"
SOURCE_ROOT="$TEST_ROOT/source"
trap 'rm -rf "$TEST_ROOT"' EXIT

fixture_files=(
  install.sh
  macos/codex-skin
  core/cdp-client.mjs
  core/cli.mjs
  core/discovery.mjs
  core/errors.mjs
  core/index.mjs
  core/injection.mjs
  core/security.mjs
  core/session.mjs
  core/surface.mjs
  core/theme-loader.mjs
  core/websocket.mjs
  themes/qq-2006/theme.json
  themes/qq-2006/skin.css
  themes/qq-2006/renderer.js
  themes/qq-2006/assets/codex-blue.png
  themes/qq-2006/assets/developer-avatar.png
)
for relative in "${fixture_files[@]}"; do
  mkdir -p "$(dirname "$SOURCE_ROOT/$relative")"
  printf '%s\n' 'fixture' > "$SOURCE_ROOT/$relative"
done
printf '%s\n' '#!/usr/bin/env bash' 'printf '\''{"ok":true,"fixture_launcher":true}\n'\''' > "$SOURCE_ROOT/install.sh"
printf '%s\n' 'console.log(JSON.stringify({ok:true}));' > "$SOURCE_ROOT/core/cli.mjs"
printf '%s\n' '{"id":"qq-2006"}' > "$SOURCE_ROOT/themes/qq-2006/theme.json"

dry_output="$(bash "$REPO_ROOT/install.sh" install --dry-run --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT")"
[[ "$dry_output" == *'"ok":true'* && "$dry_output" == *'"dry_run":true'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]

if command -v shasum >/dev/null 2>&1; then
  lock_key="$(printf '%s\n%s\n' "$STATE_ROOT" "$ENGINE_ROOT" | shasum -a 256 | awk '{print tolower($1)}')"
else
  lock_key="$(printf '%s\n%s\n' "$STATE_ROOT" "$ENGINE_ROOT" | sha256sum | awk '{print tolower($1)}')"
fi
lock_dir="$TMPDIR/codex-qq-skin-$(id -u)-locks/$lock_key.lock"
mkdir -p "$lock_dir"
printf '%s\n' '424242' > "$lock_dir/owner"
stale_lock_output="$(bash "$REPO_ROOT/install.sh" install --dry-run --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT")"
[[ "$stale_lock_output" == *'"ok":true'* && "$stale_lock_output" == *'"dry_run":true'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]

mkdir -p "$lock_dir"
printf '%s\n' "$$" > "$lock_dir/owner"
set +e
live_lock_output="$(bash "$REPO_ROOT/install.sh" install --dry-run --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" 2>&1)"
live_lock_status=$?
set -e
(( live_lock_status != 0 ))
[[ "$live_lock_output" == *'"concurrent_lifecycle"'* ]]
rm -f "$lock_dir/owner"
rmdir "$lock_dir"

install_output="$(bash "$REPO_ROOT/install.sh" install --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT")"
[[ "$install_output" == *'"ok":true'* && "$install_output" == *'"launched":false'* ]]
release="$(sed -n '1p' "$STATE_ROOT/active-release")"
[[ -d "$release" ]]
[[ -x "$STATE_ROOT/bin/codex-skin" ]]

launcher_output="$(bash "$STATE_ROOT/bin/codex-skin" verify)"
[[ "$launcher_output" == *'"fixture_launcher":true'* ]]

repeat_output="$(bash "$REPO_ROOT/install.sh" install --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT")"
[[ "$repeat_output" == *"\"release_path\":\"$release\""* ]]

printf '\nplatform-tamper\n' >> "$release/core/errors.mjs"
set +e
tamper_output="$(bash "$REPO_ROOT/install.sh" verify --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" 2>&1)"
tamper_status=$?
set -e
(( tamper_status != 0 ))
[[ "$tamper_output" == *'"ok":false'* && "$tamper_output" == *'Hash mismatch'* ]]

repair_output="$(bash "$REPO_ROOT/install.sh" install --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT")"
[[ "$repair_output" == *'"ok":true'* ]]

printf '\ncorrupt-before-uninstall\n' >> "$release/core/errors.mjs"
uninstall_output="$(bash "$REPO_ROOT/install.sh" uninstall --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT")"
[[ "$uninstall_output" == *'"ok":true'* ]]
[[ "$uninstall_output" == *'"skipped_corrupt_core":true'* ]]
[[ ! -e "$ENGINE_ROOT" && -f "$STATE_ROOT/install-state.json" ]]
[[ ! -e "$STATE_ROOT/bin/codex-skin" ]]

purge_output="$(bash "$REPO_ROOT/install.sh" purge --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --yes --confirm PURGE-CODEX-QQ-SKIN)"
[[ "$purge_output" == *'"ok":true'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]

printf '{"ok":true,"platform":"macos-fixture"}\n'

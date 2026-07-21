#!/usr/bin/env bash
set -euo pipefail
trap 'status=$?; if [[ $- == *e* ]]; then printf "macOS fixture failed at line %s: %s (exit %s)\n" "$LINENO" "$BASH_COMMAND" "$status" >&2; exit "$status"; fi' ERR
export CODEX_SKIN_PLATFORM_TEST=1

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
bash -n "$REPO_ROOT/install.sh"
bash -n "$REPO_ROOT/macos/codex-skin"

macos_installer="$(<"$REPO_ROOT/macos/codex-skin")"
for required in \
  'EXPECTED_BUNDLE_ID="com.openai.codex"' \
  'EXPECTED_TEAM_ID="2DC432GLL2"' \
  'CERTIFIED_APP_VERSIONS=("26.715.4045")' \
  'version_certified' \
  'fixture_restricted' \
  'app_ambiguous' \
  'if [[ ! -e "$saved" && ! -L "$saved" ]]' \
  '--trusted-file-root' \
  '$candidate/Contents/Resources/app.asar' \
  'CDP_PROBE_STATE="absent"' \
  'cdp_state' \
  'cdp_probe_untrusted' \
  'purge_active' \
  'curl exit $curl_status' \
  'ELECTRON_RUN_AS_NODE=1' \
  '--remote-debugging-address=127.0.0.1' \
  '/usr/bin/codesign --verify --deep --strict' \
  '/usr/sbin/spctl --assess --type execute --verbose=4' \
  '/usr/bin/plutil -lint' \
  '/Applications/ChatGPT.app' \
  'lsof -nP -a -iTCP:' \
  '-d txt -Fn' \
  'session_may_be_applied' \
  'acquire_lifecycle_lock'; do
  [[ "$macos_installer" == *"$required"* ]]
done

TEST_BASE="${TMPDIR:-/tmp}"
case "$TEST_BASE/" in
  '/tmp/'*|'/private/tmp/'*|'/var/folders/'*'/T/'*) ;;
  *) TEST_BASE='/tmp' ;;
esac
TEST_PORT="$((49152 + ($$ % 10000)))"
# A Windows host can black-hole an unused loopback port and make curl time out
# instead of returning connection-refused. Keep the fixture deterministic: tests
# that exercise malformed, remote, or timed-out CDP probes override this value.
export CODEX_SKIN_TEST_CDP_CURL_STATUS=7
mkdir -p "$TEST_BASE"
TEST_ROOT="$(mktemp -d "$TEST_BASE/codex-skin-platform.XXXXXX")"
mkdir -p "$TEST_ROOT/tmp"
export TMPDIR="$TEST_ROOT/tmp"
PLATFORM_SCRATCH_ROOT="$TMPDIR/fixture"
mkdir -p "$PLATFORM_SCRATCH_ROOT"
export CODEX_SKIN_TEST_SCRATCH_ROOT="$PLATFORM_SCRATCH_ROOT"
STATE_ROOT="$PLATFORM_SCRATCH_ROOT/CodexQQSkin"
ENGINE_ROOT="$PLATFORM_SCRATCH_ROOT/codex-qq-skin"
SOURCE_ROOT="$PLATFORM_SCRATCH_ROOT/source"
APP_BUNDLE="$PLATFORM_SCRATCH_ROOT/Codex.app"
export CODEX_SKIN_TEST_BUNDLE_ID='com.openai.codex'
export CODEX_SKIN_TEST_SIGNATURE_IDENTIFIER='com.openai.codex'
export CODEX_SKIN_TEST_TEAM_ID='2DC432GLL2'
export CODEX_SKIN_TEST_APP_VERSION='26.715.4045'
export CODEX_SKIN_TEST_BUILD_VERSION='4045'
export CODEX_SKIN_TEST_EXECUTABLE='Codex'
trap 'rm -rf "$TEST_ROOT"' EXIT

fixture_files=(
  install.sh
  macos/codex-skin
  core/cdp-client.mjs
  core/cli.mjs
  core/discovery.mjs
  core/document-policy.mjs
  core/errors.mjs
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
excluded_fixture_files=(
  README.md
  package.json
  docs/guide.md
  docs/screenshots/preview.png
  tests/not-runtime.mjs
  src/preview.tsx
)
mkdir -p "$SOURCE_ROOT/macos" "$SOURCE_ROOT/core" "$SOURCE_ROOT/themes/qq-2006/assets" "$SOURCE_ROOT/docs/screenshots" "$SOURCE_ROOT/tests" "$SOURCE_ROOT/src"
for relative in "${fixture_files[@]}"; do
  printf '%s\n' 'fixture' > "$SOURCE_ROOT/$relative"
done
for relative in "${excluded_fixture_files[@]}"; do
  printf '%s\n' 'must not ship' > "$SOURCE_ROOT/$relative"
done
printf '%s\n' \
  '#!/usr/bin/env bash' \
  'forwarded=false' \
  'for argument in "$@"; do [[ "$argument" == "--app-bundle" ]] && forwarded=true; done' \
  'printf '\''{"ok":true,"fixture_launcher":true,"app_bundle_forwarded":%s}\n'\'' "$forwarded"' > "$SOURCE_ROOT/install.sh"
printf '%s\n' 'console.log(JSON.stringify({ok:true}));' > "$SOURCE_ROOT/core/cli.mjs"
printf '%s\n' '{"id":"qq-2006"}' > "$SOURCE_ROOT/themes/qq-2006/theme.json"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
printf '%s\n' 'fixture plist; values are supplied by CODEX_SKIN_TEST_* only in platform-test mode' > "$APP_BUNDLE/Contents/Info.plist"
printf '%s\n' '#!/usr/bin/env bash' 'exit 0' > "$APP_BUNDLE/Contents/MacOS/Codex"
printf '%s\n' 'fixture app.asar' > "$APP_BUNDLE/Contents/Resources/app.asar"
chmod 700 "$APP_BUNDLE/Contents/MacOS/Codex"

dry_output="$(CODEX_SKIN_TEST_APP_VERSION='99.0.0' CODEX_SKIN_TEST_BUILD_VERSION='build-unknown' bash "$REPO_ROOT/install.sh" install --dry-run --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$dry_output" == *'"ok":true'* && "$dry_output" == *'"dry_run":true'* && "$dry_output" == *'"file_count":18'* && "$dry_output" == *'"app_version":"99.0.0"'* && "$dry_output" == *'"build_version":"build-unknown"'* && "$dry_output" == *'"version_certified":false'* && "$dry_output" == *'/Contents/Resources/app.asar"'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]

set +e
unknown_doctor_output="$(CODEX_SKIN_TEST_APP_VERSION='99.0.0' CODEX_SKIN_TEST_BUILD_VERSION='build-unknown' bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
unknown_doctor_status=$?
set -e
(( unknown_doctor_status == 0 ))
[[ "$unknown_doctor_output" == *'"ok":true'* && "$unknown_doctor_output" == *'"name":"codex_version","ok":false,"optional":true,"version_certified":false'* ]]
[[ "$unknown_doctor_output" == *'not in the tested list'* && "$unknown_doctor_output" == *'unique Codex DOM fingerprint'* ]]
[[ "$unknown_doctor_output" == *'"trusted_file_root":'*'/Contents/Resources/app.asar"'* ]]
[[ "$dry_output" == *'not in the tested list'* && "$dry_output" == *'unique Codex DOM fingerprint'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]

rm -f "$APP_BUNDLE/Contents/Resources/app.asar"
no_asar_doctor_output="$(bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$no_asar_doctor_output" == *'"ok":true'* && "$no_asar_doctor_output" == *'"trusted_file_root":""'* ]]
printf '%s\n' 'fixture app.asar' > "$APP_BUNDLE/Contents/Resources/app.asar"

assert_doctor_rejected() {
  local label="$1" expected="$2" output status
  shift 2
  set +e
  output="$(env "$@" bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
  status=$?
  set -e
  if (( status == 0 )) || [[ "$output" != *'"ok":false'* || "$output" != *"$expected"* ]]; then
    printf 'fixture rejection failed (%s): %s\n' "$label" "$output" >&2
    return 1
  fi
}

assert_doctor_rejected 'bundle identifier' 'app_identity_mismatch' 'CODEX_SKIN_TEST_BUNDLE_ID=com.example.fake'
assert_doctor_rejected 'signature identifier' 'app_identity_mismatch' 'CODEX_SKIN_TEST_SIGNATURE_IDENTIFIER=com.example.fake'
assert_doctor_rejected 'Team ID' 'app_identity_mismatch' 'CODEX_SKIN_TEST_TEAM_ID=FAKETEAM01'
assert_doctor_rejected 'strict code signature' 'signature_failed' 'CODEX_SKIN_TEST_CODESIGN_STATUS=fail'
assert_doctor_rejected 'Gatekeeper' 'gatekeeper_failed' 'CODEX_SKIN_TEST_GATEKEEPER_STATUS=fail' 'CODEX_SKIN_TEST_GATEKEEPER_DETAIL=fixture policy rejection'
assert_doctor_rejected 'version metadata' 'app_metadata_invalid' 'CODEX_SKIN_TEST_APP_VERSION='
assert_doctor_rejected 'executable containment' 'Unsafe or missing CFBundleExecutable' 'CODEX_SKIN_TEST_EXECUTABLE=../Codex'

set +e
outside_fixture_output="$(CODEX_SKIN_TEST_SCRATCH_ROOT="$PLATFORM_SCRATCH_ROOT/inner" bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
outside_fixture_status=$?
set -e
(( outside_fixture_status != 0 ))
[[ "$outside_fixture_output" == *'"code":"fixture_restricted"'* ]]

set +e
fixture_start_output="$(bash "$REPO_ROOT/install.sh" start --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
fixture_start_status=$?
set -e
(( fixture_start_status != 0 ))
[[ "$fixture_start_output" == *'"code":"fixture_restricted"'* && "$fixture_start_output" == *'start only with --dry-run'* ]]

set +e
install_launch_output="$(bash "$REPO_ROOT/install.sh" install --launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
install_launch_status=$?
set -e
(( install_launch_status != 0 ))
[[ "$install_launch_output" == *'"code":"usage"'* && "$install_launch_output" == *'install never launches Codex'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]

if command -v shasum >/dev/null 2>&1; then
  canonical_state_root="$(printf '%s' "$dry_output" | sed -n 's/.*"state_root":"\([^"]*\)".*/\1/p')"
  canonical_engine_root="$(printf '%s' "$dry_output" | sed -n 's/.*"engine_root":"\([^"]*\)".*/\1/p')"
  lock_key="$(printf '%s\n%s\n' "$canonical_state_root" "$canonical_engine_root" | shasum -a 256 | awk '{print tolower($1)}')"
else
  canonical_state_root="$(printf '%s' "$dry_output" | sed -n 's/.*"state_root":"\([^"]*\)".*/\1/p')"
  canonical_engine_root="$(printf '%s' "$dry_output" | sed -n 's/.*"engine_root":"\([^"]*\)".*/\1/p')"
  lock_key="$(printf '%s\n%s\n' "$canonical_state_root" "$canonical_engine_root" | sha256sum | awk '{print tolower($1)}')"
fi
[[ -n "$canonical_state_root" && -n "$canonical_engine_root" ]]
lock_dir="$TMPDIR/codex-qq-skin-$(id -u)-locks/$lock_key.lock"
mkdir -p "$lock_dir"
printf '%s\n' '424242' > "$lock_dir/owner"
stale_lock_output="$(bash "$REPO_ROOT/install.sh" purge --dry-run --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$stale_lock_output" == *'"ok":true'* && "$stale_lock_output" == *'"command":"purge"'* && "$stale_lock_output" == *'"dry_run":true'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]

mkdir -p "$lock_dir"
printf '%s\n' "$$" > "$lock_dir/owner"
set +e
live_lock_output="$(bash "$REPO_ROOT/install.sh" purge --dry-run --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
live_lock_status=$?
set -e
(( live_lock_status != 0 ))
[[ "$live_lock_output" == *'"concurrent_lifecycle"'* ]]
rm -f "$lock_dir/owner"
rmdir "$lock_dir"

set +e
install_output="$(CODEX_SKIN_TEST_APP_VERSION='99.0.0' CODEX_SKIN_TEST_BUILD_VERSION='build-unknown' bash "$REPO_ROOT/install.sh" install --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
install_status=$?
set -e
if (( install_status != 0 )); then printf '%s\n' "$install_output" >&2; exit "$install_status"; fi
[[ "$install_output" == *'"ok":true'* && "$install_output" == *'"launched":false'* && "$install_output" == *'"file_count":18'* && "$install_output" == *'"build_version":"build-unknown"'* && "$install_output" == *'"version_certified":false'* ]]
release="$(sed -n '1p' "$STATE_ROOT/active-release")"
[[ -d "$release" ]]
[[ "$(wc -l < "$release/deployment-manifest.tsv" | tr -d '[:space:]')" == "18" ]]
[[ "$(find "$release" -type f -print | wc -l | tr -d '[:space:]')" == "19" ]]
for relative in "${fixture_files[@]}"; do
  [[ -f "$release/$relative" ]]
done
for relative in "${excluded_fixture_files[@]}"; do
  [[ ! -e "$release/$relative" ]]
done
[[ ! -e "$release/core/index.mjs" ]]
[[ -x "$STATE_ROOT/bin/codex-skin" ]]
[[ -f "$STATE_ROOT/app-receipt.json" ]]
grep -F '"app_version":"99.0.0"' "$STATE_ROOT/app-receipt.json" >/dev/null
grep -F '"build_version":"build-unknown"' "$STATE_ROOT/app-receipt.json" >/dev/null
grep -F '"version_certified":false' "$STATE_ROOT/app-receipt.json" >/dev/null

assert_start_probe_rejected() {
  local label="$1" expected="$2" output status
  shift 2
  set +e
  output="$(env CODEX_SKIN_TEST_START_PROBE_ONLY=1 "$@" bash "$REPO_ROOT/install.sh" start --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
  status=$?
  set -e
  if (( status == 0 )) || [[ "$output" != *'"ok":false'* || "$output" != *"$expected"* ]]; then
    printf 'start probe rejection failed (%s): %s\n' "$label" "$output" >&2
    return 1
  fi
  [[ "$output" != *'"code":"fixture_launch_attempted"'* ]]
}

assert_start_probe_rejected 'timed-out CDP probe' '"code":"cdp_probe_untrusted"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=28'
assert_start_probe_rejected 'non-JSON CDP response' 'malformed JSON' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE=not-json'
assert_start_probe_rejected 'missing CDP websocket metadata' 'without a valid loopback webSocketDebuggerUrl' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE={}'
assert_start_probe_rejected 'remote CDP websocket' 'untrusted webSocketDebuggerUrl' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE={"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/fixture"}'

set +e
absent_start_output="$(CODEX_SKIN_TEST_START_PROBE_ONLY=1 CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" start --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
absent_start_status=$?
set -e
(( absent_start_status != 0 ))
[[ "$absent_start_output" == *'"code":"fixture_launch_attempted"'* && "$absent_start_output" == *'no app was opened'* ]]
grep -F '"enabled":false' "$STATE_ROOT/install-state.json" >/dev/null

install_state_content="$(<"$STATE_ROOT/install-state.json")"
install_state_content="${install_state_content/\"enabled\":false/\"enabled\":true}"
printf '%s\n' "$install_state_content" > "$STATE_ROOT/install-state.json"
set +e
malformed_restore_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE='{}' bash "$REPO_ROOT/install.sh" restore --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
malformed_restore_status=$?
set -e
(( malformed_restore_status != 0 ))
[[ "$malformed_restore_output" == *'"code":"cdp_probe_untrusted"'* && "$malformed_restore_output" == *'without a valid loopback webSocketDebuggerUrl'* ]]
grep -F '"enabled":true' "$STATE_ROOT/install-state.json" >/dev/null
[[ -d "$ENGINE_ROOT" ]]

set +e
remote_uninstall_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE='{"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/fixture"}' bash "$REPO_ROOT/install.sh" uninstall --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
remote_uninstall_status=$?
set -e
(( remote_uninstall_status != 0 ))
[[ "$remote_uninstall_output" == *'"code":"cdp_probe_untrusted"'* && "$remote_uninstall_output" == *'untrusted webSocketDebuggerUrl'* ]]
grep -F '"enabled":true' "$STATE_ROOT/install-state.json" >/dev/null
[[ -d "$ENGINE_ROOT" ]]

set +e
timeout_restore_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=28 bash "$REPO_ROOT/install.sh" restore --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
timeout_restore_status=$?
set -e
(( timeout_restore_status != 0 ))
[[ "$timeout_restore_output" == *'"code":"cdp_probe_untrusted"'* && "$timeout_restore_output" == *'curl exit 28'* ]]
grep -F '"enabled":true' "$STATE_ROOT/install-state.json" >/dev/null
[[ -d "$ENGINE_ROOT" ]]

absent_restore_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" restore --dry-run --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$absent_restore_output" == *'"ok":true'* && "$absent_restore_output" == *'"command":"restore"'* && "$absent_restore_output" == *'"would_remove":false'* ]]
grep -F '"enabled":true' "$STATE_ROOT/install-state.json" >/dev/null
[[ -d "$ENGINE_ROOT" ]]

assert_purge_rejected() {
  local label="$1" expected="$2" output status
  shift 2
  set +e
  output="$(env "$@" bash "$REPO_ROOT/install.sh" purge --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" --yes --confirm PURGE-CODEX-QQ-SKIN 2>&1)"
  status=$?
  set -e
  if (( status == 0 )) || [[ "$output" != *'"ok":false'* || "$output" != *"$expected"* ]]; then
    printf 'purge rejection failed (%s): %s\n' "$label" "$output" >&2
    return 1
  fi
  [[ -d "$STATE_ROOT" && -d "$ENGINE_ROOT" ]]
}

assert_purge_rejected 'enabled state despite double confirmation' '"code":"purge_active"'
install_state_content="$(<"$STATE_ROOT/install-state.json")"
install_state_content="${install_state_content/\"enabled\":true/\"enabled\":false}"
printf '%s\n' "$install_state_content" > "$STATE_ROOT/install-state.json"
printf '{"state":"applied","port":%s,"injection":{"scriptIdentifier":"fixture"}}\n' "$TEST_PORT" > "$STATE_ROOT/session-status.json"
assert_purge_rejected 'possibly applied session despite double confirmation' '"code":"purge_active"'
printf '{"state":"removed","port":%s,"injection":null}\n' "$TEST_PORT" > "$STATE_ROOT/session-status.json"
assert_purge_rejected 'trusted CDP still present' '"code":"purge_cdp_active"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' "CODEX_SKIN_TEST_CDP_RESPONSE={\"webSocketDebuggerUrl\":\"ws://127.0.0.1:$TEST_PORT/devtools/browser/fixture\"}"
assert_purge_rejected 'malformed CDP metadata' '"code":"cdp_probe_untrusted"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE={}'
assert_purge_rejected 'remote CDP metadata' '"code":"cdp_probe_untrusted"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE={"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/fixture"}'
assert_purge_rejected 'timed-out CDP probe' '"code":"cdp_probe_untrusted"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=28'

absent_status_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$absent_status_output" == *'"cdp_ready":false,"cdp_state":"absent"'* ]]
untrusted_status_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE='{}' bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$untrusted_status_output" == *'"cdp_ready":false,"cdp_state":"untrusted"'* && "$untrusted_status_output" == *'without a valid loopback webSocketDebuggerUrl'* ]]
untrusted_doctor_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=28 bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$untrusted_doctor_output" == *'"name":"cdp_endpoint","state":"untrusted","ok":false'* && "$untrusted_doctor_output" == *'curl exit 28'* && "$untrusted_doctor_output" != *'not running'* ]]

launcher_output="$(bash "$STATE_ROOT/bin/codex-skin" verify)"
[[ "$launcher_output" == *'"fixture_launcher":true'* && "$launcher_output" == *'"app_bundle_forwarded":true'* ]]
printf '%s\n' "$PLATFORM_SCRATCH_ROOT/RemovedCodex.app" > "$STATE_ROOT/app-bundle"
missing_hint_launcher_output="$(bash "$STATE_ROOT/bin/codex-skin" verify)"
[[ "$missing_hint_launcher_output" == *'"fixture_launcher":true'* && "$missing_hint_launcher_output" == *'"app_bundle_forwarded":false'* ]]
printf '%s\n' "$APP_BUNDLE" > "$STATE_ROOT/app-bundle"

unknown_start_output="$(CODEX_SKIN_TEST_APP_VERSION='99.0.0' CODEX_SKIN_TEST_BUILD_VERSION='build-unknown' bash "$REPO_ROOT/install.sh" start --dry-run --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$unknown_start_output" == *'"ok":true'* && "$unknown_start_output" == *'"command":"start"'* && "$unknown_start_output" == *'"dry_run":true'* && "$unknown_start_output" == *'"version_certified":false'* && "$unknown_start_output" == *'/Contents/Resources/app.asar"'* ]]

printf '\nplatform-tamper\n' >> "$release/core/errors.mjs"
set +e
tamper_output="$(bash "$REPO_ROOT/install.sh" verify --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
tamper_status=$?
set -e
(( tamper_status != 0 ))
[[ "$tamper_output" == *'"ok":false'* && "$tamper_output" == *'Hash mismatch'* ]]

repair_output="$(bash "$REPO_ROOT/install.sh" install --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$repair_output" == *'"ok":true'* && "$repair_output" == *"\"release_path\":\"$release\""* && "$repair_output" == *'"version_certified":true'* ]]
grep -F '"app_version":"26.715.4045"' "$STATE_ROOT/app-receipt.json" >/dev/null
grep -F '"version_certified":true' "$STATE_ROOT/app-receipt.json" >/dev/null

printf '\ncorrupt-before-uninstall\n' >> "$release/core/errors.mjs"
uninstall_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" uninstall --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$uninstall_output" == *'"ok":true'* ]]
[[ "$uninstall_output" == *'"skipped_corrupt_core":true'* ]]
[[ ! -e "$ENGINE_ROOT" && -f "$STATE_ROOT/install-state.json" ]]
[[ ! -e "$STATE_ROOT/bin/codex-skin" ]]

purge_output="$(bash "$REPO_ROOT/install.sh" purge --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" --yes --confirm PURGE-CODEX-QQ-SKIN)"
[[ "$purge_output" == *'"ok":true'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]

printf '{"ok":true,"platform":"macos-fixture"}\n'

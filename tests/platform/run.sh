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
  'CERTIFIED_APP_VERSIONS=()' \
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
  'lsof -nP -iTCP -sTCP:LISTEN' \
  '-d txt -Fn' \
  'classify_session_state' \
  'Fixture source tree must not contain symbolic links' \
  'Managed release is missing or redirected' \
  'invalid_release_pointer' \
  'injection_present' \
  'acquire_lifecycle_lock'; do
  [[ "$macos_installer" == *"$required"* ]]
done
[[ "$macos_installer" != *'CODEX_SKIN_SCRATCH_ROOT'* ]]

host_kernel="$(uname -s)"
if [[ "$host_kernel" == 'Darwin' ]]; then
  export CODEX_SKIN_TEST_STAT_STYLE=bsd
  TEST_BASE="${TMPDIR:-/tmp}"
  case "$TEST_BASE/" in
    '/tmp/'*|'/private/tmp/'*|'/var/folders/'*'/T/'*|'/private/var/folders/'*'/T/'*) ;;
    *) TEST_BASE='/tmp' ;;
  esac
elif [[ "$host_kernel" == MINGW* || "$host_kernel" == MSYS* || "$host_kernel" == CYGWIN* ]] && [[ -d /d/Codex/_tmp && ! -L /d/Codex/_tmp ]]; then
  export CODEX_SKIN_TEST_STAT_STYLE=gnu
  TEST_BASE="$(cd /d/Codex/_tmp && pwd -P)"
  [[ "$TEST_BASE" == '/d/Codex/_tmp' ]]
else
  export CODEX_SKIN_TEST_STAT_STYLE=gnu
  TEST_BASE="${TMPDIR:-/tmp}"
fi
TEST_PORT="$((49152 + ($$ % 10000)))"
# A Windows host can black-hole an unused loopback port and make curl time out
# instead of returning connection-refused. Keep the fixture deterministic: tests
# that exercise malformed, remote, or timed-out CDP probes override this value.
export CODEX_SKIN_TEST_CDP_CURL_STATUS=7
export CODEX_SKIN_TEST_CDP_LISTENER_SNAPSHOT_1=empty
export CODEX_SKIN_TEST_CDP_LISTENER_SNAPSHOT_2=empty
export CODEX_SKIN_TEST_CDP_BINDING=trusted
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
printf '%s\n' \
  '#!/usr/bin/env bash' \
  'if [[ "${CODEX_SKIN_TEST_CORE_FAILURE:-0}" == "1" ]]; then printf "%s\n" "${CODEX_SKIN_TEST_CORE_SECRET:-fixture-core-failure}" >&2; exit 9; fi' \
  'if [[ -n "${CODEX_SKIN_TEST_CORE_RAW_SUMMARY:-}" ]]; then printf "%s\n" "$CODEX_SKIN_TEST_CORE_RAW_SUMMARY"; exit 0; fi' \
  'action="${2:-unknown}"' \
  'state="connected"' \
  'applied=false; removed=false; injection_present=false' \
  'case "$action" in apply) state="applied"; applied=true; injection_present=true ;; remove) state="removed"; removed=true ;; esac' \
  'port=""' \
  'while [[ $# -gt 0 ]]; do if [[ "$1" == "--port" && $# -ge 2 ]]; then port="$2"; shift 2; else shift; fi; done' \
  'printf '\''{"schema_version":1,"ok":true,"action":"%s","state":"%s","port":%s,"applied":%s,"removed":%s,"injection_present":%s,"private":"%s"}\n'\'' "$action" "$state" "$port" "$applied" "$removed" "$injection_present" "${CODEX_SKIN_TEST_CORE_SECRET:-fixture-private}"' \
  > "$APP_BUNDLE/Contents/MacOS/Codex"
printf '%s\n' 'fixture app.asar' > "$APP_BUNDLE/Contents/Resources/app.asar"
chmod 700 "$APP_BUNDLE/Contents/MacOS/Codex"

snapshot_tree() {
  local root="$1" item relative digest size target
  while IFS= read -r item; do
    relative="${item#"$root"/}"
    if [[ -L "$item" ]]; then
      target="$(readlink "$item")"
      printf 'L\t%s\t%s\n' "$relative" "$target"
    elif [[ -d "$item" ]]; then
      printf 'D\t%s\n' "$relative"
    elif [[ -f "$item" ]]; then
      size="$(wc -c < "$item" | tr -d '[:space:]')"
      if command -v sha256sum >/dev/null 2>&1; then
        digest="$(sha256sum "$item" | awk '{print tolower($1)}')"
      else
        digest="$(shasum -a 256 "$item" | awk '{print tolower($1)}')"
      fi
      printf 'F\t%s\t%s\t%s\n' "$relative" "$size" "$digest"
    else
      printf 'O\t%s\n' "$relative"
    fi
  done < <(find "$root" -mindepth 1 -print | LC_ALL=C sort)
}

mkdir -p "$PLATFORM_SCRATCH_ROOT/source-symlink-target"
if ln -s "$PLATFORM_SCRATCH_ROOT/source-symlink-target" "$SOURCE_ROOT/fixture-parent-link" 2>/dev/null && [[ -L "$SOURCE_ROOT/fixture-parent-link" ]]; then
  set +e
  source_symlink_output="$(bash "$REPO_ROOT/install.sh" install --dry-run --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
  source_symlink_status=$?
  set -e
  (( source_symlink_status != 0 ))
  [[ "$source_symlink_output" == *'"code":"unsafe_path"'* && "$source_symlink_output" == *'must not contain symbolic links'* ]]
  rm -f "$SOURCE_ROOT/fixture-parent-link"
fi
if [[ -d "$SOURCE_ROOT/fixture-parent-link" && ! -L "$SOURCE_ROOT/fixture-parent-link" ]]; then rmdir "$SOURCE_ROOT/fixture-parent-link"; fi
if [[ -f "$SOURCE_ROOT/fixture-parent-link" && ! -L "$SOURCE_ROOT/fixture-parent-link" ]]; then rm -f "$SOURCE_ROOT/fixture-parent-link"; fi
rmdir "$PLATFORM_SCRATCH_ROOT/source-symlink-target"

dry_tmp_before="$(snapshot_tree "$TMPDIR")"
dry_guarded_before="$(snapshot_tree "$PLATFORM_SCRATCH_ROOT")"
dry_parent_before="$(snapshot_tree "$TEST_ROOT")"
escaped_source_index_root="$TEST_ROOT/escaped-source-index"
dry_output="$(CODEX_SKIN_SCRATCH_ROOT="$escaped_source_index_root" CODEX_SKIN_TEST_APP_VERSION='99.0.0' CODEX_SKIN_TEST_BUILD_VERSION='build-unknown' bash "$REPO_ROOT/install.sh" install --dry-run --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$dry_output" == *'"ok":true'* && "$dry_output" == *'"dry_run":true'* && "$dry_output" == *'"file_count":18'* && "$dry_output" == *'"app_version":"99.0.0"'* && "$dry_output" == *'"build_version":"build-unknown"'* && "$dry_output" == *'"version_certified":false'* && "$dry_output" == *'/Contents/Resources/app.asar"'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]
[[ ! -e "$escaped_source_index_root" ]]
[[ ! -e "$TMPDIR/codex-qq-skin-$(id -u)-locks" ]]
[[ -z "$(find "$TMPDIR" \( -name 'codex-qq-skin-files.*' -o -name 'codex-qq-skin-manifest.*' \) -print -quit)" ]]
[[ "$(snapshot_tree "$TMPDIR")" == "$dry_tmp_before" ]]
[[ "$(snapshot_tree "$PLATFORM_SCRATCH_ROOT")" == "$dry_guarded_before" ]]
[[ "$(snapshot_tree "$TEST_ROOT")" == "$dry_parent_before" ]]

set +e
unknown_doctor_output="$(CODEX_SKIN_TEST_APP_VERSION='99.0.0' CODEX_SKIN_TEST_BUILD_VERSION='build-unknown' bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
unknown_doctor_status=$?
set -e
(( unknown_doctor_status == 0 ))
[[ "$unknown_doctor_output" == *'"ok":true'* && "$unknown_doctor_output" == *'"name":"codex_version","ok":false,"optional":true,"version_certified":false'* ]]
[[ "$unknown_doctor_output" == *'"name":"cdp_endpoint","state":"absent","ok":false,"optional":true'* ]]
[[ "$unknown_doctor_output" == *'has not been certified on a real target machine'* && "$unknown_doctor_output" == *'unique Codex DOM fingerprint'* ]]
[[ "$unknown_doctor_output" == *'"trusted_file_root":'*'/Contents/Resources/app.asar"'* ]]
[[ "$dry_output" == *'has not been certified on a real target machine'* && "$dry_output" == *'unique Codex DOM fingerprint'* ]]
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

if command -v sha256sum >/dev/null 2>&1; then
  canonical_state_root="$(printf '%s' "$dry_output" | sed -n 's/.*"state_root":"\([^"]*\)".*/\1/p')"
  canonical_engine_root="$(printf '%s' "$dry_output" | sed -n 's/.*"engine_root":"\([^"]*\)".*/\1/p')"
  lock_key="$(printf '%s\n%s\n' "$canonical_state_root" "$canonical_engine_root" | sha256sum | awk '{print tolower($1)}')"
else
  canonical_state_root="$(printf '%s' "$dry_output" | sed -n 's/.*"state_root":"\([^"]*\)".*/\1/p')"
  canonical_engine_root="$(printf '%s' "$dry_output" | sed -n 's/.*"engine_root":"\([^"]*\)".*/\1/p')"
  lock_key="$(printf '%s\n%s\n' "$canonical_state_root" "$canonical_engine_root" | shasum -a 256 | awk '{print tolower($1)}')"
fi
[[ -n "$canonical_state_root" && -n "$canonical_engine_root" ]]
lock_dir="$TMPDIR/codex-qq-skin-$(id -u)-locks/$lock_key.lock"
mkdir -p "$lock_dir"
printf '%s\n' '424242' > "$lock_dir/owner"
stale_lock_output="$(bash "$REPO_ROOT/install.sh" install --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$stale_lock_output" == *'"ok":true'* && "$stale_lock_output" == *'"command":"install"'* && "$stale_lock_output" == *'"dry_run":false'* ]]
[[ -e "$STATE_ROOT" && -e "$ENGINE_ROOT" ]]

mkdir -p "$lock_dir"
printf '%s\n' "$$" > "$lock_dir/owner"
set +e
live_lock_output="$(bash "$REPO_ROOT/install.sh" install --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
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

active_release_value="$(<"$STATE_ROOT/active-release")"
missing_release_backup="$PLATFORM_SCRATCH_ROOT/release-missing-probe"
mv "$release" "$missing_release_backup"
set +e
missing_release_status_output="$(bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
missing_release_status=$?
missing_release_doctor_output="$(bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
missing_release_doctor_status=$?
set -e
(( missing_release_status != 0 && missing_release_doctor_status != 0 ))
[[ "$missing_release_status_output" == *'"ok":false'* && "$missing_release_status_output" == *'Managed release is missing or redirected'* ]]
[[ "$missing_release_doctor_output" == *'"name":"managed_release","ok":false,"optional":false'* && "$missing_release_doctor_output" == *'Managed release is missing or redirected'* ]]
mv "$missing_release_backup" "$release"

redirected_release="$PLATFORM_SCRATCH_ROOT/release-redirect-probe"
mv "$release" "$redirected_release"
if ln -s "$redirected_release" "$release" 2>/dev/null && [[ -L "$release" ]]; then
  set +e
  redirected_release_output="$(bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
  redirected_release_status=$?
  set -e
  (( redirected_release_status != 0 ))
  [[ "$redirected_release_output" == *'"ok":false'* && "$redirected_release_output" == *'Managed release is missing or redirected'* ]]
  rm -f "$release"
fi
if [[ ! -e "$release" && ! -L "$release" ]]; then
  mv "$redirected_release" "$release"
else
  [[ -d "$release" && ! -L "$release" ]] || { printf 'release symlink fixture cleanup failed\n' >&2; exit 1; }
  rmdir "$redirected_release" 2>/dev/null || true
fi

printf '%s\n' "$PLATFORM_SCRATCH_ROOT/outside-release" > "$STATE_ROOT/active-release"
set +e
invalid_pointer_status_output="$(bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
invalid_pointer_status=$?
invalid_pointer_doctor_output="$(bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
invalid_pointer_doctor_status=$?
invalid_pointer_install_output="$(bash "$REPO_ROOT/install.sh" install --dry-run --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
invalid_pointer_install_status=$?
invalid_pointer_uninstall_output="$(bash "$REPO_ROOT/install.sh" uninstall --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
invalid_pointer_uninstall_status=$?
invalid_pointer_start_output="$(bash "$REPO_ROOT/install.sh" start --dry-run --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
invalid_pointer_start_status=$?
invalid_pointer_restore_output="$(bash "$REPO_ROOT/install.sh" restore --dry-run --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
invalid_pointer_restore_status=$?
invalid_pointer_verify_output="$(bash "$REPO_ROOT/install.sh" verify --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
invalid_pointer_verify_status=$?
set -e
(( invalid_pointer_status != 0 && invalid_pointer_doctor_status != 0 && invalid_pointer_install_status != 0 && invalid_pointer_uninstall_status != 0 ))
(( invalid_pointer_start_status != 0 && invalid_pointer_restore_status != 0 && invalid_pointer_verify_status != 0 ))
[[ "$invalid_pointer_status_output" == *'"code":"invalid_release_pointer"'* ]]
[[ "$invalid_pointer_doctor_output" == *'"ok":false'* && "$invalid_pointer_doctor_output" == *'"name":"managed_release","ok":false,"optional":false'* ]]
[[ "$invalid_pointer_install_output" == *'"code":"invalid_release_pointer"'* ]]
[[ "$invalid_pointer_uninstall_output" == *'"code":"invalid_release_pointer"'* ]]
[[ "$invalid_pointer_start_output" == *'"code":"invalid_release_pointer"'* ]]
[[ "$invalid_pointer_restore_output" == *'"code":"invalid_release_pointer"'* ]]
[[ "$invalid_pointer_verify_output" == *'"code":"invalid_release_pointer"'* ]]
[[ -d "$ENGINE_ROOT" && -x "$STATE_ROOT/bin/codex-skin" ]]
printf '%s\n' "$active_release_value" > "$STATE_ROOT/active-release"

rm -f "$STATE_ROOT/active-release"
set +e
missing_pointer_status_output="$(bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
missing_pointer_status=$?
missing_pointer_doctor_output="$(bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
missing_pointer_doctor_status=$?
missing_pointer_install_output="$(bash "$REPO_ROOT/install.sh" install --dry-run --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
missing_pointer_install_status=$?
missing_pointer_uninstall_output="$(bash "$REPO_ROOT/install.sh" uninstall --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
missing_pointer_uninstall_status=$?
set -e
(( missing_pointer_status != 0 && missing_pointer_doctor_status != 0 && missing_pointer_install_status != 0 && missing_pointer_uninstall_status != 0 ))
[[ "$missing_pointer_status_output" == *'"code":"managed_state_inconsistent"'* ]]
[[ "$missing_pointer_doctor_output" == *'"ok":false'* && "$missing_pointer_doctor_output" == *'"name":"managed_release","ok":false,"optional":false'* ]]
[[ "$missing_pointer_install_output" == *'"code":"managed_state_inconsistent"'* ]]
[[ "$missing_pointer_uninstall_output" == *'"code":"managed_state_inconsistent"'* ]]
[[ -d "$ENGINE_ROOT" && -x "$STATE_ROOT/bin/codex-skin" ]]
printf '%s\n' "$active_release_value" > "$STATE_ROOT/active-release"

install_state_backup="$(<"$STATE_ROOT/install-state.json")"
printf '%s\n' 'not-json' > "$STATE_ROOT/install-state.json"
set +e
malformed_install_state_output="$(bash "$REPO_ROOT/install.sh" install --dry-run --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
malformed_install_state_status=$?
set -e
(( malformed_install_state_status != 0 ))
[[ "$malformed_install_state_output" == *'"code":"managed_state_inconsistent"'* ]]
printf '%s\n' "$install_state_backup" > "$STATE_ROOT/install-state.json"

assert_active_install_state_rejected() {
  local label="$1" expected="$2" command output status
  local -a extra_args=()
  for command in status doctor start restore verify uninstall purge; do
    extra_args=()
    case "$command" in start|restore|uninstall|purge) extra_args=(--dry-run) ;; esac
    set +e
    output="$(CODEX_SKIN_TEST_TEAM_ID='FAKETEAM01' CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE='{"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/state-contract"}' CODEX_SKIN_TEST_CORE_SECRET='STATE_CONTRACT_CORE_MUST_NOT_RUN' bash "$REPO_ROOT/install.sh" "$command" "${extra_args[@]}" --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
    status=$?
    set -e
    if (( status == 0 )); then
      printf 'active install-state rejection failed (%s / %s): %s\n' "$label" "$command" "$output" >&2
      return 1
    fi
    [[ "$output" == *'"ok":false'* && "$output" == *'"code":"managed_state_inconsistent"'* && "$output" == *"$expected"* ]] || return 1
    [[ "$output" != *'app_identity_mismatch'* && "$output" != *'example.invalid'* && "$output" != *'STATE_CONTRACT_CORE_MUST_NOT_RUN'* ]]
  done
  [[ -d "$release" && -x "$STATE_ROOT/bin/codex-skin" ]]
}

assert_active_contract_rejected_once() {
  local label="$1" expected="$2" state_content="$3" output status
  printf '%s\n' "$state_content" > "$STATE_ROOT/install-state.json"
  set +e
  output="$(CODEX_SKIN_TEST_TEAM_ID='FAKETEAM01' CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE='{"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/state-contract"}' CODEX_SKIN_TEST_CORE_RAW_SUMMARY='STATE_CONTRACT_CORE_MUST_NOT_RUN' bash "$REPO_ROOT/install.sh" start --dry-run --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
  status=$?
  set -e
  if (( status == 0 )) || [[ "$output" != *'"code":"managed_state_inconsistent"'* || "$output" != *"$expected"* || "$output" == *'app_identity_mismatch'* || "$output" == *'example.invalid'* || "$output" == *'STATE_CONTRACT_CORE_MUST_NOT_RUN'* ]]; then
    printf 'active contract rejection failed (%s): %s\n' "$label" "$output" >&2
    return 1
  fi
  [[ -d "$release" && -x "$STATE_ROOT/bin/codex-skin" ]]
}

rm -f "$STATE_ROOT/install-state.json"
assert_active_install_state_rejected 'missing install state' 'without install state'
printf '%s\n' 'not-json' > "$STATE_ROOT/install-state.json"
assert_active_install_state_rejected 'malformed install state' 'exactly one schema_version'
installed_false_state="${install_state_backup/\"installed\":true/\"installed\":false}"
installed_false_state="${installed_false_state/\"release_path\":\"$release\"/\"release_path\":\"\"}"
installed_false_state="${installed_false_state/\"tree_sha256\":\"${release##*/}\"/\"tree_sha256\":\"\"}"
printf '%s\n' "$installed_false_state" > "$STATE_ROOT/install-state.json"
assert_active_install_state_rejected 'installed false' 'install state is not installed'

missing_schema_state="${install_state_backup/\"schema_version\":1,/}"
assert_active_contract_rejected_once 'missing required field' 'exactly one schema_version' "$missing_schema_state"
duplicate_enabled_state="${install_state_backup/\"enabled\":false/\"enabled\":false,\"enabled\":false}"
assert_active_contract_rejected_once 'duplicate field' 'exactly one enabled' "$duplicate_enabled_state"
typed_schema_state="${install_state_backup/\"schema_version\":1/\"schema_version\":\"1\"}"
assert_active_contract_rejected_once 'schema type' 'schema_version must be the integer 1' "$typed_schema_state"
wrong_product_state="${install_state_backup/\"product\":\"CodexQQSkin\"/\"product\":\"OtherProduct\"}"
assert_active_contract_rejected_once 'product mismatch' 'product must be the string CodexQQSkin' "$wrong_product_state"
typed_installed_state="${install_state_backup/\"installed\":true/\"installed\":\"true\"}"
assert_active_contract_rejected_once 'installed type' 'installed boolean' "$typed_installed_state"
typed_release_state="${install_state_backup/\"release_path\":\"$release\"/\"release_path\":7}"
assert_active_contract_rejected_once 'release path type' 'release_path' "$typed_release_state"
typed_tree_state="${install_state_backup/\"tree_sha256\":\"${release##*/}\"/\"tree_sha256\":null}"
assert_active_contract_rejected_once 'tree digest type' 'tree_sha256' "$typed_tree_state"
typed_port_state="${install_state_backup/\"port\":$TEST_PORT/\"port\":\"$TEST_PORT\"}"
assert_active_contract_rejected_once 'port type' 'port must be an integer' "$typed_port_state"
mismatched_release_state="${install_state_backup/\"release_path\":\"$release\"/\"release_path\":\"$release-other\"}"
assert_active_contract_rejected_once 'release path mismatch' 'release_path does not match' "$mismatched_release_state"
mismatched_tree_state="${install_state_backup/\"tree_sha256\":\"${release##*/}\"/\"tree_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\"}"
assert_active_contract_rejected_once 'tree digest mismatch' 'tree_sha256 does not match' "$mismatched_tree_state"
mismatched_state_port="${install_state_backup/\"port\":$TEST_PORT/\"port\":$((TEST_PORT + 1))}"
assert_active_contract_rejected_once 'state port mismatch' 'port does not match the active port pointer' "$mismatched_state_port"

printf '%s\n' "$install_state_backup" > "$STATE_ROOT/install-state.json"
active_port_backup="$(<"$STATE_ROOT/active-port")"
rm -f "$STATE_ROOT/active-port"
assert_active_contract_rejected_once 'missing active port pointer' 'Active port pointer is missing' "$install_state_backup"
printf '%s\n%s\n' "$active_port_backup" "$active_port_backup" > "$STATE_ROOT/active-port"
assert_active_contract_rejected_once 'multi-line active port pointer' 'exactly one newline-terminated value' "$install_state_backup"
printf '%s\n' "$((TEST_PORT + 1))" > "$STATE_ROOT/active-port"
assert_active_contract_rejected_once 'active port mismatch' 'port does not match the active port pointer' "$install_state_backup"
printf '%s\n' "$active_port_backup" > "$STATE_ROOT/active-port"

active_release_backup="$(<"$STATE_ROOT/active-release")"
printf '%s\n%s\n' "$active_release_backup" "$active_release_backup" > "$STATE_ROOT/active-release"
set +e
multi_line_release_output="$(bash "$REPO_ROOT/install.sh" start --dry-run --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
multi_line_release_status=$?
set -e
(( multi_line_release_status != 0 ))
[[ "$multi_line_release_output" == *'"code":"invalid_release_pointer"'* ]]
printf '%s\n' "$active_release_backup" > "$STATE_ROOT/active-release"

assert_trusted_session_rejected() {
  local label="$1" command="$2" expected_code="$3" expected_session_mode="$4"
  local state_before session_before="" output status
  state_before="$(<"$STATE_ROOT/install-state.json")"
  if [[ -f "$STATE_ROOT/session-status.json" ]]; then session_before="$(<"$STATE_ROOT/session-status.json")"; fi
  set +e
  output="$(CODEX_SKIN_TEST_CORE_INVOKE_ONLY=1 CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE="{\"webSocketDebuggerUrl\":\"ws://127.0.0.1:$TEST_PORT/devtools/browser/session-contract\"}" CODEX_SKIN_TEST_CDP_BINDING=trusted CODEX_SKIN_TEST_CORE_RAW_SUMMARY='SESSION_CONTRACT_CORE_MUST_NOT_RUN' bash "$REPO_ROOT/install.sh" "$command" --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
  status=$?
  set -e
  if (( status == 0 )) || [[ "$output" != *"\"code\":\"$expected_code\""* || "$output" == *'SESSION_CONTRACT_CORE_MUST_NOT_RUN'* ]]; then
    printf 'trusted CDP session rejection failed (%s / %s): %s\n' "$label" "$command" "$output" >&2
    return 1
  fi
  [[ "$(<"$STATE_ROOT/install-state.json")" == "$state_before" ]]
  [[ -d "$release" && -x "$STATE_ROOT/bin/codex-skin" ]]
  if [[ "$expected_session_mode" == 'missing' ]]; then
    [[ ! -e "$STATE_ROOT/session-status.json" && ! -L "$STATE_ROOT/session-status.json" ]]
  else
    [[ -f "$STATE_ROOT/session-status.json" && "$(<"$STATE_ROOT/session-status.json")" == "$session_before" ]]
  fi
}

rm -f "$STATE_ROOT/session-status.json"
assert_trusted_session_rejected 'enabled false, missing session' restore session_state_unknown missing
assert_trusted_session_rejected 'enabled false, missing session' uninstall session_state_unknown missing
connected_session="$(printf '{"state":"connected","port":%s,"injection":null}' "$TEST_PORT")"
printf '%s\n' "$connected_session" > "$STATE_ROOT/session-status.json"
assert_trusted_session_rejected 'enabled false, connected session' restore session_state_unknown present
assert_trusted_session_rejected 'enabled false, connected session' uninstall session_state_unknown present

enabled_with_inactive_session="${install_state_backup/\"enabled\":false/\"enabled\":true}"
printf '%s\n' "$enabled_with_inactive_session" > "$STATE_ROOT/install-state.json"
printf '{"state":"removed","port":%s,"injection":null}\n' "$TEST_PORT" > "$STATE_ROOT/session-status.json"
assert_trusted_session_rejected 'enabled state with explicitly inactive session' restore managed_state_inconsistent present
assert_trusted_session_rejected 'enabled state with explicitly inactive session' uninstall managed_state_inconsistent present
printf '%s\n' "$install_state_backup" > "$STATE_ROOT/install-state.json"
rm -f "$STATE_ROOT/session-status.json"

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
  [[ "$output" != *'"code":"fixture_launch_attempted"'* && "$output" != *'example.invalid'* ]]
}

assert_start_probe_rejected 'timed-out CDP probe' '"code":"cdp_probe_untrusted"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=28'
assert_start_probe_rejected 'non-JSON CDP response' 'malformed JSON' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE=not-json'
assert_start_probe_rejected 'missing CDP websocket metadata' 'without a valid loopback webSocketDebuggerUrl' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE={}'
assert_start_probe_rejected 'remote CDP websocket' 'outside the exact ws://127.0.0.1:' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE={"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/fixture"}'
assert_start_probe_rejected 'listener appeared after refused connection' 'TCP listener was observed during verification' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=7' 'CODEX_SKIN_TEST_CDP_LISTENER_SNAPSHOT_1=empty' 'CODEX_SKIN_TEST_CDP_LISTENER_SNAPSHOT_2=present'
assert_start_probe_rejected 'listener inspection failed after refused connection' 'listener inspection failed' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=7' 'CODEX_SKIN_TEST_CDP_LISTENER_SNAPSHOT_1=error' 'CODEX_SKIN_TEST_CDP_LISTENER_SNAPSHOT_2=empty'
assert_start_probe_rejected 'invalid listener snapshot seam' 'listener inspection failed' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=7' 'CODEX_SKIN_TEST_CDP_LISTENER_SNAPSHOT_1=invalid' 'CODEX_SKIN_TEST_CDP_LISTENER_SNAPSHOT_2=empty'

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
printf '{"state":"applied","port":%s,"injection":{"scriptIdentifier":"fixture"}}\n' "$TEST_PORT" > "$STATE_ROOT/session-status.json"
core_secret='CORE_SECRET_SENTINEL_7d21f15d'
set +e
core_failure_output="$(CODEX_SKIN_TEST_CORE_INVOKE_ONLY=1 CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE="{\"webSocketDebuggerUrl\":\"ws://127.0.0.1:$TEST_PORT/devtools/browser/fixture\"}" CODEX_SKIN_TEST_CDP_BINDING=trusted CODEX_SKIN_TEST_CORE_FAILURE=1 CODEX_SKIN_TEST_CORE_SECRET="$core_secret" bash "$REPO_ROOT/install.sh" restore --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
core_failure_status=$?
set -e
(( core_failure_status != 0 ))
[[ "$core_failure_output" == *'"code":"core_failed"'* && "$core_failure_output" == *'diagnostic output was suppressed'* ]]
[[ "$core_failure_output" != *"$core_secret"* ]]
grep -F '"enabled":true' "$STATE_ROOT/install-state.json" >/dev/null

assert_core_protocol_rejected() {
  local label="$1" raw_summary="$2" output status
  set +e
  output="$(CODEX_SKIN_TEST_CORE_INVOKE_ONLY=1 CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE="{\"webSocketDebuggerUrl\":\"ws://127.0.0.1:$TEST_PORT/devtools/browser/fixture\"}" CODEX_SKIN_TEST_CDP_BINDING=trusted CODEX_SKIN_TEST_CORE_RAW_SUMMARY="$raw_summary" bash "$REPO_ROOT/install.sh" restore --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
  status=$?
  set -e
  if (( status == 0 )) || [[ "$output" != *'"code":"core_protocol"'* || "$output" == *"$core_secret"* ]]; then
    printf 'core public-summary rejection failed (%s): %s\n' "$label" "$output" >&2
    return 1
  fi
  [[ "$output" == *'diagnostic output was suppressed'* ]]
}

typed_core_summary="$(printf '{\"schema_version\":1,\"ok\":\"true\",\"action\":\"remove\",\"state\":\"removed\",\"port\":%s,\"applied\":false,\"removed\":true,\"injection_present\":false,\"private\":\"%s\"}' "$TEST_PORT" "$core_secret")"
assert_core_protocol_rejected 'typed fields' "$typed_core_summary"
inconsistent_core_summary="$(printf '{\"schema_version\":1,\"ok\":true,\"action\":\"remove\",\"state\":\"removed\",\"port\":%s,\"applied\":true,\"removed\":true,\"injection_present\":false,\"private\":\"%s\"}' "$TEST_PORT" "$core_secret")"
assert_core_protocol_rejected 'inconsistent lifecycle flags' "$inconsistent_core_summary"

core_success_output="$(CODEX_SKIN_TEST_CORE_INVOKE_ONLY=1 CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE="{\"webSocketDebuggerUrl\":\"ws://127.0.0.1:$TEST_PORT/devtools/browser/fixture\"}" CODEX_SKIN_TEST_CDP_BINDING=trusted CODEX_SKIN_TEST_CORE_SECRET="$core_secret" bash "$REPO_ROOT/install.sh" restore --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$core_success_output" == *'"engine":{"schema_version":1,"ok":true,"action":"remove","state":"removed"'* && "$core_success_output" == *'"applied":false,"removed":true,"injection_present":false'* ]]
[[ "$core_success_output" != *"$core_secret"* && "$core_success_output" != *'"private"'* ]]
grep -F '"state":"applied"' "$STATE_ROOT/session-status.json" >/dev/null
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
[[ "$remote_uninstall_output" == *'"code":"cdp_probe_untrusted"'* && "$remote_uninstall_output" == *'outside the exact ws://127.0.0.1:'* ]]
[[ "$remote_uninstall_output" != *'example.invalid'* ]]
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
grep -F '"state":"applied"' "$STATE_ROOT/session-status.json" >/dev/null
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
  [[ -d "$STATE_ROOT" && -d "$ENGINE_ROOT" && "$output" != *'example.invalid'* ]]
}

assert_purge_rejected 'enabled state despite double confirmation' '"code":"purge_active"'
install_state_content="$(<"$STATE_ROOT/install-state.json")"
install_state_content="${install_state_content/\"enabled\":true/\"enabled\":false}"
printf '%s\n' "$install_state_content" > "$STATE_ROOT/install-state.json"
printf '{"state":"applied","port":%s,"injection":{"scriptIdentifier":"fixture"}}\n' "$TEST_PORT" > "$STATE_ROOT/session-status.json"
assert_purge_rejected 'possibly applied session despite double confirmation' '"code":"purge_active"'
absent_session_restore_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" restore --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$absent_session_restore_output" == *'"ok":true'* && "$absent_session_restore_output" == *'"command":"restore"'* ]]
grep -F '"state":"removed"' "$STATE_ROOT/session-status.json" >/dev/null
grep -F '"injection":null' "$STATE_ROOT/session-status.json" >/dev/null
grep -F '"enabled":false' "$STATE_ROOT/install-state.json" >/dev/null
absent_session_purge_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" purge --dry-run --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$absent_session_purge_output" == *'"ok":true'* && "$absent_session_purge_output" == *'"command":"purge"'* && "$absent_session_purge_output" == *'"dry_run":true'* ]]
absent_session_uninstall_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" uninstall --dry-run --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$absent_session_uninstall_output" == *'"ok":true'* && "$absent_session_uninstall_output" == *'"command":"uninstall"'* && "$absent_session_uninstall_output" == *'"dry_run":true'* ]]
[[ -d "$ENGINE_ROOT" ]]
assert_purge_rejected 'trusted CDP still present' '"code":"purge_cdp_active"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' "CODEX_SKIN_TEST_CDP_RESPONSE={\"webSocketDebuggerUrl\":\"ws://127.0.0.1:$TEST_PORT/devtools/browser/fixture\"}"
assert_purge_rejected 'malformed CDP metadata' '"code":"cdp_probe_untrusted"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE={}'
assert_purge_rejected 'remote CDP metadata' '"code":"cdp_probe_untrusted"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=0' 'CODEX_SKIN_TEST_CDP_RESPONSE={"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/fixture"}'
assert_purge_rejected 'timed-out CDP probe' '"code":"cdp_probe_untrusted"' 'CODEX_SKIN_TEST_CDP_CURL_STATUS=28'

absent_status_output="$(CODEX_SKIN_TEST_STATUS_PROBE_ONLY=1 CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$absent_status_output" == *'"cdp_ready":false,"cdp_state":"absent"'* ]]
ready_status_output="$(CODEX_SKIN_TEST_STATUS_PROBE_ONLY=1 CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE="{\"webSocketDebuggerUrl\":\"ws://127.0.0.1:$TEST_PORT/devtools/browser/fixture\"}" CODEX_SKIN_TEST_CDP_BINDING=trusted bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$ready_status_output" == *'"cdp_ready":true,"cdp_state":"ready"'* ]]
foreign_status_output="$(CODEX_SKIN_TEST_STATUS_PROBE_ONLY=1 CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE="{\"webSocketDebuggerUrl\":\"ws://127.0.0.1:$TEST_PORT/devtools/browser/fixture\"}" CODEX_SKIN_TEST_CDP_BINDING=foreign bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$foreign_status_output" == *'"cdp_ready":false,"cdp_state":"untrusted"'* && "$foreign_status_output" == *'not owned by the verified Codex executable'* ]]
untrusted_status_output="$(CODEX_SKIN_TEST_STATUS_PROBE_ONLY=1 CODEX_SKIN_TEST_CDP_CURL_STATUS=0 CODEX_SKIN_TEST_CDP_RESPONSE='{}' bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$untrusted_status_output" == *'"cdp_ready":false,"cdp_state":"untrusted"'* && "$untrusted_status_output" == *'without a valid loopback webSocketDebuggerUrl'* ]]
set +e
untrusted_doctor_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=28 bash "$REPO_ROOT/install.sh" doctor --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
untrusted_doctor_status=$?
set -e
(( untrusted_doctor_status != 0 ))
[[ "$untrusted_doctor_output" == *'"ok":false'* && "$untrusted_doctor_output" == *'"name":"cdp_endpoint","state":"untrusted","ok":false,"optional":false'* && "$untrusted_doctor_output" == *'curl exit 28'* && "$untrusted_doctor_output" != *'not running'* ]]

launcher_output="$(bash "$STATE_ROOT/bin/codex-skin" verify)"
[[ "$launcher_output" == *'"fixture_launcher":true'* && "$launcher_output" == *'"app_bundle_forwarded":true'* ]]
printf '%s\n' "$PLATFORM_SCRATCH_ROOT/RemovedCodex.app" > "$STATE_ROOT/app-bundle"
missing_hint_launcher_output="$(bash "$STATE_ROOT/bin/codex-skin" verify)"
[[ "$missing_hint_launcher_output" == *'"fixture_launcher":true'* && "$missing_hint_launcher_output" == *'"app_bundle_forwarded":false'* ]]
printf '%s\n' "$APP_BUNDLE" > "$STATE_ROOT/app-bundle"

unknown_start_output="$(CODEX_SKIN_TEST_APP_VERSION='99.0.0' CODEX_SKIN_TEST_BUILD_VERSION='build-unknown' bash "$REPO_ROOT/install.sh" start --dry-run --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$unknown_start_output" == *'"ok":true'* && "$unknown_start_output" == *'"command":"start"'* && "$unknown_start_output" == *'"dry_run":true'* && "$unknown_start_output" == *'"version_certified":false'* && "$unknown_start_output" == *'/Contents/Resources/app.asar"'* ]]

install_state_content="$(<"$STATE_ROOT/install-state.json")"
install_state_content="${install_state_content/\"enabled\":false/\"enabled\":true}"
printf '%s\n' "$install_state_content" > "$STATE_ROOT/install-state.json"
printf '\nplatform-tamper\n' >> "$release/core/errors.mjs"
set +e
tamper_output="$(bash "$REPO_ROOT/install.sh" verify --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
tamper_status=$?
set -e
(( tamper_status != 0 ))
[[ "$tamper_output" == *'"ok":false'* && "$tamper_output" == *'Hash mismatch'* ]]
set +e
tamper_status_output="$(bash "$REPO_ROOT/install.sh" status --port "$TEST_PORT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
tamper_status_exit=$?
set -e
(( tamper_status_exit != 0 ))
[[ "$tamper_status_output" == *'"ok":false'* && "$tamper_status_output" == *'"installed":true'* && "$tamper_status_output" == *'Hash mismatch'* ]]

set +e
enabled_repair_output="$(bash "$REPO_ROOT/install.sh" install --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
enabled_repair_status=$?
set -e
(( enabled_repair_status != 0 ))
[[ "$enabled_repair_output" == *'"code":"restore_required"'* && "$enabled_repair_output" == *'failed integrity verification'* ]]
[[ -d "$release" ]]
grep -F 'platform-tamper' "$release/core/errors.mjs" >/dev/null
[[ -z "$(find "$ENGINE_ROOT/releases" -mindepth 1 -maxdepth 1 -name "${release##*/}.corrupt-*" -print -quit)" ]]
install_state_content="$(<"$STATE_ROOT/install-state.json")"
install_state_content="${install_state_content/\"enabled\":true/\"enabled\":false}"
printf '%s\n' "$install_state_content" > "$STATE_ROOT/install-state.json"
repair_output="$(bash "$REPO_ROOT/install.sh" install --no-launch --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$repair_output" == *'"ok":true'* && "$repair_output" == *"\"release_path\":\"$release\""* && "$repair_output" == *'"version_certified":false'* ]]
grep -F '"app_version":"26.715.4045"' "$STATE_ROOT/app-receipt.json" >/dev/null
grep -F '"version_certified":false' "$STATE_ROOT/app-receipt.json" >/dev/null

printf '{"state":"applied","port":%s,"injection":{"scriptIdentifier":"stale-before-corrupt-uninstall"}}\n' "$TEST_PORT" > "$STATE_ROOT/session-status.json"
printf '\ncorrupt-before-uninstall\n' >> "$release/core/errors.mjs"
uninstall_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" uninstall --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$uninstall_output" == *'"ok":true'* ]]
[[ "$uninstall_output" == *'"skipped_corrupt_core":true'* ]]
[[ ! -e "$ENGINE_ROOT" && -f "$STATE_ROOT/install-state.json" ]]
[[ ! -e "$STATE_ROOT/bin/codex-skin" ]]
grep -F '"state":"removed"' "$STATE_ROOT/session-status.json" >/dev/null
grep -F '"injection":null' "$STATE_ROOT/session-status.json" >/dev/null
second_uninstall_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" uninstall --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE")"
[[ "$second_uninstall_output" == *'"ok":true'* && "$second_uninstall_output" == *'"already_uninstalled":true'* ]]

session_state_content="$(<"$STATE_ROOT/session-status.json")"
printf '%s\n' 'not-json' > "$STATE_ROOT/session-status.json"
set +e
invalid_session_uninstall_output="$(CODEX_SKIN_TEST_CDP_CURL_STATUS=7 bash "$REPO_ROOT/install.sh" uninstall --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" 2>&1)"
invalid_session_uninstall_status=$?
set -e
(( invalid_session_uninstall_status != 0 ))
[[ "$invalid_session_uninstall_output" == *'"code":"managed_state_inconsistent"'* ]]
printf '%s\n' "$session_state_content" > "$STATE_ROOT/session-status.json"

purge_output="$(bash "$REPO_ROOT/install.sh" purge --port "$TEST_PORT" --source-root "$SOURCE_ROOT" --state-root "$STATE_ROOT" --engine-root "$ENGINE_ROOT" --app-bundle "$APP_BUNDLE" --yes --confirm PURGE-CODEX-QQ-SKIN)"
[[ "$purge_output" == *'"ok":true'* ]]
[[ ! -e "$STATE_ROOT" && ! -e "$ENGINE_ROOT" ]]

printf '{"ok":true,"platform":"macos-fixture"}\n'

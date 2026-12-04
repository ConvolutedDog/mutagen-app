#!/usr/bin/env bash
#
# Developer helper for the Mutagen macOS app.
#
# Usage: ./$SCRIPT_NAME <command> [arguments]
#
#   ./$SCRIPT_NAME help                    Show this help
#   ./$SCRIPT_NAME build [debug|release]  Build the app (debug by default)
#   ./$SCRIPT_NAME run   [debug|release]  Build, package and launch the app
#   ./$SCRIPT_NAME preview [dir]           Render the UI preview images
#   ./$SCRIPT_NAME bundle [debug|release]  Package the app as an .app bundle
#   ./$SCRIPT_NAME open   [debug|release]  Package the app and open it
#   ./$SCRIPT_NAME test                    Run the test suite
#   ./$SCRIPT_NAME check [debug|release]   Run the tests and build the app
#   ./$SCRIPT_NAME fmt [--check]           Format (or check) the sources with swift-format
#   ./$SCRIPT_NAME clean                   Remove .build/ and build/
#   ./$SCRIPT_NAME status                  Show environment, artifacts and daemon state
#   ./$SCRIPT_NAME state [debug|release|demo]  Print the daemon state the app reads
#   ./$SCRIPT_NAME daemon [start|stop|status|list]  Control the mutagen daemon
#   ./$SCRIPT_NAME demo [start|stop|clean] Run an isolated demo daemon with seeded sessions
#   ./$SCRIPT_NAME smoke                   Run an isolated sync/forward/project smoke test
#   ./$SCRIPT_NAME fixtures [debug|release] Launch with bundled sample data (no daemon writes)
#   ./$SCRIPT_NAME bridge [debug|release]  Build the Go bridge (talks to the daemon)
#   ./$SCRIPT_NAME dmg [debug|release]     Build a drag-and-drop DMG for the packaged app
#   ./$SCRIPT_NAME release-artifacts [ver] Bundle, sign/notarize when configured, zip + dmg
#
# Environment variables:
#   SWIFT_MODULE_CACHE      Module cache path (default: /tmp/mutagen-module-cache)
#   PREVIEW_DIR             Where preview images are written (default: build/previews)
#   BUNDLE_ID               App bundle identifier (default: io.mutagen.macapp)
#   MUTAGEN_DATA_DIRECTORY  mutagen data directory (default: ~/.mutagen)
#   MUTAGEN_APP_DATA_SOURCE  "live" (default) or "fixtures" to use sample data
#   CODESIGN_IDENTITY       Developer ID Application identity (else ad-hoc)
#   APPLE_ID / APPLE_TEAM_ID / APPLE_APP_SPECIFIC_PASSWORD
#                           Optional notarytool credentials for release-artifacts
#
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

# Name of this script, so messages stay correct if the file is renamed.
SCRIPT_NAME="${BASH_SOURCE[0]##*/}"

APP_NAME="MutagenApp"
APP_VERSION="${APP_VERSION:-0.0.1}"
APP_VERSION="${APP_VERSION#v}"
APP_BUILD="${APP_BUILD:-1}"
MODULE_CACHE="${SWIFT_MODULE_CACHE:-/tmp/mutagen-module-cache}"
PREVIEW_DIR="${PREVIEW_DIR:-$ROOT/build/previews}"
BUILD_DIR="$ROOT/build"
BUNDLE_ID="${BUNDLE_ID:-io.mutagen.macapp}"
MUTAGEN_DATA_DIR="${MUTAGEN_DATA_DIRECTORY:-$HOME/.mutagen}"
DAEMON_SOCKET="$MUTAGEN_DATA_DIR/daemon/daemon.sock"

# Isolated demo daemon used by `demo`. It never reads or writes ~/.mutagen.
DEMO_DIR="${DEMO_DIR:-$ROOT/build/demo}"
DEMO_DATA_DIR="$DEMO_DIR/data"
DEMO_ROOTS="$DEMO_DIR/roots"
DEMO_PROJECTS="$DEMO_DIR/projects"
DEMO_LOCAL_STORE="$HOME/Library/Application Support/MutagenApp/local-store-demo.json"
DIST_DIR="${DIST_DIR:-$BUILD_DIR/dist}"
ENTITLEMENTS="$ROOT/packaging/MutagenApp.entitlements"
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:-}"
APPLE_ID="${APPLE_ID:-}"
APPLE_TEAM_ID="${APPLE_TEAM_ID:-}"
APPLE_APP_SPECIFIC_PASSWORD="${APPLE_APP_SPECIFIC_PASSWORD:-${NOTARIZE_PASSWORD:-}}"

# ---------- output ----------
if [[ -t 1 ]]; then
  C_DIM=$'\033[2m'
  C_B=$'\033[1m'
  C_G=$'\033[32m'
  C_Y=$'\033[33m'
  C_R=$'\033[31m'
  C_C=$'\033[36m'
  C_0=$'\033[0m'
else
  C_DIM=""
  C_B=""
  C_G=""
  C_Y=""
  C_R=""
  C_C=""
  C_0=""
fi
step() { printf '%s==>%s %s%s%s\n' "$C_C" "$C_0" "$C_B" "$*" "$C_0"; }
info() { printf '%s    %s%s\n' "$C_DIM" "$*" "$C_0"; }
ok() { printf '%s  ok%s  %s\n' "$C_G" "$C_0" "$*"; }
warn() { printf '%s  !!%s  %s\n' "$C_Y" "$C_0" "$*" >&2; }
die() {
  printf '%s  xx%s  %s\n' "$C_R" "$C_0" "$*" >&2
  exit 1
}

# ---------- swift wrapper ----------
# SwiftPM writes its progress bar to stdout and refreshes it in place, but only
# when stdout is a TTY. Piping stdout through grep defeats that detection and
# spams every intermediate "[N / M]" line, so stdout stays attached to the
# terminal. Only stderr is filtered, to drop the sandbox permission warnings
# that SwiftPM emits for its user-level caches.
SWIFT_NOISE="not accessible or not writable|failed loading cached manifest|failed storing manifest|failed closing manifest"

swift_run() {
  command -v swift >/dev/null 2>&1 ||
    die "swift not found. Install the Xcode Command Line Tools: xcode-select --install"
  mkdir -p "$MODULE_CACHE"

  local fifo rc=0
  fifo="$(mktemp -u -t mutagen-stderr.XXXXXX)"
  if ! mkfifo "$fifo" 2>/dev/null; then
    # No FIFO available: run unfiltered rather than failing the build.
    env CLANG_MODULE_CACHE_PATH="$MODULE_CACHE" SWIFT_MODULECACHE_PATH="$MODULE_CACHE" \
      swift "$@" || rc=$?
    return "$rc"
  fi

  # The filter reads from the FIFO and writes to the terminal, so the noise is
  # dropped as it arrives instead of being buffered until the build ends.
  grep -vE "$SWIFT_NOISE" <"$fifo" >&2 &
  local filter_pid=$!
  exec 9>"$fifo"

  env CLANG_MODULE_CACHE_PATH="$MODULE_CACHE" SWIFT_MODULECACHE_PATH="$MODULE_CACHE" \
    swift "$@" 2>&9 || rc=$?

  # Closing fd 9 gives the filter its EOF, so it can drain and exit.
  exec 9>&-
  wait "$filter_pid" 2>/dev/null || true
  rm -f "$fifo"
  return "$rc"
}

parse_config() {
  # Prints debug / release; accepts both "release" and "--release".
  local cfg="debug"
  for a in "$@"; do
    case "$a" in
    debug) cfg="debug" ;;
    release) cfg="release" ;;
    --debug) cfg="debug" ;;
    --release) cfg="release" ;;
    *) die "unknown argument '$a' (expected: debug | release | --debug | --release)" ;;
    esac
  done
  printf '%s' "$cfg"
}

# The bundle that holds the application for a given configuration.
#
# The debug bundle gets its own name and identifier so that both can be
# installed at the same time without Launch Services confusing them.
bundle_path() {
  local cfg="$1"
  if [[ "$cfg" == "release" ]]; then
    printf '%s' "$BUILD_DIR/$APP_NAME.app"
  else
    printf '%s' "$BUILD_DIR/$APP_NAME-debug.app"
  fi
}

bundle_identifier() {
  local cfg="$1"
  if [[ "$cfg" == "release" ]]; then
    printf '%s' "$BUNDLE_ID"
  else
    printf '%s.debug' "$BUNDLE_ID"
  fi
}

# ---------- daemon state ----------
# mutagen v0.18 has no `mutagen daemon status` subcommand (only start/stop/
# register/unregister), so the state is derived from the daemon socket.
daemon_socket_exists() { [[ -S "$DAEMON_SOCKET" ]]; }

daemon_reachable() {
  daemon_socket_exists || return 1
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$DAEMON_SOCKET" <<'PY' >/dev/null 2>&1
import socket, sys
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(2)
s.connect(sys.argv[1])
s.close()
PY
    return $?
  fi
  # Without python3 the socket's existence is the best signal available.
  return 0
}

print_daemon_status() {
  if ! command -v mutagen >/dev/null 2>&1; then
    warn "mutagen CLI is not installed; the app cannot reach the daemon"
    return 0
  fi
  if ! daemon_socket_exists; then
    info "daemon    not running (no $DAEMON_SOCKET)"
    return 0
  fi
  if daemon_reachable; then
    info "daemon    running"
    local sessions
    sessions="$(mutagen sync list 2>/dev/null | sed '/^$/d' | head -8 || true)"
    if [[ -n "$sessions" ]]; then
      while IFS= read -r line; do info "          $line"; done <<<"$sessions"
    fi
  else
    info "daemon    socket present but unreachable (permission/sandbox limit, or the process exited)"
  fi
}

# ---------- source guards ----------
# The macOS 27 SDK declares `@State` as a macro and the matching SwiftUIMacros
# plugin is not part of the Command Line Tools installation, so every use of
# `@State` fails with a confusing "plugin for module 'SwiftUIMacros' not found"
# error. Catch it here and point at the supported alternative.
assert_no_state_property() {
  local hits
  hits="$(
    find "$ROOT/Sources" "$ROOT/Tools" -name '*.swift' -type f -print0 2>/dev/null |
      xargs -0 awk '{ if ($0 ~ /^[[:space:]]*(\/\/|\*)/) next; print FILENAME ":" FNR ":" $0 }' |
      grep -E '@State[[:space:]]' ||
      true
  )"
  [[ -z "$hits" ]] && return 0
  warn "@State is not compilable with the installed Command Line Tools:"
  while IFS= read -r line; do info "$line"; done <<<"$hits"
  die "replace @State with @StateObject backed by an ObservableObject"
}

# ---------- commands ----------
cmd_build() {
  local cfg
  cfg="$(parse_config "$@")"
  assert_no_state_property
  step "Building $cfg"
  if [[ "$cfg" == "release" ]]; then
    cmd_build_release
  else
    swift_run build --disable-sandbox -c "$cfg"
  fi
  ok "done -> .build/$cfg/$APP_NAME"
}

# A release build also produces a .dSYM bundle, and some restricted
# environments (sandboxes, CI containers) block dsymutil. The binary itself is
# already linked at that point, so the failure is downgraded to a warning.
# Freshness is judged by the binary's mtime so a stale binary cannot mask a
# genuine build failure.
cmd_build_release() {
  local bin="$ROOT/.build/release/$APP_NAME"
  local before=0 after=0
  [[ -x "$bin" ]] && before="$(stat -f %m "$bin" 2>/dev/null || echo 0)"

  local rc=0
  swift_run build --disable-sandbox -c release || rc=$?

  if [[ "$rc" -ne 0 ]]; then
    [[ -x "$bin" ]] && after="$(stat -f %m "$bin" 2>/dev/null || echo 0)"
    if [[ "$after" -gt "$before" ]]; then
      warn "dSYM generation was blocked by the environment (sandbox/permissions); the binary itself built fine"
      info "run './$SCRIPT_NAME build release' in a normal terminal to get a dSYM bundle"
      return 0
    fi
    return "$rc"
  fi
}

# The app is launched from a bundle rather than straight from the binary.
#
# An unbundled executable starts with a prohibited activation policy: it has
# no key window and never receives keyboard focus, so text fields cannot be
# typed into. A bundle starts with a regular policy and opens a real window.
cmd_run() {
  local cfg
  cfg="$(parse_config "$@")"
  cmd_bundle "$cfg"
  local app
  app="$(bundle_path "$cfg")"
  step "Launching $APP_NAME ($cfg)"
  info "$app"
  open -n "$app"
  ok "running"
}

# Prints what the app would show, using the very same backend pipeline the
# UI uses: daemon status, sync sessions, forwards and projects.
cmd_state() {
  local cfg="debug" target="live"
  local arg
  for arg in "$@"; do
    case "$arg" in
    demo | --demo) target="demo" ;;
    debug | release | --debug | --release) cfg="$(parse_config "$arg")" ;;
    *) die "usage: ./$SCRIPT_NAME state [debug|release|demo]" ;;
    esac
  done
  local bin="$ROOT/.build/$cfg/$APP_NAME"
  if [[ ! -x "$bin" ]]; then
    step "Building $cfg"
    cmd_build "$cfg"
  fi
  if [[ "$target" == "demo" ]]; then
    [[ -d "$DEMO_DATA_DIR" ]] || die "no demo data; run './$SCRIPT_NAME demo' first"
    step "Reading demo daemon state ($cfg)"
    info "data dir: $DEMO_DATA_DIR"
    MUTAGEN_DATA_DIRECTORY="$DEMO_DATA_DIR" MUTAGEN_APP_PROFILE=demo \
      exec "$bin" --dump-state
  fi
  step "Reading live daemon state ($cfg)"
  info "$bin --dump-state"
  info "tip: './$SCRIPT_NAME state demo' reads the isolated demo daemon"
  exec "$bin" --dump-state
}

cmd_preview() {
  local out="${1:-$PREVIEW_DIR}"
  mkdir -p "$out"
  step "Rendering UI previews -> $out"
  swift_run run --disable-sandbox -c debug RenderPreviews "$out"
  ok "previews written:"
  local f
  for f in "$out"/*.png; do
    [[ -e "$f" ]] || continue
    info "$(basename "$f")  ($(du -h "$f" | cut -f1 | tr -d ' '))"
  done
}

# ---------- demo data ----------
# The demo runs a second Mutagen daemon with its own data directory. Sessions
# are real (create, pause, terminate all work), but they are local-to-local and
# completely isolated from the user's normal daemon.
demo_mutagen() {
  MUTAGEN_DATA_DIRECTORY="$DEMO_DATA_DIR" mutagen "$@"
}

# Prints the identifier of a demo session, by name.
demo_session_id() {
  local name="$1"
  demo_mutagen sync list 2>/dev/null |
    awk -v name="$name" '
        $1 == "Name:" && $2 == name { found = 1; next }
        found && $1 == "Identifier:" { print $2; exit }
      ' ||
    true
}

seed_demo_session() {
  local name="$1" mode="$2" ignore_vcs="$3" pause="${4:-no}"
  local root="$DEMO_ROOTS/$name"
  local alpha="$root/alpha" beta="$root/beta"
  mkdir -p "$alpha/src" "$alpha/node_modules" "$alpha/.git" "$beta"
  if [[ ! -f "$alpha/src/index.html" ]]; then
    local i
    for i in 1 2 3 4 5; do
      printf 'demo file %s\n' "$i" >"$alpha/src/file-$i.txt"
    done
    printf '<h1>Mutagen demo</h1>\n' >"$alpha/src/index.html"
    printf 'this folder is ignored\n' >"$alpha/node_modules/ignored.js"
    printf 'vcs metadata is ignored\n' >"$alpha/.git/config"
    printf 'logs are ignored\n' >"$alpha/debug.log"
  fi

  # `grep -q` closes the pipe early, and `pipefail` would then treat a
  # successful match as a failure because the producer received SIGPIPE.
  # Read the whole list instead.
  local existing_name
  existing_name="$(demo_mutagen sync list 2>/dev/null | grep -F "Name: $name" || true)"
  if [[ -n "$existing_name" ]]; then
    if [[ "$pause" == "pause" ]]; then
      local existing
      existing="$(demo_session_id "$name")"
      [[ -n "$existing" ]] && demo_mutagen sync pause "$existing" >/dev/null 2>&1 || true
    fi
    return 0
  fi

  local -a args=(sync create --name="$name" --mode="$mode")
  [[ "$ignore_vcs" == "1" ]] && args+=(--ignore-vcs)
  args+=(--ignore=node_modules --ignore='*.log' "$alpha" "$beta")
  demo_mutagen "${args[@]}" >/dev/null
  if [[ "$pause" == "pause" ]]; then
    local id
    id="$(demo_session_id "$name")"
    if [[ -n "$id" ]]; then
      demo_mutagen sync pause "$id" >/dev/null 2>&1 || true
    fi
  fi
}

# Creates a paused session with arbitrary endpoint URLs. Paused sessions do
# not connect, so this produces safe SSH/Docker UI fixtures without requiring
# a reachable host or a running container.
seed_demo_url_session() {
  local name="$1" alpha="$2" beta="$3"
  local existing
  existing="$(demo_mutagen sync list 2>/dev/null | grep -F "Name: $name" || true)"
  if [[ -n "$existing" ]]; then
    return 0
  fi
  demo_mutagen sync create --paused --name="$name" "$alpha" "$beta" >/dev/null
}

# Creates a paused forwarding session with arbitrary endpoint URLs. Paused
# sessions never bind a listener, so the demo can show SSH and Docker
# forwarding rows without occupying ports or needing a reachable host.
seed_demo_forward_session() {
  local name="$1" source="$2" destination="$3"
  local existing
  existing="$(demo_mutagen forward list 2>/dev/null | grep -F "Name: $name" || true)"
  if [[ -n "$existing" ]]; then
    return 0
  fi
  demo_mutagen forward create --paused --name="$name" "$source" "$destination" >/dev/null
}

# Writes the demo projects and registers their parent directory in the demo
# profile's local store, which is where the app remembers extra project search
# roots. The file is merged rather than replaced so repeated demo runs keep any
# aliases or archived sessions created from the app.
seed_demo_projects() {
  local aurora="$DEMO_PROJECTS/aurora"
  local design="$DEMO_PROJECTS/design-system"
  mkdir -p "$aurora" "$design"

  cat >"$aurora/mutagen.yml" <<YAML
sync:
  aurora-code:
    mode: "two-way-safe"
    alpha: "$DEMO_ROOTS/demo-website/alpha"
    beta: "$DEMO_ROOTS/demo-website/beta"
    ignore:
      vcs: true
      paths:
        - "node_modules"
        - "*.log"
forward:
  aurora-web:
    source: "tcp:localhost:18080"
    destination: "deploy@demo.example.com:22:tcp:localhost:80"
YAML

  cat >"$design/mutagen.yml" <<YAML
sync:
  design-tokens:
    mode: "one-way-safe"
    alpha: "$DEMO_ROOTS/demo-assets/alpha"
    beta: "$DEMO_ROOTS/demo-assets/beta"
YAML

  mkdir -p "$(dirname "$DEMO_LOCAL_STORE")"
  /usr/bin/python3 - "$DEMO_LOCAL_STORE" "$DEMO_PROJECTS" <<'PY'
import json
import os
import sys

path, directory = sys.argv[1], sys.argv[2]
contents = {}
try:
    with open(path, encoding="utf-8") as handle:
        loaded = json.load(handle)
    if isinstance(loaded, dict):
        contents = loaded
except (OSError, ValueError):
    pass

contents.setdefault("aliases", {})
contents.setdefault("archived", [])
directories = contents.get("projectDirectories") or []
if directory not in directories:
    directories.append(directory)
contents["projectDirectories"] = directories

temporary = path + ".tmp"
with open(temporary, "w", encoding="utf-8") as handle:
    json.dump(contents, handle, indent=2, sort_keys=True)
os.replace(temporary, path)
PY

  # One project is started pre-paused so the Projects page shows a running
  # project with its sessions; the other stays configured but stopped.
  if [[ ! -f "$aurora/mutagen.yml.lock" ]]; then
    demo_mutagen project start --paused --project-file "$aurora/mutagen.yml" \
      >/dev/null 2>&1 || warn "unable to start demo project aurora"
  fi
}

seed_demo_data() {
  step "Seeding demo sessions"
  mkdir -p "$DEMO_DATA_DIR" "$DEMO_ROOTS"
  demo_mutagen daemon start >/dev/null 2>&1 || true
  seed_demo_session "demo-website" "two-way-safe" 1
  seed_demo_session "demo-assets" "one-way-safe" 0
  seed_demo_session "demo-build" "two-way-safe" 1
  seed_demo_session "demo-notes" "two-way-resolved" 1 pause

  # Protocol matrix. These are paused on purpose: the remote endpoints are
  # synthetic, so the rows exercise the SSH/Docker UI without network access.
  seed_demo_url_session \
    "demo-ssh-ssh" "user@example.com:/srv/alpha" "user2@example.net:/srv/beta"
  seed_demo_url_session \
    "demo-ssh-local" "user@example.com:/srv/alpha" "/tmp/mutagen-demo-ssh-local"
  seed_demo_url_session \
    "demo-local-ssh" "/tmp/mutagen-demo-local-ssh" "user@example.com:/srv/beta"
  seed_demo_url_session \
    "demo-docker-local" "docker://demo-alpha/var/www" "/tmp/mutagen-demo-docker-local"
  seed_demo_url_session \
    "demo-local-docker" "/tmp/mutagen-demo-local-docker" "docker://demo-beta/var/www"
  seed_demo_url_session \
    "demo-docker-docker" "docker://demo-alpha/var/www" "docker://demo-beta/var/www"
  seed_demo_url_session \
    "demo-ssh-docker" "user@example.com:/srv/alpha" "docker://demo-beta/var/www"
  seed_demo_url_session \
    "demo-docker-ssh" "docker://demo-alpha/var/www" "user@example.net:/srv/beta"

  seed_demo_forward_session \
    "demo-postgres" "tcp:localhost:15432" "deploy@prod-01.acme.dev:22:tcp:localhost:5432"
  seed_demo_forward_session \
    "demo-grafana" "tcp:localhost:13000" "deploy@prod-01.acme.dev:22:tcp:localhost:3000"
  seed_demo_forward_session \
    "demo-redis" "tcp:localhost:16379" "docker://aurora-cache:tcp:localhost:6379"

  seed_demo_projects

  info "data dir: $DEMO_DATA_DIR"
  info "protocol matrix: 8 paused synthetic SSH/Docker sessions"
  info "forwarding: 3 paused sessions (SSH and Docker)"
  info "projects: 2 (aurora running paused, design-system stopped)"
  local listing
  listing="$(demo_mutagen sync list 2>/dev/null | grep -E '^Name:' | sed 's/^Name: //' || true)"
  if [[ -n "$listing" ]]; then
    while IFS= read -r line; do info "session  $line"; done <<<"$listing"
  fi
  listing="$(demo_mutagen forward list 2>/dev/null | grep -E '^Name:' | sed 's/^Name: //' || true)"
  if [[ -n "$listing" ]]; then
    while IFS= read -r line; do info "forward  $line"; done <<<"$listing"
  fi
}

cmd_demo() {
  local action="${1:-start}"
  case "$action" in
  stop)
    command -v mutagen >/dev/null 2>&1 || die "mutagen CLI is not installed"
    if [[ -d "$DEMO_DATA_DIR" ]]; then
      step "Stopping demo daemon"
      MUTAGEN_DATA_DIRECTORY="$DEMO_DATA_DIR" mutagen daemon stop >/dev/null 2>&1 || true
      ok "demo daemon stopped"
    else
      info "no demo data at $DEMO_DIR"
    fi
    ;;
  clean)
    if command -v mutagen >/dev/null 2>&1 && [[ -d "$DEMO_DATA_DIR" ]]; then
      MUTAGEN_DATA_DIRECTORY="$DEMO_DATA_DIR" mutagen daemon stop >/dev/null 2>&1 || true
    fi
    local demo_app
    demo_app="$(bundle_path debug)"
    pkill -f "$demo_app/Contents/MacOS/$APP_NAME" >/dev/null 2>&1 || true
    step "Removing demo data"
    rm -rf "$DEMO_DIR"
    rm -f "$DEMO_LOCAL_STORE" 2>/dev/null || true
    ok "removed $DEMO_DIR"
    ;;
  start)
    command -v mutagen >/dev/null 2>&1 || die "mutagen CLI is not installed"
    seed_demo_data
    cmd_bundle debug
    local app
    app="$(bundle_path debug)"
    pkill -f "$app/Contents/MacOS/$APP_NAME" >/dev/null 2>&1 || true
    sleep 1
    step "Launching demo app"
    info "isolated daemon: $DEMO_DATA_DIR"
    info "inspect state: ./$SCRIPT_NAME state demo"
    open -n "$app" --args --data-directory "$DEMO_DATA_DIR" --profile demo
    ok "running"
    ;;
  state)
    cmd_state demo
    ;;
  *)
    die "usage: ./$SCRIPT_NAME demo [start|stop|clean|state]"
    ;;
  esac
}

# Runs the demo seeding path against a throwaway daemon and asserts the
# expected sync, forwarding and project data. This is the integration check
# that complements the dependency-free unit tests.
cmd_smoke() {
  command -v mutagen >/dev/null 2>&1 || die "mutagen CLI is not installed"
  DEMO_DIR="$ROOT/build/smoke"
  DEMO_DATA_DIR="$DEMO_DIR/data"
  DEMO_ROOTS="$DEMO_DIR/roots"
  DEMO_PROJECTS="$DEMO_DIR/projects"
  DEMO_LOCAL_STORE="$HOME/Library/Application Support/MutagenApp/local-store-smoke.json"
  trap "demo_mutagen daemon stop >/dev/null 2>&1 || true; rm -rf '$DEMO_DIR'; rm -f '$DEMO_LOCAL_STORE'" EXIT

  seed_demo_data >/dev/null

  local sync_count forward_count project_count
  sync_count="$(demo_mutagen sync list 2>/dev/null | grep -c '^Name:' || true)"
  forward_count="$(demo_mutagen forward list 2>/dev/null | grep -c '^Name:' || true)"
  project_count="$(find "$DEMO_PROJECTS" -name mutagen.yml -type f | wc -l | tr -d ' ')"

  [[ "$sync_count" == "13" ]] || die "expected 13 sync sessions, got $sync_count"
  [[ "$forward_count" == "4" ]] || die "expected 4 forwarding sessions, got $forward_count"
  [[ "$project_count" == "2" ]] || die "expected 2 project files, got $project_count"
  ok "smoke passed: $sync_count sync, $forward_count forwards, $project_count projects"
}

cmd_fixtures() {
  local cfg
  cfg="$(parse_config "$@")"
  cmd_bundle "$cfg"
  step "Launching with bundled sample data"
  open -n "$(bundle_path "$cfg")" --args --fixtures --profile fixtures
  ok "running"
}

cmd_bundle() {
  local cfg
  cfg="$(parse_config "$@")"
  cmd_build "$cfg"
  local app
  app="$(bundle_path "$cfg")"
  local identifier
  identifier="$(bundle_identifier "$cfg")"
  local bundle_name="Mutagen"
  if [[ "$cfg" != "release" ]]; then
    bundle_name="Mutagen Debug"
  fi
  step "Packaging $app"
  rm -rf "$app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  cp "$ROOT/.build/$cfg/$APP_NAME" "$app/Contents/MacOS/$APP_NAME"
  # SwiftPM resource bundles (branding images) must travel with the app.
  # AppArtwork resolves these from Contents/Resources without calling
  # Bundle.module (which fatalErrors on classic swift-build accessors).
  local resource_bundle bundle_count=0
  shopt -s nullglob
  for resource_bundle in "$ROOT/.build/$cfg/"*.bundle; do
    ditto "$resource_bundle" "$app/Contents/Resources/$(basename "$resource_bundle")"
    bundle_count=$((bundle_count + 1))
  done
  shopt -u nullglob
  if [[ "$bundle_count" -eq 0 ]]; then
    die "no SwiftPM *.bundle found under .build/$cfg — branding resources would crash at launch"
  fi
  if [[ ! -e "$app/Contents/Resources/MutagenApp_MutagenUI.bundle" ]]; then
    die "MutagenApp_MutagenUI.bundle missing from Contents/Resources after packaging"
  fi
  if [[ -f "$ROOT/Resources/Branding/AppIcon.icns" ]]; then
    cp "$ROOT/Resources/Branding/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"
  fi
  cat >"$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>            <string>en</string>
  <key>CFBundleExecutable</key>                  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>                  <string>$identifier</string>
  <key>CFBundleInfoDictionaryVersion</key>       <string>6.0</string>
  <key>CFBundleName</key>                        <string>$bundle_name</string>
  <key>CFBundleDisplayName</key>                 <string>$bundle_name</string>
  <key>CFBundleIconFile</key>                    <string>AppIcon</string>
  <key>CFBundleIconName</key>                    <string>AppIcon</string>
  <key>CFBundlePackageType</key>                 <string>APPL</string>
  <key>CFBundleShortVersionString</key>          <string>$APP_VERSION</string>
  <key>CFBundleVersion</key>                     <string>$APP_BUILD</string>
  <key>LSMinimumSystemVersion</key>              <string>14.0</string>
  <key>LSApplicationCategoryType</key>           <string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key>             <true/>
  <key>NSSupportsAutomaticTermination</key>      <true/>
  <key>NSSupportsSuddenTermination</key>         <true/>
</dict>
</plist>
PLIST
  plutil -lint "$app/Contents/Info.plist" >/dev/null
  sign_app "$app"
  ok "created $app"
  info "open \"$app\""
}

sign_app() {
  local app="$1"
  command -v codesign >/dev/null 2>&1 || {
    warn "codesign not available; leaving unsigned"
    return 0
  }

  if [[ -n "$CODESIGN_IDENTITY" ]]; then
    step "Signing with Developer ID"
    local entitlements_args=()
    if [[ -f "$ENTITLEMENTS" ]]; then
      entitlements_args=(--entitlements "$ENTITLEMENTS")
    fi
    codesign --force --options runtime --timestamp \
      "${entitlements_args[@]}" \
      --sign "$CODESIGN_IDENTITY" "$app"
    codesign --verify --deep --strict "$app"
    ok "signed with $CODESIGN_IDENTITY"
  else
    # Ad-hoc signature keeps local/CI bundles launchable without a certificate.
    codesign --force --sign - "$app" >/dev/null 2>&1 || warn "ad-hoc signing failed"
    info "ad-hoc signature (set CODESIGN_IDENTITY for distribution)"
  fi
}

notarize_app() {
  local app="$1"
  if [[ -z "$APPLE_ID" || -z "$APPLE_TEAM_ID" || -z "$APPLE_APP_SPECIFIC_PASSWORD" ]]; then
    warn "skipping notarization (APPLE_ID / APPLE_TEAM_ID / APPLE_APP_SPECIFIC_PASSWORD not set)"
    return 0
  fi
  if [[ -z "$CODESIGN_IDENTITY" ]]; then
    warn "skipping notarization without CODESIGN_IDENTITY"
    return 0
  fi

  step "Notarizing $app"
  local zip
  zip="$(mktemp -t MutagenNotarizeXXXXXX).zip"
  ditto -c -k --keepParent "$app" "$zip"
  xcrun notarytool submit "$zip" \
    --apple-id "$APPLE_ID" \
    --team-id "$APPLE_TEAM_ID" \
    --password "$APPLE_APP_SPECIFIC_PASSWORD" \
    --wait
  xcrun stapler staple "$app"
  spctl --assess --type execute --verbose "$app" || warn "spctl assessment reported a warning"
  rm -f "$zip"
  ok "notarized"
}

cmd_dmg() {
  local cfg
  cfg="$(parse_config "${1:-release}")"
  local app
  app="$(bundle_path "$cfg")"
  [[ -d "$app" ]] || die "missing $app — run ./$SCRIPT_NAME bundle $cfg first"

  mkdir -p "$DIST_DIR"
  local version="$APP_VERSION"
  local dmg="$DIST_DIR/MutagenApp-${version}.dmg"
  local stage
  stage="$(mktemp -d -t MutagenDMG)"
  step "Building DMG $dmg"
  cp -R "$app" "$stage/Mutagen.app"
  ln -s /Applications "$stage/Applications"
  rm -f "$dmg"
  hdiutil create -volname "Mutagen" -srcfolder "$stage" -ov -format UDZO "$dmg" >/dev/null
  shasum -a 256 "$dmg" >"$dmg.sha256"
  rm -rf "$stage"
  ok "created $dmg"
}

cmd_release_artifacts() {
  local version="${1:-$APP_VERSION}"
  version="${version#v}"
  [[ "$version" =~ ^[0-9]+(\.[0-9]+){1,3}$ ]] ||
    die "usage: ./$SCRIPT_NAME release-artifacts <version>  (e.g. 0.2.0)"
  APP_VERSION="$version"
  export APP_VERSION

  cmd_check release
  cmd_bundle release
  local app
  app="$(bundle_path release)"
  notarize_app "$app"

  mkdir -p "$DIST_DIR"
  local zip="$DIST_DIR/MutagenApp-${APP_VERSION}.zip"
  step "Writing release artifacts to $DIST_DIR"
  rm -f "$zip" "$zip.sha256"
  ditto -c -k --keepParent "$app" "$zip"
  shasum -a 256 "$zip" >"$zip.sha256"
  cmd_dmg release
  ok "release artifacts ready in $DIST_DIR"
}

cmd_open() {
  local cfg
  cfg="$(parse_config "$@")"
  cmd_bundle "$cfg"
  local app
  app="$(bundle_path "$cfg")"
  step "Opening $app"
  open "$app"
}

cmd_test() {
  if [[ ! -d "$ROOT/Tests" ]]; then
    warn "no Tests/ directory yet, skipping"
    return 0
  fi
  step "Running tests"
  # The Command Line Tools installation has no XCTest and no Swift Testing
  # macro plugin, so the suite is a self-contained executable. A non-zero exit
  # status still fails the script.
  swift_run run --disable-sandbox -c debug MutagenCoreChecks
  ok "tests passed"
}

# CI entry point: tests first, then a build of the requested configuration.
cmd_check() {
  cmd_test
  cmd_build "$@"
  ok "check passed"
}

cmd_fmt() {
  local bin=""
  local check=0
  case "${1:-}" in
  "") ;;
  --check | check) check=1 ;;
  *) die "usage: ./$SCRIPT_NAME fmt [--check]" ;;
  esac
  if command -v swift-format >/dev/null 2>&1; then
    bin="$(command -v swift-format)"
  elif xcrun --find swift-format >/dev/null 2>&1; then
    bin="$(xcrun --find swift-format)"
  else
    die "swift-format is required: xcrun --find swift-format, or brew install swift-format"
  fi
  if [[ "$check" == "1" ]]; then
    step "Checking formatting of Sources/, Tests, and Tools/"
    "$bin" lint --strict --recursive Sources Tests Tools
  else
    step "Formatting Sources/, Tests, and Tools/"
    "$bin" format --in-place --recursive Sources Tests Tools
  fi
  ok "sources formatted"
}

cmd_clean() {
  step "Cleaning build artifacts"
  rm -rf "$ROOT/.build" "$BUILD_DIR"
  ok "removed .build/ and build/"
}

cmd_status() {
  step "Environment"
  info "macOS      $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
  info "Swift      $(swift --version 2>&1 | sed -n 's/.*Swift version \([0-9.]*\).*/\1/p' | head -1)"
  info "Xcode CLT  $(xcode-select -p 2>/dev/null || echo 'not installed')"
  info "Go         $(go version 2>/dev/null | awk '{print $3}' || echo 'not installed')"
  info "mutagen    $(mutagen --version 2>/dev/null || echo 'CLI not installed')"

  step "Build artifacts"
  local c
  for c in debug release; do
    if [[ -x "$ROOT/.build/$c/$APP_NAME" ]]; then
      info "$c  $ROOT/.build/$c/$APP_NAME  ($(du -h "$ROOT/.build/$c/$APP_NAME" | cut -f1 | tr -d ' '))"
    else
      info "$c  (not built)"
    fi
  done

  step "mutagen daemon"
  print_daemon_status
}

cmd_daemon() {
  command -v mutagen >/dev/null 2>&1 || die "mutagen CLI is not installed"
  case "${1:-status}" in
  start)
    step "Starting daemon"
    mutagen daemon start
    ok "started"
    ;;
  stop)
    step "Stopping daemon"
    mutagen daemon stop
    ok "stopped"
    ;;
  status)
    step "Daemon status"
    print_daemon_status
    ;;
  list)
    step "Session list"
    mutagen sync list
    ;;
  *) die "usage: ./$SCRIPT_NAME daemon [start|stop|status|list]" ;;
  esac
}

cmd_bridge() {
  local cfg
  cfg="$(parse_config "$@")"
  if [[ ! -d "$ROOT/bridge" ]]; then
    die "no bridge/ directory yet (the Go <-> daemon bridge has not been written)"
  fi
  command -v go >/dev/null 2>&1 || die "go not found"
  step "Building Go bridge ($cfg)"
  local flags=()
  [[ "$cfg" == "release" ]] && flags+=("-trimpath")
  (cd "$ROOT/bridge" && go build "${flags[@]}" -o "$BUILD_DIR/mutagen-bridge" .)
  ok "created $BUILD_DIR/mutagen-bridge"
}

print_help() {
  cat <<HELP
Mutagen macOS app — developer script

  ./$SCRIPT_NAME help                             Show this help
  ./$SCRIPT_NAME build [debug|release]            Build the app (debug by default)
  ./$SCRIPT_NAME run   [debug|release]            Build, package and launch the app
  ./$SCRIPT_NAME preview [dir]                    Render the UI preview images
  ./$SCRIPT_NAME bundle [debug|release]           Package the app as an .app bundle
  ./$SCRIPT_NAME open   [debug|release]           Package the app and open it
  ./$SCRIPT_NAME test                             Run the test suite
  ./$SCRIPT_NAME check [debug|release]            Run the tests and build the app
  ./$SCRIPT_NAME fmt [--check]                    Format (or check) the sources with swift-format
  ./$SCRIPT_NAME clean                            Remove .build/ and build/
  ./$SCRIPT_NAME status                           Show environment, artifacts and daemon state
  ./$SCRIPT_NAME state [debug|release|demo]       Print the daemon state the app reads
  ./$SCRIPT_NAME daemon [start|stop|status|list]  Control the mutagen daemon
  ./$SCRIPT_NAME demo [start|stop|clean]          Run an isolated demo daemon with seeded sessions
  ./$SCRIPT_NAME smoke                            Run an isolated sync/forward/project smoke test
  ./$SCRIPT_NAME fixtures [debug|release]         Launch with bundled sample data (no daemon writes)
  ./$SCRIPT_NAME bridge [debug|release]           Build the Go bridge (talks to the daemon)
  ./$SCRIPT_NAME dmg [debug|release]              Package a drag-and-drop DMG into build/dist/
  ./$SCRIPT_NAME release-artifacts <version>      Signed/notarized zip + dmg when credentials exist

Examples:
  ./$SCRIPT_NAME build release                    # release build
  ./$SCRIPT_NAME build --release                  # same thing
  ./$SCRIPT_NAME run                              # build, package and launch (debug)
  ./$SCRIPT_NAME run release                      # build, package and launch (release)
  ./$SCRIPT_NAME preview                          # previews -> build/previews
  ./$SCRIPT_NAME open                             # package and open the .app
  ./$SCRIPT_NAME demo                             # isolated daemon + sync/forward/project demo data
  ./$SCRIPT_NAME demo clean                       # stop and remove the demo daemon/data
  ./$SCRIPT_NAME state demo                       # inspect the isolated demo daemon
  ./$SCRIPT_NAME smoke                            # integration smoke test for demo data
  ./$SCRIPT_NAME fixtures                         # bundled sample data, no daemon writes
  ./$SCRIPT_NAME check release                    # CI: tests + release build
  ./$SCRIPT_NAME release-artifacts 0.2.0          # zip + dmg (+ notarize if configured)

Notes:
  SwiftPM's progress bar stays attached to the terminal and refreshes in place
  instead of scrolling. Diagnostics and warnings are still shown.
  "run" launches the app from a bundle, because an unbundled executable has
  no key window and cannot receive keyboard input.

Data source:
  The app reads the live local Mutagen daemon in every build configuration.
  Set MUTAGEN_APP_DATA_SOURCE=fixtures to run against the bundled sample data.
  The demo command uses a separate data directory under build/demo and never
  touches the sessions in ~/.mutagen.
HELP
}

# ---------- dispatch ----------
case "${1:-help}" in
help | -h | --help) print_help ;;
build)
  shift
  cmd_build "$@"
  ;;
run)
  shift
  cmd_run "$@"
  ;;
preview | render)
  shift
  cmd_preview "$@"
  ;;
bundle)
  shift
  cmd_bundle "$@"
  ;;
open)
  shift
  cmd_open "$@"
  ;;
test)
  shift
  cmd_test "$@"
  ;;
check | verify)
  shift
  cmd_check "$@"
  ;;
fmt | format)
  shift
  cmd_fmt "$@"
  ;;
clean)
  shift
  cmd_clean "$@"
  ;;
status)
  shift
  cmd_status "$@"
  ;;
state | dump)
  shift
  cmd_state "$@"
  ;;
daemon)
  shift
  cmd_daemon "$@"
  ;;
demo)
  shift
  cmd_demo "$@"
  ;;
smoke)
  shift
  cmd_smoke "$@"
  ;;
fixtures | fixture)
  shift
  cmd_fixtures "$@"
  ;;
bridge)
  shift
  cmd_bridge "$@"
  ;;
dmg)
  shift
  cmd_dmg "$@"
  ;;
release-artifacts | release_artifacts | dist)
  shift
  cmd_release_artifacts "$@"
  ;;
*) die "unknown command '$1' (try './$SCRIPT_NAME help')" ;;
esac

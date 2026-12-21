#!/usr/bin/env bash
# =============================================================================
#  NeuroLang one-step local installer (macOS / Linux / Windows via WSL)
#
#  Unofficial helper script; see README.md next to it.
#  NeuroLang itself: https://github.com/NeuroLang/NeuroLang  (docs: https://neurolang.github.io)
#
#  After installation, the NeuroLang web page runs as a background service that
#  starts automatically at login. Bookmark http://127.0.0.1:8766 and open it any
#  time to ask questions using your own subscription.
#
#  Choose one AI assistant:
#    claude   your own Claude subscription (sign in through Claude Code,
#             e.g. Stanford Claude for Education)
#    chatgpt  your own ChatGPT subscription (sign in through the Codex CLI,
#             e.g. Stanford ChatGPT Edu)  [EXPERIMENTAL]
#    apikey   no subscription; enter your own key in the web page's API key form
#             (OpenAI / Anthropic / Stanford AI API Gateway)
#
#  Usage:
#    bash install-neurolang.sh                      # interactive, follow the prompts
#    bash install-neurolang.sh --assistant claude   # choose directly
#    bash install-neurolang.sh --help               # all options
#
#  Running this script again = updating (it reuses your previous choices;
#  command-line options override them).
#  For your own use on this computer only: the page listens on 127.0.0.1;
#  do not open it to the network.
# =============================================================================
set -euo pipefail

STATE_FILE="$HOME/.config/neurolang/installer.env"
LLM_CONFIG="$HOME/.config/neurolang/llm.yaml"
REPO_URL="https://github.com/NeuroLang/NeuroLang.git"

# ---------- Defaults (previous choices are reused if recorded) ----------
ASSISTANT=""
NL_DIR="$HOME/NeuroLang"
DATA_DIR="$HOME/neurolang_data"
ENGINE="neurosynth_disconnectome7t"
PORT="8766"
EMBEDDINGS="no"
CLAUDE_MODEL="sonnet"
CODEX_MODEL=""
SERVICE="yes"
ASSUME_YES="no"
# shellcheck disable=SC1090
[ -f "$STATE_FILE" ] && . "$STATE_FILE"

usage() {
  cat <<'EOF'
Usage: bash install-neurolang.sh [options]

  --assistant claude|chatgpt|apikey  choose the AI assistant (asked interactively if omitted)
  --dir DIR             where to put the NeuroLang code (default ~/NeuroLang)
  --data-dir DIR        where to put the data (default ~/neurolang_data; needs a few GB)
  --engine NAME|all     engine offered by the page (default neurosynth_disconnectome7t;
                        "all" offers every engine, but the first preparation takes longer)
  --port N              port of the web page (default 8766)
  --embeddings          also install semantic search over abstracts (torch etc.; large;
                        not installed by default)
  --claude-model NAME   Claude model: sonnet / opus / haiku (default sonnet)
  --codex-model NAME    model for ChatGPT mode (default: Codex's default model)
  --no-service          do not install the background service; only create a manual launcher
  --service             re-enable the background service (overrides an earlier --no-service)
  --uninstall-service   remove the background service and exit (code and data are kept)
  -y, --yes             accept all defaults (unattended)
  -h, --help            show this help
EOF
}

# ---------- Output helpers ----------
if [ -t 1 ]; then B=$'\033[1m'; G=$'\033[32m'; Y=$'\033[33m'; R=$'\033[31m'; N=$'\033[0m'
else B=""; G=""; Y=""; R=""; N=""; fi
step() { printf '\n%s==> %s%s\n' "$B" "$*" "$N"; }
info() { printf '    %s\n' "$*"; }
ok()   { printf '    %s✔ %s%s\n' "$G" "$*" "$N"; }
warn() { printf '    %s! %s%s\n' "$Y" "$*" "$N"; }
die()  { printf '\n%s✘ %s%s\n' "$R" "$*" "$N" >&2; exit 1; }
interactive() { [ "$ASSUME_YES" = "no" ] && [ -t 0 ]; }
confirm() {  # confirm "question" default(Y/N)
  local q="$1" def="${2:-Y}" ans
  if ! interactive; then [ "$def" = "Y" ]; return; fi
  read -r -p "    $q [$( [ "$def" = Y ] && echo 'Y/n' || echo 'y/N')] " ans || true
  ans="${ans:-$def}"; [[ "$ans" =~ ^[Yy] ]]
}

# ---------- Parse options ----------
UNINSTALL="no"
while [ $# -gt 0 ]; do
  case "$1" in
    --assistant)    ASSISTANT="${2:?}"; shift ;;
    --dir)          NL_DIR="${2:?}"; shift ;;
    --data-dir)     DATA_DIR="${2:?}"; shift ;;
    --engine)       ENGINE="${2:?}"; shift ;;
    --port)         PORT="${2:?}"; shift ;;
    --embeddings)   EMBEDDINGS="yes" ;;
    --claude-model) CLAUDE_MODEL="${2:?}"; shift ;;
    --codex-model)  CODEX_MODEL="${2:?}"; shift ;;
    --no-service)   SERVICE="no" ;;
    --service)      SERVICE="yes" ;;
    --uninstall-service) UNINSTALL="yes" ;;
    -y|--yes)       ASSUME_YES="yes" ;;
    -h|--help)      usage; exit 0 ;;
    *) usage; die "Unknown option: $1" ;;
  esac
  shift
done

# ---------- Environment checks ----------
OS="$(uname -s)"
IS_WSL="no"
case "$OS" in
  Darwin) PLATFORM="mac" ;;
  Linux)  PLATFORM="linux"; grep -qi microsoft /proc/version 2>/dev/null && IS_WSL="yes" ;;
  *) die "Unsupported system: $OS. On Windows, install WSL (Ubuntu) first and run this script in the WSL terminal." ;;
esac
[ "$(id -u)" -eq 0 ] && die "Please do not run this as root / with sudo. Run it from your normal user account."
export PATH="$HOME/.local/bin:$PATH"

mkdir -p "$(dirname "$STATE_FILE")"
case "$DATA_DIR" in /*) ;; *) DATA_DIR="$PWD/$DATA_DIR" ;; esac
case "$NL_DIR"   in /*) ;; *) NL_DIR="$PWD/$NL_DIR" ;; esac

SERVICE_FILE_MAC="$HOME/Library/LaunchAgents/org.neurolang.repl.plist"
SERVICE_FILE_LINUX="$HOME/.config/systemd/user/neurolang-repl.service"
service_installed() { [ -f "$SERVICE_FILE_MAC" ] || [ -f "$SERVICE_FILE_LINUX" ]; }

run_serve() {  # run neurolang-repl-serve in the checkout with the right extras
  (cd "$NL_DIR" && uv run $EXTRAS neurolang-repl-serve "$@")
}

if [ "$UNINSTALL" = "yes" ]; then
  [ -d "$NL_DIR" ] || die "Cannot find $NL_DIR"
  EXTRAS="--extra apps --extra tui --extra llm"
  run_serve --daemon remove && ok "Background service removed (code is in $NL_DIR, data in $DATA_DIR; delete them manually if you wish)"
  exit 0
fi

# Make sure new terminals can find uv, claude and codex (installed in ~/.local/bin)
ensure_path_in_shell_rc() {
  local rc candidates line='export PATH="$HOME/.local/bin:$PATH"'
  case "$(basename "${SHELL:-}")" in
    zsh)  candidates="$HOME/.zshrc $HOME/.zprofile" ;;
    bash) if [ "$PLATFORM" = mac ]; then candidates="$HOME/.bash_profile $HOME/.profile"
          else candidates="$HOME/.bashrc $HOME/.profile"; fi ;;
    *)    return 0 ;;
  esac
  # Already set up in any of them? Then nothing to do.
  for rc in $candidates; do grep -qs '\.local/bin' "$rc" && return 0; done
  # Write to the first file we are allowed to write (a root-owned file is skipped).
  for rc in $candidates; do
    if { [ ! -e "$rc" ] || [ -w "$rc" ]; } && \
       { printf '\n# Added by install-neurolang.sh\n%s\n' "$line" >> "$rc"; } 2>/dev/null; then
      info "Added ~/.local/bin to your PATH in $rc (takes effect in new terminals)"
      return 0
    fi
  done
  warn "Could not write to $candidates (owned by another user?)."
  warn "Fix with:  sudo chown \"\$(whoami)\" $candidates   then run this script again."
  return 0
}
ensure_path_in_shell_rc

for cmd in git curl; do
  command -v "$cmd" >/dev/null 2>&1 || {
    [ "$PLATFORM" = mac ] && die "$cmd is missing. Run  xcode-select --install  first, then try again."
    die "$cmd is missing. Install it first (Ubuntu: sudo apt install -y $cmd), then try again."
  }
done

# ---------- 1. Choose the AI assistant ----------
step "1/7 Choose the AI assistant"
if [ -z "$ASSISTANT" ]; then
  if ! interactive; then die "In unattended mode, choose the assistant with --assistant claude|chatgpt|apikey"; fi
  cat <<'EOF'
    1) Claude subscription   - sign in through Claude Code
                               (Stanford Claude for Education, or personal Pro/Max)
    2) ChatGPT subscription  - sign in through the Codex CLI
                               (Stanford ChatGPT Edu, or personal Plus/Pro)  [EXPERIMENTAL]
    3) API key               - no subscription; enter your own key in the web page later
                               (billed by usage)
EOF
  read -r -p "    Your choice [1/2/3]: " choice
  case "$choice" in 1) ASSISTANT=claude ;; 2) ASSISTANT=chatgpt ;; 3) ASSISTANT=apikey ;;
    *) die "Invalid choice" ;; esac
fi
case "$ASSISTANT" in claude|chatgpt|apikey) ok "Assistant: $ASSISTANT" ;;
  *) die "--assistant must be claude, chatgpt or apikey" ;; esac

EXTRAS="--extra apps --extra tui --extra llm"
[ "$ASSISTANT" = claude ] && EXTRAS="$EXTRAS --extra claude"
[ "$EMBEDDINGS" = yes ] && EXTRAS="$EXTRAS --extra embeddings"

# ---------- 2. uv ----------
step "2/7 Install uv (Python environment manager; it provides Python 3.12+ automatically)"
if command -v uv >/dev/null 2>&1; then
  ok "Already installed: $(uv --version)"
else
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"; hash -r
  command -v uv >/dev/null 2>&1 || die "uv still cannot be found after installation. Open a new terminal and run this script again."
  ok "Installed: $(uv --version)"
fi

# ---------- 3. Code ----------
step "3/7 Get the NeuroLang code -> $NL_DIR"
if [ -d "$NL_DIR/.git" ]; then
  if git -C "$NL_DIR" pull --ff-only --quiet; then ok "Updated to the latest version"
  else warn "Could not update automatically (local changes?); continuing with the existing code"; fi
elif [ -e "$NL_DIR" ]; then
  die "$NL_DIR exists but is not a NeuroLang repository. Choose another location with --dir."
else
  git clone --quiet "$REPO_URL" "$NL_DIR"; ok "Cloned"
fi
info "Version: $(git -C "$NL_DIR" log -1 --format='%h %cd' --date=short)"

# ---------- 4. Subscription sign-in ----------
# Run a command with a time limit (macOS has no `timeout` command).
run_with_timeout() {
  local secs="$1" waited=0 rc=0; shift
  "$@" & local pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$waited" -ge "$secs" ]; then kill "$pid" 2>/dev/null || true; break; fi
    sleep 1; waited=$((waited + 1))
  done
  if wait "$pid" 2>/dev/null; then rc=0; else rc=$?; fi
  return "$rc"
}
TEST_PROMPT="Reply with exactly the word OK and nothing else."
CHECK_LOG="$(mktemp "${TMPDIR:-/tmp}/neurolang-check.XXXXXX")"
trap 'rm -f "$CHECK_LOG"' EXIT
# Ask the assistant a real one-word question: a saved but expired sign-in
# looks "logged in" to the status commands, yet fails here.
claude_answers() {
  run_with_timeout 120 claude -p "$TEST_PROMPT" >"$CHECK_LOG" 2>&1 && grep -qi 'ok' "$CHECK_LOG"
}
codex_answers() {
  local out; out="$(mktemp "${TMPDIR:-/tmp}/neurolang-codex-check.XXXXXX")"
  local rc=0
  if run_with_timeout 180 codex exec --ephemeral --skip-git-repo-check --sandbox read-only \
       --color never -o "$out" "$TEST_PROMPT" >"$CHECK_LOG" 2>&1 && grep -qi 'ok' "$out"; then
    rc=0; else rc=1; fi
  rm -f "$out"; return "$rc"
}
show_check_error() { tail -n 5 "$CHECK_LOG" 2>/dev/null | sed 's/^/      | /'; }

step "4/7 Prepare the AI assistant"
case "$ASSISTANT" in
claude)
  if ! command -v claude >/dev/null 2>&1; then
    info "Installing Claude Code ..."
    curl -fsSL https://claude.ai/install.sh | bash
    export PATH="$HOME/.local/bin:$PATH"; hash -r
    command -v claude >/dev/null 2>&1 || die "Claude Code still cannot be found after installation. Open a new terminal and run this script again."
  else
    info "Updating Claude Code ..."
    if claude update >/dev/null 2>&1; then :; else warn "Could not update Claude Code automatically (continuing with the installed version)"; fi
  fi
  ok "Claude Code: $(claude --version 2>/dev/null | head -1)"
  info "Checking that Claude answers (one tiny test question) ..."
  if claude_answers; then
    ok "Claude sign-in works"
  else
    info "Claude did not answer; the sign-in is missing or expired:"
    show_check_error
    info "Signing in again. Your browser will open the sign-in page:"
    info "  - Stanford users: sign in with your Stanford account (Claude for Education);"
    info "    choose SSO if the page asks for it"
    info "  - Sign in with your Claude subscription, NOT the Anthropic Console"
    info "    (the Console bills API usage)"
    interactive || die "Interactive sign-in needed: run  claude auth logout; claude auth login --claudeai  in a terminal, then try again."
    claude auth logout >/dev/null 2>&1 || true
    claude auth login --claudeai || true
    info "Checking again ..."
    if claude_answers; then ok "Claude sign-in works"
    else show_check_error; die "Claude still does not answer. Check the message above, then run this script again."; fi
  fi
  ;;
chatgpt)
  warn "ChatGPT mode is EXPERIMENTAL: NeuroLang has no built-in ChatGPT subscription support;"
  warn "this script bridges it through the Codex CLI. Codex starts once per step, so answers"
  warn "are slower than in Claude mode. If results are poor, switch to apikey mode."
  if ! command -v codex >/dev/null 2>&1; then
    info "Installing the Codex CLI ..."
    curl -fsSL https://chatgpt.com/codex/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"; hash -r
    command -v codex >/dev/null 2>&1 || die "Codex still cannot be found after installation. Open a new terminal and run this script again."
  else
    info "Updating Codex ..."
    if codex update >/dev/null 2>&1; then :; else warn "Could not update Codex automatically (continuing with the installed version)"; fi
  fi
  ok "Codex: $(codex --version 2>/dev/null | head -1)"
  info "Checking that ChatGPT answers through Codex (one tiny test question) ..."
  if codex_answers; then
    ok "ChatGPT sign-in works"
  else
    info "ChatGPT did not answer; the sign-in is missing or expired:"
    show_check_error
    info "Signing in again. Your browser will open the sign-in page; choose 'Sign in with ChatGPT'"
    info "  - Stanford users: sign in with your Stanford ChatGPT Edu account"
    interactive || die "Interactive sign-in needed: run  codex logout; codex login  in a terminal, then try again."
    codex logout >/dev/null 2>&1 || true
    codex login || true
    info "Checking again ..."
    if codex_answers; then ok "ChatGPT sign-in works"
    else show_check_error; die "ChatGPT still does not answer. Check the message above, then run this script again."; fi
  fi
  # Bridge: NeuroLang writes the conversation to its standard input;
  # it runs codex exec and prints only the final answer.
  mkdir -p "$HOME/.local/bin"
  BRIDGE_FILE="$HOME/.local/bin/neurolang-codex"
  {
    echo '#!/usr/bin/env bash'
    echo '# NeuroLang <-> Codex CLI bridge (generated by install-neurolang.sh)'
    echo '# Runs in a read-only sandbox in an empty temporary directory, saves no session,'
    echo '# and writes only the final answer to standard output.'
    echo 'set -euo pipefail'
    [ -n "$CODEX_MODEL" ] && printf 'export NEUROLANG_CODEX_MODEL="${NEUROLANG_CODEX_MODEL:-%s}"\n' "$CODEX_MODEL"
  } > "$BRIDGE_FILE"
  cat >> "$BRIDGE_FILE" <<'BRIDGE'
work="$(mktemp -d "${TMPDIR:-/tmp}/neurolang-codex.XXXXXX")"
trap 'rm -rf "$work"' EXIT
args=(exec --ephemeral --skip-git-repo-check --sandbox read-only --color never
      -C "$work" -o "$work/reply.txt")
[ -n "${NEUROLANG_CODEX_MODEL:-}" ] && args+=(-m "$NEUROLANG_CODEX_MODEL")
if ! codex "${args[@]}" - >"$work/out.log" 2>&1; then
  tail -n 20 "$work/out.log" >&2; exit 1
fi
cat "$work/reply.txt"
BRIDGE
  chmod +x "$BRIDGE_FILE"
  ok "Created the bridge ~/.local/bin/neurolang-codex"
  ;;
apikey)
  ok "No sign-in needed: enter your key in the web page after installation (see the end)"
  ;;
esac

# ---------- 5. Python environment ----------
step "5/7 Install NeuroLang's Python environment (a few minutes the first time)"
info "extras: $EXTRAS"
(cd "$NL_DIR" && uv sync $EXTRAS --quiet) || die "uv sync failed. Please send the error above to your administrator."
ok "Environment ready"

# ---------- 6. Assistant configuration ----------
step "6/7 Write the assistant configuration -> $LLM_CONFIG"
write_llm_config() {
  local tmp; tmp="$(mktemp)"
  case "$ASSISTANT" in
  claude) cat > "$tmp" <<EOF
# Generated by install-neurolang.sh: answers with this computer's Claude Code subscription sign-in (personal use only)
default_provider: claude-agent
providers:
  claude-agent:
    api: claude-code
    model: $CLAUDE_MODEL
    effort: high
EOF
  ;;
  chatgpt) cat > "$tmp" <<'EOF'
# Generated by install-neurolang.sh: answers with this computer's ChatGPT subscription through the Codex CLI (experimental, personal use only)
default_provider: chatgpt
providers:
  chatgpt:
    api: command
    command: [neurolang-codex]
    model: codex
    tool_calling: text
assistant:
  timeout: 240        # each Codex call is slow; allow up to 240 seconds
EOF
  ;;
  apikey)
    rm -f "$tmp"
    # Move aside a subscription config written earlier by this script; otherwise the
    # page would still use the old subscription mode when no key is entered.
    if [ -f "$LLM_CONFIG" ] && grep -q 'install-neurolang.sh' <<<"$(head -1 "$LLM_CONFIG")"; then
      mv "$LLM_CONFIG" "$LLM_CONFIG.bak.$(date +%Y%m%d%H%M%S)"
      info "Moved aside the subscription config created earlier (backup: $LLM_CONFIG.bak.*)"
    fi
    return 1 ;;
  esac
  if [ -f "$LLM_CONFIG" ] && ! cmp -s "$tmp" "$LLM_CONFIG"; then
    cp "$LLM_CONFIG" "$LLM_CONFIG.bak.$(date +%Y%m%d%H%M%S)"
    info "Backed up the previous configuration as $LLM_CONFIG.bak.*"
  fi
  mv "$tmp" "$LLM_CONFIG"
}
if write_llm_config; then
  ok "Written ($ASSISTANT)"
  (cd "$NL_DIR" && uv run $EXTRAS python -c \
    "from neurolang_apps.utils.llm.config import load_config as l; c=l('$LLM_CONFIG'); print('    ✔ Configuration is valid; default assistant:', c.default_provider)") \
    || die "The configuration file failed validation: $LLM_CONFIG"
else
  ok "apikey mode: assistant configuration left unchanged (a key entered in the page takes precedence)"
fi

# Remember this run's choices; running the script again updates the installation
cat > "$STATE_FILE" <<EOF
ASSISTANT="$ASSISTANT"
NL_DIR="$NL_DIR"
DATA_DIR="$DATA_DIR"
ENGINE="$ENGINE"
PORT="$PORT"
EMBEDDINGS="$EMBEDDINGS"
CLAUDE_MODEL="$CLAUDE_MODEL"
CODEX_MODEL="$CODEX_MODEL"
SERVICE="$SERVICE"
EOF

# ---------- 7. Background service ----------
step "7/7 Set up the web page service"
mkdir -p "$DATA_DIR"
SERVE_ARGS=(--data-dir "$DATA_DIR" --port "$PORT")
[ "$ENGINE" != "all" ] && SERVE_ARGS+=(--engine "$ENGINE")
URL="http://127.0.0.1:$PORT"

# Manual launcher (always created, as a fallback)
LAUNCHER="$NL_DIR/start-neurolang.sh"
cat > "$LAUNCHER" <<EOF
#!/usr/bin/env bash
# Start the NeuroLang web page manually (runs in the foreground; closing the terminal stops it)
export PATH="\$HOME/.local/bin:\$PATH"
cd "$NL_DIR" && exec uv run $EXTRAS neurolang-repl-serve $(printf '%q ' "${SERVE_ARGS[@]}")
EOF
chmod +x "$LAUNCHER"

can_service="yes"
if [ "$PLATFORM" = linux ] && ! systemctl --user show-environment >/dev/null 2>&1; then
  can_service="no"
  warn "No systemd user service is available on this machine (common on WSL); using a manual launcher instead."
  [ "$IS_WSL" = yes ] && info "(Enable systemd=true in /etc/wsl.conf and run this script again to start it automatically at login.)"
fi

open_url() {
  if [ "$PLATFORM" = mac ]; then open "$1"
  elif [ "$IS_WSL" = yes ]; then explorer.exe "$1" >/dev/null 2>&1 || true
  else xdg-open "$1" >/dev/null 2>&1 || true; fi
}

if [ "$SERVICE" = yes ] && [ "$can_service" = yes ]; then
  action="install"; service_installed && action="reinstall"
  info "Registering the background service ($action) ..."
  run_serve --daemon "$action" "${SERVE_ARGS[@]}" || die "Installing the background service failed. Please send the error above to your administrator."
  ok "Background service started; it will run automatically at every login"
  [ "$PLATFORM" = linux ] && info "(On Linux, to keep it running after you log out:  loginctl enable-linger \$USER)"

  info "The first start downloads and prepares the data, which usually takes a few to twenty minutes."
  info "The page will open automatically when it is ready ..."
  if [ "$PLATFORM" = mac ]; then LOGCMD="tail -f ~/Library/Logs/neurolang-repl.log"
  else LOGCMD="journalctl --user -u neurolang-repl -f"; fi
  info "(To watch the progress, run in another terminal:  $LOGCMD)"
  ready="no"
  for _ in $(seq 1 180); do           # wait up to 30 minutes
    if curl -fsS "$URL/health" >/dev/null 2>&1; then ready="yes"; break; fi
    printf '.'; sleep 10
  done
  echo
  if [ "$ready" = yes ]; then ok "The page is ready"; open_url "$URL"
  else warn "Not ready yet (probably still preparing the data). Open $URL a little later, or check the log:  $LOGCMD"; fi
else
  ok "Created the manual launcher: $LAUNCHER"
  if interactive && confirm "Start it now? (the first start downloads data and takes a few minutes; then the browser opens)" Y; then
    exec "$LAUNCHER"
  fi
fi

# ---------- Done ----------
step "Done 🎉"
cat <<EOF
    Web page: ${B}$URL${N}   <- bookmark this in your browser
EOF
case "$ASSISTANT" in
claude)  info "Ask in the page's 'Ask in English' box; it uses your own Claude subscription allowance." ;;
chatgpt) info "Ask in the page's 'Ask in English' box; it uses your own ChatGPT subscription allowance (experimental)." ;;
apikey)  cat <<'EOF'
    In the web page, click "API key", fill in one of the following, and tick "remember"
    (the key is stored in this computer's browser only):
      - Stanford AI API Gateway: Provider "Other, OpenAI-compatible",
        address https://aiapi-prod.stanford.edu/v1, your Gateway key and a model name
        (list the models with:
         curl https://aiapi-prod.stanford.edu/v1/models -H "Authorization: Bearer YOUR_KEY")
      - OpenAI: Provider "OpenAI", your OpenAI API key; change the model to the one you want
      - Anthropic: Provider "Anthropic", your Anthropic API key
EOF
;;
esac
cat <<EOF

    Useful commands:
      Update NeuroLang         run this script again
      Sign-in expired?         run this script again (it tests the sign-in and signs in again)
      Switch assistant         bash install-neurolang.sh --assistant claude|chatgpt|apikey
      Service status           cd $NL_DIR && uv run $EXTRAS neurolang-repl-serve --daemon status
      Remove the service       bash install-neurolang.sh --uninstall-service
      Start manually (backup)  $LAUNCHER

    Note: the page is open to this computer only. Do not share it with --host 0.0.0.0,
    or other people would use up your subscription allowance.
EOF

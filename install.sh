#!/usr/bin/env bash
set -euo pipefail

SKILL_NAME="electron-app-reverse-engineering"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="$SCRIPT_DIR/$SKILL_NAME"

TARGETS="all"
PROJECT_DIR=""
DRY_RUN=0
FORCE=0

usage() {
  cat <<'EOF'
Install full-source electron-app-reverse-engineering skill for Desktop & Terminal agents.

Usage:
  ./install.sh [options]

Options:
  --target <list>      Comma-separated: all, claude, codex, opencode, hermes, cursor, cline, openclaw, agents, gemini
  --project <dir>      Install into <dir>/.agents/skills and <dir>/.claude/skills
  --dry-run            Show planned actions without writing
  --force              Overwrite if destination already exists and differs
  -h, --help           Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)   TARGETS="${2:-}"; shift 2 ;;
    --project)  PROJECT_DIR="${2:-}"; shift 2 ;;
    --dry-run)  DRY_RUN=1; shift ;;
    --force)    FORCE=1; shift ;;
    -h|--help)  usage; exit 0 ;;
    *)          echo "Unknown option: $1" >&2; usage; exit 1 ;;
  esac
done

if [[ ! -f "$SRC_DIR/SKILL.md" ]]; then
  echo "Source SKILL.md not found: $SRC_DIR/SKILL.md" >&2
  exit 1
fi

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "$1"
  fi
}

agent_skills_root() {
  case "$1" in
    claude)      echo "$HOME/.claude/skills" ;;
    codex)       echo "$HOME/.codex/skills" ;;
    opencode)    echo "${XDG_CONFIG_HOME:-$HOME/.config}/opencode/skills" ;;
    hermes)      echo "${HERMES_HOME:-$HOME/.hermes}/skills" ;;
    cursor)      echo "$HOME/.cursor/skills" ;;
    cline)       echo "$HOME/.cline/skills" ;;
    agents|antigravity) echo "$HOME/.agents/skills" ;;
    gemini)      echo "$HOME/.gemini/skills" ;;
    openclaw)
      if [[ -d "$HOME/.openclaw/skills-a" ]]; then
        echo "$HOME/.openclaw/skills-a"
      else
        echo "$HOME/.openclaw/skills"
      fi
      ;;
    *) echo "Unknown target: $1" >&2; return 1 ;;
  esac
}

agent_present() {
  case "$1" in
    claude)      [[ -d "$HOME/.claude" ]] ;;
    codex)       [[ -d "$HOME/.codex" ]] ;;
    opencode)    [[ -d "${XDG_CONFIG_HOME:-$HOME/.config}/opencode" ]] ;;
    hermes)      [[ -d "${HERMES_HOME:-$HOME/.hermes}" ]] ;;
    cursor)      [[ -d "$HOME/.cursor" ]] ;;
    cline)       [[ -d "$HOME/.cline" ]] ;;
    agents|antigravity) [[ -d "$HOME/.agents" ]] ;;
    gemini)      [[ -d "$HOME/.gemini" ]] ;;
    openclaw)    [[ -d "$HOME/.openclaw" ]] ;;
    *) return 1 ;;
  esac
}

declare -a LABELS=()
declare -a DESTS=()

if [[ -n "$PROJECT_DIR" ]]; then
  ABS_PROJ="$(cd "$PROJECT_DIR" && pwd)"
  LABELS+=("project:.agents" "project:.claude")
  DESTS+=("$ABS_PROJ/.agents/skills/$SKILL_NAME" "$ABS_PROJ/.claude/skills/$SKILL_NAME")
elif [[ "$TARGETS" == "all" ]]; then
  for a in claude codex opencode hermes cursor cline openclaw agents gemini; do
    if agent_present "$a"; then
      LABELS+=("$a")
      DESTS+=("$(agent_skills_root "$a")/$SKILL_NAME")
    fi
  done
  if [[ ${#DESTS[@]} -eq 0 ]]; then
    echo "No existing agent home directories detected; defaulting to ~/.agents/skills and ~/.claude/skills."
    LABELS+=("agents" "claude")
    DESTS+=("$HOME/.agents/skills/$SKILL_NAME" "$HOME/.claude/skills/$SKILL_NAME")
  fi
else
  IFS=',' read -r -a REQ <<< "$TARGETS"
  for a in "${REQ[@]}"; do
    a_trimmed="$(echo "$a" | tr -d '[:space:]')"
    [[ -z "$a_trimmed" ]] && continue
    LABELS+=("$a_trimmed")
    DESTS+=("$(agent_skills_root "$a_trimmed")/$SKILL_NAME")
  done
fi

SRC_SKILL_HASH="$(sha256_file "$SRC_DIR/SKILL.md")"
SRC_REF_HASH="$(sha256_file "$SRC_DIR/references/zcode-api-map.md")"

FAILED=0
for i in "${!DESTS[@]}"; do
  label="${LABELS[$i]}"
  dest="${DESTS[$i]}"

  if [[ -f "$dest/SKILL.md" && -f "$dest/references/zcode-api-map.md" ]]; then
    if [[ "$(sha256_file "$dest/SKILL.md")" == "$SRC_SKILL_HASH" && \
          "$(sha256_file "$dest/references/zcode-api-map.md")" == "$SRC_REF_HASH" ]]; then
      echo "[OK-UNCHANGED] $label -> $dest"
      continue
    fi
    if [[ "$FORCE" -ne 1 ]]; then
      echo "[SKIP-EXISTS]  $label -> $dest (already exists with different content; pass --force to overwrite)"
      continue
    fi
  fi

  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[DRY-RUN]      $label -> $dest (would copy full source)"
    continue
  fi

  mkdir -p "$dest"
  cp -RL "$SRC_DIR/." "$dest/"

  if [[ "$(sha256_file "$dest/SKILL.md")" == "$SRC_SKILL_HASH" && \
        "$(sha256_file "$dest/references/zcode-api-map.md")" == "$SRC_REF_HASH" ]]; then
    echo "[INSTALLED]    $label -> $dest (SHA-256 verified)"
  else
    echo "[FAILED]       $label -> $dest (checksum mismatch)" >&2
    FAILED=1
  fi
done

exit "$FAILED"

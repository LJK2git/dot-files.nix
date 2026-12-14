#!/usr/bin/env bash
#
# ingest.sh - turn a local directory into a single text file you can hand to an LLM.
# Works like gitingest, but for anything on disk (git repo or not).
#
# Output: summary + directory tree + every text file, each under a
#         "FILE: path" banner.
#
# Usage: ingest.sh [options] [directory]      (directory defaults to ".")
#
set -o pipefail

MAX_KB=500
OUT=""
COPY=0
USE_GIT=1
USE_DEFAULTS=1
INCLUDES=()
EXCLUDES=()

# Directories / files skipped by default (disable with -a)
DEFAULT_EXCLUDE_DIRS=(.git .hg .svn node_modules __pycache__ .venv venv .tox
  .mypy_cache .pytest_cache .ruff_cache .next .nuxt .cache .idea .vscode
  dist build target coverage .gradle .terraform)
DEFAULT_EXCLUDE_FILES=(.env ".env.*" "*.pem" "*.key" id_rsa id_ed25519 .DS_Store "*.lock" package-lock.json pnpm-lock.yaml
  "*.min.js" "*.min.css" "*.map" "*.pyc" "*.log" "*.sqlite" "*.db")

usage() {
  cat <<'EOF'
Usage: ingest.sh [options] [directory]

Options:
  -o, --output FILE     Output file (default: ./<dirname>-ingest.txt)
  -i, --include GLOB    Only include files matching GLOB (repeatable)
                        e.g. -i '*.py' -i 'src/*'
  -e, --exclude GLOB    Exclude files/dirs matching GLOB (repeatable)
                        e.g. -e tests -e '*.json'
  -s, --max-size KB     Skip files larger than KB kilobytes (default: 500)
  -a, --all             Don't apply the default excludes (node_modules, dist, lockfiles, ...)
      --no-gitignore    Don't use git to honor .gitignore, just walk the directory
  -c, --copy            Also copy the result to the clipboard
  -h, --help            Show this help

Binary files and files over the size limit are skipped automatically.
Inside a git repo, .gitignore is respected.
EOF
}

die() {
  echo "error: $*" >&2
  exit 1
}

DIR="."
while [[ $# -gt 0 ]]; do
  case "$1" in
  -o | --output)
    [[ $# -ge 2 ]] || die "$1 needs a value"
    OUT="$2"
    shift 2
    ;;
  -i | --include)
    [[ $# -ge 2 ]] || die "$1 needs a value"
    INCLUDES+=("$2")
    shift 2
    ;;
  -e | --exclude)
    [[ $# -ge 2 ]] || die "$1 needs a value"
    EXCLUDES+=("$2")
    shift 2
    ;;
  -s | --max-size)
    [[ $# -ge 2 ]] || die "$1 needs a value"
    MAX_KB="$2"
    shift 2
    ;;
  -a | --all)
    USE_DEFAULTS=0
    shift
    ;;
  --no-gitignore)
    USE_GIT=0
    shift
    ;;
  -c | --copy)
    COPY=1
    shift
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  -*) die "unknown option: $1 (try --help)" ;;
  *)
    DIR="$1"
    shift
    ;;
  esac
done

[[ -d "$DIR" ]] || die "not a directory: $DIR"
[[ "$MAX_KB" =~ ^[0-9]+$ ]] || die "--max-size must be a number (KB)"
DIR=$(cd "$DIR" && pwd) || die "can't enter $DIR"
NAME=$(basename "$DIR")
[[ -n "$OUT" ]] || OUT="$PWD/${NAME}-ingest.txt"
case "$OUT" in /*) ;; *) OUT="$PWD/$OUT" ;; esac

TMP=$(mktemp -d) || die "can't create temp dir"
trap 'rm -rf "$TMP"' EXIT

# matches REL_PATH GLOB -> true if the glob matches the path, the file name,
# or any directory component along the way.
matches() {
  local p="/$1" g="$2"
  g="${g#./}"
  g="${g%/}"
  # shellcheck disable=SC2053
  [[ $p == */$g || $p == */$g/* ]]
}

any_match() { # any_match REL_PATH GLOB...
  local rel="$1" g
  shift
  for g in "$@"; do matches "$rel" "$g" && return 0; done
  return 1
}

cd "$DIR" || die "can't enter $DIR"

# ---------- 1. collect candidate files ----------
if ((USE_GIT)) && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  MODE="git repo (.gitignore respected)"
  git ls-files -z --cached --others --exclude-standard | tr '\0' '\n' >"$TMP/all"
else
  MODE="plain directory walk"
  if ((USE_DEFAULTS)); then
    prune=()
    for d in "${DEFAULT_EXCLUDE_DIRS[@]}"; do prune+=(-name "$d" -o); done
    unset 'prune[${#prune[@]}-1]'
    find . \( "${prune[@]}" \) -type d -prune -o -type f -print0
  else
    find . -type f -print0
  fi | tr '\0' '\n' | sed 's|^\./||' >"$TMP/all"
fi

# ---------- 2. filter ----------
ALL_EXCLUDES=("${EXCLUDES[@]}")
if ((USE_DEFAULTS)); then
  ALL_EXCLUDES+=("${DEFAULT_EXCLUDE_DIRS[@]}" "${DEFAULT_EXCLUDE_FILES[@]}")
fi

n_big=0
n_bin=0
n_excl=0
n_ok=0
: >"$TMP/files"
while IFS= read -r rel; do
  [[ -n "$rel" && -f "$rel" && ! -L "$rel" ]] || continue
  [[ "$DIR/$rel" == "$OUT" ]] && continue

  if ((${#ALL_EXCLUDES[@]})) && any_match "$rel" "${ALL_EXCLUDES[@]}"; then
    n_excl=$((n_excl + 1))
    continue
  fi
  if ((${#INCLUDES[@]})) && ! any_match "$rel" "${INCLUDES[@]}"; then
    n_excl=$((n_excl + 1))
    continue
  fi

  size=$(wc -c <"$rel" | tr -d ' ')
  if ((size > MAX_KB * 1024)); then
    n_big=$((n_big + 1))
    continue
  fi
  if ((size > 0)) && ! LC_ALL=C grep -qI '' "$rel" 2>/dev/null; then
    n_bin=$((n_bin + 1))
    continue
  fi

  echo "$rel" >>"$TMP/files"
  n_ok=$((n_ok + 1))
done < <(LC_ALL=C sort -u "$TMP/all")

((n_ok > 0)) || die "no files to include (excluded: $n_excl, binary: $n_bin, too large: $n_big)"

# ---------- 3. directory tree ----------
build_tree() {
  awk '
    { n = split($0, parts, "/"); path = ""
      for (i = 1; i < n; i++) {
        path = path parts[i] "/"
        if (!(path in seen)) { seen[path] = 1; print path }
      }
      print $0 }
  ' "$TMP/files" | LC_ALL=C sort -u | awk -v root="$NAME" '
    { e[NR] = $0 }
    END {
      for (i = 1; i <= NR; i++) {
        p = e[i]; isdir = (p ~ /\/$/); if (isdir) sub(/\/$/, "", p)
        k = split(p, c, "/")
        depth[i] = k
        name[i] = c[k] (isdir ? "/" : "")
        par = substr(p, 1, length(p) - length(c[k]))
        parent[i] = par
        lastchild[par] = i
      }
      print "└── " root "/"
      for (i = 1; i <= NR; i++) {
        d = depth[i]; last = (lastchild[parent[i]] == i)
        pre = "    "
        for (j = 1; j < d; j++) pre = pre (isl[j] ? "    " : "│   ")
        print pre (last ? "└── " : "├── ") name[i]
        isl[d] = last
      }
    }'
}
build_tree >"$TMP/tree"

# ---------- 4. file contents ----------
SEP="================================================"
: >"$TMP/body"
while IFS= read -r rel; do
  {
    printf '%s\nFILE: %s\n%s\n' "$SEP" "$rel" "$SEP"
    cat -- "$rel"
    # make sure each file ends with a newline, then add a blank line
    [[ -s "$rel" && -n "$(tail -c1 -- "$rel")" ]] && echo
    echo
  } >>"$TMP/body"
done <"$TMP/files"

# ---------- 5. assemble ----------
chars=$(($(wc -c <"$TMP/tree") + $(wc -c <"$TMP/body")))
tokens=$((chars / 4))
if ((tokens >= 1000000)); then
  tok_h="$((tokens / 100000))"
  tok_h="${tok_h%?}.${tok_h: -1}M"
elif ((tokens >= 1000)); then
  tok_h="$((tokens / 100))"
  tok_h="${tok_h%?}.${tok_h: -1}k"
else tok_h="$tokens"; fi

{
  echo "Directory: $DIR"
  echo "Source: $MODE"
  echo "Files analyzed: $n_ok"
  echo "Estimated tokens: ~$tok_h"
  echo
  echo "Directory structure:"
  cat "$TMP/tree"
  echo
  echo
  cat "$TMP/body"
} >"$OUT"

# ---------- 6. report ----------
{
  echo "Wrote $OUT"
  echo "  files included: $n_ok  |  estimated tokens: ~$tok_h"
  skipped=""
  ((n_excl)) && skipped+=" excluded: $n_excl"
  ((n_bin)) && skipped+=" binary: $n_bin"
  ((n_big)) && skipped+=" over ${MAX_KB}KB: $n_big"
  [[ -n "$skipped" ]] && echo "  skipped:$skipped"
} >&2

if ((COPY)); then
  if command -v pbcopy >/dev/null 2>&1; then
    pbcopy <"$OUT"
  elif command -v wl-copy >/dev/null 2>&1; then
    wl-copy <"$OUT"
  elif command -v xclip >/dev/null 2>&1; then
    xclip -selection clipboard <"$OUT"
  elif command -v xsel >/dev/null 2>&1; then
    xsel --clipboard --input <"$OUT"
  elif command -v clip.exe >/dev/null 2>&1; then
    clip.exe <"$OUT"
  else echo "  (no clipboard tool found, skipped copy)" >&2; fi
  echo "  copied to clipboard" >&2
fi

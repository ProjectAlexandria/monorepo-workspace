#!/usr/bin/env bash
# Workspace commands for Project Alexandria. See README.md and AGENTS.md.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPOS_FILE="$ROOT/repos.txt"
REPOS_DIR="$ROOT/repos"

urls() { grep -vE '^\s*(#|$)' "$REPOS_FILE"; }
name_of() { basename "${1%.git}"; }
names() { local u; while read -r u; do name_of "$u"; done < <(urls); }
default_branch() {
  local b
  b="$(git -C "$1" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
  echo "${b#origin/}"
}
die() { echo "ws: $*" >&2; exit 1; }
need_repo() { [[ -d "$REPOS_DIR/$1/.git" ]] || die "repo '$1' is not cloned (run ./ws setup)"; }
check_known() { local n; for n in $(names); do [[ "$n" == "$1" ]] && return 0; done; die "unknown repo '$1' (see ./ws list)"; }

cmd_list() { names; }

cmd_setup() {
  mkdir -p "$REPOS_DIR"
  local url n dir def
  while read -r url; do
    n="$(name_of "$url")"; dir="$REPOS_DIR/$n"
    if [[ ! -d "$dir/.git" ]]; then
      echo "== clone $n"
      git clone "$url" "$dir"
    else
      echo "== update $n"
      git -C "$dir" fetch --prune --quiet
      def="$(default_branch "$dir")"
      if [[ -n "$(git -C "$dir" status --porcelain)" ]]; then
        echo "   skipped: uncommitted changes"
      elif [[ "$(git -C "$dir" branch --show-current)" == "$def" ]]; then
        git -C "$dir" merge --ff-only --quiet "origin/$def" || echo "   skipped: cannot fast-forward"
      else
        echo "   on branch $(git -C "$dir" branch --show-current), left as is"
      fi
    fi
  done < <(urls)
}

cmd_status() {
  local n dir br dirty ab
  printf '%-32s %-28s %s\n' REPO BRANCH STATE
  for n in $(names); do
    dir="$REPOS_DIR/$n"
    [[ -d "$dir/.git" ]] || { printf '%-32s %-28s %s\n' "$n" - "not cloned"; continue; }
    br="$(git -C "$dir" branch --show-current)"
    dirty=""; [[ -n "$(git -C "$dir" status --porcelain)" ]] && dirty="dirty "
    ab="$(git -C "$dir" rev-list --left-right --count "@{upstream}...HEAD" 2>/dev/null | awk '{print "behind "$1", ahead "$2}')" || true
    printf '%-32s %-28s %s\n' "$n" "$br" "${dirty}${ab:-no upstream}"
  done
}

cmd_start() {
  [[ $# -ge 2 ]] || die "usage: ./ws start <branch> <repo>..."
  local branch="$1"; shift
  local n
  for n in "$@"; do check_known "$n"; need_repo "$n"; done
  for n in "$@"; do
    echo "== $n: $branch"
    if git -C "$REPOS_DIR/$n" show-ref --verify --quiet "refs/heads/$branch"; then
      git -C "$REPOS_DIR/$n" checkout "$branch"
    else
      git -C "$REPOS_DIR/$n" checkout -b "$branch"
    fi
  done
}

cmd_push() {
  [[ $# -eq 1 ]] || die "usage: ./ws push <branch>"
  local branch="$1" n dir def ahead pushed=0
  for n in $(names); do
    dir="$REPOS_DIR/$n"
    [[ -d "$dir/.git" ]] || continue
    git -C "$dir" show-ref --verify --quiet "refs/heads/$branch" || continue
    def="$(default_branch "$dir")"
    ahead="$(git -C "$dir" rev-list --count "origin/$def..$branch")"
    if [[ "$ahead" -eq 0 ]]; then echo "== $n: no commits on $branch, skipped"; continue; fi
    echo "== $n: push $branch ($ahead commits)"
    git -C "$dir" push -u origin "$branch"
    pushed=$((pushed+1))
  done
  echo "pushed $pushed repo(s). Open one MR/PR per repo, link them, merge in the order of repos.txt."
}

cmd_build() {
  local targets=("$@") n dir
  [[ ${#targets[@]} -gt 0 ]] || mapfile -t targets < <(names)
  for n in "${targets[@]}"; do
    check_known "$n"; need_repo "$n"; dir="$REPOS_DIR/$n"
    if [[ -f "$dir/mvnw" ]]; then
      echo "== build $n"
      (cd "$dir" && sh ./mvnw -B -ntp verify)
    else
      echo "== $n: nothing to build, skipped"
    fi
  done
}

cmd_help() {
  cat <<'USAGE'
./ws setup                      clone missing repos, fast-forward the others
./ws status                     branch and state of every repo
./ws list                       repo names in dependency order
./ws start <branch> <repo>...   create/switch the branch in the given repos
./ws push <branch>              push every repo that has commits on the branch
./ws build [repo]...            ./mvnw verify in dependency order (default: all)
USAGE
}

c="${1:-help}"; shift || true
case "$c" in
  setup|status|list|start|push|build|help) "cmd_$c" "$@" ;;
  *) cmd_help; exit 1 ;;
esac

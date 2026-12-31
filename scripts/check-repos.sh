#!/usr/bin/env bash
# Checks that repos.txt lists every code repo of the ProjectAlexandria org.
# Repos that are intentionally not listed go in scripts/repos-exclude.txt.
# Usage: scripts/check-repos.sh [org]   (needs gh + GH_TOKEN)
set -euo pipefail
export LC_ALL=C
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ORG="${1:-ProjectAlexandria}"

listed="$(grep -vE '^\s*(#|$)' "$ROOT/repos.txt" \
  | grep -i "github.com/$ORG/" | sed -E 's#.*/##; s#\.git$##' | tr '[:upper:]' '[:lower:]' | sort -u)"
excluded="$(grep -vE '^\s*(#|$)' "$ROOT/scripts/repos-exclude.txt" | tr '[:upper:]' '[:lower:]' | sort -u)"
actual="$(gh api "orgs/$ORG/repos?type=public" --paginate --jq '.[] | select(.archived|not) | .name' \
  | tr '[:upper:]' '[:lower:]' | sort -u)"

missing="$(comm -23 <(echo "$actual") <(printf "%s\n%s\n" "$listed" "$excluded" | sort -u))"
stale="$(comm -13 <(printf "%s\n%s\n" "$actual" "$excluded" | sort -u) <(echo "$listed"))"
rc=0
# shellcheck disable=SC2086  # repo names contain no whitespace; word splitting is intended
if [[ -n "$missing" ]]; then echo "In org but not in repos.txt (add it, or list it in scripts/repos-exclude.txt):"; printf '  %s\n' $missing; rc=1; fi
if [[ -n "$stale" ]];   then echo "In repos.txt but not a public, active org repo:"; printf '  %s\n' $stale; rc=1; fi
[[ $rc -eq 0 ]] && echo "repos.txt is in sync with $ORG"
exit $rc

#!/usr/bin/env bash
# Bump an add-on's version and changelog for the commits in BEFORE..HEAD.
#
# Usage: bump-version.sh <app-dir> <before-sha>
#
# - If config.yaml's version already changed since <before-sha> (manual
#   bump), it is kept as is.
# - Otherwise the version is bumped: major if a commit message contains
#   "#major", minor if one contains "#minor", patch otherwise.
# - A CHANGELOG.md entry built from the commit subjects is added when the
#   new version has none.
# Prints the resulting version on stdout.
set -euo pipefail

app="${1:?app directory required}"
before="${2:?before sha required}"
config="${app}/config.yaml"
changelog="${app}/CHANGELOG.md"

read_version() {
  sed -nE 's/^version:[[:space:]]*"?([0-9]+\.[0-9]+\.[0-9]+)"?[[:space:]]*$/\1/p' | head -n1
}

current="$(read_version < "${config}")"
if [[ -z "${current}" ]]; then
  echo "No x.y.z version found in ${config}" >&2
  exit 1
fi

previous=""
if git cat-file -e "${before}^{commit}" 2>/dev/null; then
  previous="$(git show "${before}:${config}" 2>/dev/null | read_version || true)"
  range="${before}..HEAD"
else
  range="HEAD~1..HEAD"
fi

version="${current}"
if [[ -n "${previous}" && "${previous}" == "${current}" ]]; then
  messages="$(git log --format='%B' "${range}" -- "${app}" || true)"
  IFS=. read -r major minor patch <<< "${current}"
  if grep -qiE '#major\b' <<< "${messages}"; then
    version="$((major + 1)).0.0"
  elif grep -qiE '#minor\b' <<< "${messages}"; then
    version="${major}.$((minor + 1)).0"
  else
    version="${major}.${minor}.$((patch + 1))"
  fi
  sed -i -E "s/^version:[[:space:]]*\"?${current//./\\.}\"?[[:space:]]*$/version: ${version}/" "${config}"
  echo "Bumped ${app}: ${current} -> ${version}" >&2
else
  echo "Version of ${app} set manually to ${current}, not bumping" >&2
fi

if [[ -f "${changelog}" ]] && ! grep -qE "^## ${version//./\\.}[[:space:]]*$" "${changelog}"; then
  entries="$(git log --no-merges --format='- %s' "${range}" -- "${app}" \
    | sed -E 's/[[:space:]]*#(major|minor)\b//Ig' || true)"
  [[ -n "${entries}" ]] || entries="- Maintenance release"
  awk -v ver="${version}" -v entries="${entries}" '
    !done && /^## / { print "## " ver "\n\n" entries "\n"; done = 1 }
    { print }
    END { if (!done) print "\n## " ver "\n\n" entries }
  ' "${changelog}" > "${changelog}.tmp"
  mv "${changelog}.tmp" "${changelog}"
fi

echo "${version}"

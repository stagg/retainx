#!/usr/bin/env bash
# Copied over from Circuit

# -x is turned on after the confirmation prompt, so the prompt stays readable.
set -eo pipefail

# Gets a property out of a .properties file
# usage: getProperty $key $filename
function getProperty() {
  grep "${1}" "$2" | cut -d'=' -f2
}

# Increments an input version string given a version type
# usage: increment_version $version $version_type
increment_version() {
  local delimiter=.
  local array=()
  while IFS='' read -r line; do array+=("$line"); done < <(echo "$1" | tr $delimiter '\n')
  local version_type=$2
  local major=${array[0]}
  local minor=${array[1]}
  local patch=${array[2]}

  if [ "$version_type" = "--major" ]; then
    major=$((major + 1))
    minor=0
    patch=0
  elif [ "$version_type" = "--minor" ]; then
    minor=$((minor + 1))
    patch=0
  elif [ "$version_type" = "--patch" ]; then
    patch=$((patch + 1))
  else
    echo "Invalid version type. Must be one of: '--major', '--minor', '--patch'"
    exit 1
  fi

  incremented_version="$major.$minor.$patch"

  echo "${incremented_version}"
}

# Gets the latest released version from the CHANGELOG.md file, i.e. the first `## [X.Y.Z]` heading
# (Keep a Changelog style, `## [1.2.3] - 2026-01-01`). Prints 0.0.0 if nothing's been released.
# usage: get_latest_version $changelog_file
get_latest_version() {
  local changelog_file=$1
  local version
  version=$({ grep -E '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "$changelog_file" || true; } |
    head -n 1 |
    sed -E 's/^## \[([0-9]+\.[0-9]+\.[0-9]+)\].*/\1/')
  echo "${version:-0.0.0}"
}

# Fails unless $version is X.Y.Z.
# usage: check_version $version
check_version() {
  if ! [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Computed release version '$1' isn't X.Y.Z. Aborting." >&2
    exit 1
  fi
}

# Prints the entries under `## [Unreleased]`, without surrounding blank lines.
# usage: get_unreleased_notes $changelog_file
get_unreleased_notes() {
  awk '
    /^## \[Unreleased\]/ { found = 1; next }
    found && (/^## / || /^\[[^]]+\]: /) { exit }
    found { lines[n++] = $0 }
    END {
      first = 0; last = n - 1
      while (first <= last && lines[first] ~ /^[[:space:]]*$/) first++
      while (last >= first && lines[last] ~ /^[[:space:]]*$/) last--
      for (i = first; i <= last; i++) print lines[i]
    }
  ' "$1"
}

# Renames `## [Unreleased]` to `## [$new_version] - $date` and adds a fresh empty `## [Unreleased]`
# above it. Also updates Keep a Changelog compare links at the bottom, if there are any.
# usage: update_changelog $changelog_file $prev_version $new_version $date
update_changelog() {
  local changelog_file=$1
  local prev_version=$2
  local new_version=$3
  local date=$4
  local tmp
  tmp=$(mktemp)
  awk -v prev="$prev_version" -v new="$new_version" -v date="$date" '
    /^## \[Unreleased\]/ && !heading {
      print "## [Unreleased]"; print ""; print "## [" new "] - " date
      heading = 1; next
    }
    /^\[Unreleased\]: / && !link {
      base = substr($0, length("[Unreleased]: ") + 1)
      sub(/\/(compare|commits|tree)\/.*$/, "", base)
      print "[Unreleased]: " base "/compare/" new "...HEAD"
      if (prev == "0.0.0") print "[" new "]: " base "/releases/tag/" new
      else print "[" new "]: " base "/compare/" prev "..." new
      link = 1; next
    }
    { print }
  ' "$changelog_file" > "$tmp"
  mv "$tmp" "$changelog_file"
}

# Shows what's about to be released and asks for a y/Y on the terminal. Exits otherwise.
# usage: confirm_release $prev_version $new_version $date $notes
confirm_release() {
  local prev_version=$1
  local new_version=$2
  local date=$3
  local notes=$4
  local answer
  echo "Previous version: $prev_version"
  echo "New version:      $new_version"
  echo "Date:             $date"
  echo
  echo "Changelog entries:"
  echo "$notes"
  echo
  read -r -p "Release $new_version? [y/N] " answer < /dev/tty || answer=""
  if [[ "$answer" != [yY] ]]; then
    echo "Not releasing. Nothing was changed."
    exit 1
  fi
}

# Updates the VERSION_NAME prop in all gradle.properties files to a new value
# usage: update_gradle_properties $new_version
update_gradle_properties() {
  local new_version=$1

  find . -type f -name 'gradle.properties' | while read -r file; do
    if grep -q "VERSION_NAME=" "$file"; then
      local prev_version
      prev_version=$(getProperty 'VERSION_NAME' "${file}")
      sed -i '' "s/${prev_version}/${new_version}/g" "${file}"
    fi
  done
}

# Only run the release when executed, so the functions above can be sourced for testing.
if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
  return 0
fi

if [ $# -ne 1 ]; then
  echo "usage: ./release.sh (--patch|--minor|--major)" >&2
  exit 1
fi
version_type=$1
PREV_VERSION=$(get_latest_version CHANGELOG.md)
NEW_VERSION=$(increment_version "$PREV_VERSION" "$version_type")
check_version "$NEW_VERSION"
NEXT_SNAPSHOT_VERSION="$(increment_version "$NEW_VERSION" --minor)-SNAPSHOT"
RELEASE_DATE=$(date +%Y-%m-%d)
RELEASE_NOTES=$(get_unreleased_notes CHANGELOG.md)
if [ -z "$RELEASE_NOTES" ]; then
  echo "CHANGELOG.md has nothing under '## [Unreleased]'. Add the release notes first." >&2
  exit 1
fi

confirm_release "$PREV_VERSION" "$NEW_VERSION" "$RELEASE_DATE" "$RELEASE_NOTES"
set -x

echo "Publishing $NEW_VERSION"

# Prepare release
update_changelog CHANGELOG.md "$PREV_VERSION" "$NEW_VERSION" "$RELEASE_DATE"
update_gradle_properties "$NEW_VERSION"
git commit -am "Prepare for release $NEW_VERSION."
git tag -a "$NEW_VERSION" -m "Version $NEW_VERSION"

# Publish
./gradlew publish --no-configuration-cache -PSONATYPE_CONNECT_TIMEOUT_SECONDS=300

# Prepare next snapshot
echo "Setting next snapshot version $NEXT_SNAPSHOT_VERSION"
update_gradle_properties "$NEXT_SNAPSHOT_VERSION"
git commit -am "Prepare next development version."

# Push it all up
git push && git push --tags

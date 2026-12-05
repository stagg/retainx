#!/usr/bin/env bash
# Copied over from Circuit

set -exo pipefail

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

# Gets the previous release from the CHANGELOG.md file. Expects Keep a Changelog headings like
# `## [1.2.3] - 2026-01-01`, and that the changelog already has the new version as the latest, so it
# gets the *2nd* version heading. Prints nothing if there's no earlier release.
# usage: get_latest_version $changelog_file
get_latest_version() {
  local changelog_file=$1
  { grep -E '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "$changelog_file" || true; } |
    sed -n 2p |
    sed -E 's/^## \[([0-9]+\.[0-9]+\.[0-9]+)\].*/\1/'
}

# Computes the version to release. With an earlier release in the changelog, bumps it by
# $version_type. For the first release, uses VERSION_NAME from gradle.properties minus -SNAPSHOT.
# usage: get_new_version $changelog_file $version_type
get_new_version() {
  local changelog_file=$1
  local version_type=$2
  local latest_version
  latest_version=$(get_latest_version "$changelog_file")
  if [ -z "$latest_version" ]; then
    getProperty '^VERSION_NAME=' gradle.properties | sed 's/-SNAPSHOT$//'
  else
    increment_version "$latest_version" "$version_type"
  fi
}

# Fails unless $version is X.Y.Z and the changelog has a `## [X.Y.Z]` heading for it.
# usage: check_version $version $changelog_file
check_version() {
  local version=$1
  local changelog_file=$2
  if ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Computed release version '$version' isn't X.Y.Z. Aborting." >&2
    exit 1
  fi
  if ! grep -qF "## [$version]" "$changelog_file"; then
    echo "$changelog_file has no '## [$version]' heading. Update it before releasing." >&2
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

# default to patch if no argument is given. Ignored for the first release.
version_type=${1:---patch}
NEW_VERSION=$(get_new_version CHANGELOG.md "$version_type")
check_version "$NEW_VERSION" CHANGELOG.md
NEXT_SNAPSHOT_VERSION="$(increment_version "$NEW_VERSION" --minor)-SNAPSHOT"

echo "Publishing $NEW_VERSION"

# Prepare release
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


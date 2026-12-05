Releasing
=========

1. Update `CHANGELOG.md` for the release: rename `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD` and add a new empty `## [Unreleased]` above it.
   ```markdown
   ## [Unreleased]

   ## [0.2.0] - 2027-01-15
   ```
2. Run `./release.sh (--patch|--minor|--major)`.
   - The new version is the previous `## [X.Y.Z]` heading in the changelog, bumped. It has to match the heading you just added, or the script bails before committing anything.
   - First release (no earlier version heading): it releases `VERSION_NAME` from `gradle.properties` minus `-SNAPSHOT`, and the bump flag is ignored.
3. Publish the release on the repo's releases tab.

`automaticRelease` is on, so `./gradlew publish` goes straight to Maven Central. There's no undo.

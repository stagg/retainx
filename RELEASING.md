Releasing
=========

1. Make sure everything going out is listed under `## [Unreleased]` in `CHANGELOG.md`. Don't add a version heading, the script does that.
2. Run `./release.sh (--patch|--minor|--major)`.
   - It bumps the latest `## [X.Y.Z]` heading in the changelog (`0.0.0` if there isn't one, so the first release is `--minor` → `0.1.0`).
   - It shows the previous and new version, today's date and the entries being released, then asks `Release X.Y.Z? [y/N]`. Anything but `y` exits without touching anything.
   - On `y` it renames `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD`, adds a new empty `## [Unreleased]`, updates compare links if there are any, then commits, tags, publishes and pushes.
3. Publish the release on the repo's releases tab.

`automaticRelease` is on, so `./gradlew publish` goes straight to Maven Central. There's no undo.

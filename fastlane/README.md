fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## iOS

### ios unit_tests

```sh
[bundle exec] fastlane ios unit_tests
```

Run unit tests (CaloriestTests) on iPhone 17 Pro / iOS 26.2 per CLAUDE.md §12.6.

### ios build_tests

```sh
[bundle exec] fastlane ios build_tests
```

Compile-check the test target (build-for-testing, no run). The ONLY sanctioned test compile check — never call xcodebuild directly.

### ios beta

```sh
[bundle exec] fastlane ios beta
```

Archive a signed Release build and ship it to external TestFlight groups. Options: skip_tests, build, version, changelog, groups, internal, archive (re-export an existing .xcarchive).

### ios upload

```sh
[bundle exec] fastlane ios upload
```

Upload an ALREADY built .ipa and release it (no rebuild) — for retrying after a transient App Store Connect failure. Options: ipa (required), changelog, groups, internal.

### ios distribute

```sh
[bundle exec] fastlane ios distribute
```

Release an ALREADY uploaded build to the external groups (no rebuild). Options: build (required), changelog, groups.

### ios asc_check

```sh
[bundle exec] fastlane ios asc_check
```

Read-only credential check — resolves the API key, prints the next build number and the external groups. No build, no upload.

### ios archive

```sh
[bundle exec] fastlane ios archive
```

Archive a signed App Store build without uploading (signing smoke test). Options: build, version.

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).

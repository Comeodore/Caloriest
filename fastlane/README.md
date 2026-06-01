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

### ios ui_tests

```sh
[bundle exec] fastlane ios ui_tests
```

Run UI tests, sharded across real iOS 18+ simulators (no clones, no reset).

Options: only:Class1,Class2  workers:N  per_class_seconds:N

### ios unit_tests

```sh
[bundle exec] fastlane ios unit_tests
```

Run unit tests (CaloriestTests) on iPhone 17 Pro / iOS 26.2 per CLAUDE.md §12.6.

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).

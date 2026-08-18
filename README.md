# Sparkle-rootshell

`Sparkle-rootshell` is a small Swift binary-package wrapper for
[Sparkle](https://github.com/sparkle-project/Sparkle). It exists so rootshell's
direct-distribution Mac Catalyst target can consume Sparkle through Swift
Package Manager.

Sparkle itself is not modified or rebuilt. The release script downloads
Sparkle's official SwiftPM artifact, verifies its pinned checksum, and retains
the original macOS XCFramework entry. It then adds a Mac Catalyst selector
entry that contains a byte-identical copy of the upstream macOS framework.

## Current release

Package version `2.9.4-rootshell.1` wraps upstream Sparkle `2.9.4`.

```swift
.package(
    url: "https://github.com/kitknox/Sparkle-rootshell.git",
    exact: "2.9.4-rootshell.1"
)
```

The package exports the standard `Sparkle` product and module.

## Why a wrapper is required

Upstream Sparkle publishes a macOS-only XCFramework. A Mac Catalyst process can
load that native macOS framework, but SwiftPM will not select a macOS-only
XCFramework entry for a Catalyst target. This package adds the missing selector
metadata without changing Sparkle's binary.

The linker consequently emits an expected warning that a Mac Catalyst target
is linking a dylib built for macOS. Consumers should restrict this product to a
Mac Catalyst-only target and must not link it into iOS or App Store targets.

## Rebuilding the package

```bash
./scripts/build-package.sh
./scripts/test-package.sh
```

The build is pinned to the official upstream archive and checksum in
`scripts/build-package.sh`. The resulting artifact is written under the
ignored `dist/` directory. `test-package.sh` verifies the framework copies,
signatures, architecture coverage, package checksum, and arm64/x86_64 Catalyst
compile-and-link probes.

## Updating Sparkle

1. Update the upstream version, archive checksum, and package version.
2. Rebuild and test the artifact.
3. Put the generated SwiftPM checksum in `Package.swift`.
4. Commit, tag with the package version, and attach the exact ZIP to the GitHub
   release.

Sparkle is Copyright (c) 2006-2013 Andy Matuschak and Sparkle contributors and
is distributed under the MIT license. See `LICENSE`.

# Changelog

## Unreleased

### Added

- Packages for the desktop version, the terminal version and both: from a release, from the newest commit, and ready made by GitHub.
- `applecat-common`, which every folder makes too, has the command `applecat`. It starts the desktop version, or the terminal version when there is no desktop or only that one is installed.

### Changed

- The packages from the newest commit need Python to build. It sorts What's new by development build.
- The packages that are built on your computer use the system's SQLite, as they do its .NET.
- The desktop packages name a spelling dictionary among what AppleCat can use.

### Fixed

- Everything that SoX needs to load comes with the packages. Without one of its libraries, AppleCat had no sounds at all.

### Security

- The packages that are built from a release's source take its commit only when all of its downloads check out, as the ready-made ones do.
- The packages that are built from a release's source name the commit that it was made from, and not only its tag, which can be moved.
- The workflow that takes over new versions refuses files with anything but plain text in them. A line of code could be hidden behind a NUL.

# Changelog

## Unreleased

### Added

- Packages for the desktop version, the terminal version and both: from a release, from the newest commit, and ready made by GitHub.

### Security

- The packages that are built from a release's source name the commit that it was made from, and not only its tag, which can be moved.
- The workflow that takes over new versions refuses files with anything but plain text in them. A line of code could be hidden behind a NUL.

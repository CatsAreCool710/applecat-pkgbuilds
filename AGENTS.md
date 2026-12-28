# Notes for coding agents

Read [README.md](README.md) first.

- Each folder is one PKGBUILD. `applecat-both*` makes the same packages as the two folders of each program, and `scripts/test-both.sh` says when they differ. Change all that share something.
- How a program is laid out in the system is in `scripts/pack.sh` of applecat.linux, not here. What it makes has a folder `usr` with each file in its place, and the PKGBUILDs install them from there.
- Run `scripts/check.sh` before saying something is done. `scripts/test-package.sh FOLDER` changes the system: use a container, or the workflow "Update packages" with the folders as its input.
- `scripts/update.sh` writes versions and checksums. Don't edit them by hand.
- Write `.SRCINFO` again with `makepkg --printsrcinfo` whenever a PKGBUILD changes.
- The first line of a commit message is a plain sentence. Never bypass the hooks (`--no-verify`). Commit on `main`. Push only when the maintainer asks.
- Never name other IRC clients. Names in examples are reserved ones, such as `example.org`.

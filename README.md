# AppleCat packages for Arch Linux

PKGBUILDs for [AppleCat](https://github.com/CatsAreCool710/applecat.linux), an IRC client that works as well with a screen reader as without one. There is a version for the desktop and one for the terminal. Every package is for x86-64 (x86_64) and 64-bit ARM (aarch64).

AppleCat isn't released yet. The development builds may break.

These packages are not in the AUR. Build them from this repository.

## Which one

Choose what you want:

- **The desktop version:** folders that begin with `applecat` alone. The program is `applecat`, with an entry in the menu. It opens `irc:` and `ircs:` links, and packages of scripts and plugins, which end in `.applecat`.
- **The terminal version:** `applecat-cli`. The program is `applecat-cli`, and `applecat` starts it too. It needs no desktop.
- **Both:** `applecat-both`. This makes the same packages as the other folders, in one go. Later you can remove either of them.

Each folder also makes `applecat-common`, a small package with the command `applecat`. It opens the desktop version, or starts the terminal version when there is no desktop or only that one is installed. `applecat-cli` always starts the terminal version.

Then choose where it comes from, which is the end of the folder's name:

- **`-dev-bin`:** the newest development build, ready made by GitHub, with .NET in it. The quickest one to install, and the one to begin with.
- **`-git`:** the newest commit on the `dev` branch, built on your computer.
- **`-bin`:** the newest release, ready made by GitHub, with .NET in it.
- **Nothing:** the newest release, built on your computer.

So the folders are:

- `applecat-dev-bin`, `applecat-git`, `applecat-bin` and `applecat`
- `applecat-cli-dev-bin`, `applecat-cli-git`, `applecat-cli-bin` and `applecat-cli`
- `applecat-both-dev-bin`, `applecat-both-git`, `applecat-both-bin` and `applecat-both`

**There is no release yet,** so `applecat`, `applecat-cli`, `applecat-both` and the ones that end in `-bin` but not in `-dev-bin` can't be built today. They will work once 0.1.0 is out.

Of each program you can have one kind at a time. pacman offers to replace the one you have.

## Installing

You need `git` and `base-devel`:

```sh
sudo pacman -S --needed git base-devel
git clone https://github.com/CatsAreCool710/applecat-pkgbuilds.git
```

Then go to the folder you want, and build and install it. The desktop version:

```sh
cd applecat-pkgbuilds/applecat-dev-bin
makepkg -si
```

The terminal version:

```sh
cd applecat-pkgbuilds/applecat-cli-dev-bin
makepkg -si
```

Both:

```sh
cd applecat-pkgbuilds/applecat-both-dev-bin
makepkg -si
```

For another kind, use its folder instead, such as `applecat-both-git`. `makepkg -si` installs what the build needs, builds the package and installs it. Read a PKGBUILD before you build it, because it runs on your system.

Those built on your computer need the .NET 11 SDK, which `makepkg` installs from Arch's own packages. It runs AppleCat's tests too. Arch Linux ARM may not have that SDK. Use the ready made ones there.

The packages built on your computer use the system's .NET and SQLite. The ready made ones bring both.

SoX, which plays the sounds, comes along. pacman lists what else AppleCat can use, such as `libsecret` for keeping passwords, `hunspell-en_us` for checking spelling, and `speech-dispatcher` for the fallback voice.

## Updating

```sh
cd applecat-pkgbuilds
git pull
cd applecat-both-dev-bin
makepkg -si
```

A `-git` package takes the newest commit whenever you run `makepkg`, without `git pull`. Only the newest three development builds stay on GitHub, so a `-dev-bin` package that has fallen behind can't be downloaded any more. `git pull` first.

## Removing

`sudo pacman -Rns applecat-dev-bin applecat-cli-dev-bin applecat-common`, or the ones that you have. Your settings and history stay in `~/.local/share/applecat`.

## Where the downloads come from

GitHub builds them from every push to `dev` that passes AppleCat's tests, and from every release, on its own x86-64 and ARM computers. It signs which repository, workflow and commit made each one.

A workflow here looks for new ones every few hours. It takes a download only when that signature says that AppleCat's own workflow for these made it, on GitHub's computers, from the commit that the release has and the right branch: `main` for releases, `dev` for development builds. The packages that are built from a release's source take its commit only when all of its downloads pass that. The packages for the desktop, for the terminal and for both move on together, and never back to an older version by themselves. Then it writes the checksum into the PKGBUILD, and `makepkg` refuses any other file.

To check a download yourself, with the GitHub CLI:

```sh
cd applecat-pkgbuilds/applecat-dev-bin
makepkg --verifysource
. ./PKGBUILD
gh attestation verify "applecat-$_version-linux-$(uname -m).tar.gz" \
    --repo CatsAreCool710/applecat.linux \
    --signer-workflow CatsAreCool710/applecat.linux/.github/workflows/dev.yml \
    --source-ref refs/heads/dev
```

For a release, it is `release.yml` and `refs/heads/main`.

### What is tested

Before the workflow commits a change, it builds each package that changed in a clean Arch Linux, checks the PKGBUILD and the package with `namcap`, and installs it. Every program and native library has to find the libraries it needs, and every program has to say its version, the desktop version's without a window. The desktop version's menu entry, links and file type have to be known to the system. Then it is removed again.

That Arch Linux is the image that `.github/arch/Dockerfile` names, with its date and checksum. Every run first brings all that is in it up to date. Once a month Dependabot offers a newer one. Take it, because pacman may not get along with one that is many months old. It is for x86-64. For ARM, only the downloads are checked: their signatures and checksums. GitHub starts the ARM programs once when it builds them.

## Versions

A release is called what it is: `0.1.0`. A development build such as `0.1.0-dev.21` is `0.1.0dev21` here, because a package's version can't have a hyphen. pacman sorts it before `0.1.0`, the release it leads to. A `-git` package has the version, the number of commits and the commit, such as `0.1.0.r21.g2a22a78`.

## Working on them

Each folder stands alone, so what they share is written in each. `scripts/check.sh` compares them. After changing a PKGBUILD, write its `.SRCINFO` again:

```sh
makepkg --printsrcinfo > .SRCINFO
```

Turn on the hooks once with `git config core.hooksPath .githooks`. The first line of a commit message is a plain sentence of 72 characters at most.

- `scripts/check.sh` looks for secrets and checks the scripts, workflows, PKGBUILDs and `.SRCINFO` files, with whichever tools you have. GitHub does all of it.
- `scripts/update.sh` moves the packages to the newest builds, as the workflow does.
- `scripts/test-package.sh FOLDER...` builds, checks, installs and removes packages. It changes the system it runs on, so use a container.

## License

The PKGBUILDs and scripts are under the [0BSD license](LICENSE). AppleCat itself is under the GNU General Public License, version 3 or later.

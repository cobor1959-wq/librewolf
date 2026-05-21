<div align="center">
  <img src="./patches/pref-pane/category-librewolf.svg" alt="" width="128" align="center"/>

# LibreWolf

</div>

This repository contains all the patches and theming that make up LibreWolf,
as well as scripts and a Makefile to build LibreWolf.
There is also the [Settings repository](https://codeberg.org/librewolf/settings),
which contains the LibreWolf preferences.

## Content

- [LibreWolf](#librewolf)
  - [Content](#content)
  - [Infra](#infra)
    - [Overview](#overview)
    - [Packages](#packages)
    - [Forks](#forks)
  - [Build](#build)
    - [Build: Tarball](#build-tarball)
    - [Build: Repository](#build-repository)
  - [Translations](#translations)
  - [Development](#development)
    - [Development: Patch](#development-patch)
    - [Development: Existing patch](#development-existing-patch)
    - [Development: Create patch for problems in Mozilla's Bugzilla](#development-create-patch-for-problems-in-mozillas-bugzilla)
      - [Development: Contribute](#development-contribute)
  - [MacOS and Windows](#macos-and-windows)

## Infra

### Overview

```mermaid
graph LR
    FFSRC(Firefox Source)

    FFSRC--Tarball--->Source

    subgraph LibreWolf/
    Settings(Settings)--"librewolf.cfg<br>policies.json"-->Source
    Website(Website<br><br>- Documentation<br>- FAQ)
    subgraph Browser/
        Source(Source<br><br><br>- Patches<br>- Theming<br>- Weblate<br>- Build scripts)
        bsys6(bsys6<br><br>New Docker building<br>repository)
        AppImage
        ArchGentoo["Arch / Gentoo"]
    end
    end
    Website-->librewolf.net
    Source--"Source tarball"-->bsys6
    AppImage--".appimage"-->librewolf.net
    bsys6--"Windows setup.exe"--->librewolf.net
    bsys6--"Windows portable.zip"--->librewolf.net
    bsys6--"Windows .msix"--->MS("Microsoft Store")
    bsys6--"Windows .nupkg"--->Chocolatey
    bsys6--"Linux binary tarball"--->Flathub
    bsys6--"Linux binary tarball"--> AppImage
    bsys6--"Linux .deb"--->repo.librewolf.net
    bsys6--"Linux .rpm"--->repo.librewolf.net
    bsys6--"Linux binary tarball<br>for 'librewolf-bin'"--> ArchGentoo
    Source--"Source tarball<br>for 'librewolf'"-->ArchGentoo
    ArchGentoo-->AUR_Overlay["AUR / Overlay"]
```

### Packages

These are the locations where people have their repositories and build artifacts.

Active:

- [Arch](https://codeberg.org/librewolf/arch) - Arch Linux package
- [BSYS6](https://codeberg.org/librewolf/bsys6) - Linux Mint, Fedora,
Ubuntu, MacOS, portable and setup for Windows
- [Gentoo](https://codeberg.org/librewolf/gentoo) - Gentoo GNU/Linux package

Downstream:

- [Alpine Linux](https://pkgs.alpinelinux.org/packages?name=librewolf&arch=)

### Forks

Previous:

- [CachyOS Browser](https://github.com/cachyos/cachyos-browser-settings)
- [FireDragon Browser](https://github.com/dr460nf1r3/firedragon-browser)

## Build

There are two ways to build LibreWolf.
You can either use the source tarball
or compile directly with this repository.

### Build: Tarball

First, let's **[download the latest tarball](https://codeberg.org/librewolf/source/releases)**.
This tarball is the latest produced by the [CI](https://codeberg.org/librewolf/source/actions?workflow=source-release.yaml).
You can also check the `sha256sum` of the tarball there.

```sh
tar xf <tarball>
cd <folder>
```

Then, you have to bootstrap your system to be able to build LibreWolf.
You only have to do this one time.
It is done by running the following command:

```sh
./mach --no-interactive bootstrap --application-choice=browser
```

Finally, you can build LibreWolf and then package or run it with the following commands:

```sh
./mach build
./mach package
# or
./mach run
```

To get all parameters of `./mach`, use:

```sh
./mach configure -- --help | less
```

### Build: Repository

First, clone this repository with Git:

```sh
git clone --recursive https://codeberg.org/librewolf/source.git librewolf-source
cd librewolf-source
```

Next, build the LibreWolf source code with the following command:

```sh
make dir
```

After that, you have to bootstrap your system to be able to build LibreWolf.
You only have to do this one time.
It is done by running the following command:

```sh
make bootstrap
```

Finally, you can build LibreWolf and then package or run it with the following commands:

```sh
make build
make package
# OR
make run
```

## Translations

We use Weblate to localize all LibreWolf-specific strings.
You can help us by translating LibreWolf into your language at
<https://translate.codeberg.org/engage/librewolf>.
Here is the current translation status:

<a href="https://translate.codeberg.org/engage/librewolf/">
  <img src="https://translate.codeberg.org/widget/librewolf/multi-auto.svg" alt="Translation status"/>
</a>

## Development

### Development: Patch

The easiest way to make patches is to go to the LibreWolf source folder:

```sh
cd librewolf-$(cat version)
git init
git add <path_to_file_you_changed>
git commit -am initial-commit
git diff > ../mypatch.patch
```

We have Gitter / Matrix rooms,
and on the website we have links to the various issue trackers.

### Development: Existing patch

The easiest way to make patches is to go to the LibreWolf source folder:

```sh
make fetch
./scripts/git-patchtree.sh patches/sed-patches/disable-pocket.patch
```

Now change the source tree the way you want,
keeping in mind to `git add` new files.
When done, you can create the new patch with:

```sh
cd firefox-<version>
git diff 4b825dc642cb6eb9a060e54bf8d69288fbee4904 HEAD > ../my-patch-name.patch
```

This ID is the hash value of the first commit, which is called `initial`.
Don't forget to commit changes before doing this diff,
or the patch will be incomplete.

### Development: Create patch for problems in Mozilla's [Bugzilla](https://bugzilla.mozilla.org)

Well, first of all:

- [Create an account](https://bugzilla.mozilla.org/createaccount.cgi).
- Handy link: [Bugs Filed Today](https://bugzilla.mozilla.org/buglist.cgi?cmdtype=dorem&remaction=run&namedcmd=Bugs%20Filed%20Today&sharer_id=1&list_id=15939480).
- The essential: [Firefox Source Tree Documentation](https://firefox-source-docs.mozilla.org/).

Now that you have a patch in LibreWolf, that's not enough to upload to Mozilla.
See, Mozilla only accepts patches against Nightly.
So here is how to do that:

If you have not done so already,
create the `mozilla-unified` folder and build Firefox with it:

```sh
hg clone https://hg.mozilla.org/mozilla-unified
cd mozilla-unified
hg update
MOZBUILD_STATE_PATH=$HOME/.mozbuild ./mach --no-interactive bootstrap --application-choice=browser
./mach build
./mach run
```

If you skipped the previous step, you could ensure that you're up to date with:

```sh
cd mozilla-unified
hg pull
hg update
```

Now you can apply your patch to Nightly:

```sh
patch -p1 -i ../mypatch.patch
```

Now, let Mercurial create the patch:

```sh
hg diff > ../my-nightly-patch.patch
```

And it can be uploaded to Bugzilla.

#### Development: Contribute

Time to start hacking! You should join us on [Matrix](https://chat.mozilla.org/),
say hello in the [Introduction channel](https://chat.mozilla.org/#/room/#introduction:mozilla.org),
and [find a bug to start working on](https://codetribute.mozilla.org/).
See the [Firefox Contributors' Quick Reference](https://firefox-source-docs.mozilla.org/contributing/contribution_quickref.html#firefox-contributors-quick-reference)
to learn how to test your changes,
send patches to Mozilla,
update your source code locally, and more.

## MacOS and Windows

We understand, life isn't always fair 😺.
The same steps as above apply you will just have to walk through
the beginning part of the guides for:

- [MacOS](https://firefox-source-docs.mozilla.org/setup/macos_build.html):
The cross-compiled Mac `.dmg` files are somewhat new.
They should work, perhaps with the exception of the `make setup-wasi` step.
- [Windows](https://firefox-source-docs.mozilla.org/setup/windows_build.html):
Building on Windows is not very well tested.

Help with testing these targets is always welcome.

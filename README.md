# homebrew-fisk

Homebrew tap for the [fisk](https://github.com/Andersbakken/fisk) distributed
compile client on macOS: `fiskc`, `fisk-daemon` and `fisk-monitor`.

## Install

```sh
brew tap andersbakken/fisk
brew trust andersbakken/fisk   # newer Homebrew refuses untrusted third-party taps
brew install fisk
brew services start fisk       # runs fisk-daemon now and at login
```

Upgrade with `brew update && brew upgrade fisk`. `brew services` restarts the
daemon on upgrade.

## What you get

| Path                                        | What                                            |
| ------------------------------------------- | ----------------------------------------------- |
| `$(brew --prefix)/bin/fiskc`                | the compiler wrapper                            |
| `$(brew --prefix)/bin/fisk-daemon`          | the per-host daemon (run by `brew services`)    |
| `$(brew --prefix)/bin/fisk-monitor`         | terminal monitor for the scheduler              |
| `$(brew --prefix)/opt/fisk/libexec/bin`     | `cc`, `c++`, `clang`, `clang++`, `gcc`, `g++` -> `fiskc` |
| `$(brew --prefix)/etc/fisk/*.conf`          | scheduler url and daemon socket                 |
| `$(brew --prefix)/var/log/fisk-daemon.log`  | daemon log                                      |

The configuration in `$(brew --prefix)/etc/fisk` points at the Netflix
scheduler. Edit it, or override it per user in `~/.config/fisk/client.conf`
and `~/.config/fisk/daemon.conf`. Homebrew keeps edited files across upgrades
and puts the new defaults next to them as `*.default`.

`fiskc` and `fisk-daemon` must agree on the socket (`/tmp/fisk.socket` by
default).

## Using it

Build systems that point `CC`/`CXX` at `fiskc` themselves (nrdp's `configure`
does when `fiskc` is in `PATH`) need nothing else. To send every compiler
invocation through fisk, put the wrappers first in `PATH`:

```sh
export PATH="$(brew --prefix)/opt/fisk/libexec/bin:$PATH"
```

`fiskc` finds the real compiler further down `PATH`. Use `--fisk-compiler=` (or
`FISK_COMPILER`) to name it explicitly.

macOS clients compile on the Linux builders when a builder has the same clang
built for Linux (for llvm-netflix: the same recipe). `fiskc` pins the exact
macOS target, SDK and linker version for those jobs; the objects are identical
to local ones.

## Releasing

A release needs the git tag `v<version>` pushed to GitHub and
`@andersbakken/fisk@<version>` published to npm: the formula builds `fiskc`
from the tag and takes the prebuilt daemon and monitor bundles from the npm
package. Then:

```sh
scripts/bump.sh <version>
git commit -am "fisk <version>" && git push
```

`brew install --HEAD fisk` builds everything, JavaScript included, from
`master`.

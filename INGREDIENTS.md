# Build ingredients

Everything Mavergreen/junie (`dev.mavergreen.junie`, installed at `/usr/local/mavergreen/junie`) depends on, and how a change to it reaches a release.

This product is **its own upstream**: nothing external releases it.

Junie itself is never shipped: the launcher downloads the official release JAR from JetBrains' `update-info.jsonl` manifest on the user's Mac into `~/.local/share/junie/versions` (or under `$XDG_DATA_HOME/junie/versions`). When the JAR embeds `mermaid-ascii/Darwin_x86_64/mermaid-ascii` (a Go 1.25.11 executable targeting macOS 12.0), `fetch.sh` patches it once with the bundled `drydock-macho-rewrite` against `recaulk`'s `libRecaulkSystem.dylib` (lowering `minos` to `10.9`, replacing `libSystem.B.dylib`, and redirecting `_SecTrustCopyCertificateChain` and `_SecTrustEvaluateWithError`).

`binary-backports` is not called directly: `jdk25` already requires `binary-backports` and invokes `binary-backports-resolve` automatically for any native library loaded through `System.load`, `System.loadLibrary`, or FFM. Measured on Junie `4327.12`, the only other macOS x86_64 binary in the JAR is `org/jline/nativ/Mac/x86_64/libjlinenative.jnilib` (`LC_VERSION_MIN_MACOSX 10.6`, SDK 10.10, links only `libSystem.B.dylib`; already 10.9-compatible).

## Runtime requires

Verified present before launch (`share/junie/requires`); installed as `.pkg` prerequisites by `install.sh` and enforced by the `.pkg` preinstall.

- recaulk
- jdk25
- computer-use-macosx: Junie's MCP server for driving the Mac, registered through `JUNIE_MCP_LOCATIONS` using a rendered `share/junie/mcp/computer-use-macosx.json` so user entries in `~/.junie/mcp/mcp.json` still take precedence.
- agent-command-shims: the GNU-style commands Junie's bash tool expects on 10.9 (`sed -i`, `head -n -1`, `timeout`), sourced via `BASH_ENV` from `share/junie/junie-env.sh` into `agent-command-shims/share/agent-command-shims/env.sh` (floor `20261214.2`, its first release).

## Build ingredients

| Ingredient | Pinned in | Renovate | On a bump |
|---|---|---|---|
| our own source (own upstream) | `UPSTREAM_VERSION`: the declared release intent, `YYYYMMDD`, bumped by hand | ❌ untrackable: nothing external releases it | bumping it on `main` is the decision to release |
| `drydock-macho-rewrite`, thinned to x86_64, which patches Junie's embedded `mermaid-ascii` on the user's Mac | `components/drydock/version`, verified against its release's `SHA256SUMS` at package time | ✅ custom manager, `github-releases` on `Mavergreen/drydock` | a bump repackages via `.N+1` |
| MacOSX10.9 SDK, CMake modules, compat guard, packaging and signing scripts | `Mavergreen/shipyard@v1` | ✅ github-actions manager tracks the tag | `@v1` moves without the pin changing, so nothing repackages by itself |
| Sparkle, in the updater | shipyard's `fetch_sparkle_framework.sh`, pinned by hash there | ❌ untrackable here: shipyard owns that pin | follows shipyard |
| jdk25, computer-use-macosx and agent-command-shims, CI only: installed in the 10.9 guest before junie, which requires them (`jdk25` also pulls in `binary-backports` and `recaulk`) | `components/jdk25/version`, `components/computer-use-macosx/version`, `components/agent-command-shims/version`, their `Mavergreen/` release tags | ✅ custom managers, `github-releases` | CI tests against the new version; nothing is shipped from them, so nothing republishes |

## Versioning

- self-upstream-date

The date comes from the newest own-code commit through shipyard's `release-version.sh`; ingredient-only or packaging-only releases keep that date and advance N. The package carries a launcher, not Junie: users fetch and switch upstream Junie releases independently of our releases.

## Declared state

- upstream: UPSTREAM_VERSION
- drydock: components/drydock/version

## Trust

- trust: deviates: QUEUE 286: runs on jdk25 and inherits its frozen build-time cacerts

## Upstream release notes

No upstream release notes: this repo is its own upstream; Junie's own notes live at `https://junie.jetbrains.com/whats-new` and are not tied to our releases.

## Conformance deviations

- unpinned:tests/readme-test.sh: it asserts that the README gives the end-user install one-liner, which installs the newest release by design; the test fetches nothing. Reconsider if the README's install command ever pins a version.

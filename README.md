# Junie for Mavericks

JetBrains' `junie` for Mac OS X 10.9 Mavericks.

Well, actually, it's just a script named `junie` that does these things for you:

- Verify `jdk25` is installed
- Fetch and SHA-256-verify the official Junie release JAR from JetBrains' `update-info.jsonl`
- Run it directly on `mavergreen-jdk-25` with update checks disabled

## How to use

```sh
curl -fsSL https://github.com/Mavergreen/junie/releases/latest/download/install.sh | sh
```

That installs `recaulk`, `binary-backports`, `jdk25`, `computer-use-macosx`, and `agent-command-shims` if needed, then unpacks the standalone archive in your home directory under `~/.local/share/junie` (or `$XDG_DATA_HOME/junie`) and links `~/.local/bin/junie`. Put `~/.local/bin` first on your `PATH`:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

Run it again to update. To install the system-wide `.pkg` kept current by its Sparkle updater instead:

```sh
curl -fsSL https://github.com/Mavergreen/junie/releases/latest/download/install.sh | sh -s -- --pkg
```

For a shared `/usr/local/bin/junie` that prefers the current account's standalone install over the system `.pkg`, follow the command printed by `install.sh`.

## Technical details

The official Junie distribution for macOS targets modern macOS and bundles an incompatible JRE. This port:

1. **Uses `mavergreen-jdk-25`**: executes the official Junie JAR directly with `java -jar` and `--enable-native-access=ALL-UNNAMED -Dapple.awt.UIElement=true`.
2. **Owns Junie updates**: sets `JUNIE_SKIP_UPDATE_CHECK=1` so background auto-updates never replace the managed JAR or shim, and intercepts `junie update` to fetch, verify, and patch the latest release JAR through the launcher.
3. **Patches embedded `mermaid-ascii`**: at fetch time, `fetch.sh` rewrites the JAR's `mermaid-ascii/Darwin_x86_64/mermaid-ascii` (Go 1.25.11, `minos 12.0`) with `drydock-macho-rewrite` against `recaulk`'s `libRecaulkSystem.dylib`, lowering `minos` to `10.9` and redirecting `_SecTrustCopyCertificateChain` and `_SecTrustEvaluateWithError`, so ASCII Mermaid rendering works on 10.9.
4. **Leaves `binary-backports` to `jdk25`**: Junie's embedded `libjlinenative.jnilib` already targets 10.6 (SDK 10.10) and links only `libSystem.B.dylib`, and `jdk25` already requires `binary-backports` and runs its hook automatically on every native library load.
5. **Wires `computer-use-macosx` and `agent-command-shims`**: registers `computer-use-macosx` via `JUNIE_MCP_LOCATIONS` (so user entries in `~/.junie/mcp/mcp.json` still take precedence) and prepends `agent-command-shims/bin` for Junie's non-interactive `bash -c` commands via `BASH_ENV` (`share/junie/junie-env.sh`), leaving interactive shells unchanged.

Builds use shipyard’s `x86_64` preset on Linux or macOS; release packaging and portable tests run on Linux, and installed launcher compatibility runs in a Mavericks VM.

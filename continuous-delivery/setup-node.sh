#!/usr/bin/env bash
# Makes the Node.js major version from builder.json (variables.node_version) the default node.
# Run it with bash, or source it when the install directory may not be writable (it then updates PATH).

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Read node_version with grep so the script also works on images without python3.
WANT="$(grep -o '"node_version":[[:space:]]*"[0-9]*"' "$ROOT/builder.json" | grep -o '[0-9][0-9]*')"
if [ -z "$WANT" ]; then
    echo "Could not read node_version from $ROOT/builder.json."
    return 1 2>/dev/null || exit 1
fi

current_major() {
    if command -v node >/dev/null 2>&1; then
        node -p 'process.versions.node.split(".")[0]'
    else
        echo none
    fi
}

install_node() {
    set -eo pipefail
    case "$(uname -s)" in
        Linux) OS=linux ;;
        Darwin) OS=darwin ;;
        *) echo "Unsupported OS $(uname -s)."; return 1 ;;
    esac
    ARCH="$(uname -m | sed 's/x86_64/x64/;s/aarch64/arm64/')"
    BASE_URL="https://nodejs.org/dist/latest-v${WANT}.x"
    WORK_DIR="$(mktemp -d)"
    curl -fsSL "$BASE_URL/SHASUMS256.txt" -o "$WORK_DIR/SHASUMS256.txt"
    TARBALL="$(grep -o "node-v${WANT}\.[0-9.]*-${OS}-${ARCH}\.tar\.gz" "$WORK_DIR/SHASUMS256.txt" | head -1)"
    curl -fsSL "$BASE_URL/$TARBALL" -o "$WORK_DIR/$TARBALL"
    if command -v sha256sum >/dev/null 2>&1; then
        (cd "$WORK_DIR" && grep " $TARBALL\$" SHASUMS256.txt | sha256sum -c -)
    else
        (cd "$WORK_DIR" && grep " $TARBALL\$" SHASUMS256.txt | shasum -a 256 -c -)
    fi
    # Install into /usr/local when writable, otherwise into the home directory and put it first on PATH.
    if [ -w /usr/local ] && { [ ! -e /usr/local/bin ] || [ -w /usr/local/bin ]; }; then
        tar -xzf "$WORK_DIR/$TARBALL" -C /usr/local --strip-components=1
    else
        PREFIX="$HOME/.node/node-v$WANT"
        rm -rf "$PREFIX" && mkdir -p "$PREFIX"
        tar -xzf "$WORK_DIR/$TARBALL" -C "$PREFIX" --strip-components=1
        export PATH="$PREFIX/bin:$PATH"
    fi
    rm -rf "$WORK_DIR"
}

if [ "$(current_major)" = "$WANT" ]; then
    echo "Node.js $(node -v) is already installed, using it."
elif command -v n >/dev/null 2>&1; then
    echo "Installing Node.js $WANT with n."
    n "$WANT" || { echo "n failed to install Node.js $WANT."; return 1 2>/dev/null || exit 1; }
else
    echo "Installing Node.js $WANT from nodejs.org."
    (install_node) || { echo "Node.js $WANT download failed."; return 1 2>/dev/null || exit 1; }
    # The subshell keeps set -e out of the caller, so redo the PATH update here when it used the home directory.
    if [ -x "$HOME/.node/node-v$WANT/bin/node" ]; then
        export PATH="$HOME/.node/node-v$WANT/bin:$PATH"
    fi
fi

hash -r
if [ "$(current_major)" != "$WANT" ]; then
    echo "Node.js $WANT setup failed, found $(node -v 2>/dev/null || echo 'no node') at $(command -v node || echo 'no path')."
    return 1 2>/dev/null || exit 1
fi
echo "Using Node.js $(node -v) from $(command -v node)."

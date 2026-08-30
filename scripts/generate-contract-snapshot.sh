#!/usr/bin/env bash
# Generates wiki/Contract-Snapshot.md from the canonical contract files.
# Embeds the source git hash and timestamp of each file so the snapshot
# is self-describing and independently verifiable.
#
# Run from RealityEngine_CI root:
#   bash wiki/scripts/generate-contract-snapshot.sh [--commit]
#
# --commit  Stage and commit the generated snapshot into the wiki submodule.

set -euo pipefail

CI_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORKSPACE="$(cd "$CI_DIR/.." && pwd)"
WIKI_DIR="$CI_DIR/wiki"
OUT="$WIKI_DIR/Contract-Snapshot.md"

stamp() {
    local file="$1" repo_dir="$2"
    git -C "$repo_dir" log -1 --format="%H %ai" -- "$(basename "$file")" 2>/dev/null \
        || echo "(untracked)"
}

section() {
    local label="$1" file="$2" repo_dir="$3"
    local hash_line; hash_line="$(stamp "$file" "$repo_dir")"
    local hash="${hash_line%% *}"
    local ts="${hash_line#* }"
    printf '\n## %s\n\n' "$label"
    printf 'Source: `%s`  \n' "${file#"$WORKSPACE/"}"
    printf 'Commit: `%s`  \n' "${hash:0:12}"
    printf 'As of:  `%s`\n\n' "$ts"
    printf '```\n'
    cat "$file"
    printf '\n```\n'
}

GENERATED_AT="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"

{
printf '# RealityEngine Contract Snapshot\n\n'
printf 'Generated: `%s`\n\n' "$GENERATED_AT"
printf 'This snapshot was produced by `wiki/scripts/generate-contract-snapshot.sh`\n'
printf 'from the canonical contract files at the commits shown below.\n'
printf 'It is a read-only reference; edit the source files, not this page.\n'

section "Deployment Contract" \
    "$CI_DIR/DEPLOYMENT_CONTRACT.md" \
    "$CI_DIR"

section "Integrated Specification" \
    "$CI_DIR/INTEGRATED_SPECIFICATION.md" \
    "$CI_DIR"

# The single master, in RealityEngine_CI. This read
# ../RealityEngine_CPP/SURFACE_SPEC.md, which since RealityEngine_CI#180 holds a
# ~1.6KB pointer rather than the ~24KB specification — so the next run of this
# script would have embedded the pointer text as the contract, silently, since
# the file still exists and nothing here had reason to complain
# (RealityEngine_CI#183).
section "Surface Specification (single master)" \
    "$CI_DIR/SURFACE_SPEC.md" \
    "$CI_DIR"

} > "$OUT"

echo "wrote $OUT"

if [[ "${1:-}" == "--commit" ]]; then
    git -C "$WIKI_DIR" add Contract-Snapshot.md
    git -C "$WIKI_DIR" commit -m "docs: regenerate contract snapshot ($GENERATED_AT)"
    echo "committed snapshot to wiki"
fi

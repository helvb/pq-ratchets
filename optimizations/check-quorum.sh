#!/usr/bin/env bash
# Local diagnostic only. Set OPEN_MATH_VERIFIER_DIR to the pnp.fun checkout
# pinned in .open-math/open.json, with its Python dependencies and Anvil installed.
set -euo pipefail
cd "$(dirname "$0")/.."
target=quorum-precomputed-quotient-evm
source_file=optimizations/QuorumQuotient.sol
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

jq -e --arg id "$target" '.ratchets[] | select(.id == $id)' \
    .open-math/open-policy.json > "$tmp/config.json"
"${RATCHET_SOLC:-solc}" --evm-version prague --via-ir --optimize --optimize-runs 100000 \
    --metadata-hash none --no-cbor-metadata --bin-runtime -o "$tmp" "$source_file"
jq -n --arg target "$target" --rawfile source "$source_file" \
    --rawfile code "$tmp/QuorumQuotient.bin-runtime" '{
        format: "evm-equivalence-v1", target: $target, source: $source,
        bytecode: ("0x" + ($code | rtrimstr("\n"))),
        compiler: {language: "Solidity", optimize: true, optimize_runs: 100000, via_ir: true}
    }' > "$tmp/artifact.json"

"${RATCHET_PYTHON:-python3}" "${OPEN_MATH_VERIFIER_DIR:?}/scripts/verify_ratchet.py" \
    --local-dev --checker evm-equivalence-v1 --ratchet-config "$tmp/config.json" \
    --artifact "$tmp/artifact.json" --output "$tmp/report.json"
jq -e 'select(.result == "pass") | .report |
    select(.candidate_worst_gas < .reference_worst_gas) |
    {reference_worst_gas, candidate_worst_gas}' "$tmp/report.json"

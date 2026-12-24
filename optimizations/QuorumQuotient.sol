// SPDX-License-Identifier: MIT
// Adapted from glaux-eth/pq-stark-prover@6c03b1df0789f31151723ff8309159eeb2ab0f08
// quorum/contracts/src/generated/QuorumPrecomputed.sol:132-154.
pragma solidity ^0.8.28;

contract QuorumQuotient {
    uint256 private constant P = 0xffffffff00000001;
    uint256 private constant MASK = 0xffffffffffffffff;

    function quotient(uint256[7] calldata q, uint256 zn) external pure returns (uint256 value) {
        assembly ("memory-safe") {
            function unpack(v) -> a, b, c {
                // Leave a unmasked so its range check also rejects nonzero padding.
                a := shr(128, v)
                b := and(shr(64, v), MASK)
                c := and(v, MASK)
                if iszero(and(lt(a, P), and(lt(b, P), lt(c, P)))) { revert(0, 0) }
            }

            function step(acc, x, y, z, k) -> v {
                let a := shr(128, acc)
                let b := and(shr(64, acc), MASK)
                let c := and(acc, MASK)
                let u, h, w := unpack(k)
                u := mod(add(u, add(mul(a, x), shl(1, add(mul(b, z), mul(c, y))))), P)
                h := mod(add(h, add(add(mul(a, y), mul(b, x)), shl(1, mul(c, z)))), P)
                w := mod(add(w, add(add(mul(a, z), mul(b, y)), mul(c, x))), P)
                v := or(shl(128, u), or(shl(64, h), w))
            }

            let x, y, z := unpack(zn)
            value := calldataload(add(q, 192))
            let a, b, c := unpack(value) // Validate q[6] before using it as the initial accumulator.
            value := step(value, x, y, z, calldataload(add(q, 160)))
            value := step(value, x, y, z, calldataload(add(q, 128)))
            value := step(value, x, y, z, calldataload(add(q, 96)))
            value := step(value, x, y, z, calldataload(add(q, 64)))
            value := step(value, x, y, z, calldataload(add(q, 32)))
            value := step(value, x, y, z, calldataload(q))
            value := step(value, add(x, sub(P, 1)), y, z, 0)
        }
    }
}

pragma circom 2.0.0;

include "../node_modules/circomlib/circuits/poseidon.circom";
include "../node_modules/circomlib/circuits/mimcsponge.circom";
include "../node_modules/circomlib/circuits/comparators.circom";

/*
 * MerkleProof
 * -----------
 * Recomputes a Merkle root from a leaf + sibling path.
 * Used INVERTED for non-revocation:
 * if computedRoot != revocationRoot → credential is NOT revoked.
 */
template MerkleProof(levels) {
    signal input leaf;
    signal input pathElements[levels];
    signal input pathIndices[levels];
    signal output root;

    component hashers[levels];
    signal levelHashes[levels + 1];
    signal lefts[levels];
    signal rights[levels];

    levelHashes[0] <== leaf;

    for (var i = 0; i < levels; i++) {
        // pathIndices[i] must be 0 or 1
        // left  = pathIndices==0 ? levelHashes[i] : pathElements[i]
        // right = pathIndices==0 ? pathElements[i] : levelHashes[i]
        // Linearized: left = levelHashes[i] + pathIndices[i] * (pathElements[i] - levelHashes[i])
        lefts[i]  <== levelHashes[i]  + pathIndices[i] * (pathElements[i] - levelHashes[i]);
        rights[i] <== pathElements[i] + pathIndices[i] * (levelHashes[i]  - pathElements[i]);

        hashers[i] = MiMCSponge(2, 220, 1);
        hashers[i].ins[0] <== lefts[i];
        hashers[i].ins[1] <== rights[i];
        hashers[i].k <== 0;
        levelHashes[i + 1] <== hashers[i].outs[0];
    }

    root <== levelHashes[levels];
}
/*
 * KYCCredential
 * -------------
 * Proves: I hold a valid, non-revoked KYC credential bound to my wallet.
 * Reveals nothing about nationalID.
 *
 * Public inputs:
 *   identityCommitment  — Poseidon(nationalID, secretSalt), stored on-chain
 *   walletAddress       — Ethereum address as field element
 *   revocationRoot      — current Merkle root of revoked credentials
 *
 * Private inputs (never leave the prover's device):
 *   nationalID, secretSalt, credentialHash
 *   merklePathElements[20], merklePathIndices[20]
 *
 * Three constraints:
 *   1. Poseidon(nationalID, secretSalt)            == identityCommitment
 *   2. Poseidon(identityCommitment, walletAddress) == credentialHash
 *   3. MerkleRoot(credentialHash, path)            != revocationRoot
 */
template KYCCredential(MERKLE_LEVELS) {

    // ── Public inputs ──────────────────────────────────────────
    signal input identityCommitment;
    signal input walletAddress;
    signal input revocationRoot;

    // ── Private inputs ─────────────────────────────────────────
    signal input nationalID;
    signal input secretSalt;
    signal input credentialHash;
    signal input merklePathElements[MERKLE_LEVELS];
    signal input merklePathIndices[MERKLE_LEVELS];

    // ── Constraint 1: Identity binding ─────────────────────────
    // Poseidon(nationalID, secretSalt) must match on-chain commitment
    component commitmentHasher = Poseidon(2);
    commitmentHasher.inputs[0] <== nationalID;
    commitmentHasher.inputs[1] <== secretSalt;
    commitmentHasher.out === identityCommitment;

    // ── Constraint 2: Wallet binding ───────────────────────────
    // Ties this credential to a specific wallet — prevents reuse
    component walletHasher = Poseidon(2);
    walletHasher.inputs[0] <== identityCommitment;
    walletHasher.inputs[1] <== walletAddress;
    walletHasher.out === credentialHash;

    // ── Constraint 3: Non-revocation ───────────────────────────
    // Recompute Merkle root for our credentialHash + path.
    // If it matches revocationRoot → credential is revoked → reject.
    component merkle = MerkleProof(MERKLE_LEVELS);
    merkle.leaf <== credentialHash;
    for (var i = 0; i < MERKLE_LEVELS; i++) {
        merkle.pathElements[i] <== merklePathElements[i];
        merkle.pathIndices[i]  <== merklePathIndices[i];
    }

    component isRevoked = IsEqual();
    isRevoked.in[0] <== merkle.root;
    isRevoked.in[1] <== revocationRoot;
    isRevoked.out === 0;  // 0 = not revoked ✓
}

component main {public [identityCommitment, walletAddress, revocationRoot]} = KYCCredential(20);
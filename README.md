# Decentralised Land Registry

> A privacy-preserving, atomic coordination protocol for multi-institutional
> property registration on Ethereum L2.

## Problem

Land registry systems globally fail not because of missing digitization — but
because of missing coordination. In India, land disputes consume 66% of all
civil litigation. Countries like Kenya and Rwanda have digitized records
extensively, yet fraud and ownership disputes persist.

The root cause: no shared, tamper-evident coordination layer across institutions.

## Solution

An Ethereum L2-anchored canonical state layer shared across all government
departments — leaving existing databases completely untouched.
The blockchain is not the database. It is the trust anchor that makes all
other databases agree with each other.

## Architecture

| Layer | Component | What it solves |
|-------|-----------|----------------|
| 1 | ERC-721 Parcel Token | Canonical ownership state — one token per parcel |
| 2 | Transfer Multisig (3-of-3) | Atomic transfers — no partial or stuck state |
| 3 | Judicial Override (2-of-3) | Court actions — publicly auditable, never silent |
| 4 | ZK-KYC Circuit | Identity verified without revealing nationalID |
| 5 | Middleware Nodes | Per-department bridge — no existing system replaced |

## ZK-KYC Circuit — Core Research Contribution

The primary cryptographic contribution is a Groth16 ZK circuit that proves:

1. `Poseidon(nationalID, secretSalt) == identityCommitment` — identity binding
2. `Poseidon(identityCommitment, walletAddress) == credentialHash` — wallet binding
3. `MerkleRoot(credentialHash, path) != revocationRoot` — non-revocation

**The contract learns only that a valid, non-revoked human is present.
It learns nothing about who that person is.**

### Circuit Stats
```
Constraints : 26,927 non-linear
Public inputs  : 3  (identityCommitment, walletAddress, revocationRoot)
Private inputs : 43 (nationalID, secretSalt, path elements — never revealed)
Proving system : Groth16
Powers of Tau  : 2^16 (required for 27k constraints)
```

### Verified Proof ✅
```
snarkjs groth16 verify → [INFO] snarkJS: OK!
```

## Project Status

- [x] ZK-KYC circuit — compiled, witness generated, proof verified
- [x] Trusted setup — Powers of Tau ceremony complete
- [x] Verification key exported
- [ ] Smart contracts — in progress
- [ ] Testnet deployment — Arbitrum Sepolia
- [ ] Academic paper — in progress

## Quickstart

### Prerequisites
- Node.js >= 18
- circom 2.2.3 (`cargo install circom`)
- snarkjs (`npm install -g snarkjs`)

### Install
```bash
npm install
```

### Compile Circuit
```bash
circom circuits/kyc_credential.circom --r1cs --wasm --sym -o circuits/build/
```

### Trusted Setup
```bash
npx snarkjs powersoftau new bn128 16 circuits/build/pot16_0000.ptau -v
npx snarkjs powersoftau contribute circuits/build/pot16_0000.ptau circuits/build/pot16_0001.ptau --name="First contribution" -e="entropy"
npx snarkjs powersoftau prepare phase2 circuits/build/pot16_0001.ptau circuits/build/pot16_final.ptau -v
npx snarkjs groth16 setup circuits/build/kyc_credential.r1cs circuits/build/pot16_final.ptau circuits/build/kyc_credential_0000.zkey
npx snarkjs zkey contribute circuits/build/kyc_credential_0000.zkey circuits/build/kyc_credential_0001.zkey --name="contributor" -e="entropy"
npx snarkjs zkey export verificationkey circuits/build/kyc_credential_0001.zkey circuits/build/verification_key.json
```

### Generate & Verify Proof
```bash
node scripts/compute_inputs.js
node circuits/build/kyc_credential_js/generate_witness.js \
  circuits/build/kyc_credential_js/kyc_credential.wasm \
  circuits/input.json \
  circuits/build/witness.wtns
npx snarkjs groth16 prove circuits/build/kyc_credential_0001.zkey circuits/build/witness.wtns circuits/build/proof.json circuits/build/public.json
npx snarkjs groth16 verify circuits/build/verification_key.json circuits/build/public.json circuits/build/proof.json
```

## Tech Stack

- **Circom 2.2.3** — ZK circuit language
- **snarkjs** — Groth16 proving system  
- **circomlib** — Poseidon hash, MiMC, comparators
- **Hardhat** — smart contract development
- **Solidity 0.8.x** — ERC-721 parcel tokens, multisig contracts
- **OpenZeppelin** — contract standards
- **Ethereum L2** — Arbitrum / Polygon deployment target

## Research Context

Submitted as part of the **Ethereum Foundation PhD Fellowship Program 2026**.
RFP: Coordination Rails for City Governments & Urban Systems.

Primary research contribution: ZK credential architecture for government-scale
identity verification in property workflows, including circuit design for
revocation at national KYC scale and feasibility analysis of proof generation
on low-resource mobile devices.

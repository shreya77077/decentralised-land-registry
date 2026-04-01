const { buildPoseidon } = require("circomlibjs");

async function main() {
    const poseidon = await buildPoseidon();
    const F = poseidon.F;

    const nationalID = BigInt("123456789012");
    const secretSalt = BigInt("9876543210987654321");
    const walletAddress = BigInt("742159367891234567890123456789012345678901");

    // Constraint 1: identityCommitment = Poseidon(nationalID, secretSalt)
    const identityCommitment = F.toObject(poseidon([nationalID, secretSalt]));

    // Constraint 2: credentialHash = Poseidon(identityCommitment, walletAddress)
    const credentialHash = F.toObject(poseidon([identityCommitment, walletAddress]));

    console.log("identityCommitment:", identityCommitment.toString());
    console.log("credentialHash:    ", credentialHash.toString());

    // Write the correct input.json
    const input = {
        nationalID: nationalID.toString(),
        secretSalt: secretSalt.toString(),
        identityCommitment: identityCommitment.toString(),
        walletAddress: walletAddress.toString(),
        credentialHash: credentialHash.toString(),
        revocationRoot: "1",
        merklePathElements: ["1","2","3","4","5","6","7","8","9","10",
                             "11","12","13","14","15","16","17","18","19","20"],
        merklePathIndices:  ["0","0","0","0","0","0","0","0","0","0",
                             "0","0","0","0","0","0","0","0","0","0"]
    };

    require("fs").writeFileSync("circuits/input.json", JSON.stringify(input, null, 2));
    console.log("\nWritten circuits/input.json with correct values");
}

main().catch(console.error);

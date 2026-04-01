// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./ParcelToken.sol";

interface IKYCVerifier {
    function verifyProof(
        uint[2] calldata a,
        uint[2][2] calldata b,
        uint[2] calldata c,
        uint[3] calldata input
    ) external view returns (bool);
}

/**
 * @title TransferMultisig
 * @notice Layer 2 — Atomic 3-of-3 property transfer.
 * Requires: seller signature + buyer signature + registrar signature.
 * Enforces: no encumbrance, no freeze, valid ZK identity proofs.
 * If any condition fails or timeout passes — entire tx reverts.
 * No partial or stuck state is possible.
 */
contract TransferMultisig {

    ParcelToken public parcelToken;
    IKYCVerifier public kycVerifier;
    address public registrar;

    uint256 public constant TIMEOUT = 7 days;

    enum Status { Pending, Completed, Expired }

    struct Transfer {
        uint256 tokenId;
        address seller;
        address buyer;
        bool    sellerSigned;
        bool    buyerSigned;
        bool    registrarSigned;
        uint256 initiatedAt;
        Status  status;
    }

    mapping(bytes32 => Transfer) public transfers;

    event TransferInitiated(bytes32 indexed txHash, uint256 tokenId, address seller, address buyer);
    event Signed(bytes32 indexed txHash, address signer);
    event TransferCompleted(bytes32 indexed txHash, uint256 tokenId, address newOwner);
    event TransferExpired(bytes32 indexed txHash);

    constructor(address _parcelToken, address _kycVerifier, address _registrar) {
        parcelToken = ParcelToken(_parcelToken);
        kycVerifier = IKYCVerifier(_kycVerifier);
        registrar   = _registrar;
    }

    /// @notice Seller initiates transfer with their ZK proof
    function initiateTransfer(
        uint256 tokenId,
        address buyer,
        uint[2] calldata a,
        uint[2][2] calldata b,
        uint[2] calldata c,
        uint[3] calldata zkInputs  // [identityCommitment, walletAddress, revocationRoot]
    ) external returns (bytes32) {
        require(parcelToken.ownerOf(tokenId) == msg.sender, "Not owner");
        require(parcelToken.isTransferable(tokenId), "Parcel not transferable");
        require(kycVerifier.verifyProof(a, b, c, zkInputs), "Invalid ZK proof");

        bytes32 txHash = keccak256(abi.encodePacked(tokenId, msg.sender, buyer, block.timestamp));

        transfers[txHash] = Transfer({
            tokenId:          tokenId,
            seller:           msg.sender,
            buyer:            buyer,
            sellerSigned:     true,   // initiator has signed
            buyerSigned:      false,
            registrarSigned:  false,
            initiatedAt:      block.timestamp,
            status:           Status.Pending
        });

        emit TransferInitiated(txHash, tokenId, msg.sender, buyer);
        emit Signed(txHash, msg.sender);
        return txHash;
    }

    /// @notice Buyer signs with their ZK proof
    function buyerSign(
        bytes32 txHash,
        uint[2] calldata a,
        uint[2][2] calldata b,
        uint[2] calldata c,
        uint[3] calldata zkInputs
    ) external {
        Transfer storage t = transfers[txHash];
        require(t.status == Status.Pending,   "Not pending");
        require(msg.sender == t.buyer,        "Not buyer");
        require(!_isExpired(t),               "Transfer expired");
        require(kycVerifier.verifyProof(a, b, c, zkInputs), "Invalid ZK proof");

        t.buyerSigned = true;
        emit Signed(txHash, msg.sender);
        _tryExecute(txHash);
    }

    /// @notice Registrar countersigns — triggers atomic execution
    function registrarSign(bytes32 txHash) external {
        Transfer storage t = transfers[txHash];
        require(t.status == Status.Pending,      "Not pending");
        require(msg.sender == registrar,          "Not registrar");
        require(!_isExpired(t),                   "Transfer expired");
        require(t.sellerSigned && t.buyerSigned,  "Parties not signed");

        t.registrarSigned = true;
        emit Signed(txHash, msg.sender);
        _tryExecute(txHash);
    }

    function _tryExecute(bytes32 txHash) internal {
        Transfer storage t = transfers[txHash];
        if (t.sellerSigned && t.buyerSigned && t.registrarSigned) {
            t.status = Status.Completed;
            parcelToken.registryTransfer(t.seller, t.buyer, t.tokenId);
            emit TransferCompleted(txHash, t.tokenId, t.buyer);
        }
    }

    function expireTransfer(bytes32 txHash) external {
        Transfer storage t = transfers[txHash];
        require(t.status == Status.Pending, "Not pending");
        require(_isExpired(t), "Not yet expired");
        t.status = Status.Expired;
        emit TransferExpired(txHash);
    }

    function _isExpired(Transfer storage t) internal view returns (bool) {
        return block.timestamp > t.initiatedAt + TIMEOUT;
    }
}
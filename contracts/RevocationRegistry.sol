// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title RevocationRegistry
 * @notice Layer 4 support — Maintains the Merkle root of revoked KYC credentials.
 * Updated when: identity expires, legal capacity changes, court restriction imposed.
 * The ZK circuit checks credential is NOT in this tree before allowing transfer.
 */
contract RevocationRegistry {
    address public authority; // Government KYC authority
    uint256 public root; // Current Merkle root of revoked credentials
    uint256 public updateCount;

    event RootUpdated(
        uint256 indexed updateCount,
        uint256 newRoot,
        string reason
    );

    modifier onlyAuthority() {
        require(msg.sender == authority, "Not authority");
        _;
    }

    constructor(uint256 initialRoot) {
        authority = msg.sender;
        root = initialRoot;
    }

    /// @notice Update revocation root — called when credentials are revoked
    function updateRoot(
        uint256 newRoot,
        string calldata reason
    ) external onlyAuthority {
        root = newRoot;
        updateCount++;
        emit RootUpdated(updateCount, newRoot, reason);
    }

    function getRoot() external view returns (uint256) {
        return root;
    }
}

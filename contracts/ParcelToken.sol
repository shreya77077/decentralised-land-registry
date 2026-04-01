// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title ParcelToken
 * @notice Layer 1 — One ERC-721 token per land parcel.
 * Stores only cryptographic commitments, never raw records.
 * This is the canonical ownership state all departments read from.
 */
contract ParcelToken is ERC721, Ownable {

    struct Parcel {
        string  propertyUID;        // Government-assigned parcel ID
        bytes32 gisHash;            // Hash of GIS boundary data
        bytes32 documentHash;       // IPFS CID hash of title documents
        bool    encumbered;         // Mortgage or lien active
        bool    frozen;             // Judicial freeze active
    }

    mapping(uint256 => Parcel) public parcels;
    uint256 public nextTokenId;

    // Only the TransferMultisig or JudicialOverride can call transfer functions
    address public transferContract;
    address public judicialContract;

    event ParcelMinted(uint256 indexed tokenId, string propertyUID, address owner);
    event EncumbranceUpdated(uint256 indexed tokenId, bool encumbered);
    event FreezeUpdated(uint256 indexed tokenId, bool frozen);

    modifier onlyAuthorized() {
        require(
            msg.sender == transferContract || 
            msg.sender == judicialContract ||
            msg.sender == owner(),
            "Not authorized"
        );
        _;
    }

    constructor() ERC721("LandParcel", "PARCEL") Ownable(msg.sender) {}

    function setTransferContract(address _transfer) external onlyOwner {
        transferContract = _transfer;
    }

    function setJudicialContract(address _judicial) external onlyOwner {
        judicialContract = _judicial;
    }

    /// @notice Mint a new parcel token — called by government registrar
    function mintParcel(
        address to,
        string calldata propertyUID,
        bytes32 gisHash,
        bytes32 documentHash
    ) external onlyOwner returns (uint256) {
        uint256 tokenId = nextTokenId++;
        parcels[tokenId] = Parcel({
            propertyUID:  propertyUID,
            gisHash:      gisHash,
            documentHash: documentHash,
            encumbered:   false,
            frozen:       false
        });
        _mint(to, tokenId);
        emit ParcelMinted(tokenId, propertyUID, to);
        return tokenId;
    }

    /// @notice Transfer ownership — only callable by TransferMultisig
    function registryTransfer(address from, address to, uint256 tokenId) 
        external onlyAuthorized 
    {
        require(!parcels[tokenId].frozen,     "Parcel is frozen");
        require(!parcels[tokenId].encumbered, "Parcel is encumbered");
        _transfer(from, to, tokenId);
    }

    function setEncumbrance(uint256 tokenId, bool status) external onlyAuthorized {
        parcels[tokenId].encumbered = status;
        emit EncumbranceUpdated(tokenId, status);
    }

    function setFreeze(uint256 tokenId, bool status) external onlyAuthorized {
        parcels[tokenId].frozen = status;
        emit FreezeUpdated(tokenId, status);
    }

    function isTransferable(uint256 tokenId) external view returns (bool) {
        return !parcels[tokenId].frozen && !parcels[tokenId].encumbered;
    }
}
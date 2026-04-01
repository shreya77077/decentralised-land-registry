// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./ParcelToken.sol";

/**
 * @title JudicialOverride
 * @notice Layer 3 — 2-of-3 judicial multisig for court actions.
 * Courts can freeze, encumber, or force-transfer a parcel.
 * Every action emits a public audit event with a case reference hash.
 * Courts cannot act silently — all actions are publicly verifiable.
 */
contract JudicialOverride {

    ParcelToken public parcelToken;

    // Three designated judicial signers (e.g. judge + court clerk + registry officer)
    address[3] public judicialSigners;

    enum ActionType { Freeze, Unfreeze, Encumber, RemoveEncumbrance, ForceTransfer }

    struct JudicialAction {
        uint256    tokenId;
        ActionType actionType;
        address    newOwner;      // only for ForceTransfer
        bytes32    caseHash;      // hash of court case reference
        uint8      signatureCount;
        mapping(address => bool) signed;
        bool       executed;
    }

    mapping(bytes32 => JudicialAction) public actions;

    event ActionProposed(bytes32 indexed actionId, uint256 tokenId, ActionType actionType, bytes32 caseHash);
    event ActionSigned(bytes32 indexed actionId, address signer);
    event ActionExecuted(bytes32 indexed actionId, uint256 tokenId, ActionType actionType, bytes32 caseHash);

    modifier onlyJudicial() {
        require(
            msg.sender == judicialSigners[0] ||
            msg.sender == judicialSigners[1] ||
            msg.sender == judicialSigners[2],
            "Not a judicial signer"
        );
        _;
    }

    constructor(address _parcelToken, address[3] memory _signers) {
        parcelToken    = ParcelToken(_parcelToken);
        judicialSigners = _signers;
    }

    function proposeAction(
        uint256    tokenId,
        ActionType actionType,
        address    newOwner,
        bytes32    caseHash
    ) external onlyJudicial returns (bytes32) {
        bytes32 actionId = keccak256(abi.encodePacked(tokenId, actionType, caseHash, block.timestamp));

        JudicialAction storage a = actions[actionId];
        a.tokenId     = tokenId;
        a.actionType  = actionType;
        a.newOwner    = newOwner;
        a.caseHash    = caseHash;
        a.executed    = false;

        // Proposer auto-signs
        a.signed[msg.sender] = true;
        a.signatureCount     = 1;

        emit ActionProposed(actionId, tokenId, actionType, caseHash);
        emit ActionSigned(actionId, msg.sender);
        return actionId;
    }

    function signAction(bytes32 actionId) external onlyJudicial {
        JudicialAction storage a = actions[actionId];
        require(!a.executed,             "Already executed");
        require(!a.signed[msg.sender],   "Already signed");

        a.signed[msg.sender] = true;
        a.signatureCount++;
        emit ActionSigned(actionId, msg.sender);

        // Execute on 2-of-3 threshold
        if (a.signatureCount >= 2) {
            _execute(actionId);
        }
    }

    function _execute(bytes32 actionId) internal {
        JudicialAction storage a = actions[actionId];
        a.executed = true;

        if (a.actionType == ActionType.Freeze) {
            parcelToken.setFreeze(a.tokenId, true);
        } else if (a.actionType == ActionType.Unfreeze) {
            parcelToken.setFreeze(a.tokenId, false);
        } else if (a.actionType == ActionType.Encumber) {
            parcelToken.setEncumbrance(a.tokenId, true);
        } else if (a.actionType == ActionType.RemoveEncumbrance) {
            parcelToken.setEncumbrance(a.tokenId, false);
        } else if (a.actionType == ActionType.ForceTransfer) {
            address currentOwner = parcelToken.ownerOf(a.tokenId);
            parcelToken.setFreeze(a.tokenId, false);
            parcelToken.registryTransfer(currentOwner, a.newOwner, a.tokenId);
        }

        emit ActionExecuted(actionId, a.tokenId, a.actionType, a.caseHash);
    }
}
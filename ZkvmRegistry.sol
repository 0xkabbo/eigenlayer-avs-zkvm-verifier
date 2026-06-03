// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title ZkvmRegistry
 * @dev On-chain settlement registry verifying zkVM computational proofs via restaked AVS operators.
 */
contract ZkvmRegistry is Ownable {

    struct VerificationJob {
        bytes32 imageId;          // Cryptographic hash of the zkVM guest program binary
        bytes32 journalDigest;    // Cryptographic digest of the committed output data
        uint32 accumulatedWeight; // Combined voting weight of confirming operators
        bool isValidated;         // Final execution settlement confirmation flag
    }

    mapping(bytes32 => VerificationJob) public verificationRegistry;
    mapping(address => uint32) public operatorStakeWeights;
    
    uint32 public totalStakedWeight;

    event ProofSubmitted(bytes32 indexed jobHash, bytes32 indexed imageId);
    event ProofSettled(bytes32 indexed jobHash, bool indexed success);

    constructor() Ownable(msg.sender) {}

    function updateOperatorWeight(address operator, uint32 weight) external onlyOwner {
        totalStakedWeight -= operatorStakeWeights[operator];
        operatorStakeWeights[operator] = weight;
        totalStakedWeight += weight;
    }

    /**
     * @notice Submits off-chain calculation proofs validated by restaked network infrastructure nodes.
     */
    function settleZkvmProof(
        bytes32 jobHash,
        bytes32 imageId,
        bytes32 journalDigest,
        address[] calldata signers
    ) external {
        require(!verificationRegistry[jobHash].isValidated, "AVSError: Proof payload already settled");

        uint32 combinedWeight = 0;
        for (uint256 i = 0; i < signers.length; i++) {
            combinedWeight += operatorStakeWeights[signers[i]];
        }

        // Verify that the signing quorum meets requirements (67% threshold check)
        uint32 weightPercentage = (combinedWeight * 100) / totalStakedWeight;
        require(weightPercentage >= 67, "AVSError: Quorum threshold parameters unfulfilled");

        verificationRegistry[jobHash] = VerificationJob({
            imageId: imageId,
            journalDigest: journalDigest,
            accumulatedWeight: combinedWeight,
            isValidated: true
        });

        emit ProofSettled(jobHash, true);
    }
}

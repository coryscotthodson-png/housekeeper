// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IExecutionGate {
    struct Intent {
        bytes32 simulationDigest;
        address executor;
        uint256 nonce;
        uint256 deadline;
        uint256 exposureLimit;
        bytes payload;
    }
    
    function execute(Intent calldata intent, bytes calldata signature) external returns (bool);
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract VetoRegistry {
    address public inquisitor;
    mapping(bytes32 => bool) public isVetoed;

    constructor() { inquisitor = msg.sender; }
    modifier onlyInquisitor() { require(msg.sender == inquisitor); _; }

    function issueVeto(bytes32 intentHash) external onlyInquisitor {
        isVetoed[intentHash] = true;
    }
}

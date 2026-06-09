// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract VetoRegistry {
    address public inquisitor;
    mapping(bytes32 => bool) public isVetoed;
    mapping(bytes32 => string) public vetoReasons;

    event VetoIssued(bytes32 indexed intentHash, string reason);

    constructor(address _inquisitor) {
        inquisitor = _inquisitor;
    }

    modifier onlyInquisitor() {
        require(msg.sender == inquisitor, "Not inquisitor");
        _;
    }

    function issueVeto(bytes32 intentHash, string calldata reason) external onlyInquisitor {
        isVetoed[intentHash] = true;
        vetoReasons[intentHash] = reason;
        emit VetoIssued(intentHash, reason);
    }
}

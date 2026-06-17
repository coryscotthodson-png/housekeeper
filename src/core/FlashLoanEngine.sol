// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.35;

import "./ExecutionGate.sol";

contract FlashLoanEngine {
    ExecutionGate public gate;

    struct Instruction {
        address target;
        bytes4 selector;
        bytes callData;
    }

    function setGate(address _gate) external {
        gate = ExecutionGate(_gate);
    }

    function executeCompiledTape(
        bytes32 intentId,
        uint256 nonce,
        Instruction[] calldata tape,
        bytes32[] calldata,
        bytes calldata signature,
        address
    ) external {
        gate.validateAndCommitIntent(intentId, nonce, tape, signature);

        for (uint256 i = 0; i < tape.length; i++) {
            (bool ok,) = tape[i].target.call(tape[i].callData);
            require(ok, "Execution failed");
        }
    }
}

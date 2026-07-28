// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.35;

import "forge-std/Test.sol";
import "src/core/ExecutionGate.sol";
import "src/crypto/IntentSpec.sol";
import "src/core/FlashLoanEngine.sol";

contract FuzzExecutionGate is Test {
    ExecutionGate gate;

    function setUp() public {
        gate = new ExecutionGate(address(0xBEEF));
    }

    // Fuzz a single-instruction tape and ensure hashTape is deterministic and digest builds
    function testFuzz_hashTape_and_digest(address target, bytes4 selector, bytes calldata callData, bytes32 simulationDigest, uint256 nonce) public {
        FlashLoanEngine.Instruction[] memory tape = new FlashLoanEngine.Instruction[](1);
        tape[0].target = target;
        tape[0].selector = selector;
        tape[0].callData = callData;

        bytes32 h1 = IntentSpec.hashTape(tape);
        // calling twice should be equal
        bytes32 h2 = IntentSpec.hashTape(tape);
        assertEq(h1, h2);

        // build a digest with empty payload for sanity (uses domain separator from gate)
        bytes memory payload = callData;
        bytes32 digest = IntentSpec.digest(simulationDigest, address(this), nonce, block.timestamp + 1000, 0, payload, gate.DOMAIN_SEPARATOR());
        // digest should be non-zero in general
        assertTrue(digest != bytes32(0));
    }
}

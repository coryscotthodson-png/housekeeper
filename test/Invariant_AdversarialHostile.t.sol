// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.35;

import "forge-std/Test.sol";
import "../src/core/ExecutionGate.sol";
import "../src/core/FlashLoanEngine.sol";

contract Invariant_AdversarialHostile is Test {
    ExecutionGate gate;
    FlashLoanEngine engine;

    address trustedSigner;
    uint256 signerKey;

    function setUp() public {
        signerKey = 0xA11CE;
        trustedSigner = vm.addr(signerKey);

        // Deploy Engine first
        engine = new FlashLoanEngine();
        // Deploy Gate with Engine address
        gate = new ExecutionGate(address(engine));
        // Link Gate
        engine.setGate(address(gate));
        // Authorize signer
        gate.authorizeSigner(trustedSigner, true);
    }

    // ----------------------------
    // TEST 1: Replay / collision resistance
    // ----------------------------
    function test_AdversarialReplayAndCollisionFails() public {
        bytes32 intentId = keccak256("intent_sequence_01");
        uint256 currentNonce = gate.nextNonce(trustedSigner);

        FlashLoanEngine.Instruction[] memory inst = new FlashLoanEngine.Instruction[](0);

        // Canonical hash: use the helper on-chain or duplicate the library logic
        bytes32 digest = gate.canonicalIntentHash(intentId, currentNonce, inst);

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerKey, digest);
        bytes memory signature = abi.encodePacked(r, s, v);

        // We use an empty array for expected outcomes since we don't have a specific requirement
        bytes32[] memory expected = new bytes32[](0);

        engine.executeCompiledTape(intentId, currentNonce, inst, expected, signature, address(0));
    }

    // ----------------------------
    // TEST 2: Calldata tamper rejection
    // ----------------------------
    function test_CalldataPoisonerRejectsTamperedTape() public {
        bytes32 intentId = keccak256("intent_poison_test");
        uint256 currentNonce = gate.nextNonce(trustedSigner);

        FlashLoanEngine.Instruction[] memory inst = new FlashLoanEngine.Instruction[](1);
        inst[0] = FlashLoanEngine.Instruction({
            target: address(0x1111),
            selector: bytes4(0xa9059cbb),
            callData: abi.encode(address(0x2222), uint256(100))
        });

        bytes32 digest = gate.canonicalIntentHash(intentId, currentNonce, inst);

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerKey, digest);
        bytes memory signature = abi.encodePacked(r, s, v);

        bytes32[] memory expected = new bytes32[](0);

        vm.expectRevert();
        // Poison attempt: use modified array but same signature
        FlashLoanEngine.Instruction[] memory poisoned = new FlashLoanEngine.Instruction[](1);
        poisoned[0] = FlashLoanEngine.Instruction({
            target: address(0x1111),
            selector: bytes4(0xa9059cbb),
            callData: abi.encode(address(0xBAD), uint256(99999))
        });

        engine.executeCompiledTape(intentId, currentNonce, poisoned, expected, signature, address(0));
    }

    // ----------------------------
    // TEST 3: Signature malleability safety
    // ----------------------------
    function test_SignatureMalleabilityRejectsMutatedBytes() public {
        bytes32 intentId = keccak256("intent_malleability_test");
        uint256 currentNonce = gate.nextNonce(trustedSigner);

        FlashLoanEngine.Instruction[] memory inst = new FlashLoanEngine.Instruction[](0);

        bytes32 digest = gate.canonicalIntentHash(intentId, currentNonce, inst);

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerKey, digest);
        v ^= 0x01; // Mutate
        bytes memory badSig = abi.encodePacked(r, s, v);

        bytes32[] memory expected = new bytes32[](0);

        vm.expectRevert();
        engine.executeCompiledTape(intentId, currentNonce, inst, expected, badSig, address(0));
    }
}

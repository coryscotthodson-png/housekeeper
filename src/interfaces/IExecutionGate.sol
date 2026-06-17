// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.35;
import "../core/FlashLoanEngine.sol";

interface IExecutionGate {
    function verifyIntent(
        bytes32 intentId, 
        uint256 nonce, 
        FlashLoanEngine.Instruction[] calldata tape, 
        bytes calldata sig
    ) external view returns (address);

    function consumeNonce(address signer) external;
}

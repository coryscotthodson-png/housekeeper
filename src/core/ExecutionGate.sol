// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.35;

import "../crypto/IntentSpec.sol";
import "../interfaces/IExecutionGate.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "./FlashLoanEngine.sol";

contract ExecutionGate is IExecutionGate {
    using ECDSA for bytes32;

    address public immutable ENGINE;
    bytes32 public immutable DOMAIN_SEPARATOR;
    mapping(address => uint256) public nextNonce;
    mapping(address => bool) public isAuthorized;

    constructor(address _engine) {
        ENGINE = _engine;
        DOMAIN_SEPARATOR = keccak256(
            abi.encode(
                keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
                keccak256(bytes("Housekeeper")),
                keccak256(bytes("1")),
                block.chainid,
                address(this)
            )
        );
    }

    function authorizeSigner(address signer, bool status) external {
        isAuthorized[signer] = status;
    }

    function canonicalIntentHash(
        bytes32 intentId,
        uint256 nonce,
        FlashLoanEngine.Instruction[] calldata tape
    ) external view returns (bytes32) {
        return IntentSpec.digest(intentId, nonce, IntentSpec.hashTape(tape), DOMAIN_SEPARATOR);
    }

    function validateAndCommitIntent(
        bytes32 intentId,
        uint256 nonce,
        FlashLoanEngine.Instruction[] calldata tape,
        bytes calldata sig
    ) external returns (address signer, bytes32 intentHash) {
        bytes32 digest = IntentSpec.digest(intentId, nonce, IntentSpec.hashTape(tape), DOMAIN_SEPARATOR);
        signer = digest.recover(sig);
        require(isAuthorized[signer], "Signer not authorized");
        require(nonce == nextNonce[signer], "Bad nonce");
        nextNonce[signer]++;
        intentHash = digest;
    }

    function verifyIntent(
        bytes32 intentId, 
        uint256 nonce, 
        FlashLoanEngine.Instruction[] calldata tape, 
        bytes calldata sig
    ) external view override returns (address) {
        bytes32 digest = IntentSpec.digest(intentId, nonce, IntentSpec.hashTape(tape), DOMAIN_SEPARATOR);
        return digest.recover(sig);
    }

    function consumeNonce(address signer) external override {
        nextNonce[signer]++;
    }
}

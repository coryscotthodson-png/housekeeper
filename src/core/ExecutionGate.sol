// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.35;

import "../crypto/IntentSpec.sol";
import "../interfaces/IExecutionGate.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "./FlashLoanEngine.sol";

contract ExecutionGate is IExecutionGate {
    using ECDSA for bytes32;

    /* ========== ERRORS ========== */
    error SignerNotAuthorized(address signer);
    error BadNonce(address signer, uint256 expected, uint256 got);
    error InvalidSignatureLength(uint256 len);
    error IntentExpired(uint256 deadline, uint256 nowTs);
    error OnlyEngine(address caller);
    error OnlyOwner(address caller);

    /* ========== EVENTS ========== */
    event AuthorizationChanged(address indexed signer, bool status);
    event OwnerChanged(address indexed previousOwner, address indexed newOwner);

    /* ========== STATE ========== */
    address public immutable ENGINE;
    bytes32 public immutable DOMAIN_SEPARATOR;
    mapping(address => uint256) public nextNonce;
    mapping(address => bool) public isAuthorized;

    // minimal owner implementation (keeps bytecode small)
    address public owner;

    constructor(address _engine) {
        ENGINE = _engine;

        DOMAIN_SEPARATOR = keccak256(
            abi.encode(
                keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
                keccak256(bytes("Housekeeper")), // must match signing client
                keccak256(bytes("1")),
                block.chainid,
                address(this)
            )
        );

        owner = msg.sender;
        emit OwnerChanged(address(0), owner);
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert OnlyOwner(msg.sender);
        _;
    }

    modifier onlyEngine() {
        if (msg.sender != ENGINE) revert OnlyEngine(msg.sender);
        _;
    }

    function setOwner(address newOwner) external onlyOwner {
        emit OwnerChanged(owner, newOwner);
        owner = newOwner;
    }

    function authorizeSigner(address signer, bool status) external onlyOwner {
        isAuthorized[signer] = status;
        emit AuthorizationChanged(signer, status);
    }

    /// Utility: compute canonical intent hash used for signing & verification
    function canonicalIntentHash(
        bytes32 intentId,
        uint256 nonce,
        FlashLoanEngine.Instruction[] calldata tape
    ) external view returns (bytes32) {
        return IntentSpec.digest(intentId, nonce, IntentSpec.hashTape(tape), DOMAIN_SEPARATOR);
    }

    /// Validate then commit nonce (increment). Reverts with typed errors.
    function validateAndCommitIntent(
        bytes32 intentId,
        uint256 nonce,
        FlashLoanEngine.Instruction[] calldata tape,
        bytes calldata sig
    ) external returns (address signer, bytes32 intentHash) {
        if (sig.length != 65) revert InvalidSignatureLength(sig.length);

        bytes32 digest = IntentSpec.digest(intentId, nonce, IntentSpec.hashTape(tape), DOMAIN_SEPARATOR);

        signer = digest.recover(sig);

        if (!isAuthorized[signer]) revert SignerNotAuthorized(signer);

        uint256 expected = nextNonce[signer];
        if (nonce != expected) revert BadNonce(signer, expected, nonce);

        // NOTE: if your IntentSpec includes a deadline field, check it here.
        // If deadline is encoded into the intentId or tape, ensure caller passes that value and check block.timestamp against it.

        // commit nonce after all checks succeed
        nextNonce[signer] = expected + 1;

        intentHash = digest;
    }

    function verifyIntent(
        bytes32 intentId,
        uint256 nonce,
        FlashLoanEngine.Instruction[] calldata tape,
        bytes calldata sig
    ) external view override returns (address) {
        if (sig.length != 65) revert InvalidSignatureLength(sig.length);

        bytes32 digest = IntentSpec.digest(intentId, nonce, IntentSpec.hashTape(tape), DOMAIN_SEPARATOR);
        return digest.recover(sig);
    }

    // allow the engine to consume a nonce on behalf of a signer (restricted)
    function consumeNonce(address signer) external override onlyEngine {
        nextNonce[signer]++;
    }
}

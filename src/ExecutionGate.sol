// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IVetoRegistry {
    function isVetoed(bytes32 intentHash) external view returns (bool);
}

contract ExecutionGate {
    struct Intent {
        bytes32 simulationDigest;
        address executor;
        uint256 nonce;
        uint256 deadline;
        uint256 exposureLimit;
        bytes payload;
    }

    IVetoRegistry public immutable vetoRegistry;

    bytes32 public constant INTENT_TYPEHASH =
        keccak256(
            "Intent(bytes32 simulationDigest,address executor,uint256 nonce,uint256 deadline,uint256 exposureLimit,bytes payload)"
        );

    bytes32 public constant DOMAIN_TYPEHASH =
        keccak256(
            "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
        );

    constructor(address _vetoRegistry) {
        vetoRegistry = IVetoRegistry(_vetoRegistry);
    }

    function _getIntentHash(Intent calldata intent) internal pure returns (bytes32) {
        return keccak256(
            abi.encode(
                intent.simulationDigest,
                intent.executor,
                intent.nonce,
                intent.deadline,
                intent.exposureLimit,
                keccak256(intent.payload)
            )
        );
    }

    function execute(Intent calldata intent, bytes calldata signature) external returns (bool) {
        require(block.timestamp <= intent.deadline, "Intent expired");

        bytes32 intentHash = _getIntentHash(intent);
        require(!vetoRegistry.isVetoed(intentHash), "Intent is vetoed");

        bytes32 structHash = keccak256(
            abi.encode(
                INTENT_TYPEHASH,
                intent.simulationDigest,
                intent.executor,
                intent.nonce,
                intent.deadline,
                intent.exposureLimit,
                keccak256(intent.payload)
            )
        );

        bytes32 domainSeparator = keccak256(
            abi.encode(
                DOMAIN_TYPEHASH,
                keccak256("HousekeeperExecutionGate"),
                keccak256("1"),
                block.chainid,
                address(this)
            )
        );

        bytes32 hash = keccak256(abi.encodePacked("\u0019\u0001", domainSeparator, structHash));

        require(signature.length == 65, "Invalid signature length");

        bytes32 r;
        bytes32 s;
        uint8 v;
        assembly {
            r := mload(add(signature, 32))
            s := mload(add(signature, 64))
            v := byte(0, mload(add(signature, 96)))
        }

        address signer = ecrecover(hash, v, r, s);
        require(signer == intent.executor, "Invalid signature");

        return true;
    }
}

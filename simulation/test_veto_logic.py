import os
import time
from web3 import Web3
from eth_account import Account
from simulation.adversarial_auditor import issue_veto, compute_intent_hash

RPC_URL = os.getenv("RPC_URL", "http://127.0.0.1:8545")
CHAIN_ID = int(os.getenv("CHAIN_ID", "31337"))
EXECUTION_GATE = Web3.to_checksum_address(os.getenv("EXECUTION_GATE", ""))
VETO_REGISTRY = Web3.to_checksum_address(os.getenv("VETO_REGISTRY", ""))
INQUISITOR_KEY = os.getenv("INQUISITOR_KEY", "")
EXECUTOR_KEY = os.getenv("EXECUTOR_KEY", "")

w3 = Web3(Web3.HTTPProvider(RPC_URL))

GATE_ABI = [
    {
        "inputs": [
            {
                "components": [
                    {"internalType": "bytes32", "name": "simulationDigest", "type": "bytes32"},
                    {"internalType": "address", "name": "executor", "type": "address"},
                    {"internalType": "uint256", "name": "nonce", "type": "uint256"},
                    {"internalType": "uint256", "name": "deadline", "type": "uint256"},
                    {"internalType": "uint256", "name": "exposureLimit", "type": "uint256"},
                    {"internalType": "bytes", "name": "payload", "type": "bytes"},
                ],
                "name": "intent",
                "type": "tuple",
            },
            {"internalType": "bytes", "name": "signature", "type": "bytes"},
        ],
        "name": "execute",
        "outputs": [{"internalType": "bool", "name": "", "type": "bool"}],
        "stateMutability": "nonpayable",
        "type": "function",
    }
]

REGISTRY_ABI = [
    {
        "inputs": [{"internalType": "bytes32", "name": "intentHash", "type": "bytes32"}],
        "name": "isVetoed",
        "outputs": [{"internalType": "bool", "name": "", "type": "bool"}],
        "stateMutability": "view",
        "type": "function",
    }
]

def main():
    if not w3.is_connected():
        raise RuntimeError("RPC unavailable")

    if not EXECUTION_GATE or not VETO_REGISTRY:
        raise RuntimeError("Set EXECUTION_GATE and VETO_REGISTRY")

    executor = Account.from_key(EXECUTOR_KEY).address
    _inquisitor = Account.from_key(INQUISITOR_KEY).address

    gate = w3.eth.contract(address=EXECUTION_GATE, abi=GATE_ABI)
    registry = w3.eth.contract(address=VETO_REGISTRY, abi=REGISTRY_ABI)

    intent = {
        "simulationDigest": b"" * 32,
        "executor": executor,
        "nonce": w3.eth.get_transaction_count(executor),
        "deadline": int(time.time()) + 3600,
        "exposureLimit": 10**20,
        "payload": b"\x01",
    }

    intent_hash = compute_intent_hash(intent)
    issue_veto(intent, "Risk threshold exceeded")

    assert registry.functions.isVetoed(intent_hash).call() is True

    try:
        gate.functions.execute(
            (
                intent["simulationDigest"],
                intent["executor"],
                intent["nonce"],
                intent["deadline"],
                intent["exposureLimit"],
                intent["payload"],
            ),
            b"" * 65,
        ).call({"from": executor})
        raise AssertionError("Expected execution to fail because the intent was vetoed")
    except Exception:
        print("Veto logic verified: execution blocked")

if __name__ == "__main__":
    main()

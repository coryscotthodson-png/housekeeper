import os
from web3 import Web3
from eth_account import Account

RPC_URL = os.getenv("RPC_URL", "http://127.0.0.1:8545")
REGISTRY_ADDRESS = Web3.to_checksum_address(os.getenv("VETO_REGISTRY", ""))
INQUISITOR_KEY = os.getenv("INQUISITOR_KEY", "")
CHAIN_ID = int(os.getenv("CHAIN_ID", "31337"))

w3 = Web3(Web3.HTTPProvider(RPC_URL))

REGISTRY_ABI = [
    {
        "inputs": [
            {"internalType": "bytes32", "name": "intentHash", "type": "bytes32"},
            {"internalType": "string", "name": "reason", "type": "string"},
        ],
        "name": "issueVeto",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function",
    }
]

def compute_intent_hash(intent):
    return w3.solidity_keccak(
        ["bytes32", "address", "uint256", "uint256", "uint256", "bytes32"],
        [
            intent["simulationDigest"],
            Web3.to_checksum_address(intent["executor"]),
            intent["nonce"],
            intent["deadline"],
            intent["exposureLimit"],
            w3.keccak(intent["payload"]),
        ],
    )

def issue_veto(intent, reason="Risk threshold exceeded"):
    if not REGISTRY_ADDRESS or not INQUISITOR_KEY:
        raise RuntimeError("Set VETO_REGISTRY and INQUISITOR_KEY")

    registry = w3.eth.contract(address=REGISTRY_ADDRESS, abi=REGISTRY_ABI)
    inquisitor = Account.from_key(INQUISITOR_KEY).address
    intent_hash = compute_intent_hash(intent)

    tx = registry.functions.issueVeto(intent_hash, reason).build_transaction({
        "from": inquisitor,
        "nonce": w3.eth.get_transaction_count(inquisitor),
        "chainId": CHAIN_ID,
        "gas": 300000,
        "gasPrice": w3.eth.gas_price,
    })

    signed = Account.sign_transaction(tx, INQUISITOR_KEY)
    tx_hash = w3.eth.send_raw_transaction(signed.raw_transaction)
    receipt = w3.eth.wait_for_transaction_receipt(tx_hash)
    print(f"Veto issued for {intent_hash.hex()}: {reason}")
    return tx_hash.hex(), receipt.status

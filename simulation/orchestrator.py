import os
import time
import json
from web3 import Web3
from eth_account import Account
from python.signing_service import sign_intent

RPC_URL = os.getenv("RPC_URL", "http://127.0.0.1:8545")
CHAIN_ID = int(os.getenv("CHAIN_ID", "31337"))
CONTRACT_ADDRESS = os.getenv("CONTRACT_ADDRESS", "")
PRIVATE_KEY = os.getenv("PRIVATE_KEY", "")
EXECUTOR_ADDRESS = os.getenv("EXECUTOR_ADDRESS", "")

ABI = json.loads("""
[
  {
    "inputs": [
      {
        "components": [
          {"internalType": "bytes32", "name": "simulationDigest", "type": "bytes32"},
          {"internalType": "address", "name": "executor", "type": "address"},
          {"internalType": "uint256", "name": "nonce", "type": "uint256"},
          {"internalType": "uint256", "name": "deadline", "type": "uint256"},
          {"internalType": "uint256", "name": "exposureLimit", "type": "uint256"},
          {"internalType": "bytes", "name": "payload", "type": "bytes"}
        ],
        "name": "intent",
        "type": "tuple"
      },
      {"internalType": "bytes", "name": "signature", "type": "bytes"}
    ],
    "name": "execute",
    "outputs": [{"internalType": "bool", "name": "", "type": "bool"}],
    "stateMutability": "nonpayable",
    "type": "function"
  }
]
""")

w3 = Web3(Web3.HTTPProvider(RPC_URL))

def orchestrate_trade(simulation_digest: bytes, exposure_limit: int, payload: bytes):
    if not w3.is_connected():
        raise RuntimeError("Could not connect to local RPC")

    if not CONTRACT_ADDRESS or not PRIVATE_KEY or not EXECUTOR_ADDRESS:
        raise RuntimeError("Set CONTRACT_ADDRESS, PRIVATE_KEY, and EXECUTOR_ADDRESS")

    executor = Web3.to_checksum_address(EXECUTOR_ADDRESS)
    contract_address = Web3.to_checksum_address(CONTRACT_ADDRESS)

    nonce = w3.eth.get_transaction_count(executor)

    intent = {
        "simulationDigest": simulation_digest,
        "executor": executor,
        "nonce": nonce,
        "deadline": int(time.time()) + 3600,
        "exposureLimit": exposure_limit,
        "payload": payload,
    }

    signed = sign_intent(intent, PRIVATE_KEY, CHAIN_ID, contract_address)

    contract = w3.eth.contract(address=contract_address, abi=ABI)

    tx = contract.functions.execute(
        (
            intent["simulationDigest"],
            intent["executor"],
            intent["nonce"],
            intent["deadline"],
            intent["exposureLimit"],
            intent["payload"],
        ),
        signed.signature
    ).build_transaction({
        "from": executor,
        "nonce": nonce,
        "chainId": CHAIN_ID,
        "gas": 500000,
        "gasPrice": w3.eth.gas_price,
    })

    raw = Account.sign_transaction(tx, PRIVATE_KEY).raw_transaction
    tx_hash = w3.eth.send_raw_transaction(raw)
    receipt = w3.eth.wait_for_transaction_receipt(tx_hash)
    return tx_hash.hex(), receipt.status

if __name__ == "__main__":
    digest = b"" * 32
    tx_hash, status = orchestrate_trade(digest, 1_000_000, b"")
    print(f"tx_hash={tx_hash}")
    print(f"status={status}")

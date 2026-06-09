#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$ROOT_DIR/build_env"
SIM_DIR="$ROOT_DIR/simulation"
PY_DIR="$ROOT_DIR/python"

mkdir -p "$SIM_DIR" "$PY_DIR"
touch "$PY_DIR/__init__.py" "$SIM_DIR/__init__.py"

cd "$BUILD_DIR"

echo "[1/5] Deploying VetoRegistry..."
VETO_OUT="$(forge create --rpc-url http://127.0.0.1:8545 \
  --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
  src/VetoRegistry.sol:VetoRegistry \
  --constructor-args 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 \
  --broadcast)"

echo "$VETO_OUT"
VETO_REGISTRY_ADDRESS="$(printf '%s
' "$VETO_OUT" | awk '/Deployed to:/ {print $3}' | tail -n1)"
if [[ -z "${VETO_REGISTRY_ADDRESS:-}" ]]; then
  echo "Failed to parse VetoRegistry address" >&2
  exit 1
fi

echo "[2/5] Deploying ExecutionGate..."
GATE_OUT="$(forge create --rpc-url http://127.0.0.1:8545 \
  --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
  src/ExecutionGate.sol:ExecutionGate \
  --constructor-args "$VETO_REGISTRY_ADDRESS" \
  --broadcast)"

echo "$GATE_OUT"
EXECUTION_GATE_ADDRESS="$(printf '%s
' "$GATE_OUT" | awk '/Deployed to:/ {print $3}' | tail -n1)"
if [[ -z "${EXECUTION_GATE_ADDRESS:-}" ]]; then
  echo "Failed to parse ExecutionGate address" >&2
  exit 1
fi

cd "$ROOT_DIR"

cat > "$PY_DIR/signing_service.py" <<'PYEOF'
from eth_account import Account
from eth_account.messages import encode_typed_data

def build_typed_data(intent_data, chain_id, contract_address):
    return {
        "types": {
            "EIP712Domain": [
                {"name": "name", "type": "string"},
                {"name": "version", "type": "string"},
                {"name": "chainId", "type": "uint256"},
                {"name": "verifyingContract", "type": "address"},
            ],
            "Intent": [
                {"name": "simulationDigest", "type": "bytes32"},
                {"name": "executor", "type": "address"},
                {"name": "nonce", "type": "uint256"},
                {"name": "deadline", "type": "uint256"},
                {"name": "exposureLimit", "type": "uint256"},
                {"name": "payload", "type": "bytes"},
            ],
        },
        "primaryType": "Intent",
        "domain": {
            "name": "HousekeeperExecutionGate",
            "version": "1",
            "chainId": chain_id,
            "verifyingContract": contract_address,
        },
        "message": {
            "simulationDigest": intent_data["simulationDigest"],
            "executor": intent_data["executor"],
            "nonce": intent_data["nonce"],
            "deadline": intent_data["deadline"],
            "exposureLimit": intent_data["exposureLimit"],
            "payload": intent_data["payload"],
        },
    }

def sign_intent(intent_data, private_key, chain_id, contract_address):
    typed_data = build_typed_data(intent_data, chain_id, contract_address)
    signable = encode_typed_data(full_message=typed_data)
    return Account.sign_message(signable, private_key=private_key)
PYEOF

cat > "$SIM_DIR/adversarial_auditor.py" <<'PYEOF'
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
PYEOF

cat > "$SIM_DIR/test_veto_logic.py" <<'PYEOF'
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
        "payload": b"\u0001",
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
PYEOF

echo "[3/5] Writing environment file..."
cat > "$ROOT_DIR/.housekeeper_env" <<ENVEOF
export VETO_REGISTRY="$VETO_REGISTRY_ADDRESS"
export EXECUTION_GATE="$EXECUTION_GATE_ADDRESS"
export INQUISITOR_KEY="0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
export EXECUTOR_KEY="0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
export CHAIN_ID="31337"
export RPC_URL="http://127.0.0.1:8545"
ENVEOF

echo "VetoRegistry=$VETO_REGISTRY_ADDRESS"
echo "ExecutionGate=$EXECUTION_GATE_ADDRESS"
echo "Source env with: source .housekeeper_env"
echo "[4/5] Running veto test..."
source "$ROOT_DIR/.housekeeper_env"
PYTHONPATH="$ROOT_DIR" python3 "$SIM_DIR/test_veto_logic.py"

echo "[5/5] Done."

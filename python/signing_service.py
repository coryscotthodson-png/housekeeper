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

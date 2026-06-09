import json
from web3 import Web3

# Auditor Configuration
INQUISITOR_KEY = "0x..." 
REGISTRY_ADDRESS = "0x..."

w3 = Web3(Web3.HTTPProvider('http://127.0.0.1:8545'))

def issue_veto(intent, reason="Risk threshold exceeded"):
    # Calculate hash identically to the contract
    intent_hash = w3.solidity_keccak(
        ['bytes32', 'address', 'uint256', 'uint256', 'uint256', 'bytes32'],
        [intent['digest'], intent['executor'], intent['nonce'], 
         intent['deadline'], intent['exposureLimit'], w3.keccak(intent['payload'])]
    )
    
    # Send Veto Transaction
    # contract.functions.issueVeto(intent_hash, reason).transact({...})
    print(f"Veto issued for {intent_hash.hex()}: {reason}")

# Monitoring loop logic would go here...

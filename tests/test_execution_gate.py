import time
import os
from python.signing_service import sign_intent

def test_signing():
    mock_intent = {
        'simulationDigest': b'\x00'*32,
        'executor': '0x' + '0'*39 + '1',
        'nonce': 1,
        'deadline': int(time.time()) + 3600,
        'exposureLimit': 1000000,
        'payload': b'\x01'
    }
    key = os.urandom(32)
    sig = sign_intent(mock_intent, key, 1, '0x' + '0'*39 + '2')
    print(f"Verified Signature: {sig.signature.hex()}")

if __name__ == "__main__":
    test_signing()

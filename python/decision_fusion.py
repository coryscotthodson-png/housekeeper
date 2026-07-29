import asyncio
import time
import os
from typing import Any, Dict, Callable, Optional

# Optional: use uvloop for lower-latency event loop (install via pip)
try:
    import uvloop
    asyncio.set_event_loop_policy(uvloop.EventLoopPolicy())
except Exception:
    pass

from eth_account import Account
from eth_account.messages import encode_structured_data

# Reuse signing_service.build_typed_data semantics. Keep a small, fast in-memory
# representation of the EIP-712 typed data and avoid reallocation where possible.

# NOTE: This file is a performance-minded control-plane template. You must adapt
# `serialize_payload`/`typed_data_template` to match the exact on-chain
# IntentSpec.hashTape and EIP-712 encoding used by the Solidity contract.

# Target: keep per-intent processing in Python as low-latency as possible.
# Real sub-millisecond per-intent on typical CPython is challenging; use PyPy
# or run on extremely fast hardware and tune I/O. This module minimizes
# allocations and schedules work with asyncio for low-latency processing.

DEFAULT_LOOP = asyncio.get_event_loop()

# Typed-data template that mirrors the Solidity Intent struct fields.
# Keep this as a shallow dict and clone only what changes per-intent.
typed_data_template = {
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
        "name": "Housekeeper",
        "version": "1",
        # chainId and verifyingContract are filled per-run
        "chainId": None,
        "verifyingContract": None,
    },
    "message": {
        # runtime filled fields
    },
}


def _hex_prefixed(b: bytes) -> str:
    """Return hex string prefixed with 0x without copying if possible."""
    return "0x" + b.hex()


class DecisionFusion:
    """High-performance decision fusion control plane.

    Usage:
      df = DecisionFusion(private_key, chain_id, contract_address)
      await df.start()
      await df.enqueue_intent(intent_dict)

    intent_dict keys expected:
      - simulationDigest: bytes (32)
      - executor: str (0x...)
      - nonce: int
      - deadline: int
      - exposureLimit: int
      - payload: bytes

    The module minimizes per-intent allocations by reusing the typed-data
    template and doing only minimal per-intent dict creation.
    """

    def __init__(
        self,
        private_key: str,
        chain_id: int,
        contract_address: str,
        max_concurrency: int = 64,
        loop: Optional[asyncio.AbstractEventLoop] = None,
    ) -> None:
        self.loop = loop or DEFAULT_LOOP
        self.account = Account.from_key(private_key)
        self.chain_id = chain_id
        self.contract_address = contract_address
        self.queue: asyncio.Queue = asyncio.Queue()
        self._running = False
        self._workers = []
        self._semaphore = asyncio.Semaphore(max_concurrency)

        # Pre-fill immutable domain values for fewer dict copies
        typed_data_template['domain']['chainId'] = chain_id
        typed_data_template['domain']['verifyingContract'] = contract_address

        # warm-up encoded typed-data machinery if needed
        # Note: encode_structured_data is relatively expensive; we only call it per-intent

    async def start(self, workers: int = 4) -> None:
        """Start worker tasks. Keep workers small and leverage semaphore for concurrency."""
        self._running = True
        for _ in range(workers):
            w = self.loop.create_task(self._worker())
            self._workers.append(w)

    async def stop(self) -> None:
        self._running = False
        # drain queue and wait for workers
        await self.queue.join()
        for w in self._workers:
            w.cancel()
        await asyncio.gather(*self._workers, return_exceptions=True)
        self._workers = []

    async def enqueue_intent(self, intent: Dict[str, Any]) -> None:
        await self.queue.put(intent)

    async def _worker(self) -> None:
        while self._running:
            try:
                intent = await self.queue.get()
            except asyncio.CancelledError:
                break

            # throttle concurrency
            async with self._semaphore:
                try:
                    t0 = time.perf_counter()
                    signed = await self.loop.run_in_executor(None, self._sign_intent_sync, intent)
                    # signed is eth-account SignedMessage with signature bytes
                    # Here you can push signed intent to network / engine with minimal overhead
                    t1 = time.perf_counter()
                    # Optionally record telemetry
                    # print(f"intent processed in {(t1 - t0)*1e6:.0f} us")
                except Exception:
                    # Handle per-intent failures; do not crash worker
                    pass
                finally:
                    self.queue.task_done()

    def _sign_intent_sync(self, intent: Dict[str, Any]):
        """Synchronous signing path executed in a threadpool to avoid Python GIL blocking
        the event loop. Keep this function allocation-light.
        """
        # Build message with minimal temporary allocations
        msg = {
            "types": typed_data_template["types"],
            "primaryType": "Intent",
            "domain": typed_data_template["domain"],
            "message": {
                "simulationDigest": _hex_prefixed(intent["simulationDigest"]) if isinstance(intent["simulationDigest"], bytes) else intent["simulationDigest"],
                "executor": intent["executor"],
                "nonce": int(intent["nonce"]),
                "deadline": int(intent["deadline"]),
                "exposureLimit": int(intent["exposureLimit"]),
                "payload": intent["payload"],
            },
        }

        # encode_structured_data expects a structured data dict and will do hashing
        signable = encode_structured_data(primitive=msg)
        signed = Account.sign_message(signable, private_key=self.account.key)
        return signed


# Simple standalone runner for testing
async def main_test():
    # Read private key from env for safety in CI
    pk = os.environ.get("HK_PRIVATE_KEY")
    if not pk:
        raise RuntimeError("Set HK_PRIVATE_KEY for test run")

    df = DecisionFusion(pk, chain_id=1, contract_address="0x0000000000000000000000000000000000000000")
    await df.start(workers=2)

    # Example test intent (32-byte digest, executor, nonce, deadline, exposure, payload)
    intent = {
        "simulationDigest": bytes.fromhex("00" * 32),
        "executor": "0x0000000000000000000000000000000000000000",
        "nonce": 0,
        "deadline": int(time.time()) + 60,
        "exposureLimit": 0,
        "payload": b"",
    }

    await df.enqueue_intent(intent)
    await asyncio.sleep(0.1)
    await df.stop()


if __name__ == "__main__":
    asyncio.run(main_test())

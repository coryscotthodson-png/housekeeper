#!/usr/bin/env bash
set -euo pipefail

cd ~/work/housekeeper/build_env
forge create --rpc-url http://127.0.0.1:8545 \
  --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
  src/VetoRegistry.sol:VetoRegistry \
  --constructor-args 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 \
  --broadcast

echo "Replace the placeholder registry address in the next command with the real deployed address."

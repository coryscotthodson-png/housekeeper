// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/VetoRegistry.sol";
import "../src/ExecutionGate.sol";

contract Deploy is Script {
    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address inquisitor = vm.envAddress("INQUISITOR_ADDRESS");

        vm.startBroadcast(deployerKey);
        VetoRegistry registry = new VetoRegistry(inquisitor);
        ExecutionGate gate = new ExecutionGate(address(registry));
        vm.stopBroadcast();

        console2.log("VetoRegistry:", address(registry));
        console2.log("ExecutionGate:", address(gate));
    }
}

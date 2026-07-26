// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import {Script, console} from "forge-std/Script.sol";
import {StockOracleRateProvider} from "../src/StockOracleRateProvider.sol";
import {IStockOracle} from "../src/interfaces/IStockOracle.sol";

contract Deploy is Script {
    // Monad StockOracle proxy
    address constant STOCK_ORACLE = 0x037848af338C38e1e0AB722bE80BF4C2E612a1F7;
    // BIL price ID
    bytes32 constant PRICE_ID = 0x8c744a35dcf16af5b20ee9fba365846ae8d495bc0039006d17cd75b70651ea25;
    // Maximum age of a quote served during a trading session. The feed updates about every 600 seconds in
    // every session type, so this tolerates three consecutive missed updates.
    uint256 constant MAX_PRICE_AGE = 1800;

    function run() external {
        vm.startBroadcast();
        StockOracleRateProvider provider =
            new StockOracleRateProvider(IStockOracle(STOCK_ORACLE), PRICE_ID, MAX_PRICE_AGE);
        vm.stopBroadcast();

        console.log("StockOracleRateProvider:", address(provider));

        // This call reverts unless the underlying is trading, so the script only completes during a session:
        // not at weekends, on market holidays, or if the feed has gone stale. That is deliberate, since it
        // confirms the provider returns a rate before the script finishes. Drop this line if deployment needs
        // to be possible while the market is closed.
        console.log("getRate():", provider.getRate());
    }
}

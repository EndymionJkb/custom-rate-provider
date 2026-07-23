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

    function run() external {
        vm.startBroadcast();
        StockOracleRateProvider provider =
            new StockOracleRateProvider(IStockOracle(STOCK_ORACLE), PRICE_ID);
        vm.stopBroadcast();

        console.log("StockOracleRateProvider:", address(provider));
        console.log("getRate():", provider.getRate());
    }
}

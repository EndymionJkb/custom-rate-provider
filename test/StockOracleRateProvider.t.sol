// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import {Test, console} from "forge-std/Test.sol";
import {StockOracleRateProvider} from "../src/StockOracleRateProvider.sol";
import {IStockOracle} from "../src/interfaces/IStockOracle.sol";

contract StockOracleRateProviderTest is Test {
    address constant STOCK_ORACLE = 0x037848af338C38e1e0AB722bE80BF4C2E612a1F7;
    bytes32 constant PRICE_ID = 0x8c744a35dcf16af5b20ee9fba365846ae8d495bc0039006d17cd75b70651ea25;

    StockOracleRateProvider internal provider;

    function setUp() public {
        vm.createSelectFork(vm.envOr("MONAD_RPC_URL", string("https://rpc.monad.xyz")));
        provider = new StockOracleRateProvider(IStockOracle(STOCK_ORACLE), PRICE_ID);
    }

    function test_getRate_matchesOracleScaled() public view {
        IStockOracle.PricePayload memory payload = IStockOracle(STOCK_ORACLE).latestPrice(PRICE_ID);
        uint256 expected = uint256(int256(payload.price)) * 1e10; // 8 -> 18 decimals

        uint256 rate = provider.getRate();
        console.log("oracle price (8dp):", uint256(int256(payload.price)));
        console.log("getRate (18dp):", rate);

        assertGt(rate, 0);
        assertEq(rate, expected);
        assertEq(address(provider.pricefeed()), STOCK_ORACLE);
        assertEq(provider.priceId(), PRICE_ID);
    }
}

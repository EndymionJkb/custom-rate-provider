// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import {Test, console} from "forge-std/Test.sol";
import {StockOracleRateProvider} from "../src/StockOracleRateProvider.sol";
import {IStockOracle} from "../src/interfaces/IStockOracle.sol";

/// @dev Stand-in for the StockOracle, so session and freshness behavior can be tested without a fork.
contract MockStockOracle is IStockOracle {
    PricePayload internal _payload;

    function setPayload(int128 price, uint64 feedUpdateTimestamp, Session session) external {
        _payload.price = price;
        _payload.bestBid = price;
        _payload.bestAsk = price;
        _payload.feedUpdateTimestamp = feedUpdateTimestamp;
        _payload.publishedAt = feedUpdateTimestamp;
        _payload.roundId = 1;
        _payload.session = uint8(session);
    }

    /// @dev Sets a session value directly, so a value outside the current enum can be tested.
    function setRawSession(uint8 session) external {
        _payload.session = session;
    }

    function decimals() external pure returns (uint8) {
        return 8;
    }

    function latestPrice(bytes32) external view returns (PricePayload memory) {
        return _payload;
    }
}

contract StockOracleRateProviderUnitTest is Test {
    bytes32 constant PRICE_ID = 0x8c744a35dcf16af5b20ee9fba365846ae8d495bc0039006d17cd75b70651ea25;
    uint256 constant MAX_PRICE_AGE = 1800;
    int128 constant PRICE_8DP = 9161000000; // 91.61 at 8 decimals

    MockStockOracle internal oracle;
    StockOracleRateProvider internal provider;

    function setUp() public {
        // Move away from a zero timestamp so a quote can be given an age without underflowing.
        vm.warp(10_000_000);
        oracle = new MockStockOracle();
        provider = new StockOracleRateProvider(IStockOracle(address(oracle)), PRICE_ID, MAX_PRICE_AGE);
    }

    function _setQuote(uint256 age, IStockOracle.Session session) internal {
        oracle.setPayload(PRICE_8DP, uint64(block.timestamp - age), session);
    }

    function test_scalesEightDecimalsToEighteen() public {
        _setQuote(0, IStockOracle.Session.REGULAR);
        assertEq(provider.getRate(), uint256(int256(PRICE_8DP)) * 1e10);
    }

    function test_acceptsEverySessionWhereUnderlyingTrades() public {
        IStockOracle.Session[4] memory trading = [
            IStockOracle.Session.PRE_MARKET,
            IStockOracle.Session.REGULAR,
            IStockOracle.Session.POST_MARKET,
            IStockOracle.Session.OVERNIGHT
        ];

        for (uint256 i = 0; i < trading.length; ++i) {
            _setQuote(0, trading[i]);
            assertGt(provider.getRate(), 0);
        }
    }

    function test_revertsWhenMarketClosed() public {
        _setQuote(0, IStockOracle.Session.CLOSED);
        vm.expectRevert("Market not trading");
        provider.getRate();
    }

    function test_revertsWhenSessionUnknown() public {
        _setQuote(0, IStockOracle.Session.UNKNOWN);
        vm.expectRevert("Market not trading");
        provider.getRate();
    }

    /// @dev A session value the contract does not recognize is rejected by the enum conversion, not served.
    function test_revertsWhenSessionOutsideEnum() public {
        _setQuote(0, IStockOracle.Session.REGULAR);
        oracle.setRawSession(6);
        vm.expectRevert();
        provider.getRate();
    }

    function test_revertsWhenQuoteOlderThanMaxAge() public {
        _setQuote(MAX_PRICE_AGE + 1, IStockOracle.Session.REGULAR);
        vm.expectRevert("Stale price rate response");
        provider.getRate();
    }

    function test_acceptsQuoteAtExactlyMaxAge() public {
        _setQuote(MAX_PRICE_AGE, IStockOracle.Session.REGULAR);
        assertGt(provider.getRate(), 0);
    }

    function test_revertsWhenPriceNotPositive() public {
        oracle.setPayload(0, uint64(block.timestamp), IStockOracle.Session.REGULAR);
        vm.expectRevert("Invalid price rate response");
        provider.getRate();
    }

    function testFuzz_freshTradingQuoteAlwaysScales(int128 price, uint256 age, uint8 session) public {
        price = int128(bound(int256(price), 1, type(int128).max / 1e10));
        age = bound(age, 0, MAX_PRICE_AGE);
        // 1 through 4 are the sessions in which the underlying trades.
        IStockOracle.Session tradingSession = IStockOracle.Session(bound(session, 1, 4));

        oracle.setPayload(price, uint64(block.timestamp - age), tradingSession);
        assertEq(provider.getRate(), uint256(int256(price)) * 1e10);
    }
}

contract StockOracleRateProviderForkTest is Test {
    address constant STOCK_ORACLE = 0x037848af338C38e1e0AB722bE80BF4C2E612a1F7;
    bytes32 constant PRICE_ID = 0x8c744a35dcf16af5b20ee9fba365846ae8d495bc0039006d17cd75b70651ea25;
    uint256 constant MAX_PRICE_AGE = 1800;

    StockOracleRateProvider internal provider;

    function setUp() public {
        vm.createSelectFork(vm.envOr("MONAD_RPC_URL", string("https://rpc.monad.xyz")));
        provider = new StockOracleRateProvider(IStockOracle(STOCK_ORACLE), PRICE_ID, MAX_PRICE_AGE);
    }

    /// @dev Asserts the provider agrees with whatever state the live feed is in, so this passes at any hour.
    function test_getRate_tracksLiveSessionState() public {
        IStockOracle.PricePayload memory payload = IStockOracle(STOCK_ORACLE).latestPrice(PRICE_ID);
        uint256 age = block.timestamp - payload.feedUpdateTimestamp;
        bool trading = payload.session >= uint8(IStockOracle.Session.PRE_MARKET) &&
            payload.session <= uint8(IStockOracle.Session.OVERNIGHT);

        console.log("session:", payload.session);
        console.log("quote age (seconds):", age);
        console.log("oracle price (8dp):", uint256(int256(payload.price)));

        if (trading && age <= MAX_PRICE_AGE) {
            assertEq(provider.getRate(), uint256(int256(payload.price)) * 1e10);
        } else if (trading == false) {
            vm.expectRevert("Market not trading");
            provider.getRate();
        } else {
            vm.expectRevert("Stale price rate response");
            provider.getRate();
        }

        assertEq(address(provider.pricefeed()), STOCK_ORACLE);
        assertEq(provider.priceId(), PRICE_ID);
        assertEq(provider.maxPriceAge(), MAX_PRICE_AGE);
    }
}

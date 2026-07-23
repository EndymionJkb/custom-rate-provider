// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

/**
 * @title StockOracle Interface
 * @notice Minimal interface for the Monad StockOracle price feed (e.g. BIL)
 */
interface IStockOracle {
    struct PricePayload {
        int128 price;
        int128 bestBid;
        int128 bestAsk;
        uint64 feedUpdateTimestamp;
        uint64 publishedAt;
        uint80 roundId;
        uint8 session; // IStockOracle.Session
    }

    function decimals() external pure returns (uint8);

    function latestPrice(bytes32 priceId) external view returns (PricePayload memory);
}

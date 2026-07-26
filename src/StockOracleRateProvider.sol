// SPDX-License-Identifier: GPL-3.0-or-later
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.

// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.

// You should have received a copy of the GNU General Public License
// along with this program.  If not, see <http://www.gnu.org/licenses/>.

pragma solidity ^0.8.0;

import "./interfaces/IRateProvider.sol";
import "./interfaces/IStockOracle.sol";

/**
 * @title StockOracle Rate Provider
 * @notice Returns a StockOracle price feed's quote for a fixed price ID
 * @dev Adapted from ChainlinkRateProvider for environments that use StockOracle
 *      (latestPrice(bytes32)) instead of Chainlink AggregatorV3 (latestRoundData).
 *      Rate providers are expected to respond with a fixed-point value with 18 decimals.
 */
contract StockOracleRateProvider is IRateProvider {
    IStockOracle public immutable pricefeed;
    bytes32 public immutable priceId;

    // Maximum age, in seconds, of a quote served while the underlying is trading. This only has to cover a
    // missed update inside a session; the scheduled gaps at night and over weekends are handled by the
    // session check in getRate, so the value can be set from the feed's update cadence.
    uint256 public immutable maxPriceAge;

    // Scale StockOracle output (typically 8 decimals) to 18-decimal rates
    uint256 internal immutable _scalingFactor;

    /**
     * @param feed - The StockOracle price feed contract
     * @param _priceId - The price ID to query (e.g. BIL)
     * @param _maxPriceAge - Maximum age in seconds of a quote served during a trading session
     */
    constructor(IStockOracle feed, bytes32 _priceId, uint256 _maxPriceAge) {
        pricefeed = feed;
        priceId = _priceId;
        maxPriceAge = _maxPriceAge;
        _scalingFactor = 10 ** (18 - feed.decimals());
    }

    /**
     * @return the value of the quote currency in terms of the base currency
     */
    function getRate() external view override returns (uint256) {
        IStockOracle.PricePayload memory payload = pricefeed.latestPrice(priceId);

        // Serve a price only from a session where the underlying is trading. This is written as a list of
        // permitted sessions rather than a test against CLOSED, so that a session value this contract does
        // not know about is rejected instead of served. The oracle sits behind an upgradeable proxy and
        // could add states later; a value outside the enum is rejected by the conversion on the next line.
        IStockOracle.Session session = IStockOracle.Session(payload.session);
        require(
            session == IStockOracle.Session.REGULAR ||
                session == IStockOracle.Session.PRE_MARKET ||
                session == IStockOracle.Session.POST_MARKET ||
                session == IStockOracle.Session.OVERNIGHT,
            "Market not trading"
        );

        // Measure age from feedUpdateTimestamp, when the venue produced the quote, rather than publishedAt,
        // when it reached the chain: a relay republishing an old quote would still look current under
        // publishedAt. A timestamp ahead of the current block reverts on the subtraction, which is intended.
        require(block.timestamp - payload.feedUpdateTimestamp <= maxPriceAge, "Stale price rate response");

        require(payload.price > 0, "Invalid price rate response");

        return uint256(int256(payload.price)) * _scalingFactor;
    }
}

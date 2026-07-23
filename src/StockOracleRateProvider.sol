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

import "@openzeppelin/contracts/utils/math/SafeMath.sol";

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

    // Scale StockOracle output (typically 8 decimals) to 18-decimal rates
    uint256 internal immutable _scalingFactor;

    /**
     * @param feed - The StockOracle price feed contract
     * @param _priceId - The price ID to query (e.g. BIL)
     */
    constructor(IStockOracle feed, bytes32 _priceId) {
        pricefeed = feed;
        priceId = _priceId;
        _scalingFactor = 10**SafeMath.sub(18, feed.decimals());
    }

    /**
     * @return the value of the quote currency in terms of the base currency
     */
    function getRate() external view override returns (uint256) {
        IStockOracle.PricePayload memory payload = pricefeed.latestPrice(priceId);
        require(payload.price > 0, "Invalid price rate response");
        return uint256(int256(payload.price)) * _scalingFactor;
    }
}

// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import { IPositionManager, PoolKey } from "./interfaces/IPositionManager.sol";
import { IUnistreetsFactory } from "./interfaces/IUnistreetsFactory.sol";
import { LaunchpadFactoryBase } from "./LaunchpadFactoryBase.sol";

/// @notice Fully fixed reference factory.
/// @dev The caller no longer supplies arbitrary calldata. The factory builds the
///      pool initialization itself from a typed PoolKey, validates that the key
///      contains the new launch token and the paired stock, forbids hooks, and
///      never calls `setApprovalForAll` or `multicall`. The LP NFT is still
///      custodied by the factory, but no caller can make the factory grant
///      operator rights or burn positions.
///
///      `mintPosition` is a harness-only PositionManager extension; a production
///      implementation would build a MINT_POSITION action internally instead of
///      accepting a caller-supplied action array.
contract LaunchpadFactoryAutoFixed is LaunchpadFactoryBase {
    uint160 private constant MIN_SQRT_PRICE = 4_295_128_739;
    uint160 private constant MAX_SQRT_PRICE = 1_461_446_703_485_210_103_287_273_052_203_988_822_378_723_970_342;

    constructor(IPositionManager positionManager_) LaunchpadFactoryBase(positionManager_) { }

    function launch(
        IUnistreetsFactory.Params calldata p,
        PoolKey calldata key,
        uint160 sqrtPriceX96,
        IUnistreetsFactory.SeedBuys calldata sb
    ) external payable returns (address token) {
        require(msg.value == 0, "eth not supported");
        require(key.hooks == address(0), "hooks not allowed");
        require(key.currency0 != address(0) && key.currency1 != address(0), "native not supported");
        require(key.currency0 < key.currency1, "unsorted currencies");
        require(key.fee <= 1_000_000, "fee too high");
        require(key.tickSpacing > 0 && key.tickSpacing <= 32_767, "tick spacing out of bounds");
        require(sqrtPriceX96 >= MIN_SQRT_PRICE && sqrtPriceX96 <= MAX_SQRT_PRICE, "sqrt price out of bounds");

        token = _deployToken(p);
        require(p.pairedStock != token, "paired stock token");
        require(key.currency0 == token || key.currency1 == token, "token not in pool");
        require(key.currency0 == p.pairedStock || key.currency1 == p.pairedStock, "paired stock not in pool");

        // Typed call. No caller-controlled calldata and no multicall.
        // forge-lint: disable-next-line(unused-return)
        positionManager.initializePool(key, sqrtPriceX96);

        uint256 positionId = 0;
        if (sb.totalPayIn > 0) {
            positionId = _mintPosition(token, p.pairedStock, sb.totalPayIn, p.seedAmount);
        }

        emit Launched(token, msg.sender, p.salt, positionId);
    }
}

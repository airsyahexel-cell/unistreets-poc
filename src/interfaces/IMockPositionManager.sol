// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import { IPositionManager, PoolKey } from "./IPositionManager.sol";

/// @notice Harness-only extension. The real V4 PositionManager does not expose
///         `mintPosition`; the local mock uses it to make the custody model
///         explicit without reimplementing the full V4 action encoding.
interface IMockPositionManager is IPositionManager {
    function mintPosition(address owner, address currency0, address currency1, uint256 amount0, uint256 amount1)
        external
        returns (uint256 tokenId);

    function getPosition(uint256 tokenId)
        external
        view
        returns (address owner, address currency0, address currency1, uint256 amount0, uint256 amount1, bool burned);

    function isPoolInitialized(PoolKey calldata key) external view returns (bool);
}

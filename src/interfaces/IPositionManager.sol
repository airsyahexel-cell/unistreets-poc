// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @notice The subset of Uniswap V4's PositionManager used by the incident.
/// @dev `multicall` self-delegatecalls every entry, so `msg.sender` is preserved
///      as the original caller (the factory) for every subcall.
struct PoolKey {
    address currency0;
    address currency1;
    uint24 fee;
    int24 tickSpacing;
    address hooks;
}

interface IPositionManager {
    function multicall(bytes[] calldata data) external payable returns (bytes[] memory results);
    function setApprovalForAll(address operator, bool approved) external;
    function isApprovedForAll(address owner, address operator) external view returns (bool);
    function nextTokenId() external view returns (uint256);
    function initializePool(PoolKey calldata key, uint160 sqrtPriceX96) external payable returns (int24 tick);
    function modifyLiquidities(bytes calldata unlockData, uint256 deadline) external payable;
    function ownerOf(uint256 tokenId) external view returns (address);
    function balanceOf(address owner) external view returns (uint256);
}

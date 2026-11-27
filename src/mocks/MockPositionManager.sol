// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import { IERC20 } from "../interfaces/IERC20.sol";
import { IMockPositionManager } from "../interfaces/IMockPositionManager.sol";
import { PoolKey } from "../interfaces/IPositionManager.sol";

/// @notice Local model of the parts of Uniswap V4's PositionManager that the
///         Unistreets incident touched.
/// @dev The important property is preserved exactly: `multicall` self-
///      delegatecalls every entry, so `msg.sender` inside each forwarded call
///      is the original caller (the factory), not the PositionManager.
///
///      The harness uses token amounts instead of V4 liquidity math, and
///      `mintPosition` is a harness-only helper. Action encoding for
///      BURN_POSITION (0x03) and TAKE_PAIR (0x11) matches the real ABI shape.
contract MockPositionManager is IMockPositionManager {
    struct Position {
        address owner;
        address currency0;
        address currency1;
        uint256 amount0;
        uint256 amount1;
        bool burned;
    }

    struct Pending {
        address currency0;
        address currency1;
        uint256 amount0;
        uint256 amount1;
    }

    mapping(uint256 => Position) private _positions;
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => bool)) private _operatorApprovals;
    mapping(bytes32 => bool) private _pools;
    mapping(address => Pending) private _pending;

    uint256 private _nextTokenId;

    event PoolInitialized(
        bytes32 indexed poolId,
        address currency0,
        address currency1,
        uint24 fee,
        int24 tickSpacing,
        address hooks,
        uint160 sqrtPriceX96,
        int24 tick
    );
    event PositionMinted(
        uint256 indexed tokenId,
        address indexed owner,
        address currency0,
        address currency1,
        uint256 amount0,
        uint256 amount1
    );
    event PositionBurned(uint256 indexed tokenId, address indexed caller, uint256 amount0, uint256 amount1);
    event PairTaken(
        address indexed caller,
        address indexed recipient,
        address currency0,
        address currency1,
        uint256 amount0,
        uint256 amount1
    );
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);
    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);

    function multicall(bytes[] calldata data) external payable override returns (bytes[] memory results) {
        results = new bytes[](data.length);
        for (uint256 i; i < data.length; i++) {
            if (data[i].length == 0) {
                results[i] = "";
                continue;
            }

            // Self-delegatecall preserves msg.sender. This is the exact
            // property that let the attacker act as the factory.
            (bool success, bytes memory result) = address(this).delegatecall(data[i]);
            if (!success) {
                assembly {
                    revert(add(result, 32), mload(result))
                }
            }
            results[i] = result;
        }
    }

    function initializePool(PoolKey calldata key, uint160 sqrtPriceX96) external payable override returns (int24) {
        bytes32 poolId = keccak256(abi.encode(key));
        require(!_pools[poolId], "pool exists");
        _pools[poolId] = true;
        emit PoolInitialized(
            poolId, key.currency0, key.currency1, key.fee, key.tickSpacing, key.hooks, sqrtPriceX96, int24(0)
        );
        return int24(0);
    }

    function setApprovalForAll(address operator, bool approved) external override {
        require(operator != msg.sender, "self approval");
        _operatorApprovals[msg.sender][operator] = approved;
        emit ApprovalForAll(msg.sender, operator, approved);
    }

    function isApprovedForAll(address owner, address operator) external view override returns (bool) {
        return _operatorApprovals[owner][operator];
    }

    function nextTokenId() external view override returns (uint256) {
        return _nextTokenId;
    }

    function ownerOf(uint256 tokenId) external view override returns (address) {
        Position storage position = _positions[tokenId];
        require(position.owner != address(0), "not minted");
        require(!position.burned, "burned");
        return position.owner;
    }

    function balanceOf(address owner) external view override returns (uint256) {
        return _balances[owner];
    }

    function mintPosition(address owner, address currency0, address currency1, uint256 amount0, uint256 amount1)
        external
        override
        returns (uint256 tokenId)
    {
        require(owner != address(0), "owner zero");
        require(currency0 != address(0) && currency1 != address(0), "currency zero");
        require(currency0 < currency1, "unsorted currencies");

        tokenId = ++_nextTokenId;
        _positions[tokenId] = Position({
            owner: owner, currency0: currency0, currency1: currency1, amount0: amount0, amount1: amount1, burned: false
        });
        _balances[owner] += 1;

        if (amount0 > 0) {
            require(IERC20(currency0).transferFrom(msg.sender, address(this), amount0), "transfer0 failed");
        }
        if (amount1 > 0) {
            require(IERC20(currency1).transferFrom(msg.sender, address(this), amount1), "transfer1 failed");
        }

        emit Transfer(address(0), owner, tokenId);
        emit PositionMinted(tokenId, owner, currency0, currency1, amount0, amount1);
    }

    function modifyLiquidities(bytes calldata unlockData, uint256 deadline) external payable override {
        // forge-lint: disable-next-line(block-timestamp)
        require(block.timestamp <= deadline, "expired");
        (bytes memory actions, bytes[] memory params) = abi.decode(unlockData, (bytes, bytes[]));
        require(actions.length == params.length, "length mismatch");

        for (uint256 i; i < actions.length; i++) {
            uint8 action = uint8(actions[i]);
            if (action == 0x03) {
                _burnPosition(params[i]);
            } else if (action == 0x11) {
                _takePair(params[i]);
            } else {
                revert("unsupported action");
            }
        }
    }

    function getPosition(uint256 tokenId)
        external
        view
        override
        returns (address owner, address currency0, address currency1, uint256 amount0, uint256 amount1, bool burned)
    {
        Position storage position = _positions[tokenId];
        return
            (
                position.owner,
                position.currency0,
                position.currency1,
                position.amount0,
                position.amount1,
                position.burned
            );
    }

    function isPoolInitialized(PoolKey calldata key) external view override returns (bool) {
        return _pools[keccak256(abi.encode(key))];
    }

    function _burnPosition(bytes memory params) internal {
        (uint256 tokenId, uint128 amount0Min, uint128 amount1Min,) =
            abi.decode(params, (uint256, uint128, uint128, bytes));

        Position storage position = _positions[tokenId];
        require(position.owner != address(0), "not minted");
        require(!position.burned, "burned");
        require(_isAuthorized(position.owner, msg.sender), "not authorized");
        require(position.amount0 >= amount0Min && position.amount1 >= amount1Min, "slippage");

        position.burned = true;
        _balances[position.owner] -= 1;

        Pending storage pending = _pending[msg.sender];
        require(pending.amount0 == 0 && pending.amount1 == 0, "pending exists");
        pending.currency0 = position.currency0;
        pending.currency1 = position.currency1;
        pending.amount0 = position.amount0;
        pending.amount1 = position.amount1;

        emit Transfer(position.owner, address(0), tokenId);
        emit PositionBurned(tokenId, msg.sender, position.amount0, position.amount1);
    }

    function _takePair(bytes memory params) internal {
        (address currency0, address currency1, address recipient) = abi.decode(params, (address, address, address));

        Pending storage pending = _pending[msg.sender];
        require(pending.amount0 > 0 || pending.amount1 > 0, "nothing to take");
        require(pending.currency0 == currency0 && pending.currency1 == currency1, "currency mismatch");
        require(recipient != address(0), "recipient zero");

        uint256 amount0 = pending.amount0;
        uint256 amount1 = pending.amount1;
        pending.amount0 = 0;
        pending.amount1 = 0;

        if (amount0 > 0) {
            require(IERC20(currency0).transfer(recipient, amount0), "take0 failed");
        }
        if (amount1 > 0) {
            require(IERC20(currency1).transfer(recipient, amount1), "take1 failed");
        }

        emit PairTaken(msg.sender, recipient, currency0, currency1, amount0, amount1);
    }

    function _isAuthorized(address owner, address caller) internal view returns (bool) {
        return owner == caller || _operatorApprovals[owner][caller];
    }
}

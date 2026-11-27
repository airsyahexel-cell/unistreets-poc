// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import { IERC20 } from "./interfaces/IERC20.sol";
import { IMockPositionManager } from "./interfaces/IMockPositionManager.sol";
import { IPositionManager } from "./interfaces/IPositionManager.sol";
import { IUnistreetsFactory } from "./interfaces/IUnistreetsFactory.sol";
import { LaunchToken } from "./LaunchToken.sol";

/// @notice Shared token-deployment and LP-custody plumbing for the local
///         Unistreets reconstructions.
/// @dev The vulnerable, selector-guarded, and fixed factories differ only in
///      how much caller-controlled calldata they accept. The token deployment
///      and custody model is deliberately identical so the regression tests
///      isolate the authorization/calldata bug.
abstract contract LaunchpadFactoryBase {
    IPositionManager public immutable positionManager;
    address public immutable tokenImplementation;

    mapping(address => uint256) private _positionIdOf;

    event Launched(address indexed token, address indexed launcher, bytes32 salt, uint256 positionId);

    constructor(IPositionManager positionManager_) {
        require(address(positionManager_) != address(0), "posm zero");
        positionManager = positionManager_;
        tokenImplementation = address(new LaunchToken());
    }

    function predict(bytes32 salt) public view virtual returns (address) {
        bytes32 bytecodeHash = keccak256(
            abi.encodePacked(
                hex"3d602d80600a3d3981f3363d3d373d3d3d363d73", tokenImplementation, hex"5af43d82803e903d91602b57fd5bf3"
            )
        );
        return address(uint160(uint256(keccak256(abi.encodePacked(hex"ff", address(this), salt, bytecodeHash)))));
    }

    function positionIdOf(address token) public view virtual returns (uint256) {
        return _positionIdOf[token];
    }

    function _deployToken(IUnistreetsFactory.Params calldata p) internal returns (address token) {
        require(p.pairedStock != address(0), "paired stock zero");
        require(p.supply > 0, "supply zero");

        token = predict(p.salt);
        require(token.code.length == 0, "salt used");
        token = _clone(tokenImplementation, p.salt);
        LaunchToken(token).initialize(p.name, p.symbol, p.supply, address(this));
    }

    /// @dev Mirrors the vulnerable factory's forwarding step: every entry is
    ///      executed by the PositionManager via self-delegatecall, so the
    ///      factory remains msg.sender.
    function _forwardCalls(bytes calldata initCalldata, bytes calldata modifyCalldata) internal {
        uint256 callCount = 0;
        if (initCalldata.length > 0) callCount++;
        if (modifyCalldata.length > 0) callCount++;
        if (callCount == 0) return;

        bytes[] memory calls = new bytes[](callCount);
        uint256 index = 0;
        if (initCalldata.length > 0) {
            calls[index++] = initCalldata;
        }
        if (modifyCalldata.length > 0) {
            calls[index++] = modifyCalldata;
        }
        // forge-lint: disable-next-line(unused-return)
        positionManager.multicall(calls);
    }

    function _mintPosition(address token, address payAsset, uint256 payAmount, uint256 seedAmount)
        internal
        returns (uint256 positionId)
    {
        require(payAmount > 0, "pay amount zero");
        require(seedAmount > 0, "seed amount zero");
        require(payAsset != address(0), "pay asset zero");
        require(payAsset != token, "pay asset token");

        require(IERC20(payAsset).transferFrom(msg.sender, address(this), payAmount), "pay transfer failed");
        require(IERC20(payAsset).approve(address(positionManager), payAmount), "pay approve failed");
        require(LaunchToken(token).approve(address(positionManager), seedAmount), "token approve failed");

        (address currency0, address currency1) = token < payAsset ? (token, payAsset) : (payAsset, token);
        uint256 amount0 = currency0 == token ? seedAmount : payAmount;
        uint256 amount1 = currency1 == token ? seedAmount : payAmount;

        positionId = IMockPositionManager(address(positionManager))
            .mintPosition(address(this), currency0, currency1, amount0, amount1);
        _positionIdOf[token] = positionId;
    }

    function _selector(bytes calldata data) internal pure returns (bytes4 selector) {
        require(data.length >= 4, "short calldata");
        assembly {
            selector := calldataload(data.offset)
        }
    }

    function _clone(address implementation, bytes32 salt) internal returns (address instance) {
        bytes memory code = abi.encodePacked(
            hex"3d602d80600a3d3981f3363d3d373d3d3d363d73", implementation, hex"5af43d82803e903d91602b57fd5bf3"
        );
        assembly {
            instance := create2(0, add(code, 0x20), mload(code), salt)
        }
        require(instance != address(0), "clone failed");
    }
}

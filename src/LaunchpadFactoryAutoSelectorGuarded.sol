// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import { IPositionManager } from "./interfaces/IPositionManager.sol";
import { IUnistreetsFactory } from "./interfaces/IUnistreetsFactory.sol";
import { LaunchpadFactoryBase } from "./LaunchpadFactoryBase.sol";

/// @notice A superficially hardened factory that allowlists the outer selectors
///         of the forwarded calldata.
/// @dev This is intentionally insufficient. Allowing `modifyLiquidities` lets
///      the attacker encode BURN_POSITION + TAKE_PAIR *inside* the call. Because
///      the PositionManager executes it as the factory, the factory's own
///      custody rights authorize the burn. The regression test proves that a
///      selector-only fix still loses the position.
contract LaunchpadFactoryAutoSelectorGuarded is LaunchpadFactoryBase {
    constructor(IPositionManager positionManager_) LaunchpadFactoryBase(positionManager_) { }

    function launch(
        IUnistreetsFactory.Params calldata p,
        bytes calldata initCalldata,
        bytes calldata modifyCalldata,
        IUnistreetsFactory.SeedBuys calldata sb
    ) external payable returns (address token) {
        require(msg.value == 0, "eth not supported");
        require(_selector(initCalldata) == IPositionManager.initializePool.selector, "init selector not allowed");
        if (modifyCalldata.length > 0) {
            require(
                _selector(modifyCalldata) == IPositionManager.modifyLiquidities.selector, "modify selector not allowed"
            );
        }

        token = _deployToken(p);
        _forwardCalls(initCalldata, modifyCalldata);

        uint256 positionId = 0;
        if (sb.totalPayIn > 0) {
            positionId = _mintPosition(token, p.pairedStock, sb.totalPayIn, p.seedAmount);
        }

        emit Launched(token, msg.sender, p.salt, positionId);
    }
}

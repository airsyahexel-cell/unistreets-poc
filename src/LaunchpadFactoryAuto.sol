// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import { IPositionManager } from "./interfaces/IPositionManager.sol";
import { IUnistreetsFactory } from "./interfaces/IUnistreetsFactory.sol";
import { LaunchpadFactoryBase } from "./LaunchpadFactoryBase.sol";

/// @notice Editorial reconstruction of the vulnerable LaunchpadFactoryAuto
///         launch path.
/// @dev `initCalldata` and `modifyCalldata` are forwarded verbatim into the
///      PositionManager's self-delegatecalling `multicall`, with the factory as
///      msg.sender. The factory is also the ERC-721 owner of every launch's LP
///      position, so any call that grants an operator or moves a position is
///      catastrophic.
contract LaunchpadFactoryAuto is LaunchpadFactoryBase, IUnistreetsFactory {
    constructor(IPositionManager positionManager_) LaunchpadFactoryBase(positionManager_) { }

    function predict(bytes32 salt) public view override(LaunchpadFactoryBase, IUnistreetsFactory) returns (address) {
        return super.predict(salt);
    }

    function positionIdOf(address token)
        public
        view
        override(LaunchpadFactoryBase, IUnistreetsFactory)
        returns (uint256)
    {
        return super.positionIdOf(token);
    }

    function launch(
        IUnistreetsFactory.Params calldata p,
        bytes calldata initCalldata,
        bytes calldata modifyCalldata,
        IUnistreetsFactory.SeedBuys calldata sb
    ) external payable override returns (address token) {
        require(msg.value == 0, "eth not supported");

        token = _deployToken(p);
        _forwardCalls(initCalldata, modifyCalldata);

        uint256 positionId = 0;
        if (sb.totalPayIn > 0) {
            positionId = _mintPosition(token, p.pairedStock, sb.totalPayIn, p.seedAmount);
        }

        emit Launched(token, msg.sender, p.salt, positionId);
    }
}

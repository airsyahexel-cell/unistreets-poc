// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

interface IUnistreetsFactory {
    struct Params {
        string name;
        string symbol;
        uint256 supply;
        address pairedStock;
        uint256 seedAmount;
        bytes32 salt;
        string description;
        string image;
        string website;
        string twitter;
        bool holdersShare;
    }

    struct SeedBuys {
        address payAsset;
        uint256 totalPayIn;
        bytes preCommands;
        bytes[] preInputs;
        uint128[] amounts;
        address[] recipients;
    }

    function launch(Params calldata p, bytes calldata initCalldata, bytes calldata modifyCalldata, SeedBuys calldata sb)
        external
        payable
        returns (address token);

    function predict(bytes32 salt) external view returns (address);
    function positionIdOf(address token) external view returns (uint256);
}

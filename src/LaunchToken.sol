// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import { IERC20 } from "./interfaces/IERC20.sol";

/// @notice Cloneable launch token used by the local factory reconstruction.
/// @dev The factory deploys one minimal-proxy clone per launch. `initialize`
///      mints the entire supply to the factory, which then custodies the
///      Uniswap V4 LP position.
contract LaunchToken is IERC20 {
    string public override name;
    string public override symbol;
    uint8 public constant override decimals = 18;
    uint256 public override totalSupply;

    address public factory;
    bool public initialized;

    mapping(address => uint256) public override balanceOf;
    mapping(address => mapping(address => uint256)) public override allowance;

    function initialize(string calldata name_, string calldata symbol_, uint256 supply_, address factory_) external {
        require(!initialized, "already initialized");
        require(factory_ != address(0), "factory zero");
        require(supply_ > 0, "supply zero");

        initialized = true;
        name = name_;
        symbol = symbol_;
        factory = factory_;
        totalSupply = supply_;
        balanceOf[factory_] = supply_;

        emit Transfer(address(0), factory_, supply_);
    }

    function approve(address spender, uint256 amount) external override returns (bool) {
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transfer(address to, uint256 amount) external override returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external override returns (bool) {
        uint256 allowed = allowance[from][msg.sender];
        if (from != msg.sender && allowed != type(uint256).max) {
            require(allowed >= amount, "insufficient allowance");
            allowance[from][msg.sender] = allowed - amount;
        }
        _transfer(from, to, amount);
        return true;
    }

    function _transfer(address from, address to, uint256 amount) internal {
        require(to != address(0), "transfer to zero");
        require(balanceOf[from] >= amount, "insufficient balance");
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
    }
}

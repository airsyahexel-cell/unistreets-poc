# Notices and attribution

## Unistreets

The Unistreets `LaunchpadFactoryAuto` involved in the August 2026 incident is
a verified contract on Ethereum mainnet at
`0xFB60CD0B36aD4bD839b91767a6Ad9055AB6aD825`. The factory reconstruction in
`src/LaunchpadFactoryBase.sol` and its variants is an **original, editorial
reconstruction** of the launch and custody flow described in public traces and
analyses. It is not a byte-for-byte copy of the deployed source, and it should
not be treated as such.

The fork test in `test/ForkReplay.t.sol` replays the historical attack against
real Ethereum mainnet state. It calls the real factory and the real Uniswap V4
`PositionManager`; it does not depend on the local reconstruction.

The mock `PositionManager` in `src/mocks/MockPositionManager.sol` is a
harness-only model of the V4 `multicall` self-delegatecall pattern, ERC-721
custody, and the `BURN_POSITION` / `TAKE_PAIR` actions. It uses token amounts
instead of full V4 liquidity accounting. It is not a Uniswap contract.

## Foundry standard library

`lib/forge-std` is the Foundry standard library, vendored so the repository
builds without submodule initialization.

- License: MIT or Apache-2.0 (see `lib/forge-std/LICENSE-MIT` and
  `lib/forge-std/LICENSE-APACHE`)
- Source: <https://github.com/foundry-rs/forge-std>

## Uniswap V4

The repository references the public Uniswap V4 `PositionManager` and
`PoolManager` interfaces and action byte values for explanatory purposes.
Uniswap V4 is licensed under the Business Source License 1.1 / GPL-2.0
depending on the component. No Uniswap source is vendored here.

- Source: <https://github.com/Uniswap/v4-core>

## Public analyses

The post-mortem references public incident analyses and alerts. They are
credited in `README.md` and are not redistributed here.

- DeFiHackLabs: <https://github.com/SunWeb3Sec/DeFiHackLabs>
- ChainClarity: <https://chainclarity.cc/scam-database/unistreet-launchpad-forwards-caller-calldata-as-itself-handing-over-every-custodied-lp-position/>
- Alphaday: <https://alphaday.com/security/exploits/unistreetlaunchpad-exploit-analysis>
- Olympix: <https://olympix.security/exploits/unistreet-launchpads-17-8k-loss-and-how-olympix-would-have-prevented-it>

## Trademarks

Unistreets, Uniswap, Ethereum, and other names are trademarks of their
respective owners. This repository is an independent security research project
and is not affiliated with or endorsed by Unistreets.

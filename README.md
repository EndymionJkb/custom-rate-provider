# StockOracle Rate Provider (Monad)

Balancer-compatible rate provider that reads from Monad's StockOracle via `latestPrice(bytes32)` and exposes an 18-decimal rate through `getRate()`.

## Deployed feed (Monad mainnet)

| Param | Value |
| --- | --- |
| StockOracle | `0x037848af338C38e1e0AB722bE80BF4C2E612a1F7` |
| Price ID (BIL) | `0x8c744a35dcf16af5b20ee9fba365846ae8d495bc0039006d17cd75b70651ea25` |
| Feed decimals | 8 |

## Build / test

```bash
forge build
forge test --fork-url https://rpc.monad.xyz -vv
```

## Deploy

```bash
forge script script/Deploy.s.sol:Deploy \
  --rpc-url https://rpc.monad.xyz \
  --broadcast \
  --private-key $PRIVATE_KEY
```

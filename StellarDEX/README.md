# StellarDEX

A decentralized exchange protocol built on the Stacks blockchain, secured by Bitcoin finality. StellarDEX implements a constant-product automated market maker (AMM) for trustless token swaps.

## Overview

StellarDEX enables users to:
- Establish trading markets for any token pair
- Provide liquidity and earn trading fees
- Execute token swaps with slippage protection
- Withdraw liquidity and claim proportional market shares

## Features

### Trading Markets
- **Permissionless Creation**: Anyone can establish a new market for any token pair
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Accrues to liquidity providers

### Liquidity Management
- **Provide Liquidity**: Supply token pairs to earn STELLAR tokens
- **Withdraw Liquidity**: Burn STELLAR tokens to withdraw proportional assets
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade unit-x for unit-y or vice versa
- **Preview System**: Preview trade outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### State Variables
- `market-sequence`: Tracks total number of markets created

### Data Maps
- `stellar-markets`: Stores market metadata and token liquidity
- `stellar-balances`: Tracks STELLAR token balances per provider
- `market-index`: Maps token pairs to market IDs

### Key Functions

#### Read-Only
- `get-market`: Retrieve market data by ID
- `get-stellar-balance`: Check STELLAR token balance for a provider
- `find-market`: Look up market ID by token pair
- `compute-output`: Calculate swap output with fees applied
- `preview-trade`: Preview trade result before execution

#### Public
- `establish-market`: Initialise a new trading market with seed amounts
- `provide-liquidity`: Deposit assets and mint STELLAR tokens
- `withdraw-liquidity`: Burn STELLAR tokens and withdraw assets
- `trade-x-for-y`: Execute unit-x to unit-y swap
- `trade-y-for-x`: Execute unit-y to unit-x swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Market lacks sufficient liquidity |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-market-exists | Market already exists for token pair |
| u307 | err-market-not-found | Market does not exist |
| u308 | err-insufficient-balance | Insufficient STELLAR token balance |

## Usage Examples

### Establishing a Market
```clarity
(contract-call? .stellardex establish-market
  'SP2..unit-x
  'SP2..unit-y
  u1000000
  u1000000)
```

### Providing Liquidity
```clarity
(contract-call? .stellardex provide-liquidity
  u0        ;; market-id
  u500000   ;; amount-x
  u500000   ;; amount-y
  u1000)    ;; min-stellar
```

### Trading Tokens
```clarity
(contract-call? .stellardex trade-x-for-y
  u0        ;; market-id
  u10000    ;; amount-in
  u9500)    ;; min-out
```

### Withdrawing Liquidity
```clarity
(contract-call? .stellardex withdraw-liquidity
  u0       ;; market-id
  u5000    ;; stellar-burned
  u4900    ;; min-x
  u4900)   ;; min-y
```

## Security Considerations

- Always use minimum output parameters to guard against slippage
- Verify market data before executing large trades
- Large swaps may experience significant price impact
- Liquidity providers may be exposed to impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee**: 0.3% per swap to liquidity providers
- **Pricing Model**: Constant product (x*y=k)
- **LP Token**: STELLAR

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```
# DeFi Vault Architecture

## Overview
A tokenized vault implementing share-based asset management, following ERC-4626 standard.

## ASCII Architecture
```
┌─────────────────────────────────────────────────────────────┐
│                         User                                 │
└───────────────┬─────────────────────────────────────────────┘
                │
                │ deposit(100 DAI)
                ▼
┌─────────────────────────────────────────────────────────────┐
│                      DeFi Vault                              │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  State:                                              │  │
│  │  - asset: IERC20 (underlying asset, e.g., DAI)      │  │
│  │  - totalAssets: uint256 (total DAI in vault)        │  │
│  │  - totalShares: uint256 (total shares issued)       │  │
│  │  - balances: mapping(address => uint256)            │  │
│  └──────────────────────────────────────────────────────┘  │
│                                                              │
│  Core Formula:                                               │
│  sharePrice = totalAssets / totalShares                     │
│                                                              │
│  Deposit Flow:                                               │
│  1. User transfers assets to vault                          │
│  2. Calculate shares: assets * totalShares / totalAssets   │
│  3. Mint shares to user                                     │
│                                                              │
│  Withdraw Flow:                                              │
│  1. Calculate assets: shares * totalAssets / totalShares   │
│  2. Burn user's shares                                      │
│  3. Transfer assets to user                                 │
└─────────────────────────────────────────────────────────────┘
                │
                │ yield generation
                ▼
         totalAssets increases
         (but totalShares stays same)
         → share price goes up!
```

## Data Flow: Deposit
```
User wants to deposit 100 DAI
    ↓
User calls deposit(100)
    ↓
Vault receives 100 DAI (totalAssets += 100)
    ↓
Calculate shares:
  if (totalShares == 0):
    shares = assets  // 1:1 for first deposit
  else:
    shares = assets * totalShares / totalAssets
    ↓
Mint shares to user (totalShares += shares)
    ↓
Emit Deposit event
    ↓
Return shares amount
```

## Data Flow: Withdraw
```
User wants to withdraw (using shares)
    ↓
User calls withdraw(shares)
    ↓
Calculate assets:
  assets = shares * totalAssets / totalShares
    ↓
Burn user's shares (totalShares -= shares)
    ↓
Transfer assets to user (totalAssets -= assets)
    ↓
Emit Withdraw event
    ↓
Return assets amount
```

## Share Price Evolution
```
Time 0: First deposit
  User deposits: 100 DAI
  Gets: 100 shares
  totalAssets: 100 DAI
  totalShares: 100
  sharePrice: 100/100 = 1.0 DAI per share

Time 1: Vault earns yield
  totalAssets: 120 DAI (earned 20 DAI)
  totalShares: 100 (unchanged)
  sharePrice: 120/100 = 1.2 DAI per share
  
Time 2: User withdraws
  User burns: 100 shares
  Gets: 100 * 120/100 = 120 DAI
  Profit: 20 DAI (20% return!)
```

## Key Challenges

### Challenge 1: First Deposit
```solidity
Problem: totalShares = 0, totalAssets = 0
Solution: Special case, mint shares = assets (1:1)
```

### Challenge 2: Rounding
```solidity
Problem: 
  shares = 1 DAI * 100 shares / 120 DAI = 0.833... = 0 shares
  User loses 1 DAI!
  
Solution:
  - Round down in favor of vault (safer)
  - Set minimum deposit amount
  - Use virtual shares (ERC-4626)
```

### Challenge 3: Inflation Attack
```solidity
Attack:
  1. Attacker deposits 1 wei, gets 1 share
  2. Attacker transfers 1 ether directly to vault
  3. sharePrice = 1 ether / 1 share (very high!)
  4. Victim deposits 1 ether
     shares = 1 ether * 1 / (1 ether + 1 wei) ≈ 0
  5. Victim gets 0 shares, loses 1 ether
  
Defense:
  - Minimum deposit (e.g., 1000 wei)
  - Virtual shares/assets offset
  - Dead shares on first deposit
```

## Security Considerations

1. **Rounding Direction**: Always round down to favor vault
2. **Reentrancy**: Use checks-effects-interactions pattern
3. **Integer Overflow**: Use Solidity 0.8+ (built-in checks)
4. **Direct Transfers**: Handle assets sent directly to vault
5. **Share Price Manipulation**: Monitor for donation attacks

## Phase 1 Scope

- [x] Basic vault structure
- [x] deposit() function
- [x] withdraw() function
- [x] totalAssets() tracking
- [x] totalShares() tracking
- [x] Share price calculation
- [x] Rounding awareness
- [x] Basic tests
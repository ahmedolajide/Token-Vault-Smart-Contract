# Token Vault Smart Contract

A secure and feature-rich smart contract for depositing SIP-010 compatible tokens into a vault system with time-locked deposits and earnings generation.

## Overview

The Token Vault Smart Contract allows users to deposit fungible tokens for a specified term and earn passive income through an automated earnings system. The contract implements security measures including early withdrawal penalties and comprehensive validation checks.

## Key Features

### 🏦 Vault Deposits
- **Minimum Deposit**: 100 tokens
- **Maximum Deposit**: 10,000 tokens
- **Maximum Term**: 52,560 blocks (~1 year)
- **Base Earning Rate**: 5% per block period

### 💰 Earnings System
- Automatic earnings calculation based on deposit amount and time
- Real-time earnings tracking
- Separate earnings claiming functionality
- Earnings accumulate over the entire deposit period

### 🔒 Security Features
- One active deposit per user
- Early withdrawal penalties (10% if withdrawn before term completion)
- Minimum withdrawal period (50% of original term must pass)
- Comprehensive input validation
- SIP-010 token standard compatibility verification

## Core Functions

### Public Functions

#### `deposit(token-trait, value, term)`
Deposits tokens into the vault for a specified term.
- **token-trait**: SIP-010 compatible token contract
- **value**: Amount of tokens to deposit (100-10,000)
- **term**: Duration in blocks (max 52,560)
- **Returns**: Success confirmation

#### `withdraw(token-trait)`
Withdraws the original deposit (minus penalties if applicable).
- Automatically claims any pending earnings
- Applies 10% penalty for early withdrawal
- Requires minimum 50% of term to have passed

#### `claim-earnings(token-trait)`
Claims accumulated earnings without withdrawing the principal.
- Can be called multiple times during the deposit period
- Only transfers unclaimed earnings
- Updates the claimed earnings record

#### `fund-earnings-pool(token-trait, value)`
Allows anyone to fund the earnings pool (typically used by administrators).

### Read-Only Functions

#### `get-deposit-info(depositor)`
Returns complete deposit information for a given principal:
- Deposit value
- Creation block
- Term length
- Claimed earnings amount

#### `get-total-deposits()`
Returns the total amount of tokens currently deposited in the vault.

### Administrative Functions

#### `update-earning-rate(token-trait, new-rate)`
Updates the base earning rate (contract manager only).

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u1   | ERR-UNAUTHORIZED | Access denied for administrative functions |
| u2   | ERR-BALANCE-TOO-LOW | Insufficient token balance |
| u3   | ERR-DEPOSIT-NOT-FOUND | No active deposit found for user |
| u4   | ERR-WITHDRAWAL-BLOCKED | Withdrawal not allowed (minimum term not met) |
| u5   | ERR-ALREADY-DEPOSITED | User already has an active deposit |
| u6   | ERR-INVALID-VALUE | Invalid deposit amount or term |
| u7   | ERR-EARNINGS-COMPUTATION | Error calculating earnings |
| u8   | ERR-INVALID-TOKEN-TRAIT | Invalid or incompatible token contract |
| u9   | ERR-TRANSACTION-ERROR | Token transfer failed |

## Usage Example

```clarity
;; Deposit 1000 tokens for 26280 blocks (~6 months)
(contract-call? .token-vault deposit .my-token u1000 u26280)

;; Check deposit information
(contract-call? .token-vault get-deposit-info tx-sender)

;; Claim earnings
(contract-call? .token-vault claim-earnings .my-token)

;; Withdraw after term completion
(contract-call? .token-vault withdraw .my-token)
```

## Security Considerations

1. **Single Deposit Limit**: Users can only have one active deposit at a time
2. **Minimum Withdrawal Period**: Prevents immediate withdrawals, ensuring some commitment
3. **Penalty System**: Discourages early withdrawals while still allowing emergency access
4. **Token Validation**: Ensures only valid SIP-010 tokens can be used
5. **Balance Verification**: Checks user balances before accepting deposits

## Contract Constants

- `MINIMUM-DEPOSIT`: 100 tokens
- `MAXIMUM-DEPOSIT`: 10,000 tokens
- `BASE-EARNING-RATE`: 5%
- `MAX-TERM`: 52,560 blocks (~1 year)

## Deployment Notes

- The contract deployer becomes the `CONTRACT-MANAGER`
- The earnings pool should be funded before users can claim earnings
- Compatible with any SIP-010 compliant fungible token

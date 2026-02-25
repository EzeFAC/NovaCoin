# NovaCoin — SIP-010 Fungible Token on Stacks

NovaCoin (`NOVA`) is a production-ready fungible token implementation built entirely in Clarity for the Stacks blockchain. It is fully compliant with the SIP-010 fungible token standard, meaning it integrates out of the box with any wallet, DEX, or DeFi protocol that supports the Stacks ecosystem. The contract is designed with security, composability, and operator control in mind, making it suitable for both experimental projects and production-grade token launches.

---

## Token Details

| Property | Value |
|----------|-------|
| Name | NovaCoin |
| Symbol | NOVA |
| Decimals | 6 |
| Max Supply | 1,000,000,000,000,000 (1 billion with 6 decimals) |
| Standard | SIP-010 |

---

## Overview

NovaCoin is more than a basic token. It includes a complete allowance system for third-party spending, an account freeze mechanism for compliance use cases, a configurable mint cap to prevent runaway inflation, and a clean ownership transfer primitive for handing control over to a DAO or multisig. The contract is initialized separately from deployment, giving deployers a chance to configure supply and cap before the token becomes active.

---

## Features

### SIP-010 Compliance
NovaCoin implements the full SIP-010 trait, including `transfer`, `get-name`, `get-symbol`, `get-decimals`, `get-balance`, `get-total-supply`, and `get-token-uri`. This ensures it works seamlessly with any tooling or protocol built on the Stacks SIP-010 standard.

### Allowance System
Inspired by ERC-20, the allowance system lets token holders approve specific spenders (such as smart contracts or trusted addresses) to transfer tokens on their behalf. The `approve` function sets an allowance, and `transfer-from` allows the approved party to execute transfers up to that amount. Allowances are decremented atomically on each transfer to prevent double-spend scenarios.

### Mint Cap
At initialization, the owner sets both an initial supply and a mint cap. The contract enforces the mint cap on every future `mint` call, ensuring the total supply can never exceed the configured ceiling — even if the owner key is compromised. This creates a verifiable, on-chain supply guarantee.

### Account Freezing
The owner can freeze or unfreeze any account. Frozen accounts cannot send or receive tokens. This feature is intended for compliance scenarios, such as freezing wallets under legal investigation or flagged by an AML process.

### Burn Mechanics
Any token holder can burn their own tokens at any time by calling `burn`. This permanently reduces the circulating supply and is irreversible. There is also a `burn-from` function for owner-authorized burns on behalf of another account.

### Ownership Transfer
The current owner can transfer contract ownership to a new principal, such as a multisig wallet or a DAO contract. This is a one-step, immediate transfer with no confirmation step, so it should be used carefully.

---

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- A Stacks wallet for mainnet/testnet deployment

### Deployment
```bash
clarinet new nova-coin
cd nova-coin
# Place token.clar in contracts/
clarinet check
clarinet deploy --network testnet
```

### Initialization

After deployment, call `initialize` to bootstrap the token supply and set the mint ceiling:
```clarity
(contract-call? .token initialize u500000000000000 u1000000000000000)
```

The first argument is the initial supply minted to the deployer. The second is the hard cap — the maximum amount that can ever exist. Both are expressed in the smallest denomination (i.e., with 6 decimal places applied).

---

## Function Reference

### Initialization

| Function | Parameters | Description |
|----------|-----------|-------------|
| `initialize` | `initial-supply uint, cap uint` | One-time bootstrap. Mints initial supply to owner and sets mint ceiling. Reverts if already called. |

### SIP-010 Functions

| Function | Parameters | Description |
|----------|-----------|-------------|
| `transfer` | `amount uint, sender principal, recipient principal, memo (optional buff 34)` | Transfer tokens from sender to recipient. Sender must be tx-sender. |
| `transfer-from` | `amount uint, sender principal, recipient principal, memo (optional buff 34)` | Transfer using an existing allowance. Decrements allowance atomically. |
| `approve` | `spender principal, amount uint` | Grant a spender the right to transfer up to `amount` tokens on behalf of tx-sender. |
| `get-name` | — | Returns "NovaCoin" |
| `get-symbol` | — | Returns "NOVA" |
| `get-decimals` | — | Returns 6 |
| `get-balance` | `account principal` | Returns token balance of any address |
| `get-total-supply` | — | Returns current circulating supply |
| `get-token-uri` | — | Returns optional metadata URI |

### Admin Functions

| Function | Parameters | Description |
|----------|-----------|-------------|
| `mint` | `recipient principal, amount uint` | Owner-only. Creates new tokens up to the mint cap. |
| `burn` | `amount uint` | Burns caller's own tokens permanently. |
| `burn-from` | `account principal, amount uint` | Owner-only burn on behalf of another account. |
| `freeze-account` | `account principal` | Owner-only. Prevents account from sending or receiving. |
| `unfreeze-account` | `account principal` | Owner-only. Restores account activity. |
| `set-token-uri` | `new-uri (optional string-utf8 256)` | Owner-only. Updates the metadata URI. |
| `transfer-ownership` | `new-owner principal` | Transfers contract ownership immediately. |

---

## Error Codes

| Code | Constant | Trigger Condition |
|------|----------|--------------------|
| u200 | ERR_OWNER_ONLY | A non-owner address called an owner-gated function |
| u201 | ERR_INSUFFICIENT_BALANCE | Account does not have enough tokens for the operation |
| u202 | ERR_INVALID_RECIPIENT | Recipient is frozen, invalid, or same as sender |
| u203 | ERR_ZERO_AMOUNT | Amount parameter was zero |
| u204 | ERR_NOT_AUTHORIZED | tx-sender does not match sender, or account is frozen |
| u205 | ERR_OVERFLOW | Mint would push total supply above the mint cap |
| u206 | ERR_ALLOWANCE_EXCEEDED | transfer-from amount exceeds the current allowance |
| u207 | ERR_ALREADY_INITIALIZED | initialize was called a second time |

---

## Security Considerations

- `initialize` is protected by both an ownership check and an `is-initialized` boolean, making it completely one-shot
- The mint cap is enforced independently of the MAX_SUPPLY constant, giving operators a configurable ceiling without redeploying
- Allowances should be reset to `u0` before setting a new value to prevent race condition attacks where a spender front-runs a new approval
- Frozen accounts cannot send or receive, but their balance is preserved — unfreeze restores full functionality
- Ownership transfer is immediate with no confirmation window — production deployments should use a multisig principal as the owner

---

## Testing

Run the full test suite locally with Clarinet:
```bash
clarinet test
```

Key scenarios to cover:
- `initialize` reverts on second call
- `transfer` fails when sender or recipient is frozen
- `transfer-from` fails when allowance is insufficient
- `mint` reverts when new supply would exceed mint cap
- `burn` correctly reduces `get-total-supply`

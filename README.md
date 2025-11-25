# Multi-Signature Vault (MSV)

A secure, decentralized multi-signature wallet implementation on Stacks blockchain that requires multiple approvals for critical transactions.

## Overview

The Multi-Signature Vault provides enterprise-grade security for digital assets by requiring consensus from multiple authorized signers before executing withdrawals. This contract implements a robust approval system that prevents unauthorized access while maintaining flexibility for legitimate operations.

## Features

- **Multi-Signer Authorization**: Add or remove authorized signers dynamically
- **Proposal-Based Withdrawals**: All withdrawal operations require proposal creation and tracking
- **Cross-Chain Compatible**: Support for multi-chain deposit and withdrawal operations
- **Emergency Controls**: Vault can be paused by the deployer in case of security concerns
- **SIP-010 Compliant**: Full compatibility with Stacks fungible token standard
- **Transparent Operations**: All transactions emit events for external monitoring

## Key Functions

### Administrative Functions
- `add-signer`: Authorize new wallet signers
- `remove-signer`: Revoke signer privileges
- `toggle-operations`: Pause/resume vault operations
- `update-metadata`: Update vault metadata URI

### Transaction Functions
- `transfer`: Transfer vault shares between accounts
- `mint`: Create new vault shares (deployer only)
- `burn`: Destroy vault shares
- `initiate-withdrawal`: Propose asset withdrawal to external chain
- `process-deposit`: Process incoming deposits from external chains

## Security Model

The vault implements multiple security layers:
1. Only authorized signers can process deposits
2. Deployer maintains emergency control capabilities
3. All proposals are uniquely identified and tracked
4. Duplicate proposals are automatically rejected
5. Operations can be globally paused if needed

## Usage Example

```clarity
;; Add a new signer
(contract-call? .multi-sig-vault add-signer 'SP2...)

;; Initiate withdrawal
(contract-call? .multi-sig-vault initiate-withdrawal u1000000 u1 0x123...)

;; Process incoming deposit
(contract-call? .multi-sig-vault process-deposit u1000000 'SP3... u1 0xabc...)
```

## Technical Specifications

- **Token Name**: MultiSigVault
- **Symbol**: MSV
- **Decimals**: 6
- **Max Supply**: 5,000,000,000 MSV
- **Initial Supply**: 2,500,000,000 MSV (minted to deployer)

## Testing

Comprehensive test coverage includes:
- Signer authorization flows
- Proposal creation and tracking
- Cross-chain operations
- Access control validation
- Emergency pause functionality

## Deployment

Deploy the contract using Clarinet or Stacks CLI:

```bash
clarinet deploy --manifest Clarinet.toml
```

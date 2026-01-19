# 🌉 NFT Bridging Mechanism

> 🚀 A secure cross-chain NFT ownership swap system using escrow contracts on Stacks blockchain

## 📋 Overview

The NFT Bridging Mechanism enables secure cross-chain NFT transfers through an escrow-based system. Users can deposit their NFTs along with STX tokens, specify destination chains, and reclaim ownership after validator consensus is reached.

## ✨ Features

- 🔒 **Secure Escrow System** - NFTs are held safely in smart contract custody
- 🌐 **Cross-Chain Support** - Bridge NFTs to any supported destination chain
- 👥 **Multi-Validator Consensus** - Requires multiple validators to approve claims
- 💰 **STX Collateral** - Users deposit STX tokens as bridge collateral
- ⚡ **Emergency Withdrawal** - Safety mechanism for stuck transactions
- 🔧 **Admin Controls** - Bridge fee management and validator administration

## 📁 Contract Architecture

### Core Contracts

- **`nft-bridge.clar`** - Main bridging contract with escrow functionality
- **`test-nft.clar`** - Sample NFT contract for testing bridge operations

## 🔄 Bridge Flow

1. **Deposit Phase** 🏦
   - User calls `bridge-nft` with NFT details and destination info
   - NFT and STX tokens are escrowed in the contract
   - Bridge request is created with unique ID

2. **Validation Phase** ✅
   - Authorized validators call `validate-claim` for the bridge request
   - Minimum of 2 validators required for consensus

3. **Claim Phase** 🎯
   - Original NFT owner calls `claim-bridged-nft` after validation
   - STX collateral (minus fees) is returned to user
   - Bridge request marked as completed

## 💻 Usage Instructions

### Deploy Contracts

```bash
clarinet deploy --network=testnet
```

### Bridge an NFT

```clarity
(contract-call? .nft-bridge bridge-nft 
  .test-nft 
  u1 
  "ethereum" 
  "0x1234...abcd" 
  u2000000)
```

### Validate a Claim (Validators Only)

```clarity
(contract-call? .nft-bridge validate-claim u1)
```

### Claim Bridged NFT

```clarity
(contract-call? .nft-bridge claim-bridged-nft u1)
```

### Emergency Withdrawal

```clarity
(contract-call? .nft-bridge emergency-withdraw u1)
```

## 🔧 Admin Functions

### Set Bridge Fee

```clarity
(contract-call? .nft-bridge set-bridge-fee u1500000)
```

### Add Validator

```clarity
(contract-call? .nft-bridge add-validator 'SP1234...ABCD)
```

### Toggle Bridge Status

```clarity
(contract-call? .nft-bridge toggle-bridge false)
```

## 📊 Read-Only Functions

- `get-bridge-request` - Get bridge request details
- `get-user-deposits` - Get user's bridge history  
- `get-bridge-fee` - Current bridge fee
- `is-bridge-enabled` - Bridge operational status
- `get-nft-owner` - Original NFT owner lookup
- `is-validator` - Check validator status
- `get-claim-validators` - Get validators for claim

## 🛡️ Security Features

- **Access Control** - Owner-only admin functions
- **Validation Requirements** - Multi-validator consensus
- **Time Locks** - Emergency withdrawal after 1000 blocks
- **Fee Protection** - Minimum STX deposit requirements
- **Status Tracking** - Prevent double-spending and replay attacks

## ⚠️ Error Codes

- `u100` - Unauthorized access
- `u101` - Resource not found
- `u102` - Already exists/processed
- `u103` - Invalid amount
- `u104` - Bridge locked/disabled
- `u105` - Insufficient funds
- `u106` - Invalid destination



## 📄 License

MIT License - Built for cross-chain NFT interoperability

---

*🎨 Empowering seamless NFT transfers across blockchain ecosystems* 🌟
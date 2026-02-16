# FeedIndex

A comprehensive data feed reputation contract for the Stacks blockchain that measures accuracy, uptime, and dispute resolution history with cryptographic proof verification and penalty escrows.

## Overview

FeedIndex is a Clarity smart contract designed to create a trustless reputation system for data feed providers. It enables transparent tracking of feed reliability through accuracy metrics, uptime monitoring, dispute resolution mechanisms, and cryptographic proof verification. Providers must maintain escrow balances that can be penalized in case of disputes, ensuring accountability.

## Features

### Core Functionality

- **Feed Registration**: Providers can register data feeds with mandatory escrow deposits
- **Cryptographic Proof System**: Submit updates with proof hashes and data hashes for verification
- **Accuracy Tracking**: Automatic calculation of success rates based on update history
- **Uptime Monitoring**: Real-time tracking of expected vs actual updates
- **Dispute Resolution**: Challenge system with evidence-based dispute handling
- **Penalty Escrows**: Financial accountability through lockable escrow balances
- **Reputation Scoring**: Composite scoring system (40% accuracy, 30% uptime, 30% dispute history)
- **Provider Management**: Activate, deactivate, and manage multiple feeds per provider

### Security Features

- Owner-only dispute resolution
- Provider authentication for feed operations
- Minimum escrow requirements (1,000,000 microSTX)
- Escrow withdrawal restrictions (only when feed is inactive)
- Comprehensive error handling with specific error codes

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks
- **Language**: Clarity 3
- **Epoch**: Latest

### Data Structures

#### Feed Registry
Stores comprehensive information about each data feed:
- Provider principal
- Feed name and description
- Active status
- Update statistics (total, successful, failed)
- Dispute history (total, resolved, won)
- Escrow balance
- Registration and last update heights

#### Proof Storage
Cryptographic proofs for each feed update:
- Proof hash (32 bytes)
- Data hash (32 bytes)
- Timestamp and block height
- Verification status

#### Dispute Records
Complete dispute tracking:
- Feed ID and challenger principal
- Reason and evidence hash
- Status and resolution
- Penalty amounts
- Resolution outcomes

#### Uptime Metrics
Real-time uptime tracking:
- Expected vs actual updates
- Uptime percentage
- Last check timestamp

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-found | Resource not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-invalid-proof | Cryptographic proof invalid |
| u104 | err-insufficient-escrow | Escrow balance too low |
| u105 | err-feed-inactive | Feed is not active |
| u106 | err-unauthorized | Caller not authorized |
| u107 | err-invalid-parameters | Invalid function parameters |
| u108 | err-dispute-not-found | Dispute record not found |
| u109 | err-dispute-already-resolved | Dispute already resolved |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- Node.js v16 or higher (for testing)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd FeedIndex
```

2. Install dependencies:
```bash
cd FeedIndex_contract
npm install
```

3. Verify installation:
```bash
clarinet --version
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Register a New Feed

```clarity
;; Register a feed with 2 STX escrow
(contract-call? .FeedIndex register-feed
  "Price Feed Oracle"
  "Provides BTC/USD price updates every 10 minutes"
  u2000000)
```

**Parameters:**
- `name`: ASCII string up to 64 characters
- `description`: ASCII string up to 256 characters
- `escrow-amount`: Amount in microSTX (minimum 1,000,000)

**Returns:** Feed ID (uint)

### Submit a Feed Update

```clarity
;; Submit update with cryptographic proof
(contract-call? .FeedIndex submit-update
  u1  ;; feed-id
  u100  ;; update-id
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef  ;; proof-hash
  0xfedcba0987654321fedcba0987654321fedcba0987654321fedcba0987654321)  ;; data-hash
```

**Requirements:**
- Caller must be the feed provider
- Feed must be active
- Proof and data hashes must be 32 bytes

### Report a Failed Update

```clarity
;; Transparently report a failed update
(contract-call? .FeedIndex report-failed-update u1)
```

**Purpose:** Maintains transparency and accurate uptime metrics

### Raise a Dispute

```clarity
;; Challenge a feed update with evidence
(contract-call? .FeedIndex raise-dispute
  u1  ;; feed-id
  u100  ;; disputed-update-id
  "Incorrect price data submitted"
  0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890)
```

**Returns:** Dispute ID (uint)

### Query Feed Information

```clarity
;; Get complete feed details
(contract-call? .FeedIndex get-feed u1)

;; Get accuracy score (percentage)
(contract-call? .FeedIndex get-accuracy-score u1)

;; Get reputation score (composite)
(contract-call? .FeedIndex get-reputation-score u1)

;; Get uptime metrics
(contract-call? .FeedIndex get-uptime-metrics u1)

;; Check if feed is active
(contract-call? .FeedIndex is-feed-active u1)
```

### Manage Escrow

```clarity
;; Add escrow to existing feed
(contract-call? .FeedIndex add-escrow u1 u1000000)

;; Withdraw escrow (only when feed is inactive)
(contract-call? .FeedIndex deactivate-feed u1)
(contract-call? .FeedIndex withdraw-escrow u1 u500000)
```

### Feed Lifecycle Management

```clarity
;; Deactivate a feed
(contract-call? .FeedIndex deactivate-feed u1)

;; Reactivate a feed (requires minimum escrow)
(contract-call? .FeedIndex reactivate-feed u1)
```

## Contract Functions Documentation

### Read-Only Functions

#### `get-feed`
```clarity
(get-feed (feed-id uint)) => (optional {feed-data})
```
Retrieves complete feed information including statistics and escrow balance.

#### `get-feed-proof`
```clarity
(get-feed-proof (feed-id uint) (update-id uint)) => (optional {proof-data})
```
Returns cryptographic proof details for a specific update.

#### `get-dispute`
```clarity
(get-dispute (dispute-id uint)) => (optional {dispute-data})
```
Retrieves dispute information including status and resolution.

#### `get-uptime-metrics`
```clarity
(get-uptime-metrics (feed-id uint)) => (optional {uptime-data})
```
Returns uptime statistics for a feed.

#### `get-provider-feeds`
```clarity
(get-provider-feeds (provider principal)) => (optional {feed-ids: (list uint)})
```
Lists all feed IDs associated with a provider.

#### `get-accuracy-score`
```clarity
(get-accuracy-score (feed-id uint)) => (response uint uint)
```
Calculates accuracy percentage based on successful vs total updates.

#### `get-reputation-score`
```clarity
(get-reputation-score (feed-id uint)) => (response uint uint)
```
Returns composite reputation score (accuracy 40%, uptime 30%, dispute resolution 30%).

#### `is-feed-active`
```clarity
(is-feed-active (feed-id uint)) => (response bool uint)
```
Checks if a feed is currently active.

### Public Functions

#### `register-feed`
```clarity
(register-feed (name (string-ascii 64)) (description (string-ascii 256)) (escrow-amount uint)) => (response uint uint)
```
Registers a new feed with escrow deposit. Minimum escrow: 1,000,000 microSTX.

#### `submit-update`
```clarity
(submit-update (feed-id uint) (update-id uint) (proof-hash (buff 32)) (data-hash (buff 32))) => (response bool uint)
```
Submits a feed update with cryptographic proof. Updates accuracy and uptime metrics.

#### `report-failed-update`
```clarity
(report-failed-update (feed-id uint)) => (response bool uint)
```
Allows providers to report failed updates for transparency.

#### `raise-dispute`
```clarity
(raise-dispute (feed-id uint) (disputed-update-id uint) (reason (string-ascii 256)) (evidence-hash (buff 32))) => (response uint uint)
```
Raises a dispute against a specific feed update with evidence.

#### `resolve-dispute`
```clarity
(resolve-dispute (dispute-id uint) (provider-won bool) (resolution (string-ascii 256)) (penalty-amount uint)) => (response bool uint)
```
Resolves a dispute (owner-only). Transfers penalties to challenger if provider loses.

#### `add-escrow`
```clarity
(add-escrow (feed-id uint) (amount uint)) => (response bool uint)
```
Adds additional escrow to a feed.

#### `withdraw-escrow`
```clarity
(withdraw-escrow (feed-id uint) (amount uint)) => (response bool uint)
```
Withdraws escrow (only allowed when feed is inactive).

#### `deactivate-feed`
```clarity
(deactivate-feed (feed-id uint)) => (response bool uint)
```
Deactivates a feed (provider-only).

#### `reactivate-feed`
```clarity
(reactivate-feed (feed-id uint)) => (response bool uint)
```
Reactivates a feed if minimum escrow is maintained (provider-only).

## Deployment Guide

### Development Network (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
(contract-call? .FeedIndex register-feed "Test Feed" "Test Description" u1000000)
```

### Testnet Deployment

1. Configure testnet settings:
```bash
cd FeedIndex_contract
cat settings/Testnet.toml
```

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Review mainnet configuration:
```bash
cat settings/Mainnet.toml
```

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the generated deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

5. Verify contract on Stacks Explorer

### Post-Deployment

1. Note the contract deployment address
2. Fund the contract owner account for dispute resolution
3. Update any frontend integrations with the contract address
4. Monitor initial feed registrations

## Security Considerations

### Best Practices

1. **Escrow Management**
   - Always maintain minimum escrow balance (1 STX)
   - Monitor escrow levels to avoid forced deactivation
   - Add escrow before potential disputes

2. **Proof Generation**
   - Use cryptographically secure hash functions (SHA-256 recommended)
   - Store proof data off-chain for verification
   - Never reuse proof hashes

3. **Dispute Handling**
   - Provide clear, verifiable evidence with disputes
   - Document all dispute resolutions
   - Review dispute history before trusting feeds

4. **Access Control**
   - Contract owner has privileged access to dispute resolution
   - Provider authentication enforced on all feed operations
   - Consider multi-sig for owner account in production

### Known Limitations

1. **List Size Constraints**: Maximum 100 feeds per provider due to Clarity list limitations
2. **Dispute Resolution**: Centralized dispute resolution by contract owner (consider governance improvements)
3. **Proof Verification**: Contract stores proof hashes but does not verify cryptographic proofs on-chain
4. **Escrow Recovery**: Escrow can only be withdrawn after feed deactivation

### Audit Recommendations

Before mainnet deployment:
- Conduct formal security audit
- Test dispute resolution scenarios extensively
- Verify escrow transfer logic
- Review access control patterns
- Test edge cases with list operations

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with detailed description

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Support

For issues, questions, or contributions:
- Open an issue on GitHub
- Review existing documentation
- Check Clarity language documentation

## Acknowledgments

Built with Clarity 3 on the Stacks blockchain. Designed for transparent and accountable data feed reputation management.

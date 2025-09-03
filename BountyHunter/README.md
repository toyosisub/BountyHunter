# BountyHunter Smart Contract

A decentralized quest and bounty management system built on the Stacks blockchain. This smart contract enables hunters to post quests, validators to verify completion, and automatic reward distribution through a guild treasury system.

## 🎯 Overview

The BountyHunter contract facilitates a gamified bounty system where:
- **Hunters** can post quests with reward amounts
- **Guild Validators** review and validate quest completions
- **Treasury Management** handles automatic reward distribution
- **Achievement Tracking** records hunter statistics and earnings

## 📋 Features

### Core Functionality
- **Quest Management**: Post, validate, reject, and claim bounty quests
- **Treasury System**: Secure fund management with deposit/withdrawal controls
- **Validator Network**: Multi-validator system with guild master oversight
- **Achievement System**: Track hunter performance and earnings
- **Time-Based Expiry**: Automatic quest abandonment after 72 hours
- **State Management**: Complete quest lifecycle tracking

### Security Features
- Role-based access control (Guild Master vs Validators)
- Treasury balance validation before payouts
- Time-window enforcement for quest validity
- State transition validation to prevent double-claims

## 🏗️ Architecture

### Quest States
- `POSTED (0)`: Quest submitted, awaiting validation
- `VALIDATED (1)`: Quest approved by validator, ready for bounty claim
- `FAILED (2)`: Quest rejected by validator
- `COMPLETED (3)`: Bounty claimed and paid out
- `ABANDONED (4)`: Quest expired without validation

### Key Constants
- `QUEST-DURATION`: 432 blocks (~72 hours)
- `MIN-BOUNTY-REWARD`: 2,000,000 microSTX (2 STX minimum)
- `GUILD-MASTER`: Contract deployer with administrative privileges

## 🚀 Deployment

### Prerequisites
- Stacks CLI or compatible deployment tool
- STX tokens for deployment and treasury funding
- Clarinet for local testing (recommended)

### Deploy Steps
1. Deploy the contract to Stacks blockchain
2. Fund the guild treasury using `fund-treasury`
3. Appoint additional validators if needed
4. Contract is ready for quest posting

## 📖 Usage Guide

### For Hunters

#### Posting a Quest
```clarity
(contract-call? .bountyhunter post-quest u5000000 "Complete marketplace integration")
```
- Minimum reward: 2 STX (2,000,000 microSTX)
- Quest expires after 72 hours if not validated
- Description limited to 256 ASCII characters

#### Claiming Bounty
```clarity
(contract-call? .bountyhunter claim-bounty u1)
```
- Only available for validated quests
- Automatically transfers STX reward
- Updates achievement statistics

### For Validators

#### Validating a Quest
```clarity
(contract-call? .bountyhunter validate-quest u1)
```
- Only active validators can validate
- Must be done within 72-hour window
- Changes quest state to VALIDATED

#### Rejecting a Quest
```clarity
(contract-call? .bountyhunter reject-quest u1)
```
- Marks quest as FAILED
- Hunter cannot claim bounty
- Quest becomes permanently rejected

### For Guild Master

#### Managing Validators
```clarity
;; Appoint new validator
(contract-call? .bountyhunter appoint-validator 'SP1234567890...)

;; Remove validator
(contract-call? .bountyhunter dismiss-validator 'SP1234567890...)
```

#### Treasury Management
```clarity
;; Fund treasury
(contract-call? .bountyhunter fund-treasury u10000000)

;; Emergency withdrawal
(contract-call? .bountyhunter emergency-drain u5000000)
```

## 🔍 Read-Only Functions

### Quest Information
```clarity
;; Get quest details
(contract-call? .bountyhunter get-quest-info u1)

;; Check if quest is abandoned
(contract-call? .bountyhunter is-quest-abandoned u1)

;; Get human-readable state
(contract-call? .bountyhunter get-state-description u1)
```

### Hunter Statistics
```clarity
;; Get hunter achievements
(contract-call? .bountyhunter get-hunter-achievements 'SP1234567890...)
```

### System Status
```clarity
;; Treasury balance
(contract-call? .bountyhunter get-guild-treasury)

;; Total completed bounties
(contract-call? .bountyhunter get-total-bounties-paid)

;; Next quest ID
(contract-call? .bountyhunter get-next-quest-id)
```

## 🎮 Example Workflow

1. **Guild Master** funds treasury with 100 STX
2. **Hunter Alice** posts quest for 5 STX reward
3. Alice completes the work off-chain
4. **Validator Bob** reviews and validates the quest
5. **Alice** claims bounty, receiving 5 STX automatically
6. Alice's achievement stats are updated

## ⚠️ Error Codes

| Code | Error | Description |
|------|-------|-------------|
| 300 | ERR-FORBIDDEN-ACTION | Insufficient permissions |
| 301 | ERR-INVALID-BOUNTY-VALUE | Reward below minimum threshold |
| 302 | ERR-QUEST-NOT-EXISTS | Quest ID not found |
| 303 | ERR-BOUNTY-ALREADY-CLAIMED | Quest already completed |
| 304 | ERR-QUEST-TIME-EXPIRED | Quest validation window closed |
| 305 | ERR-INSUFFICIENT-TREASURY | Not enough funds for payout |
| 306 | ERR-INVALID-QUEST-STATE | Quest in wrong state for action |
| 307 | ERR-ALREADY-VALIDATED | Quest already validated |
| 308 | ERR-VALIDATION-WINDOW-EXPIRED | 72-hour window passed |

## 🛡️ Security Considerations

### Access Control
- Guild Master has exclusive rights to validator management and emergency functions
- Validators can only validate/reject within time windows
- Treasury operations require sufficient balance validation

### Time-Based Security
- Quests auto-expire after 72 hours to prevent indefinite pending states
- Validation must occur within the active time window
- Completion timestamps are recorded for audit trails

### Financial Security
- Minimum bounty requirements prevent spam
- Treasury balance checks before any payout
- Emergency drain function for crisis management

## 🧪 Testing

### Local Testing with Clarinet
```bash
# Test quest posting
clarinet console
>> (contract-call? .bountyhunter post-quest u5000000 "Test quest")

# Test validation flow
>> (contract-call? .bountyhunter validate-quest u1)
>> (contract-call? .bountyhunter claim-bounty u1)
```

### Test Scenarios
- Quest lifecycle from posting to completion
- Treasury funding and withdrawal
- Validator appointment/dismissal
- Error condition handling
- Time-based expiry mechanics

## 📊 Gas Optimization

The contract is optimized for gas efficiency through:
- Minimal storage operations per transaction
- Efficient error handling with early returns
- Consolidated state updates
- Read-only function caching where applicable

## 🔮 Future Enhancements

Potential improvements could include:
- Multi-signature validation requirements
- Reputation scoring system for hunters
- Quest categories and filtering
- Automatic quest distribution algorithms
- Integration with external oracle services
- Mobile app integration APIs
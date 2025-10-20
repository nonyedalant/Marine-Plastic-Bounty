# Marine Debris Removal Incentive Contract

## Overview

This smart contract implements a decentralized incentive system that rewards verified ocean plastic cleanup activities with cryptocurrency tokens. The system creates economic motivation for environmental conservation by providing tokenized rewards to participants who submit documented evidence of marine debris removal.

## Purpose

The contract establishes a transparent and verifiable mechanism for:
- Incentivizing ocean plastic cleanup through token rewards
- Tracking and documenting cleanup activities globally
- Building a reputation system for active participants and verifiers
- Maintaining geographic statistics on cleanup efforts

## Key Features

### Participant Functions
- Submit cleanup activities with photographic evidence stored on IPFS
- Earn tokens based on the quantity of plastic removed
- Build reputation scores through consistent participation
- Track personal cleanup history and earnings

### Verifier System
- Authorized verifiers validate cleanup submissions
- Verifiers stake tokens to participate in the verification process
- Reputation scoring system for verifiers based on verification activity
- Ability to withdraw stake and deactivate verifier status

### Reward Mechanism
- Base reward: 100 tokens per kilogram of plastic collected
- Verified cleanup bonus: 150% of base reward (150 tokens per kilogram)
- Rewards distributed from a managed pool
- Preview potential rewards before submission

### Geographic Tracking
- Aggregate statistics by location
- Track total cleanups and plastic removed per location
- Monitor most recent cleanup activity by area

## Constants and Parameters

### Validation Limits
- Minimum plastic submission: 1 kilogram
- Maximum plastic submission: 10,000 kilograms
- Base reward rate: 100 tokens per kilogram
- Verification bonus multiplier: 150%
- Verification deadline: 144 blocks after submission

### System Configuration
- Initial reward pool: 1,000,000 tokens
- Required verifier stake: 10,000 tokens
- Maximum location string length: 100 characters
- IPFS hash length: 32-64 characters

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u100)`: Caller lacks required permissions
- `ERR-INVALID-QUANTITY (u101)`: Submitted quantity outside valid range
- `ERR-INSUFFICIENT-BALANCE (u102)`: Insufficient tokens for operation
- `ERR-PARTICIPANT-NOT-REGISTERED (u103)`: Participant not found in registry
- `ERR-CLEANUP-RECORD-NOT-FOUND (u104)`: Cleanup submission not found
- `ERR-VERIFICATION-ALREADY-COMPLETED (u105)`: Cleanup already verified
- `ERR-INVALID-GEOGRAPHIC-DATA (u106)`: Invalid location information
- `ERR-REWARD-COMPUTATION-FAILED (u107)`: Reward calculation error
- `ERR-TOKEN-TRANSFER-FAILED (u108)`: Token transfer unsuccessful
- `ERR-INVALID-VERIFIER-CREDENTIALS (u109)`: Verifier not authorized
- `ERR-SUBMISSION-WINDOW-EXPIRED (u110)`: Verification deadline passed

## Public Functions

### Administrative Functions

#### toggle-system-operational-state
Enables or disables contract operations. Only callable by contract administrator.
```clarity
(toggle-system-operational-state)
```

#### adjust-reward-pool-balance
Updates the available reward pool balance. Only callable by contract administrator.
```clarity
(adjust-reward-pool-balance (new-pool-amount uint))
```

#### execute-emergency-pool-withdrawal
Withdraws remaining reward pool to administrator. Emergency use only.
```clarity
(execute-emergency-pool-withdrawal)
```

### Participant Functions

#### register-cleanup-activity
Submit a new cleanup activity with evidence.
```clarity
(register-cleanup-activity 
    (geographic-location (string-ascii 100)) 
    (plastic-kilograms uint) 
    (evidence-ipfs-hash (string-ascii 64)))
```

Parameters:
- `geographic-location`: Location identifier (1-100 characters)
- `plastic-kilograms`: Amount of plastic collected (1-10,000 kg)
- `evidence-ipfs-hash`: IPFS hash of photographic evidence (32-64 characters)

Returns: Cleanup identifier (uint)

### Verifier Functions

#### enroll-as-cleanup-verifier
Stake tokens to become an authorized verifier.
```clarity
(enroll-as-cleanup-verifier (stake-token-amount uint))
```

Requirements:
- Stake amount must meet minimum requirement (10,000 tokens)
- Sufficient token balance to cover stake

#### process-cleanup-verification
Verify or reject a cleanup submission.
```clarity
(process-cleanup-verification 
    (cleanup-identifier uint) 
    (verification-approved bool))
```

Requirements:
- Must be an active authorized verifier
- Cleanup must not be previously verified
- Verification must occur within deadline (144 blocks)

#### withdraw-verifier-stake-and-deactivate
Deactivate verifier status and recover staked tokens.
```clarity
(withdraw-verifier-stake-and-deactivate)
```

## Read-Only Functions

### fetch-cleanup-submission-details
Retrieve complete information about a specific cleanup submission.
```clarity
(fetch-cleanup-submission-details (cleanup-identifier uint))
```

### fetch-participant-activity-summary
Get performance statistics for a participant.
```clarity
(fetch-participant-activity-summary (participant-address principal))
```

### fetch-verifier-credentials
Retrieve credentials and statistics for a verifier.
```clarity
(fetch-verifier-credentials (verifier-address principal))
```

### fetch-location-cleanup-summary
Get aggregated cleanup statistics for a geographic location.
```clarity
(fetch-location-cleanup-summary (geographic-location (string-ascii 100)))
```

### fetch-participant-token-balance
Check token balance for a participant.
```clarity
(fetch-participant-token-balance (participant-address principal))
```

### fetch-system-statistics
Retrieve system-wide statistics and operational status.
```clarity
(fetch-system-statistics)
```

Returns:
- Total plastic removed (kilograms)
- Total rewards distributed
- Current reward pool balance
- Contract operational status
- Next cleanup identifier

### preview-potential-reward
Calculate potential reward before submitting cleanup.
```clarity
(preview-potential-reward 
    (plastic-kilograms uint) 
    (assume-verified bool))
```

## Reputation System

### Participant Reputation
Calculated based on:
- Number of completed cleanups (10 points per cleanup)
- Total plastic collected (1 point per 10 kilograms)
- Maximum reputation score: 1,000

### Verifier Reputation
- Starts at 100 points upon enrollment
- Increases by 5 points per verification completed
- Maximum reputation score: 1,000

## Data Structures

### Cleanup Submission
- Submitter address
- Geographic location
- Collected plastic (kilograms)
- Submission block height
- Verification status
- Verifying authority
- Awarded token amount
- IPFS hash of evidence photo

### Participant Activity Record
- Completed cleanup count
- Total plastic collected (kilograms)
- Total tokens earned
- Reputation score
- Registration block height

### Verifier Registry Entry
- Staked token amount
- Completed verification count
- Reputation score
- Active status

### Location Metrics
- Cleanup count for location
- Total plastic removed from location
- Most recent cleanup block

## Usage Example

### Submitting a Cleanup
1. Collect marine debris and document with photographs
2. Upload evidence photos to IPFS
3. Call `register-cleanup-activity` with location, quantity, and IPFS hash
4. Receive cleanup identifier
5. Wait for verifier to process submission
6. Receive tokens upon successful verification

### Becoming a Verifier
1. Ensure sufficient token balance (minimum 10,000 tokens)
2. Call `enroll-as-cleanup-verifier` with stake amount
3. Verify cleanup submissions using `process-cleanup-verification`
4. Build reputation through consistent verification activity

## Security Considerations

- Only contract administrator can modify system settings
- Verifiers must stake tokens, creating accountability
- Cleanup submissions must occur within verification deadline
- All token transfers are validated against available balances
- IPFS hashes are required for evidence submission

## Contract Administration

The contract administrator has exclusive authority to:
- Toggle system operational status
- Adjust reward pool balance
- Execute emergency pool withdrawal

## Technical Requirements

- Written in Clarity smart contract language
- Designed for Stacks blockchain
- Requires IPFS for evidence storage
- Block-based timing for verification deadlines
# Community Savings Vault

A decentralized savings pool platform enabling groups to collectively save and democratically manage fund withdrawals on the Stacks blockchain.

## Overview

This smart contract facilitates community-based savings groups where members can contribute funds to a shared pool and vote on withdrawal proposals. Each group operates independently with democratic governance, requiring majority approval for fund disbursements. Members track individual contributions while maintaining collective ownership of pooled resources.

## Features

- Create independent savings groups with unique identifiers
- Member enrollment and contribution tracking
- Democratic withdrawal proposal system
- Time-bound voting periods (144 blocks)
- Majority-rule governance for fund disbursements
- Individual contribution history tracking
- Transparent group balance management

## Contract Structure

### Data Variables

- `next-group-id-counter`: Tracks the total number of groups created

### Data Maps

1. **group-registry**: Stores group information including name, balance, member count, and active proposals
2. **membership-records**: Tracks individual member enrollment and contribution history
3. **proposal-vote-records**: Records voting participation and choices for each proposal

## Public Functions

### initialize-savings-group

Creates a new savings group and enrolls the creator as the first member.

**Parameters:**
- `group-name` (string-ascii 50): Name of the savings group

**Returns:**
- `(ok uint)`: The newly assigned group ID
- `ERR-INVALID-GROUP-NAME`: If the group name is empty

**Usage:**
```clarity
(contract-call? .community-savings-vault initialize-savings-group "Family Savings Pool")
```

### enroll-in-group

Allows a user to join an existing savings group.

**Parameters:**
- `target-group-id` (uint): The ID of the group to join

**Returns:**
- `(ok true)`: Successfully enrolled
- `ERR-GROUP-NOT-FOUND`: Invalid group ID
- `ERR-ALREADY-MEMBER`: User is already a member

**Usage:**
```clarity
(contract-call? .community-savings-vault enroll-in-group u1)
```

### deposit-to-pool

Deposits STX tokens into a group's shared pool.

**Parameters:**
- `target-group-id` (uint): The group ID
- `deposit-amount` (uint): Amount of STX to deposit (in microSTX)

**Returns:**
- `(ok true)`: Deposit successful
- `ERR-GROUP-NOT-FOUND`: Invalid group ID
- `ERR-NOT-MEMBER`: Caller is not a member of the group
- `ERR-INVALID-AMOUNT`: Deposit amount must be greater than zero

**Usage:**
```clarity
(contract-call? .community-savings-vault deposit-to-pool u1 u1000000)
```

### submit-withdrawal-proposal

Creates a withdrawal proposal for group members to vote on.

**Parameters:**
- `target-group-id` (uint): The group ID
- `withdrawal-amount` (uint): Amount to withdraw (in microSTX)
- `proposal-reason` (string-ascii 100): Reason for withdrawal

**Returns:**
- `(ok true)`: Proposal submitted successfully
- `ERR-GROUP-NOT-FOUND`: Invalid group ID
- `ERR-NOT-MEMBER`: Caller is not a member
- `ERR-DUPLICATE-VOTE`: A proposal is already active
- `ERR-INSUFFICIENT-FUNDS`: Withdrawal amount exceeds pool balance
- `ERR-INVALID-AMOUNT`: Amount must be greater than zero

**Usage:**
```clarity
(contract-call? .community-savings-vault submit-withdrawal-proposal u1 u500000 "Emergency medical expenses")
```

### cast-vote

Allows members to vote on the active proposal.

**Parameters:**
- `target-group-id` (uint): The group ID
- `approve-proposal` (bool): true for approval, false for rejection

**Returns:**
- `(ok true)`: Vote recorded successfully
- `ERR-GROUP-NOT-FOUND`: Invalid group ID
- `ERR-NOT-MEMBER`: Caller is not a member
- `ERR-NO-ACTIVE-PROPOSAL`: No proposal to vote on
- `ERR-PROPOSAL-EXPIRED`: Voting period has ended
- `ERR-DUPLICATE-VOTE`: Member has already voted

**Usage:**
```clarity
(contract-call? .community-savings-vault cast-vote u1 true)
```

### finalize-proposal

Executes an approved proposal after the voting period ends.

**Parameters:**
- `target-group-id` (uint): The group ID

**Returns:**
- `(ok true)`: Proposal finalized and funds transferred
- `ERR-GROUP-NOT-FOUND`: Invalid group ID
- `ERR-NO-ACTIVE-PROPOSAL`: No proposal to finalize
- `ERR-PROPOSAL-STILL-ACTIVE`: Voting period has not ended
- `ERR-PROPOSAL-REJECTED`: More rejection votes than approval votes

**Usage:**
```clarity
(contract-call? .community-savings-vault finalize-proposal u1)
```

## Read-Only Functions

### retrieve-group-info

Retrieves detailed information about a savings group.

**Parameters:**
- `target-group-id` (uint): The group ID

**Returns:**
- Group data including name, balance, member count, and active proposal details

**Usage:**
```clarity
(contract-call? .community-savings-vault retrieve-group-info u1)
```

### retrieve-member-info

Retrieves membership information for a specific member in a group.

**Parameters:**
- `target-group-id` (uint): The group ID
- `member-address` (principal): The member's address

**Returns:**
- Member data including enrollment block and total contributions

**Usage:**
```clarity
(contract-call? .community-savings-vault retrieve-member-info u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### retrieve-vote-status

Checks if a member has voted on the current proposal.

**Parameters:**
- `target-group-id` (uint): The group ID
- `member-address` (principal): The member's address

**Returns:**
- Voting status including whether the member voted and their choice

**Usage:**
```clarity
(contract-call? .community-savings-vault retrieve-vote-status u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-UNAUTHORIZED-ACCESS | Unauthorized operation attempted |
| u101 | ERR-GROUP-NOT-FOUND | Invalid or non-existent group ID |
| u102 | ERR-ALREADY-MEMBER | User is already a member of the group |
| u103 | ERR-NOT-MEMBER | User is not a member of the group |
| u104 | ERR-INSUFFICIENT-FUNDS | Pool balance is insufficient for withdrawal |
| u105 | ERR-INVALID-AMOUNT | Invalid amount provided (must be greater than zero) |
| u106 | ERR-DUPLICATE-VOTE | Member has already voted or proposal already exists |
| u107 | ERR-NO-ACTIVE-PROPOSAL | No active proposal to vote on or finalize |
| u108 | ERR-PROPOSAL-EXPIRED | Voting period has ended |
| u109 | ERR-PROPOSAL-STILL-ACTIVE | Voting period has not yet ended |
| u110 | ERR-PROPOSAL-REJECTED | Proposal did not receive majority approval |
| u111 | ERR-INVALID-GROUP-NAME | Group name is empty or invalid |

## Constants

- `PROPOSAL-DURATION-BLOCKS`: 144 blocks (approximately 24 hours on Stacks)

## Workflow Example

1. **Create a Group**: Alice initializes a new savings group called "Wedding Fund"
2. **Add Members**: Bob and Carol enroll in the group
3. **Contribute Funds**: All members deposit STX into the shared pool
4. **Propose Withdrawal**: Alice submits a proposal to withdraw funds for venue deposit
5. **Vote**: All members vote on the proposal within 144 blocks
6. **Finalize**: If approved by majority, anyone can finalize the proposal to execute the withdrawal
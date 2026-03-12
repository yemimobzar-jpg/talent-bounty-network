
## Overview

The Talent Bounty Network smart contract enables:

- **Bounty Creation**: Companies define tasks with token rewards and acceptance criteria
- **Contributor Registration**: Skilled individuals register profiles and track their reputation
- **Submission Management**: Contributors submit work for review and approval
- **Token Distribution**: Automatic reward distribution upon bounty completion
- **Reputation System**: Performance tracking for both companies and contributors
- **Dispute Handling**: Built-in mechanisms for managing disagreements
- **Milestone Support**: Large bounties can be divided into smaller checkpoints

## Core Features

### For Companies
- Post bounties with customizable reward amounts
- Review and approve contributor submissions
- Cancel open bounties if needed
- Track reputation scores based on payment history
- Manage multiple active bounties simultaneously

### For Contributors
- Browse available opportunities
- Submit completed work for evaluation
- Earn tokens and build reputation
- View personal statistics and earnings history
- Accept bounties before starting work

### System Features
- Escrow mechanism ensuring payment security
- Anti-spam controls through minimum bounty amounts
- Time-lock mechanisms for bounty cancellations
- Transparent on-chain activity logging
- Administrative controls for platform maintenance

## Technical Architecture

Built entirely in Clarity for the Stacks blockchain, this contract operates without external dependencies or cross-contract interactions. All state management, token handling, and business logic exist within a single, auditable smart contract.

### Data Structures

**Bounties**: Unique opportunities with descriptions, reward amounts, status tracking, and ownership information

**Contributors**: Registered users with reputation scores, submission counts, and earning statistics

**Submissions**: Work proposals linked to specific bounties with approval status

**Companies**: Organizations with reputation metrics based on bounty creation and payment behavior

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity smart contracts

### Installation

```bash
cd talent-bounty-network
npm install
```

### Development

Check contract syntax:
```bash
clarinet check
```

Run tests:
```bash
clarinet test
```

### Contract Deployment

Deploy to Devnet for testing:
```bash
clarinet integrate
```

## Usage Examples

### Creating a Bounty

Companies call `create-bounty` with:
- Bounty description/title
- Reward amount in micro-STX
- Optional expiration block height

### Accepting Work

Contributors call `accept-bounty` with the bounty ID to indicate interest and lock the opportunity.

### Submitting Completed Work

After finishing, contributors call `submit-work` with:
- Bounty ID
- Submission details/proof of completion

### Approving and Distributing Payment

Companies review submissions and call `approve-submission` to:
- Mark the bounty as completed
- Transfer tokens to the contributor
- Update reputation scores

## Security Considerations

- Funds are held in escrow within the contract
- Only bounty creators can approve their own submissions
- Contributors cannot accept multiple bounties simultaneously beyond the configured limit
- Time-locked cancellations prevent instant rug-pulls
- All state transitions are atomic and verifiable

## Configuration

Contract parameters can be adjusted:

- `minimum-bounty-amount`: Prevents spam bounties
- `cancellation-lock-period`: Blocks required before canceling
- `platform-fee-percentage`: Optional fee for platform sustainability

## License

MIT License - See LICENSE file for details

## Support

For issues or questions about the Talent Bounty Network smart contract, please open an issue in the project repository.

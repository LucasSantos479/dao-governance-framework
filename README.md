# DAO Governance Framework

A comprehensive governance system for decentralised organisations enabling democratic decision-making with various voting mechanisms.

## Overview

The DAO Governance Framework provides a complete solution for decentralized autonomous organizations (DAOs) to implement democratic governance processes. This system enables transparent, secure, and efficient decision-making through smart contracts deployed on the Stacks blockchain.

## Features

### Core Governance Capabilities

- **Proposal Creation & Discussion**: Submit proposals with structured formatting and engage in threaded discussions
- **Multiple Voting Mechanisms**: 
  - Token-weighted voting
  - Quadratic voting for fairer representation
  - Simple majority and supermajority options
  - Conviction voting support
- **Delegation & Liquid Democracy**: Delegate voting rights to trusted representatives while maintaining ultimate control
- **Time-Locked Execution**: Security review periods for approved proposals before execution
- **Treasury Management**: Built-in spending limits and financial controls
- **Spam Prevention**: Required deposits and identity verification to prevent abuse

### Security Features

- Sybil attack prevention through identity verification and stake requirements
- Time-locked proposal execution for security review
- Quorum tracking to ensure sufficient participation
- Reputation-based scoring system

## Architecture

The framework consists of two primary smart contracts:

### 1. Membership Registry (`membership-registry.clar`)

Manages the identity and participation layer of the DAO:

- **Member Identity Management**: Track member profiles with reputation scores and participation history
- **Governance Token Issuance**: Issue tokens or NFTs representing voting power and organizational stake
- **Membership Tiers**: Implement different privilege levels and responsibilities
- **Voting Power Allocation**: Time-based vesting schedules and delegation mechanisms
- **Anti-Sybil Protection**: Identity verification and stake-based requirements

### 2. Proposal Executor (`proposal-executor.clar`)

Handles the proposal lifecycle and execution:

- **Proposal Submission**: Structured templates and spam-prevention deposits
- **Discussion Management**: Comment threading and amendment suggestions
- **Voting Systems**: Multiple voting mechanisms with real-time tallying
- **Quorum Enforcement**: Ensure minimum participation thresholds
- **Time-Lock Security**: Mandatory review periods for approved proposals
- **Automated Execution**: Execute approved actions or flag for manual implementation

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for deployment
- Node.js for running tests

### Installation

```bash
# Clone the repository
git clone https://github.com/LucasSantos479/dao-governance-framework.git
cd dao-governance-framework

# Install dependencies
npm install

# Check contract syntax
clarinet check
```

### Running Tests

```bash
# Run all tests
npm test

# Run specific test file
npm test -- membership-registry.test.ts
```

### Deployment

1. Configure your deployment settings in `settings/Devnet.toml`, `settings/Testnet.toml`, or `settings/Mainnet.toml`
2. Deploy contracts using Clarinet:

```bash
# Deploy to devnet
clarinet integrate

# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Usage Examples

### Creating a DAO

1. Deploy both contracts to the Stacks blockchain
2. Initialize the membership registry with founding members
3. Configure voting parameters and quorum requirements
4. Issue governance tokens to members based on stake

### Submitting a Proposal

1. Member submits proposal with required deposit
2. Discussion period opens for comments and amendments
3. Voting period begins once discussion concludes
4. Votes are tallied with selected mechanism (token-weighted, quadratic, etc.)
5. If quorum is met and proposal passes, time-lock period begins
6. After time-lock, proposal is executed automatically or manually

### Delegating Votes

1. Member selects trusted delegate
2. Voting power is transferred while ownership remains with member
3. Member can revoke delegation at any time
4. Delegate votes on behalf of delegators

## Contract API

### Membership Registry Functions

- `register-member`: Register a new DAO member
- `issue-governance-token`: Mint voting tokens
- `delegate-votes`: Delegate voting power to another member
- `revoke-delegation`: Remove voting delegation
- `update-reputation`: Modify member reputation score

### Proposal Executor Functions

- `submit-proposal`: Create a new proposal
- `cast-vote`: Vote on an active proposal
- `execute-proposal`: Execute an approved proposal after time-lock
- `add-comment`: Participate in proposal discussions
- `check-quorum`: Verify if minimum participation is met

## Security Considerations

- All proposals require deposits to prevent spam
- Time-locks provide security review windows
- Quorum requirements ensure sufficient participation
- Reputation system discourages malicious behavior
- Delegation is revocable to maintain member sovereignty

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

## License

MIT License - see LICENSE file for details

## Support

For questions and support, please open an issue on the GitHub repository.

## Acknowledgments

Built with Clarity on Stacks blockchain, leveraging the security and simplicity of Bitcoin-based smart contracts.

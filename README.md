A blockchain-based system that rewards community members with tokens for verified tree planting activities. Users submit geotagged proof of their tree planting efforts and earn GREEN tokens upon verification by designated validators.

## Overview

This smart contract enables a transparent, decentralized tree-planting incentive program where:

- Community members plant trees and submit geotagged evidence
- Validators verify submissions based on location data and proof
- Verified planters receive GREEN tokens as rewards
- The system tracks total trees planted and maintains a registry of all planting activities

## Core Features

### Token System
- Native GREEN token for rewarding tree planters
- Configurable token rewards per verified tree
- Token transfer capabilities between participants

### Submission & Verification
- Geotagged tree planting submissions with latitude/longitude coordinates
- Multi-validator approval system for submission verification
- Immutable proof storage with IPFS hash references
- Status tracking (pending, verified, rejected)

### Validator Management
- Admin-controlled validator registration and removal
- Minimum validator threshold requirements for verification
- Validator reputation and activity tracking

### Analytics & Reporting
- Total trees planted counter
- Individual planter statistics
- Geographic distribution tracking
- Historical submission records

## Contract Functions

### Public Functions
- `submit-tree-planting` - Submit new tree planting with geotagged proof
- `verify-submission` - Validators approve or reject submissions
- `claim-reward` - Claim GREEN tokens for verified submissions
- `transfer-tokens` - Transfer tokens between addresses

### Read-Only Functions
- `get-submission-details` - Retrieve submission information
- `get-planter-stats` - View individual planter statistics
- `get-total-trees-planted` - Get global tree count
- `get-token-balance` - Check GREEN token balance
- `is-validator` - Check validator status

### Admin Functions
- `add-validator` - Register new validators
- `remove-validator` - Revoke validator privileges
- `update-reward-amount` - Modify token rewards per tree
- `set-min-validators-required` - Adjust verification threshold

## Token Economics

- Initial reward: 100 GREEN tokens per verified tree
- Adjustable by contract administrator
- Tokens can be transferred freely within the ecosystem
- Future integrations possible with other environmental initiatives

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
cd tokenized-tree-planting
clarinet check
```

### Testing

Run contract checks:
```bash
clarinet check
```

### Deployment

Configure your network settings in the `settings/` directory and deploy using Clarinet.

## Project Structure

```
tokenized-tree-planting/
├── contracts/
│   └── tree-planting-rewards.clar
├── tests/
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Security Considerations

- Only authorized validators can verify submissions
- Geographic coordinates validated for reasonable ranges
- Each submission requires unique proof hash
- Reward claiming restricted to verified submissions only
- Admin functions protected by contract deployer authentication

## Environmental Impact

This system promotes environmental sustainability by:
- Incentivizing reforestation efforts
- Creating transparent tracking of tree planting activities
- Building community engagement around ecological restoration
- Providing verifiable proof of environmental action

## License

MIT License

## Contributing

Contributions welcome! Please ensure all contracts pass `clarinet check` before submitting.

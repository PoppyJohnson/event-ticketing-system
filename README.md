# Event Ticketing System

An anti-scalping ticketing platform built on Stacks blockchain ensuring fair access to events while preventing fraud and price gouging.

## Overview

The Event Ticketing System revolutionizes event access by leveraging blockchain technology to create a transparent, fair, and secure ticketing ecosystem. By issuing tickets as NFTs with embedded metadata and implementing controlled resale mechanisms, this platform protects consumers from scalpers while ensuring artists and organizers benefit from secondary sales.

## Features

### Fair Access & Distribution
- **NFT-Based Tickets**: Each ticket is a unique non-fungible token with embedded event metadata (venue, date, seat, access level)
- **Anti-Bot Protection**: Identity verification and purchase limits prevent automated bulk buying
- **Fair Distribution**: Lottery or queue systems for high-demand events ensure equal opportunity
- **Purchase Limits**: Per-wallet restrictions prevent ticket hoarding

### Fraud Prevention
- **Immutable Records**: Blockchain-based ownership prevents counterfeit tickets
- **Unique Identifiers**: Each ticket has a cryptographically secure unique ID
- **Transfer Controls**: Enforced rules governing ticket transferability and resale

### Controlled Secondary Market
- **Price Caps**: Maximum resale prices prevent predatory scalping
- **Official Channels**: All resales go through verified marketplace
- **Royalty System**: Artists and organizers earn from every resale transaction
- **Authenticity Verification**: Real-time validation of ticket ownership

### Mobile Integration
- **Wallet Integration**: Seamless mobile wallet support for ticket storage
- **Entry Validation**: QR code or NFC scanning at venue gates
- **Real-Time Updates**: Instant ticket transfers and status changes

## Smart Contracts

### ticket-minter
Issues and manages NFT tickets with fair distribution mechanisms. Handles ticket creation, metadata embedding, purchase limits, transferability rules, tier management, and group bookings with seat adjacency guarantees.

### resale-marketplace
Manages the secondary market for legitimate ticket transfers. Enforces price ceilings, collects royalties, validates authenticity, provides inventory visibility, cancels unauthorized scalped tickets, and integrates with venue entry systems.

## Architecture

The system uses two independent smart contracts deployed on the Stacks blockchain:

1. **Ticket Minting Layer**: Controls primary ticket issuance and distribution
2. **Resale Layer**: Manages secondary market transactions with built-in protections

Both contracts operate independently without cross-contract calls, ensuring simplicity and reliability.

## Use Cases

- **Concert Tours**: Fair ticket distribution for popular artists with resale royalties
- **Sports Events**: Season tickets and individual game access with transfer controls
- **Conferences**: Tiered access (general, VIP, speaker) with group registration
- **Festivals**: Multi-day passes with identity verification
- **Theater**: Reserved seating with family transfer allowances

## Benefits

**For Event Organizers:**
- Eliminate scalping and fraud
- Earn royalties on secondary sales
- Real-time sales analytics
- Direct fan relationships

**For Attendees:**
- Fair pricing and access
- Secure ticket ownership
- Legitimate resale options
- Mobile convenience

**For Artists:**
- Protect fans from price gouging
- Benefit from resale market
- Build loyal fan base
- Control ticket distribution

## Technology Stack

- **Blockchain**: Stacks (Bitcoin-anchored)
- **Smart Contracts**: Clarity
- **Token Standard**: NFT with custom metadata
- **Development**: Clarinet framework

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet

### Installation

```bash
# Clone the repository
git clone <repository-url>

# Navigate to project directory
cd event-ticketing-system

# Install dependencies
npm install

# Check contracts
clarinet check
```

### Testing

```bash
# Run contract tests
clarinet test

# Run integration tests
npm test
```

### Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Security Considerations

- Purchase limits enforced at smart contract level
- Identity verification prevents sybil attacks
- Price caps prevent scalping
- Immutable blockchain records ensure authenticity
- Multi-signature controls for contract upgrades

## Roadmap

- [ ] Dynamic pricing algorithms for fair market value
- [ ] Integration with major ticketing platforms
- [ ] Mobile app development
- [ ] AI-based fraud detection
- [ ] Cross-chain compatibility
- [ ] Venue partnership program

## Contributing

Contributions are welcome! Please read our contributing guidelines and submit pull requests to the development branch.

## License

MIT License - see LICENSE file for details

## Contact

For questions, partnerships, or support, please open an issue or contact the development team.

---

Built with ❤️ on Stacks blockchain

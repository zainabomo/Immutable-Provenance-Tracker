# Immutable Provenance Tracker for Journalistic Sources and Research

A blockchain-based system built on Stacks that enables journalists, researchers, and fact-checkers to create, verify, and maintain immutable records of information sources and research data provenance. By leveraging Bitcoin's security through Stacks' Proof of Transfer (PoX) consensus mechanism, this system provides cryptographic proof of content authenticity, chain of custody, and temporal verification that cannot be altered or disputed.

## Problem Statement

Journalists and researchers face critical challenges in source verification and data integrity. Sources can be disputed or denied after publication, research provenance is often undocumented or centralized, and there is no standardized mechanism for proving content authenticity. This system solves these problems by providing an immutable, decentralized infrastructure for source attribution and research integrity backed by Bitcoin's security.

## Key Features

- **Immutable Source Registration**: Register sources with cryptographic verification, multi-level verification system (self, third-party, institutional), and anonymous source support with pseudonymous identifiers.

- **Provenance Chain Tracking**: Create immutable provenance records, link records through cryptographic hashing, support multi-source attribution, and query full chain history with integrity verification.

- **Metadata Management**: Standardized metadata schema compliant with ALCOA++ principles, on-chain critical data with off-chain detailed metadata, metadata versioning with immutable history, and encrypted sensitive information.

- **Verification and Query**: Search by source, content hash, timestamp, or status; verify content authenticity against stored hashes; generate verification certificates; and provide public read-only verification interface.

- **Access Control**: Role-based access control (RBAC), multi-signature requirements for sensitive operations, permission management and delegation, and comprehensive audit logging.

- **Bitcoin-Backed Security**: Stacks PoX consensus anchors records to Bitcoin, Bitcoin finality ensures immutability, cryptographic proof of authenticity, and temporal verification through block heights.

- **Decentralized Architecture**: No intermediaries required, transparent audit trails, community verification network, and integration with news organizations and academic institutions.

## Technology Stack

- **Stacks 2.0+**: Bitcoin Layer 2 blockchain with smart contract support
- **Clarity**: Decidable smart contract language with built-in security features
- **Bitcoin**: Base layer security and finality
- **IPFS/Gaia**: Decentralized storage for metadata and detailed records
- **Clarinet**: Development framework for Clarity smart contracts
- **Vitest**: Testing framework for smart contract unit tests
- **Node.js**: Runtime for development and testing

## Project Structure

```
.
├── contracts/              # Clarity smart contracts (source registry, provenance chain, verification)
├── tests/                  # Unit tests for smart contracts using Vitest
├── settings/               # Network configuration files
│   ├── Devnet.toml        # Local development network configuration
│   ├── Testnet.toml       # Stacks testnet configuration
│   └── Mainnet.toml       # Stacks mainnet configuration
├── docs/                   # Comprehensive documentation
│   ├── PRD-Immutable-Provenance-Tracker.md    # Product requirements document
│   ├── TECHNICAL-REFERENCE.md                 # Smart contract patterns and best practices
│   ├── RESEARCH-FINDINGS.md                   # Research on provenance tracking and blockchain
│   ├── ARCHITECTURE-OVERVIEW.md               # System architecture and data flows
│   ├── RESEARCH-SUMMARY.md                    # Research completion report
│   └── README.md                              # Documentation index
├── Clarinet.toml           # Clarinet project configuration
├── package.json            # Node.js dependencies and scripts
├── tsconfig.json           # TypeScript configuration
├── vitest.config.js        # Vitest testing configuration
└── README.md               # This file
```

## Prerequisites

Before setting up the development environment, ensure you have the following installed:

- **Node.js**: Version 18.0 or higher (download from https://nodejs.org/)
- **Clarinet**: Latest version (install via `cargo install clarinet` or download from https://github.com/hirosystems/clarinet)
- **Rust**: Required for Clarinet (install from https://rustup.rs/)
- **Docker**: Required for running local Stacks devnet (download from https://www.docker.com/)
- **Git**: For version control (download from https://git-scm.com/)

Optional but recommended:
- **Stacks Wallet**: For testnet/mainnet interaction (https://www.hiro.so/wallet)
- **VS Code**: With Clarity extension for smart contract development

## Installation and Setup

### 1. Clone the Repository

```bash
git clone https://github.com/yourusername/Immutable-Provenance-Tracker.git
cd Immutable-Provenance-Tracker
```

### 2. Install Dependencies

```bash
npm install
```

### 3. Verify Clarinet Installation

```bash
clarinet --version
```

### 4. Configure Environment Variables

Create a `.env` file in the root directory (optional for local development):

```
STACKS_NETWORK=devnet
STACKS_API_URL=http://localhost:3999
BITCOIN_NETWORK=regtest
```

### 5. Start Local Development Network

To run a local Stacks devnet with Bitcoin integration:

```bash
clarinet devnet start
```

This will start:
- Local Stacks blockchain on port 20443
- Bitcoin regtest on port 18443
- Stacks API on port 3999
- Stacks Explorer on port 8000

The devnet configuration includes pre-funded test accounts defined in `settings/Devnet.toml`.

### 6. Verify Setup

```bash
npm run test
```

This should run all unit tests and confirm your environment is properly configured.

## Usage

### Deploy Smart Contracts

To deploy contracts to the local devnet:

```bash
clarinet contract deploy
```

To deploy to testnet:

```bash
clarinet contract deploy --network testnet
```

To deploy to mainnet (requires careful review):

```bash
clarinet contract deploy --network mainnet
```

### Run Tests

Execute all unit tests:

```bash
npm run test
```

Run tests with coverage report:

```bash
npm run test:report
```

Watch mode for continuous testing during development:

```bash
npm run test:watch
```

### Interact with Smart Contracts

Use the Clarinet REPL to interact with deployed contracts:

```bash
clarinet repl
```

Example interactions:

```clarity
;; Register a source
(contract-call? .source-registry register-source "journalist-001" "John Doe" "named")

;; Create a provenance record
(contract-call? .provenance-chain create-provenance-record "journalist-001" 0x1234... "Article Title")

;; Verify content
(contract-call? .verification verify-content 0x1234... 0x5678...)
```

### Query Blockchain State

Use the Stacks API to query contract state:

```bash
curl http://localhost:3999/v2/contracts/call-read/ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM/source-registry/get-source
```

## Documentation

Comprehensive documentation is available in the `docs/` directory:

- **[PRD-Immutable-Provenance-Tracker.md](docs/PRD-Immutable-Provenance-Tracker.md)**: Complete product requirements document with functional specifications, technical architecture, security considerations, user stories, success metrics, and implementation phases.

- **[TECHNICAL-REFERENCE.md](docs/TECHNICAL-REFERENCE.md)**: Developer guide with Clarity smart contract patterns, data structure design, access control patterns, cryptographic verification, chain integrity verification, error handling, event logging, gas optimization, testing patterns, and security best practices.

- **[RESEARCH-FINDINGS.md](docs/RESEARCH-FINDINGS.md)**: Comprehensive research on journalistic standards, cryptographic proof mechanisms, Stacks blockchain architecture, Clarity language features, metadata standards, timestamping, existing implementations, security threat models, performance considerations, and regulatory compliance.

- **[ARCHITECTURE-OVERVIEW.md](docs/ARCHITECTURE-OVERVIEW.md)**: System architecture diagrams, data flow diagrams for registration/provenance/verification, component interaction diagrams, storage architecture, security layers, and deployment architecture.

- **[RESEARCH-SUMMARY.md](docs/RESEARCH-SUMMARY.md)**: Research completion report with key findings, recommendations, implementation readiness assessment, and success criteria.

## Development Roadmap

The project is organized into four implementation phases:

**Phase 1: MVP (Months 1-3)**
- Core smart contracts (source registry, provenance chain)
- Basic web interface
- IPFS integration
- Testnet deployment

**Phase 2: Enhanced Features (Months 4-6)**
- Multi-source attribution
- Advanced query capabilities
- Verification certificates
- Access control system

**Phase 3: Integration and Scale (Months 7-9)**
- Third-party verification integrations
- Public API
- Performance optimization
- Mainnet deployment

**Phase 4: Ecosystem Development (Months 10-12)**
- Community verification network
- News organization partnerships
- Academic institution integrations
- Regulatory compliance features

See [PRD-Immutable-Provenance-Tracker.md](docs/PRD-Immutable-Provenance-Tracker.md) for detailed implementation phases and milestones.

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository and create a feature branch
2. Follow the Clarity coding standards defined in TECHNICAL-REFERENCE.md
3. Write unit tests for all new functionality (target >90% code coverage)
4. Ensure all tests pass: `npm run test`
5. Submit a pull request with a clear description of changes

For major changes, please open an issue first to discuss proposed modifications.

## Testing

The project uses Vitest for unit testing Clarity smart contracts. Tests are located in the `tests/` directory.

### Running Tests

```bash
# Run all tests once
npm run test

# Run tests with coverage report
npm run test:report

# Watch mode for continuous testing
npm run test:watch
```

### Test Coverage

Target test coverage is >90% for all smart contracts. Coverage reports are generated with:

```bash
npm run test:report
```

### Writing Tests

Tests use the Clarinet SDK and Vitest. Example test structure:

```typescript
import { describe, it, expect } from "vitest";
import { Clarinet, Tx, Chain, Account } from "@hirosystems/clarinet-sdk";

describe("Source Registry", () => {
  it("should register a new source", () => {
    const chain = new Chain();
    const accounts = chain.getAccounts();
    const deployer = accounts.get("deployer")!;

    let block = chain.mineBlock([
      Tx.contractCall("source-registry", "register-source", 
        ["journalist-001", "John Doe", "named"], 
        deployer.address)
    ]);

    expect(block.receipts[0].result).toBeOk();
  });
});
```

## License

This project is licensed under the ISC License. See LICENSE file for details.

## Contact and Support

For questions, issues, or contributions:

- **GitHub Issues**: Report bugs or request features via GitHub Issues
- **Documentation**: Refer to the comprehensive documentation in the `docs/` directory
- **Technical Questions**: Consult TECHNICAL-REFERENCE.md for smart contract patterns and best practices
- **Architecture Questions**: Review ARCHITECTURE-OVERVIEW.md for system design details

## Additional Resources

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://clarity-lang.org/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet)
- [Stacks Blockchain API](https://docs.hiro.so/api)
- [Bitcoin Finality and PoX Consensus](https://docs.stacks.co/understand-stacks/proof-of-transfer)

---

**Project Status**: Research Complete - Ready for Development  
**Last Updated**: October 23, 2025  
**Version**: 1.0


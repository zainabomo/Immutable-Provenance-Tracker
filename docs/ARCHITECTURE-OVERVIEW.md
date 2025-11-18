# Architecture Overview: Immutable Provenance Tracker

## System Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                         User Interfaces                              │
├─────────────────────────────────────────────────────────────────────┤
│  Web App (React/Next.js) │ Mobile App │ API Clients │ CLI Tools    │
└────────────┬──────────────────────────────────────────────┬─────────┘
             │                                              │
             ▼                                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    Application Layer                                 │
├─────────────────────────────────────────────────────────────────────┤
│  Source Management │ Provenance Tracking │ Verification │ Query API │
└────────────┬──────────────────────────────────────────────┬─────────┘
             │                                              │
             ▼                                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                  Stacks Smart Contracts (Clarity)                    │
├─────────────────────────────────────────────────────────────────────┤
│  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐  │
│  │ Source Registry  │  │ Provenance Chain │  │ Verification Mgmt│  │
│  │ - Register       │  │ - Create Record  │  │ - Verify Source  │  │
│  │ - Update         │  │ - Append Chain   │  │ - Grant Access   │  │
│  │ - Revoke         │  │ - Query History  │  │ - Audit Logs     │  │
│  └──────────────────┘  └──────────────────┘  └──────────────────┘  │
│                                                                      │
│  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐  │
│  │ Access Control   │  │ Cryptographic    │  │ Event Logging    │  │
│  │ - RBAC           │  │ Verification     │  │ - Print Events   │  │
│  │ - Permissions    │  │ - Hash Verify    │  │ - Audit Trail    │  │
│  │ - Multi-sig      │  │ - Sig Verify     │  │ - Notifications  │  │
│  └──────────────────┘  └──────────────────┘  └──────────────────┘  │
└────────────┬──────────────────────────────────────────────┬─────────┘
             │                                              │
             ▼                                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    Stacks Blockchain Layer                           │
├─────────────────────────────────────────────────────────────────────┤
│  Proof of Transfer (PoX) │ Block Production │ Transaction Settlement │
└────────────┬──────────────────────────────────────────────┬─────────┘
             │                                              │
             ▼                                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    Bitcoin Base Layer                                │
├─────────────────────────────────────────────────────────────────────┤
│  Bitcoin Blocks │ Finality │ Security │ Immutability                │
└─────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────┐
│                  Decentralized Storage Layer                         │
├─────────────────────────────────────────────────────────────────────┤
│  IPFS / Gaia │ Metadata Storage │ Encrypted Data │ Verification     │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Data Flow Diagram

### Source Registration Flow

```
User Input
    │
    ▼
┌─────────────────────────────────┐
│ Validate Source Information     │
│ - Check format                  │
│ - Verify permissions            │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Create Metadata Hash            │
│ - SHA-256(source_data)          │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Sign with Private Key           │
│ - secp256k1 signature           │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Submit to Smart Contract        │
│ - register-source()             │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Store on Stacks Blockchain      │
│ - Immutable record              │
│ - Block height timestamp        │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Emit Event                      │
│ - source-registered             │
│ - Notify verifiers              │
└─────────────────────────────────┘
```

### Provenance Record Creation Flow

```
Content + Source Reference
    │
    ▼
┌─────────────────────────────────┐
│ Compute Content Hash            │
│ - SHA-256(content)              │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Create Metadata                 │
│ - Title, description, context   │
│ - Store in IPFS/Gaia            │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Link to Previous Record         │
│ - Chain integrity verification  │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Submit Provenance Record        │
│ - create-provenance-record()    │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Store on Blockchain             │
│ - Immutable chain link          │
│ - Bitcoin-anchored timestamp    │
└─────────────────────────────────┘
```

### Verification Flow

```
Verification Request
    │
    ▼
┌─────────────────────────────────┐
│ Query Source Registry           │
│ - Retrieve source details       │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Verify Source Credentials       │
│ - Check verification status     │
│ - Validate signatures           │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Retrieve Provenance Chain       │
│ - Query chain history           │
│ - Verify chain integrity        │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Verify Content Hash             │
│ - Compare with stored hash      │
│ - Detect tampering              │
└─────────────────────────────────┘
    │
    ▼
┌─────────────────────────────────┐
│ Generate Verification Report    │
│ - Cryptographic proof           │
│ - Audit trail                   │
│ - Verification certificate      │
└─────────────────────────────────┘
```

---

## Component Interaction Diagram

```
┌──────────────────────────────────────────────────────────────────┐
│                    Frontend Application                          │
│  ┌────────────────┐  ┌────────────────┐  ┌────────────────┐    │
│  │ Source Mgmt UI │  │ Provenance UI  │  │ Verification UI│    │
│  └────────┬───────┘  └────────┬───────┘  └────────┬───────┘    │
└───────────┼──────────────────┼──────────────────┼──────────────┘
            │                  │                  │
            ▼                  ▼                  ▼
┌──────────────────────────────────────────────────────────────────┐
│                    API Layer / Service                           │
│  ┌────────────────┐  ┌────────────────┐  ┌────────────────┐    │
│  │ Source Service │  │ Provenance Svc │  │ Verify Service │    │
│  └────────┬───────┘  └────────┬───────┘  └────────┬───────┘    │
└───────────┼──────────────────┼──────────────────┼──────────────┘
            │                  │                  │
            ▼                  ▼                  ▼
┌──────────────────────────────────────────────────────────────────┐
│              Smart Contract Interaction Layer                    │
│  ┌────────────────┐  ┌────────────────┐  ┌────────────────┐    │
│  │ Source Contract│  │ Provenance Ctr │  │ Verify Contract│    │
│  └────────┬───────┘  └────────┬───────┘  └────────┬───────┘    │
└───────────┼──────────────────┼──────────────────┼──────────────┘
            │                  │                  │
            └──────────────────┼──────────────────┘
                               │
                               ▼
                    ┌──────────────────────┐
                    │ Stacks Blockchain    │
                    │ (PoX Consensus)      │
                    └──────────┬───────────┘
                               │
                               ▼
                    ┌──────────────────────┐
                    │ Bitcoin Base Layer    │
                    │ (Finality & Security)│
                    └──────────────────────┘
```

---

## Data Storage Architecture

### On-Chain Storage (Stacks)

```
Stacks Blockchain
├── Source Registry Map
│   ├── source-id → {owner, type, status, metadata-hash, ...}
│   └── Indexed for O(1) lookup
├── Provenance Records Map
│   ├── record-id → {source-id, content-hash, timestamp, ...}
│   └── Indexed for O(1) lookup
├── Verification Registry Map
│   ├── verification-id → {source-id, verifier, status, ...}
│   └── Indexed for O(1) lookup
└── Access Control Map
    ├── {user, resource} → {permission}
    └── Indexed for O(1) lookup
```

### Off-Chain Storage (IPFS/Gaia)

```
IPFS/Gaia Network
├── Source Metadata
│   ├── Detailed source information
│   ├── Encrypted contact details
│   └── Verification documents
├── Provenance Metadata
│   ├── Full record descriptions
│   ├── Context and background
│   └── Related documents
└── Verification Reports
    ├── Detailed verification results
    ├── Audit trails
    └── Certificates
```

---

## Security Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    Security Layers                              │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  Layer 1: Cryptographic Security                               │
│  ├── SHA-256 content hashing                                   │
│  ├── secp256k1 signature verification                          │
│  └── Immutable blockchain settlement                           │
│                                                                 │
│  Layer 2: Access Control                                       │
│  ├── Role-based access control (RBAC)                          │
│  ├── Multi-signature requirements                              │
│  └── Permission management                                     │
│                                                                 │
│  Layer 3: Data Integrity                                       │
│  ├── Cryptographic hashing verification                        │
│  ├── Chain integrity validation                                │
│  └── Audit trail logging                                       │
│                                                                 │
│  Layer 4: Privacy Protection                                   │
│  ├── Encrypted sensitive metadata                              │
│  ├── Anonymous source support                                  │
│  └── Selective disclosure                                      │
│                                                                 │
│  Layer 5: Bitcoin Finality                                     │
│  ├── Proof of Transfer consensus                               │
│  ├── Bitcoin block anchoring                                   │
│  └── Immutability guarantee                                    │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## Deployment Architecture

```
Production Environment
├── Stacks Mainnet
│   ├── Smart Contracts (Clarity)
│   ├── Transaction Processing
│   └── State Management
├── Bitcoin Mainnet
│   ├── Block Anchoring
│   ├── Finality Verification
│   └── Security Inheritance
├── IPFS/Gaia Network
│   ├── Metadata Storage
│   ├── Decentralized Replication
│   └── Content Addressing
└── Frontend Infrastructure
    ├── Web Application
    ├── API Servers
    └── Indexing Services
```

---

**Architecture Version:** 1.0  
**Last Updated:** October 23, 2025


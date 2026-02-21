# Localhost-3000-Cemetery

> Maps the graveyard of dev servers you forgot to kill.

## Overview

Localhost-3000-Cemetery is a smart contract system built on the Stacks blockchain using Clarity. This project provides a decentralized registry for tracking and managing "orphaned" development processes and port conflicts that developers commonly encounter in their local environments.

## Problem Statement

Every developer has experienced the frustration of starting a new development server only to discover that port 3000 (or any other port) is already in use by a forgotten process from a previous project. This project creates a blockchain-based solution to track, identify, and manage these "zombie" processes.

## Features

### Core Functionality

- **Process Registry**: Register and track development server processes with metadata
- **Port Conflict Detection**: Identify and log port conflicts before they cause issues
- **Rage Meter Tracking**: Measure and record developer frustration levels when encountering port conflicts
- **Historical Archaeology**: Discover and document long-running orphaned processes
- **Automated Cleanup Suggestions**: Smart contract logic to suggest cleanup actions

## Smart Contracts

The system consists of two primary smart contracts:

### 1. orphaned-process-archaeology
Discovers and catalogs webpack servers and other development processes from abandoned projects still consuming system resources.

**Key Features:**
- Process registration with timestamps
- Project metadata tracking
- Duration calculations
- Process lifecycle management

### 2. port-already-in-use-rage-meter
Measures and tracks developer frustration levels when applications fail to start due to port conflicts.

**Key Features:**
- Rage level measurement (0-100 scale)
- Conflict event logging
- Historical frustration analytics
- Port usage tracking

## Architecture

```
Localhost-3000-Cemetery
├── contracts/
│   ├── orphaned-process-archaeology.clar
│   └── port-already-in-use-rage-meter.clar
├── tests/
│   ├── orphaned-process-archaeology.test.ts
│   └── port-already-in-use-rage-meter.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
└── Clarinet.toml
```

## Technology Stack

- **Language**: Clarity (Smart Contract Language for Stacks)
- **Framework**: Clarinet
- **Testing**: Vitest
- **Blockchain**: Stacks

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Basic understanding of Clarity and smart contracts

### Installation

1. Clone the repository:
```bash
git clone https://github.com/egisaba32-art/Localhost-3000-Cemetery.git
cd Localhost-3000-Cemetery
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

### Running Tests

```bash
npm test
```

### Deployment

1. **Devnet** (Local Development):
```bash
clarinet integrate
```

2. **Testnet**:
```bash
clarinet deploy --testnet
```

3. **Mainnet**:
```bash
clarinet deploy --mainnet
```

## Usage Examples

### Register an Orphaned Process

```clarity
(contract-call? .orphaned-process-archaeology register-process
  "webpack-dev-server"
  u3000
  "old-react-project"
)
```

### Record a Port Conflict

```clarity
(contract-call? .port-already-in-use-rage-meter record-conflict
  u3000
  u85
  "Failed to start Express server"
)
```

### Query Process History

```clarity
(contract-call? .orphaned-process-archaeology get-process-info u1)
```

## Data Structures

### Process Record
- **process-id**: Unique identifier
- **process-name**: Name of the process (e.g., "webpack-dev-server")
- **port**: Port number in use
- **project-name**: Associated project
- **start-time**: Block height when registered
- **owner**: Principal who registered the process

### Rage Meter Event
- **event-id**: Unique identifier
- **port**: Port number causing conflict
- **rage-level**: Frustration score (0-100)
- **message**: Description of the conflict
- **timestamp**: Block height when recorded
- **developer**: Principal experiencing the frustration

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Development Workflow

1. Write Clarity code in the `contracts/` directory
2. Run `clarinet check` to validate syntax
3. Write tests in the `tests/` directory
4. Run tests with `npm test`
5. Deploy to devnet for integration testing

## Security Considerations

- All process registrations are immutable once recorded
- Only the process owner can mark processes as terminated
- Rage meter entries are publicly viewable but tied to developer principals
- No sensitive process information should be stored on-chain

## Roadmap

- [ ] Add process cleanup automation
- [ ] Implement rage meter analytics dashboard
- [ ] Create browser extension for easy process registration
- [ ] Add multi-chain support
- [ ] Develop notification system for high rage levels

## License

MIT License - feel free to use this project for any purpose.

## Support

For issues, questions, or contributions:
- Open an issue on GitHub
- Contact: egisaba32@gmail.com
- GitHub: [@egisaba32-art](https://github.com/egisaba32-art)

## Acknowledgments

Built with ❤️ for developers who keep forgetting to kill their dev servers.

---

**Remember**: Always `kill -9` your orphaned processes! 🪦

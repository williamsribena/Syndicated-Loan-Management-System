# Syndicated Loan Management System

A comprehensive blockchain-based system for managing large corporate syndicated loans using Clarity smart contracts on the Stacks blockchain.

## Overview

This system provides a complete solution for syndicated loan management, enabling multiple banks to participate in large corporate financing deals with automated processes for interest calculation, payment distribution, collateral management, and regulatory compliance.

## Key Features

### 1. Multi-Bank Participation Tracking
- Track multiple participating banks and their loan commitments
- Manage bank roles (lead arranger, participant, agent bank)
- Handle bank entry/exit from syndicate
- Maintain participation percentages and limits

### 2. Automated Interest Calculation & Payment Distribution
- Calculate interest based on loan terms and market rates
- Distribute payments proportionally to participating banks
- Handle different interest rate types (fixed, floating, tiered)
- Automated payment scheduling and execution

### 3. Collateral Management & Monitoring
- Register and track loan collateral assets
- Monitor collateral values and coverage ratios
- Automated margin calls and collateral adjustments
- Collateral release mechanisms upon loan satisfaction

### 4. Regulatory Reporting
- Generate compliance reports for multiple jurisdictions
- Track regulatory capital requirements
- Maintain audit trails for all transactions
- Support for various regulatory frameworks

### 5. Default Risk Assessment & Early Warning
- Continuous monitoring of borrower financial health
- Risk scoring algorithms and threshold alerts
- Early warning system for potential defaults
- Automated risk mitigation procedures

## Smart Contract Architecture

The system consists of five interconnected Clarity smart contracts:

1. **loan-core.clar** - Main loan contract managing loan lifecycle
2. **bank-participation.clar** - Handles bank syndicate participation
3. **interest-distribution.clar** - Manages interest calculations and payments
4. **collateral-manager.clar** - Collateral tracking and management
5. **risk-monitor.clar** - Risk assessment and early warning system

## Contract Interactions

\`\`\`
┌─────────────────┐    ┌──────────────────────┐    ┌─────────────────────┐
│   loan-core     │────│ bank-participation   │────│ interest-distribution│
│                 │    │                      │    │                     │
└─────────────────┘    └──────────────────────┘    └─────────────────────┘
│                        │                           │
│                        │                           │
▼                        ▼                           ▼
┌─────────────────┐    ┌──────────────────────┐    ┌─────────────────────┐
│collateral-manager│    │    risk-monitor     │    │   Payment Gateway   │
│                 │    │                      │    │                     │
└─────────────────┘    └──────────────────────┘    └─────────────────────┘
\`\`\`

## Data Structures

### Loan Structure
- Loan ID, borrower, principal amount
- Interest rate, term, maturity date
- Current status, payment schedule
- Collateral requirements, covenants

### Bank Participation
- Bank principal, participation percentage
- Role in syndicate, commitment amount
- Entry/exit dates, voting rights

### Payment Distribution
- Interest calculations, payment amounts
- Distribution schedules, bank allocations
- Payment history, outstanding balances

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation

\`\`\`bash
# Clone the repository
git clone <repository-url>
cd syndicated-loan-system

# Install dependencies
npm install

# Run tests
npm test

# Deploy contracts (testnet)
clarinet deploy --testnet
\`\`\`

### Testing

The system includes comprehensive tests using Vitest:

\`\`\`bash
# Run all tests
npm test

# Run specific test file
npm test loan-core.test.js

# Run tests with coverage
npm run test:coverage
\`\`\`

## Usage Examples

### Creating a Syndicated Loan

```clarity
;; Create a new syndicated loan
(contract-call? .loan-core create-loan
  u1000000000 ;; $1B principal
  u500 ;; 5% interest rate (basis points)
  u365 ;; 1 year term
  "CORP-LOAN-2024-001" ;; loan identifier
  'SP1BORROWER... ;; borrower principal
)

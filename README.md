# MegaBall

A decentralized multi-ball lottery system with cascading prize tiers built on the Stacks blockchain using Clarity smart contracts.

## Overview

MegaBall is a provably fair lottery system where players select 6 numbers from a pool of 1-50. Prizes are awarded based on how many numbers match the winning draw, with multiple prize tiers creating more opportunities to win. The contract manages the entire lottery lifecycle including ticket sales, drawing, and prize distribution.

## Features

- **Multi-Ball Selection**: Players choose 6 numbers from a pool of 50
- **Cascading Prize Tiers**: Win prizes by matching 2 or more numbers
- **Decentralized**: Fully on-chain lottery management
- **Transparent Prize Distribution**: Pre-defined percentage allocations
- **Multiple Lottery Rounds**: Support for sequential lottery events
- **User Ticket Tracking**: Track all tickets purchased by each player
- **Claim-Based Payouts**: Winners claim their prizes on demand

## Prize Tiers

The prize pool is distributed across five tiers based on the number of matching numbers:

| Matches | Prize Pool % | Basis Points |
|---------|--------------|--------------|
| 6 of 6  | 50%          | 5000         |
| 5 of 6  | 25%          | 2500         |
| 4 of 6  | 15%          | 1500         |
| 3 of 6  | 7%           | 700          |
| 2 of 6  | 3%           | 300          |

Note: Matching fewer than 2 numbers does not qualify for a prize.

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Ticket Price**: 1 STX (1,000,000 microSTX)
- **Number Range**: 1-50
- **Numbers Per Ticket**: 6
- **Max Tickets Per User**: 100 per lottery
- **Contract Version**: 1.0.0

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js (v16 or higher)
- npm or yarn

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd MegaBall
```

2. Install dependencies:
```bash
cd MegaBall_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

## Usage

### Starting a Lottery

Only the contract owner can start a new lottery:

```clarity
(contract-call? .MegaBall start-lottery u1440) ;; Lottery runs for 1440 blocks (~10 days)
```

### Buying a Ticket

Players can purchase tickets by selecting 6 unique numbers between 1 and 50:

```clarity
(contract-call? .MegaBall buy-ticket (list u5 u12 u23 u34 u41 u50))
```

The transaction will:
- Transfer 1 STX from the player to the contract
- Create a ticket with the selected numbers
- Add the ticket to the player's ticket list
- Increment the lottery prize pool

### Drawing Winning Numbers

After the lottery end block is reached, the owner draws the winning numbers:

```clarity
(contract-call? .MegaBall draw-winning-numbers u1 (list u7 u14 u21 u28 u35 u42))
```

### Claiming Prizes

Winners claim their prizes by providing the lottery ID and ticket ID:

```clarity
(contract-call? .MegaBall claim-prize u1 u5)
```

The contract will:
- Verify the ticket belongs to the caller
- Calculate the number of matches
- Determine the prize amount based on the tier
- Transfer the prize to the winner
- Mark the ticket as claimed

## Contract Functions

### Read-Only Functions

#### get-current-lottery-id
Returns the ID of the current lottery.

```clarity
(get-current-lottery-id)
```

#### is-lottery-active
Returns whether a lottery is currently active.

```clarity
(is-lottery-active)
```

#### get-lottery
Retrieves lottery information by ID.

```clarity
(get-lottery lottery-id)
```

Returns:
- `start-block`: Starting block height
- `end-block`: Ending block height
- `total-pool`: Total STX in prize pool
- `ticket-count`: Number of tickets sold
- `winning-numbers`: List of winning numbers (after draw)
- `drawn`: Whether winning numbers have been drawn

#### get-ticket
Retrieves ticket information.

```clarity
(get-ticket lottery-id ticket-id)
```

Returns:
- `player`: Principal who owns the ticket
- `numbers`: List of selected numbers
- `claimed`: Whether the prize has been claimed

#### get-user-tickets
Retrieves all ticket IDs for a specific player in a lottery.

```clarity
(get-user-tickets lottery-id player-principal)
```

#### get-prize-tier
Returns the prize percentage for a given number of matches.

```clarity
(get-prize-tier matches)
```

#### calculate-matches
Calculates the number of matches between ticket numbers and winning numbers.

```clarity
(calculate-matches ticket-numbers winning-numbers)
```

### Public Functions

#### start-lottery
Starts a new lottery round (owner only).

```clarity
(start-lottery duration-blocks)
```

**Parameters:**
- `duration-blocks`: Number of blocks the lottery will run

**Returns:** New lottery ID

#### buy-ticket
Purchases a lottery ticket.

```clarity
(buy-ticket numbers)
```

**Parameters:**
- `numbers`: List of 6 unique numbers (1-50)

**Returns:** New ticket ID

**Errors:**
- `err-lottery-not-active` (u104): No active lottery
- `err-lottery-ended` (u105): Lottery has ended
- `err-invalid-numbers` (u106): Invalid number selection
- `err-insufficient-funds` (u103): Insufficient STX balance

#### draw-winning-numbers
Draws the winning numbers for a lottery (owner only).

```clarity
(draw-winning-numbers lottery-id winning-numbers)
```

**Parameters:**
- `lottery-id`: ID of the lottery to draw
- `winning-numbers`: List of 6 winning numbers

**Errors:**
- `err-owner-only` (u100): Caller is not the contract owner
- `err-not-found` (u101): Lottery not found
- `err-lottery-not-active` (u104): Lottery has not ended yet
- `err-already-exists` (u102): Winning numbers already drawn
- `err-invalid-draw` (u109): Invalid winning numbers

#### claim-prize
Claims a prize for a winning ticket.

```clarity
(claim-prize lottery-id ticket-id)
```

**Parameters:**
- `lottery-id`: ID of the lottery
- `ticket-id`: ID of the ticket

**Returns:** Prize amount in microSTX

**Errors:**
- `err-not-found` (u101): Ticket or lottery not found
- `err-owner-only` (u100): Caller does not own the ticket
- `err-lottery-not-active` (u104): Winning numbers not yet drawn
- `err-already-claimed` (u107): Prize already claimed
- `err-no-prize` (u108): Ticket did not win (less than 2 matches)

#### end-lottery
Manually ends the current lottery (owner only).

```clarity
(end-lottery)
```

## Development

### Running Tests

Execute the test suite:

```bash
npm test
```

Run tests with coverage:

```bash
npm run test:report
```

Watch mode for development:

```bash
npm run test:watch
```

### Project Structure

```
MegaBall/
├── MegaBall_contract/
│   ├── contracts/
│   │   └── MegaBall.clar          # Main lottery contract
│   ├── tests/                      # Test files
│   ├── package.json                # Dependencies and scripts
│   └── tsconfig.json               # TypeScript configuration
└── README.md                       # This file
```

## Deployment

### Testnet Deployment

1. Configure your Clarinet settings for testnet:
```bash
clarinet integrate
```

2. Deploy the contract:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Verify all tests pass:
```bash
npm run test:report
```

2. Review the contract thoroughly and conduct security audits

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify the deployment on the Stacks Explorer

## Security Considerations

### Access Control
- Only the contract owner can start lotteries, draw winning numbers, and end lotteries
- Players can only claim prizes for tickets they own
- Tickets cannot be claimed multiple times

### Input Validation
- All number selections are validated to be within range (1-50)
- Ticket purchases require exactly 6 numbers
- Winning numbers must be valid before being set

### State Management
- Lottery state is tracked to prevent overlapping lotteries
- Tickets are marked as claimed to prevent double-spending
- Prize pool calculations use basis points to ensure accurate percentage distribution

### Known Limitations
- The contract owner must manually draw winning numbers (no on-chain randomness)
- Maximum 100 tickets per user per lottery
- Prize distribution assumes winners will claim; unclaimed prizes remain in contract
- No automatic rollovers for unclaimed prizes

### Best Practices
- Conduct thorough testing before mainnet deployment
- Consider implementing a verifiable random function (VRF) for drawing
- Implement time-locks for owner functions
- Consider multi-signature requirements for owner operations
- Audit the contract with professional security auditors

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Caller is not the contract owner |
| u101 | err-not-found | Requested resource not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-insufficient-funds | Insufficient STX balance |
| u104 | err-lottery-not-active | Lottery is not active or has not ended |
| u105 | err-lottery-ended | Lottery has already ended |
| u106 | err-invalid-numbers | Invalid number selection |
| u107 | err-already-claimed | Prize already claimed |
| u108 | err-no-prize | Ticket did not win a prize |
| u109 | err-invalid-draw | Invalid winning numbers |

## License

ISC

## Contributing

Contributions are welcome. Please submit pull requests or open issues for bugs and feature requests.

## Support

For questions and support, please open an issue in the repository.

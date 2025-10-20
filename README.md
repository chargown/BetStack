# BetStack

A decentralized sports betting protocol built on the Stacks blockchain with oracle-fed results and peer-to-peer bet matching.

## Overview

BetStack enables trustless sports betting through smart contracts on Stacks. Users can create custom bets with their own odds, match bets created by others, and have outcomes automatically settled based on oracle-provided event results. The protocol uses a peer-to-peer model where bettors are matched directly, eliminating the need for a traditional bookmaker.

## Features

- **Peer-to-Peer Betting**: Direct matching between bet creators and matchers without intermediaries
- **Custom Odds**: Users set their own odds when creating bets (numerator/denominator format)
- **Oracle Integration**: Trusted oracle feeds provide verifiable event results for automatic settlement
- **Flexible Event Types**: Support for any sports event or outcome (team wins, over/under, etc.)
- **User Balance Management**: Deposit and withdraw STX with internal balance tracking
- **Bet Lifecycle Management**: Create, match, cancel (if unmatched), and settle bets
- **Platform Fee System**: Configurable platform fee (default 2%, max 10%)
- **Security Controls**: Owner-only administrative functions and comprehensive error handling

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 2
- **Epoch**: 2.5
- **Contract**: BetStack.clar

### Bet States

- `0` - Open: Bet created, awaiting matcher
- `1` - Matched: Bet matched, awaiting settlement
- `2` - Settled: Bet completed or cancelled

### Bet Outcomes

- `0` - Pending: Awaiting result
- `1` - Creator Wins: Bet creator won
- `2` - Matcher Wins: Bet matcher won
- `3` - Draw: (Reserved for future use)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for testnet/mainnet deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd BetStack
```

2. Navigate to the contract directory:
```bash
cd BetStack_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check the contract syntax:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### 1. Deposit Funds

Before creating or matching bets, users must deposit STX:

```clarity
(contract-call? .BetStack deposit u1000000) ;; Deposit 1 STX (in microSTX)
```

### 2. Create a Bet

Create a bet with custom odds on a sports event:

```clarity
(contract-call? .BetStack create-bet
    u500000           ;; Amount: 0.5 STX
    u3                ;; Odds numerator: 3
    u2                ;; Odds denominator: 2 (3:2 odds = 1.5x payout)
    "nba-lal-gsw-2024-03-15"  ;; Event ID
    "lal-wins"        ;; Creator's position
)
```

This creates a bet where:
- Creator stakes 0.5 STX
- If matched, the matcher must stake 0.75 STX (0.5 * 3/2)
- Total pool: 1.25 STX (minus 2% platform fee)
- Winner receives approximately 1.225 STX

### 3. Match a Bet

Match an existing open bet:

```clarity
(contract-call? .BetStack match-bet u0) ;; Match bet ID 0
```

The matcher automatically stakes the calculated amount based on the odds.

### 4. Check Bet Details

Query bet information:

```clarity
(contract-call? .BetStack get-bet u0)
```

### 5. Submit Oracle Result (Oracle Only)

The designated oracle submits event results:

```clarity
(contract-call? .BetStack submit-result
    "nba-lal-gsw-2024-03-15"
    "lal-wins"
)
```

### 6. Settle Bet

Anyone can settle a matched bet after the oracle submits results:

```clarity
(contract-call? .BetStack settle-bet u0)
```

### 7. Cancel Unmatched Bet

Creators can cancel their bets if not yet matched:

```clarity
(contract-call? .BetStack cancel-bet u0)
```

### 8. Withdraw Funds

Withdraw STX from your balance:

```clarity
(contract-call? .BetStack withdraw u500000) ;; Withdraw 0.5 STX
```

## Contract Functions Documentation

### Public Functions

#### User Functions

**`deposit`**
- **Parameters**: `amount` (uint) - Amount in microSTX
- **Returns**: `(response bool uint)`
- **Description**: Deposits STX into user's betting balance

**`withdraw`**
- **Parameters**: `amount` (uint) - Amount in microSTX
- **Returns**: `(response bool uint)`
- **Description**: Withdraws STX from user's betting balance
- **Requirement**: Sufficient balance

**`create-bet`**
- **Parameters**:
  - `amount` (uint) - Bet amount in microSTX
  - `odds-numerator` (uint) - Odds numerator
  - `odds-denominator` (uint) - Odds denominator
  - `event-id` (string-ascii 64) - Unique event identifier
  - `creator-position` (string-ascii 32) - Bet position/outcome
- **Returns**: `(response uint uint)` - Bet ID on success
- **Description**: Creates a new bet with custom odds
- **Requirements**: Valid odds, sufficient balance

**`match-bet`**
- **Parameters**: `bet-id` (uint) - ID of bet to match
- **Returns**: `(response bool uint)`
- **Description**: Matches an open bet
- **Requirements**: Bet must be open, sufficient balance, cannot match own bet

**`cancel-bet`**
- **Parameters**: `bet-id` (uint) - ID of bet to cancel
- **Returns**: `(response bool uint)`
- **Description**: Cancels an unmatched bet and refunds creator
- **Requirements**: Must be bet creator, bet must be unmatched

**`settle-bet`**
- **Parameters**: `bet-id` (uint) - ID of bet to settle
- **Returns**: `(response bool uint)`
- **Description**: Settles a matched bet based on oracle result
- **Requirements**: Bet must be matched, oracle result must exist

#### Oracle Functions

**`submit-result`**
- **Parameters**:
  - `event-id` (string-ascii 64) - Event identifier
  - `result` (string-ascii 64) - Event outcome
- **Returns**: `(response bool uint)`
- **Description**: Submits event result for bet settlement
- **Authorization**: Oracle address only

#### Admin Functions

**`set-oracle`**
- **Parameters**: `new-oracle` (principal) - New oracle address
- **Returns**: `(response bool uint)`
- **Description**: Updates the oracle address
- **Authorization**: Contract owner only

**`set-platform-fee`**
- **Parameters**: `new-fee-percent` (uint) - New fee percentage
- **Returns**: `(response bool uint)`
- **Description**: Updates platform fee (max 10%)
- **Authorization**: Contract owner only

### Read-Only Functions

**`get-bet`**
- **Parameters**: `bet-id` (uint)
- **Returns**: `(optional bet-data)`
- **Description**: Retrieves bet details

**`get-balance`**
- **Parameters**: `user` (principal)
- **Returns**: `(response uint uint)`
- **Description**: Gets user's betting balance

**`get-event-result`**
- **Parameters**: `event-id` (string-ascii 64)
- **Returns**: `(optional string-ascii 64)`
- **Description**: Gets oracle result for an event

**`get-oracle`**
- **Returns**: `(response principal uint)`
- **Description**: Gets current oracle address

**`get-platform-fee`**
- **Returns**: `(response uint uint)`
- **Description**: Gets current platform fee percentage

**`get-next-bet-id`**
- **Returns**: `(response uint uint)`
- **Description**: Gets the next bet ID to be created

**`calculate-matcher-amount`**
- **Parameters**: `bet-id` (uint)
- **Returns**: `(response uint uint)`
- **Description**: Calculates required amount for matching a bet

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Note the deployed contract address for integration

### Mainnet Deployment

1. Review and audit the contract thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

4. Set up the oracle address:
```clarity
(contract-call? .BetStack set-oracle <oracle-principal>)
```

5. Verify deployment and test all functions

## Security Notes

### Security Features

- **Access Control**: Owner-only functions for oracle and fee management
- **Balance Validation**: All operations verify sufficient balance before execution
- **State Validation**: Comprehensive checks prevent invalid state transitions
- **Bet Matching Protection**: Users cannot match their own bets
- **Fee Limits**: Platform fee capped at 10% maximum

### Error Codes

- `u100` - Owner only operation
- `u101` - Resource not found
- `u102` - Resource already exists
- `u103` - Unauthorized access
- `u104` - Bet is closed
- `u105` - Bet already settled
- `u106` - Invalid amount
- `u107` - Invalid odds
- `u108` - Bet already matched
- `u109` - Cannot match own bet
- `u110` - Insufficient balance
- `u111` - Bet not in correct state for settlement

### Best Practices

1. **Oracle Security**: Use a trusted, reliable oracle source with proper authentication
2. **Event ID Format**: Maintain consistent event ID naming conventions (e.g., "sport-team1-team2-date")
3. **Testing**: Thoroughly test on testnet before mainnet deployment
4. **Odds Validation**: Ensure odds calculations are accurate before creating bets
5. **Balance Management**: Keep track of deposited funds and withdraw when needed
6. **Result Finality**: Only submit oracle results when event outcomes are final and verified

### Known Limitations

- No support for partial bet matching (all-or-nothing matching)
- Draw outcomes are defined but not implemented in current settlement logic
- No automatic bet expiration mechanism
- Oracle is centralized (single trusted address)
- No mechanism for disputing results

### Recommendations for Production Use

1. Implement multi-signature oracle or decentralized oracle network
2. Add time-based bet expiration
3. Implement partial matching capabilities
4. Add event verification and dispute resolution mechanism
5. Consider implementing bet history and statistics tracking
6. Add events/logging for better transaction tracking
7. Implement rate limiting or minimum bet amounts to prevent spam

## License

This project is provided as-is for educational and development purposes. Please ensure compliance with local gambling and betting regulations before deployment.

## Contributing

Contributions are welcome. Please submit pull requests or open issues for bugs and feature requests.

## Support

For questions and support, please open an issue in the repository.

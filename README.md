# ModuleGlide Smart Contract

## Description

ModuleGlide is a next-generation liquid staking protocol built on Stacks/Clarity that revolutionizes traditional staking through dynamic validator rotation and cross-chain yield optimization. The protocol implements an AI-driven validator selection system that continuously optimizes staking distribution across multiple proof-of-stake networks based on real-time performance metrics and risk assessment.

The contract features a modular architecture with elastic staking modules that automatically rebalance validator selections to maximize yield while maintaining decentralization. Users receive liquid staking tokens (LSTs) representing their staked positions across different chains (Ethereum, Cosmos, Solana, Avalanche), alongside a dual-token system where MGD governance tokens reward staking duration and validator performance. The protocol includes automated compound staking, MEV reward distribution, cross-chain arbitrage capabilities, and emergency withdrawal mechanisms with minimal slashing penalties.

ModuleGlide addresses critical issues of capital inefficiency in traditional staking and validator centralization risks while simplifying multi-chain staking management. The liquid staking tokens can be used as collateral in DeFi protocols or traded on AMMs, providing enhanced capital efficiency for both retail and institutional users.

## Features

- **Liquid Staking Tokens (LST)**: Multi-chain LST issuance (mgETH, mgATOM, mgSOL, mgAVAX) representing staked positions across different blockchain networks
- **Dual-Token System**: MGD governance tokens rewarding staking duration and validator performance participation
- **Dynamic Validator Registration**: Validators stake STX tokens and set commission rates, with performance tracking and reputation scoring
- **Multi-Chain Support**: Chain-specific configurations with APY tracking, staking balances, and validator management
- **Automated Compound Staking**: One-click reward compounding with performance bonuses based on validator scores
- **Cross-Chain Arbitrage**: Execute yield optimization by moving LSTs between chains based on profitability analysis
- **MEV Rewards Distribution**: Track and distribute Maximum Extractable Value rewards to delegators
- **Performance-Based Rewards**: Validator performance scores and uptime percentages affect reward calculations
- **Emergency Withdrawal Mechanism**: Protocol-level emergency mode for protecting user funds during critical situations
- **Fee Management**: Configurable performance fees (5%), bridge fees (0.3%), and withdrawal fees (0.5%)
- **Position Tracking**: Individual stake position management with historical tracking and rewards calculation
- **Validator Reputation System**: Performance scoring based on uptime, reward generation, and delegation management
- **Protocol Treasury**: Centralized fee collection and withdrawal system for protocol sustainability

## Contract Functions

### Read-Only Functions

**`(get-lst-balance (user principal) (chain (string-ascii 20)))`**
- Returns the liquid staking token balance for a user on a specific chain
- Parameters: user principal address, chain identifier (e.g., "ethereum", "cosmos")
- Returns: uint representing LST balance

**`(get-mgd-balance (user principal))`**
- Returns the MGD governance token balance for a user
- Parameters: user principal address
- Returns: uint representing MGD token balance

**`(get-validator (validator-id uint))`**
- Retrieves complete validator information including performance metrics
- Parameters: validator-id (unique identifier)
- Returns: Optional validator record with operator, chain, stakes, performance scores, and activity status

**`(get-validator-by-operator (operator principal))`**
- Looks up validator information by operator principal address
- Parameters: operator principal
- Returns: Optional validator record

**`(get-stake-position (position-id uint))`**
- Retrieves detailed information about a specific stake position
- Parameters: position-id (unique identifier)
- Returns: Optional stake position record with staker, amount, rewards, and validator assignment

**`(get-user-position (user principal) (index uint))`**
- Gets a user's stake position by index number
- Parameters: user principal, index (0-based position number)
- Returns: Optional stake position record

**`(get-user-position-count (user principal))`**
- Returns the total number of stake positions for a user
- Parameters: user principal
- Returns: uint count of positions

**`(get-arbitrage-route (from-chain to-chain))`**
- Retrieves arbitrage route information between two chains
- Parameters: from-chain string, to-chain string
- Returns: Optional route record with yield difference, bridge costs, and active status

**`(get-chain-config (chain (string-ascii 20)))`**
- Gets configuration details for a specific blockchain
- Parameters: chain identifier
- Returns: Optional chain config with total staked, validator count, and average APY

**`(get-emergency-withdrawal (user principal))`**
- Checks emergency withdrawal status for a user
- Parameters: user principal
- Returns: Optional emergency withdrawal record with amount and completion status

**`(calculate-estimated-rewards (position-id uint))`**
- Calculates estimated rewards for a stake position based on elapsed blocks
- Parameters: position-id
- Returns: Response with estimated reward amount

**`(get-protocol-stats)`**
- Returns comprehensive protocol statistics
- Returns: Tuple with total-staked, total-mgd-supply, validator-count, emergency-mode, accumulated-fees

### Public Functions

**`(initialize-chain (chain (string-ascii 20)) (avg-apy uint))`**
- Initializes a new blockchain configuration for staking
- Parameters: chain identifier, average APY in basis points
- Returns: Response with success/failure
- Only callable by contract owner

**`(register-validator (chain commission-rate))`**
- Registers caller as a validator by staking minimum required STX
- Parameters: chain identifier, commission rate in basis points (max 1000 = 10%)
- Returns: Response with new validator-id
- Requires min-validator-stake (10,000,000 microSTX) transfer to contract

**`(stake (chain amount validator-id))`**
- Stakes STX tokens and receives LST tokens plus MGD governance tokens
- Parameters: chain identifier, amount in microSTX, validator-id to delegate to
- Returns: Response with new position-id
- Mints LST at 1:1 ratio and MGD at 1% bonus rate
- Requires minimum stake of 1,000,000 microSTX

**`(compound-rewards (position-id uint))`**
- Compounds accumulated staking rewards back into the position
- Parameters: position-id
- Returns: Response with net rewards compounded
- Applies performance bonuses based on validator score and collects 5% performance fee

**`(unstake (position-id amount))`**
- Unstakes tokens, burns LST, and returns STX to user
- Parameters: position-id, amount in microSTX to unstake
- Returns: Response with net amount returned (after 0.5% withdrawal fee)
- Updates validator delegation and protocol statistics

**`(update-validator-performance (validator-id new-score uptime))`**
- Updates validator performance metrics (admin function)
- Parameters: validator-id, new performance score (0-100), uptime percentage (0-100)
- Returns: Response with success/failure
- Only callable by contract owner

**`(distribute-mev-rewards (validator-id mev-amount))`**
- Distributes MEV (Maximum Extractable Value) rewards to validator
- Parameters: validator-id, mev amount in microSTX
- Returns: Response with success/failure
- Only callable by contract owner

**`(create-arbitrage-route (from-chain to-chain yield-diff bridge-cost))`**
- Creates a cross-chain arbitrage route configuration
- Parameters: from-chain, to-chain, yield difference, bridge cost
- Returns: Response with success/failure
- Only callable by contract owner

**`(execute-arbitrage (from-chain to-chain amount))`**
- Executes cross-chain arbitrage by burning LST on source chain and minting on destination
- Parameters: from-chain, to-chain, amount to arbitrage
- Returns: Response with net amount after bridge fees (0.3%)
- Requires profitable route (yield difference > bridge cost)

**`(emergency-withdraw (amount uint))`**
- Initiates emergency withdrawal during protocol emergency mode
- Parameters: amount of MGD tokens
- Returns: Response with success/failure
- Only available when emergency mode is active

**`(toggle-emergency-mode)`**
- Activates or deactivates protocol emergency mode
- Returns: Response with new emergency mode status
- Only callable by contract owner

**`(deactivate-validator (validator-id uint))`**
- Deactivates a validator preventing new delegations
- Parameters: validator-id
- Returns: Response with success/failure
- Only callable by contract owner

**`(withdraw-fees (amount uint))`**
- Withdraws accumulated protocol fees to treasury
- Parameters: amount in microSTX to withdraw
- Returns: Response with amount withdrawn
- Only callable by contract owner

## Usage Examples

### Example 1: Initialize Chain Configuration
```clarity
(contract-call? .module-glide initialize-chain "ethereum" u800)
```
Initializes Ethereum chain with 8% average APY (800 basis points).

### Example 2: Register as Validator
```clarity
(contract-call? .module-glide register-validator "ethereum" u500)
```
Registers caller as Ethereum validator with 5% commission rate, staking 10,000,000 microSTX.

### Example 3: Stake Tokens and Receive LST
```clarity
(contract-call? .module-glide stake "ethereum" u5000000 u1)
```
Stakes 5 STX to validator #1 on Ethereum, receives 5 mgETH LST tokens and 0.05 MGD governance tokens.

### Example 4: Compound Staking Rewards
```clarity
(contract-call? .module-glide compound-rewards u1)
```
Compounds accumulated rewards for stake position #1, applying performance bonuses and collecting fees.

### Example 5: Unstake Tokens
```clarity
(contract-call? .module-glide unstake u1 u2000000)
```
Unstakes 2 STX from position #1, burns 2 mgETH LST, returns 1.99 STX after 0.5% withdrawal fee.

### Example 6: Update Validator Performance
```clarity
(contract-call? .module-glide update-validator-performance u1 u95 u98)
```
Updates validator #1 with 95% performance score and 98% uptime (owner only).

### Example 7: Distribute MEV Rewards
```clarity
(contract-call? .module-glide distribute-mev-rewards u1 u1000000)
```
Distributes 1 STX of MEV rewards to validator #1's delegators (owner only).

### Example 8: Create Arbitrage Route
```clarity
(contract-call? .module-glide create-arbitrage-route
  "ethereum"
  "cosmos"
  u200
  u50)
```
Creates arbitrage route from Ethereum to Cosmos with 2% yield difference and 0.5% bridge cost.

### Example 9: Execute Cross-Chain Arbitrage
```clarity
(contract-call? .module-glide execute-arbitrage "ethereum" "cosmos" u3000000)
```
Arbitrages 3 mgETH to mgATOM, burning source LST and minting destination LST after 0.3% bridge fee.

### Example 10: Check Protocol Statistics
```clarity
(contract-call? .module-glide get-protocol-stats)
```
Returns total staked amount, MGD supply, validator count, emergency status, and accumulated fees.

### Example 11: Calculate Estimated Rewards
```clarity
(contract-call? .module-glide calculate-estimated-rewards u1)
```
Calculates estimated pending rewards for stake position #1 based on blocks elapsed.

### Example 12: Check LST Balance
```clarity
(contract-call? .module-glide get-lst-balance tx-sender "ethereum")
```
Returns caller's mgETH liquid staking token balance.

## Testing

### Prerequisites
- Clarinet CLI installed (version 2.0+)
- Node.js and npm (for TypeScript tests)

### Running Clarinet Check
```bash
cd module-glide
clarinet check
```
Validates contract syntax, performs static analysis, and checks for common issues.

### Running Unit Tests
```bash
npm install
npm test
```
Executes comprehensive test suites in the `./tests` folder using Clarinet's TypeScript SDK.

### Test Coverage Areas
- Chain initialization and configuration management
- Validator registration with stake requirements
- Multi-position staking and LST minting
- MGD governance token issuance and tracking
- Reward compounding with performance bonuses
- Unstaking mechanics and fee collection
- Validator performance updates and scoring
- MEV reward distribution workflows
- Cross-chain arbitrage execution
- Emergency withdrawal mechanisms
- Authorization and access control for all admin functions
- Edge cases: insufficient balances, inactive validators, invalid chains
- Fee calculation accuracy across all operations
- Position tracking and user balance management

### Manual Testing with Clarinet Console
```bash
clarinet console
```
Opens interactive REPL for manual contract interaction, state inspection, and debugging.

### Example Test Scenario
```clarity
;; Initialize chains
(contract-call? .module-glide initialize-chain "ethereum" u800)
(contract-call? .module-glide initialize-chain "cosmos" u1200)

;; Register validators
(contract-call? .module-glide register-validator "ethereum" u300)

;; Stake and verify LST minting
(contract-call? .module-glide stake "ethereum" u5000000 u1)
(contract-call? .module-glide get-lst-balance tx-sender "ethereum")

;; Compound rewards after blocks pass
(contract-call? .module-glide compound-rewards u1)

;; Check protocol statistics
(contract-call? .module-glide get-protocol-stats)
```

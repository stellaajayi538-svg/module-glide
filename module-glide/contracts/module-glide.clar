;; ModuleGlide - Liquid Staking Protocol with Dynamic Validator Rotation
;; A next-generation staking protocol with cross-chain yield optimization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-insufficient-balance (err u105))
(define-constant err-validator-inactive (err u106))
(define-constant err-invalid-chain (err u107))
(define-constant err-slashing-cooldown (err u108))
(define-constant err-insufficient-stake (err u109))
(define-constant err-emergency-active (err u110))

;; Minimum stake amounts
(define-constant min-stake-amount u1000000)
(define-constant min-validator-stake u10000000)

;; Fee constants (in basis points, 100 = 1%)
(define-constant performance-fee u500)  ;; 5%
(define-constant bridge-fee u30)  ;; 0.3%
(define-constant withdrawal-fee u50)  ;; 0.5%

;; Data Variables
(define-data-var total-staked uint u0)
(define-data-var total-mgd-supply uint u0)
(define-data-var validator-counter uint u0)
(define-data-var stake-position-counter uint u0)
(define-data-var emergency-mode bool false)
(define-data-var protocol-treasury principal contract-owner)
(define-data-var accumulated-fees uint u0)

;; Liquid Staking Token (LST) balances per chain
(define-map lst-balances
  {user: principal, chain: (string-ascii 20)}
  uint
)

;; MGD Governance Token balances
(define-map mgd-balances
  principal
  uint
)

;; Validator registry with performance metrics
(define-map validators
  uint
  {
    operator: principal,
    chain: (string-ascii 20),
    stake-amount: uint,
    delegated-amount: uint,
    performance-score: uint,
    uptime-percentage: uint,
    total-rewards: uint,
    active: bool,
    commission-rate: uint,
    last-reward-block: uint
  }
)

;; Validator lookup by operator
(define-map validator-by-operator
  principal
  uint
)

;; Stake positions for users
(define-map stake-positions
  uint
  {
    staker: principal,
    chain: (string-ascii 20),
    amount: uint,
    lst-minted: uint,
    validator-id: uint,
    stake-block: uint,
    last-compound-block: uint,
    accumulated-rewards: uint
  }
)

;; User stake position IDs
(define-map user-stake-positions
  {user: principal, index: uint}
  uint
)

(define-map user-position-count
  principal
  uint
)

;; Cross-chain arbitrage opportunities
(define-map arbitrage-routes
  {from-chain: (string-ascii 20), to-chain: (string-ascii 20)}
  {
    yield-difference: uint,
    bridge-cost: uint,
    active: bool,
    last-update: uint
  }
)

;; MEV rewards distribution
(define-map mev-rewards
  {validator-id: uint, block-height: uint}
  {
    total-mev: uint,
    distributed: bool,
    beneficiaries: uint
  }
)

;; Emergency withdrawal tracking
(define-map emergency-withdrawals
  principal
  {
    amount: uint,
    initiated-block: uint,
    completed: bool
  }
)

;; Chain configurations
(define-map chain-configs
  (string-ascii 20)
  {
    active: bool,
    total-staked: uint,
    validator-count: uint,
    avg-apy: uint,
    last-rebalance: uint
  }
)

;; Read-only functions

;; Get LST balance for user on specific chain
(define-read-only (get-lst-balance (user principal) (chain (string-ascii 20)))
  (default-to u0 (map-get? lst-balances {user: user, chain: chain}))
)

;; Get MGD governance token balance
(define-read-only (get-mgd-balance (user principal))
  (default-to u0 (map-get? mgd-balances user))
)

;; Get validator information
(define-read-only (get-validator (validator-id uint))
  (map-get? validators validator-id)
)

;; Get validator by operator
(define-read-only (get-validator-by-operator (operator principal))
  (match (map-get? validator-by-operator operator)
    validator-id (get-validator validator-id)
    none
  )
)

;; Get stake position
(define-read-only (get-stake-position (position-id uint))
  (map-get? stake-positions position-id)
)

;; Get user's stake position by index
(define-read-only (get-user-position (user principal) (index uint))
  (match (map-get? user-stake-positions {user: user, index: index})
    position-id (get-stake-position position-id)
    none
  )
)

;; Get user position count
(define-read-only (get-user-position-count (user principal))
  (default-to u0 (map-get? user-position-count user))
)

;; Get arbitrage route
(define-read-only (get-arbitrage-route (from-chain (string-ascii 20)) (to-chain (string-ascii 20)))
  (map-get? arbitrage-routes {from-chain: from-chain, to-chain: to-chain})
)

;; Get chain configuration
(define-read-only (get-chain-config (chain (string-ascii 20)))
  (map-get? chain-configs chain)
)

;; Get emergency withdrawal status
(define-read-only (get-emergency-withdrawal (user principal))
  (map-get? emergency-withdrawals user)
)

;; Calculate estimated rewards for a stake position
(define-read-only (calculate-estimated-rewards (position-id uint))
  (match (get-stake-position position-id)
    position
    (let
      (
        (blocks-elapsed (- block-height (get last-compound-block position)))
        (base-rewards (/ (* (get amount position) blocks-elapsed) u100000))
      )
      (ok (+ (get accumulated-rewards position) base-rewards))
    )
    err-not-found
  )
)

;; Get total protocol statistics
(define-read-only (get-protocol-stats)
  {
    total-staked: (var-get total-staked),
    total-mgd-supply: (var-get total-mgd-supply),
    validator-count: (var-get validator-counter),
    emergency-mode: (var-get emergency-mode),
    accumulated-fees: (var-get accumulated-fees)
  }
)

;; Public functions

;; Initialize chain configuration
(define-public (initialize-chain (chain (string-ascii 20)) (avg-apy uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set chain-configs chain {
      active: true,
      total-staked: u0,
      validator-count: u0,
      avg-apy: avg-apy,
      last-rebalance: block-height
    }))
  )
)

;; Register as a validator
(define-public (register-validator
  (chain (string-ascii 20))
  (commission-rate uint))
  (let
    (
      (validator-id (+ (var-get validator-counter) u1))
    )
    (asserts! (is-none (map-get? validator-by-operator tx-sender)) err-already-exists)
    (asserts! (is-some (get-chain-config chain)) err-invalid-chain)
    (asserts! (<= commission-rate u1000) err-invalid-amount)

    (try! (stx-transfer? min-validator-stake tx-sender (as-contract tx-sender)))

    (map-set validators validator-id {
      operator: tx-sender,
      chain: chain,
      stake-amount: min-validator-stake,
      delegated-amount: u0,
      performance-score: u100,
      uptime-percentage: u100,
      total-rewards: u0,
      active: true,
      commission-rate: commission-rate,
      last-reward-block: block-height
    })

    (map-set validator-by-operator tx-sender validator-id)
    (var-set validator-counter validator-id)

    (ok validator-id)
  )
)

;; Stake tokens and receive LST
(define-public (stake (chain (string-ascii 20)) (amount uint) (validator-id uint))
  (let
    (
      (position-id (+ (var-get stake-position-counter) u1))
      (validator (unwrap! (get-validator validator-id) err-not-found))
      (chain-config (unwrap! (get-chain-config chain) err-invalid-chain))
      (user-pos-count (get-user-position-count tx-sender))
      (lst-amount amount)  ;; 1:1 ratio for simplicity
      (mgd-reward (/ amount u100))  ;; 1% MGD bonus
    )
    (asserts! (>= amount min-stake-amount) err-insufficient-stake)
    (asserts! (get active validator) err-validator-inactive)
    (asserts! (is-eq (get chain validator) chain) err-invalid-chain)
    (asserts! (not (var-get emergency-mode)) err-emergency-active)

    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Create stake position
    (map-set stake-positions position-id {
      staker: tx-sender,
      chain: chain,
      amount: amount,
      lst-minted: lst-amount,
      validator-id: validator-id,
      stake-block: block-height,
      last-compound-block: block-height,
      accumulated-rewards: u0
    })

    ;; Update user position tracking
    (map-set user-stake-positions {user: tx-sender, index: user-pos-count} position-id)
    (map-set user-position-count tx-sender (+ user-pos-count u1))

    ;; Mint LST tokens
    (map-set lst-balances
      {user: tx-sender, chain: chain}
      (+ (get-lst-balance tx-sender chain) lst-amount)
    )

    ;; Mint MGD governance tokens
    (map-set mgd-balances tx-sender (+ (get-mgd-balance tx-sender) mgd-reward))
    (var-set total-mgd-supply (+ (var-get total-mgd-supply) mgd-reward))

    ;; Update validator delegation
    (map-set validators validator-id
      (merge validator {delegated-amount: (+ (get delegated-amount validator) amount)})
    )

    ;; Update protocol stats
    (var-set total-staked (+ (var-get total-staked) amount))
    (var-set stake-position-counter position-id)

    (ok position-id)
  )
)

;; Compound staking rewards
(define-public (compound-rewards (position-id uint))
  (let
    (
      (position (unwrap! (get-stake-position position-id) err-not-found))
      (validator (unwrap! (get-validator (get validator-id position)) err-not-found))
      (blocks-elapsed (- block-height (get last-compound-block position)))
      (rewards (/ (* (get amount position) blocks-elapsed) u100000))
      (performance-bonus (/ (* rewards (get performance-score validator)) u10000))
      (total-rewards (+ rewards performance-bonus))
      (fee-amount (/ (* total-rewards performance-fee) u10000))
      (net-rewards (- total-rewards fee-amount))
    )
    (asserts! (is-eq (get staker position) tx-sender) err-unauthorized)
    (asserts! (> blocks-elapsed u0) err-invalid-amount)

    ;; Update position with compounded rewards
    (map-set stake-positions position-id
      (merge position {
        amount: (+ (get amount position) net-rewards),
        accumulated-rewards: u0,
        last-compound-block: block-height
      })
    )

    ;; Collect fees
    (var-set accumulated-fees (+ (var-get accumulated-fees) fee-amount))

    (ok net-rewards)
  )
)

;; Unstake and burn LST
(define-public (unstake (position-id uint) (amount uint))
  (let
    (
      (position (unwrap! (get-stake-position position-id) err-not-found))
      (validator (unwrap! (get-validator (get validator-id position)) err-not-found))
      (chain (get chain position))
      (fee-amount (/ (* amount withdrawal-fee) u10000))
      (net-amount (- amount fee-amount))
      (lst-to-burn amount)
    )
    (asserts! (is-eq (get staker position) tx-sender) err-unauthorized)
    (asserts! (<= amount (get amount position)) err-insufficient-balance)
    (asserts! (>= (get-lst-balance tx-sender chain) lst-to-burn) err-insufficient-balance)

    ;; Burn LST tokens
    (map-set lst-balances
      {user: tx-sender, chain: chain}
      (- (get-lst-balance tx-sender chain) lst-to-burn)
    )

    ;; Update stake position
    (map-set stake-positions position-id
      (merge position {
        amount: (- (get amount position) amount),
        lst-minted: (- (get lst-minted position) lst-to-burn)
      })
    )

    ;; Update validator delegation
    (map-set validators (get validator-id position)
      (merge validator {delegated-amount: (- (get delegated-amount validator) amount)})
    )

    ;; Transfer STX back to user
    (try! (as-contract (stx-transfer? net-amount tx-sender (get staker position))))

    ;; Update protocol stats
    (var-set total-staked (- (var-get total-staked) amount))
    (var-set accumulated-fees (+ (var-get accumulated-fees) fee-amount))

    (ok net-amount)
  )
)

;; Update validator performance score
(define-public (update-validator-performance
  (validator-id uint)
  (new-score uint)
  (uptime uint))
  (let
    (
      (validator (unwrap! (get-validator validator-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-score u100) err-invalid-amount)
    (asserts! (<= uptime u100) err-invalid-amount)

    (ok (map-set validators validator-id
      (merge validator {
        performance-score: new-score,
        uptime-percentage: uptime
      })
    ))
  )
)

;; Distribute MEV rewards
(define-public (distribute-mev-rewards (validator-id uint) (mev-amount uint))
  (let
    (
      (validator (unwrap! (get-validator validator-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active validator) err-validator-inactive)

    (map-set mev-rewards {validator-id: validator-id, block-height: block-height} {
      total-mev: mev-amount,
      distributed: true,
      beneficiaries: (get delegated-amount validator)
    })

    (map-set validators validator-id
      (merge validator {total-rewards: (+ (get total-rewards validator) mev-amount)})
    )

    (ok true)
  )
)

;; Create arbitrage route
(define-public (create-arbitrage-route
  (from-chain (string-ascii 20))
  (to-chain (string-ascii 20))
  (yield-diff uint)
  (bridge-cost uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (get-chain-config from-chain)) err-invalid-chain)
    (asserts! (is-some (get-chain-config to-chain)) err-invalid-chain)

    (ok (map-set arbitrage-routes
      {from-chain: from-chain, to-chain: to-chain}
      {
        yield-difference: yield-diff,
        bridge-cost: bridge-cost,
        active: true,
        last-update: block-height
      }
    ))
  )
)

;; Execute cross-chain arbitrage
(define-public (execute-arbitrage
  (from-chain (string-ascii 20))
  (to-chain (string-ascii 20))
  (amount uint))
  (let
    (
      (route (unwrap! (get-arbitrage-route from-chain to-chain) err-not-found))
      (bridge-fee-amount (/ (* amount bridge-fee) u10000))
      (net-amount (- amount bridge-fee-amount))
    )
    (asserts! (get active route) err-unauthorized)
    (asserts! (>= (get-lst-balance tx-sender from-chain) amount) err-insufficient-balance)
    (asserts! (> (get yield-difference route) (get bridge-cost route)) err-invalid-amount)

    ;; Burn LST from source chain
    (map-set lst-balances
      {user: tx-sender, chain: from-chain}
      (- (get-lst-balance tx-sender from-chain) amount)
    )

    ;; Mint LST on destination chain
    (map-set lst-balances
      {user: tx-sender, chain: to-chain}
      (+ (get-lst-balance tx-sender to-chain) net-amount)
    )

    (var-set accumulated-fees (+ (var-get accumulated-fees) bridge-fee-amount))

    (ok net-amount)
  )
)

;; Emergency withdrawal
(define-public (emergency-withdraw (amount uint))
  (let
    (
      (user-balance (get-mgd-balance tx-sender))
    )
    (asserts! (var-get emergency-mode) err-unauthorized)
    (asserts! (>= user-balance amount) err-insufficient-balance)

    (map-set emergency-withdrawals tx-sender {
      amount: amount,
      initiated-block: block-height,
      completed: false
    })

    (ok true)
  )
)

;; Toggle emergency mode
(define-public (toggle-emergency-mode)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set emergency-mode (not (var-get emergency-mode)))
    (ok (var-get emergency-mode))
  )
)

;; Deactivate validator
(define-public (deactivate-validator (validator-id uint))
  (let
    (
      (validator (unwrap! (get-validator validator-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    (ok (map-set validators validator-id
      (merge validator {active: false})
    ))
  )
)

;; Withdraw protocol fees (owner only)
(define-public (withdraw-fees (amount uint))
  (let
    (
      (fees (var-get accumulated-fees))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount fees) err-insufficient-balance)

    (try! (as-contract (stx-transfer? amount tx-sender (var-get protocol-treasury))))
    (var-set accumulated-fees (- fees amount))

    (ok amount)
  )
)

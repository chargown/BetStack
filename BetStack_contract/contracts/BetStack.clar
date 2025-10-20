;; title: BetStack
;; version: 1.0.0
;; summary: A decentralized sports betting protocol with oracle-fed results and peer-to-peer matching
;; description: This contract enables users to create bets, match with peers, and settle outcomes via oracle feeds

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-bet-closed (err u104))
(define-constant err-bet-settled (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-invalid-odds (err u107))
(define-constant err-already-matched (err u108))
(define-constant err-cannot-match-own-bet (err u109))
(define-constant err-insufficient-balance (err u110))
(define-constant err-bet-not-settled (err u111))

;; data vars
(define-data-var bet-nonce uint u0)
(define-data-var oracle-address principal contract-owner)
(define-data-var platform-fee-percent uint u2) ;; 2% platform fee

;; bet status: 0=open, 1=matched, 2=settled
;; bet outcome: 0=pending, 1=creator-wins, 2=matcher-wins, 3=draw

;; data maps
(define-map bets
    uint
    {
        creator: principal,
        matcher: (optional principal),
        amount: uint,
        odds-numerator: uint,
        odds-denominator: uint,
        event-id: (string-ascii 64),
        creator-position: (string-ascii 32), ;; e.g., "team-a-wins", "over-150"
        status: uint,
        outcome: uint,
        created-at: uint,
        settled-at: (optional uint)
    }
)

(define-map user-balances principal uint)
(define-map event-results (string-ascii 64) (string-ascii 64))

;; private functions

(define-private (get-user-balance (user principal))
    (default-to u0 (map-get? user-balances user))
)

(define-private (set-user-balance (user principal) (amount uint))
    (map-set user-balances user amount)
)

(define-private (calculate-payout (amount uint) (odds-num uint) (odds-denom uint))
    (/ (* amount odds-num) odds-denom)
)

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percent)) u100)
)

;; public functions

;; Deposit STX to betting balance
(define-public (deposit (amount uint))
    (let
        (
            (current-balance (get-user-balance tx-sender))
        )
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (set-user-balance tx-sender (+ current-balance amount))
        (ok true)
    )
)

;; Withdraw STX from betting balance
(define-public (withdraw (amount uint))
    (let
        (
            (current-balance (get-user-balance tx-sender))
        )
        (asserts! (>= current-balance amount) err-insufficient-balance)
        (set-user-balance tx-sender (- current-balance amount))
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (ok true)
    )
)

;; Create a new bet
(define-public (create-bet
    (amount uint)
    (odds-numerator uint)
    (odds-denominator uint)
    (event-id (string-ascii 64))
    (creator-position (string-ascii 32)))
    (let
        (
            (bet-id (var-get bet-nonce))
            (user-balance (get-user-balance tx-sender))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (and (> odds-numerator u0) (> odds-denominator u0)) err-invalid-odds)
        (asserts! (>= user-balance amount) err-insufficient-balance)

        ;; Deduct bet amount from user balance
        (set-user-balance tx-sender (- user-balance amount))

        ;; Create the bet
        (map-set bets bet-id {
            creator: tx-sender,
            matcher: none,
            amount: amount,
            odds-numerator: odds-numerator,
            odds-denominator: odds-denominator,
            event-id: event-id,
            creator-position: creator-position,
            status: u0,
            outcome: u0,
            created-at: block-height,
            settled-at: none
        })

        (var-set bet-nonce (+ bet-id u1))
        (ok bet-id)
    )
)

;; Match an existing bet
(define-public (match-bet (bet-id uint))
    (let
        (
            (bet (unwrap! (map-get? bets bet-id) err-not-found))
            (matcher-amount (calculate-payout
                (get amount bet)
                (get odds-numerator bet)
                (get odds-denominator bet)))
            (user-balance (get-user-balance tx-sender))
        )
        (asserts! (is-eq (get status bet) u0) err-bet-closed)
        (asserts! (not (is-eq tx-sender (get creator bet))) err-cannot-match-own-bet)
        (asserts! (>= user-balance matcher-amount) err-insufficient-balance)

        ;; Deduct matcher amount from user balance
        (set-user-balance tx-sender (- user-balance matcher-amount))

        ;; Update bet with matcher
        (map-set bets bet-id (merge bet {
            matcher: (some tx-sender),
            status: u1
        }))

        (ok true)
    )
)

;; Cancel an unmatched bet
(define-public (cancel-bet (bet-id uint))
    (let
        (
            (bet (unwrap! (map-get? bets bet-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get creator bet)) err-unauthorized)
        (asserts! (is-eq (get status bet) u0) err-already-matched)

        ;; Refund the creator
        (set-user-balance
            (get creator bet)
            (+ (get-user-balance (get creator bet)) (get amount bet)))

        ;; Mark bet as settled (cancelled)
        (map-set bets bet-id (merge bet {
            status: u2,
            settled-at: (some block-height)
        }))

        (ok true)
    )
)

;; Oracle function to submit event results
(define-public (submit-result (event-id (string-ascii 64)) (result (string-ascii 64)))
    (begin
        (asserts! (is-eq tx-sender (var-get oracle-address)) err-unauthorized)
        (map-set event-results event-id result)
        (ok true)
    )
)

;; Settle a matched bet based on oracle results
(define-public (settle-bet (bet-id uint))
    (let
        (
            (bet (unwrap! (map-get? bets bet-id) err-not-found))
            (event-result (unwrap! (map-get? event-results (get event-id bet)) err-not-found))
            (matcher (unwrap! (get matcher bet) err-bet-closed))
            (total-pool (+ (get amount bet)
                          (calculate-payout (get amount bet) (get odds-numerator bet) (get odds-denominator bet))))
            (platform-fee (calculate-platform-fee total-pool))
            (payout (- total-pool platform-fee))
        )
        (asserts! (is-eq (get status bet) u1) err-bet-not-settled)
        (asserts! (is-eq (get outcome bet) u0) err-bet-settled)

        (let
            (
                (winner (if (is-eq event-result (get creator-position bet))
                    (get creator bet)
                    matcher))
                (outcome-value (if (is-eq event-result (get creator-position bet)) u1 u2))
            )
            ;; Pay winner
            (set-user-balance winner (+ (get-user-balance winner) payout))

            ;; Pay platform fee to contract owner
            (set-user-balance contract-owner (+ (get-user-balance contract-owner) platform-fee))

            ;; Update bet outcome
            (map-set bets bet-id (merge bet {
                status: u2,
                outcome: outcome-value,
                settled-at: (some block-height)
            }))

            (ok true)
        )
    )
)

;; Admin function to update oracle address
(define-public (set-oracle (new-oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set oracle-address new-oracle)
        (ok true)
    )
)

;; Admin function to update platform fee
(define-public (set-platform-fee (new-fee-percent uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee-percent u10) err-invalid-amount) ;; Max 10% fee
        (var-set platform-fee-percent new-fee-percent)
        (ok true)
    )
)

;; read only functions

(define-read-only (get-bet (bet-id uint))
    (map-get? bets bet-id)
)

(define-read-only (get-balance (user principal))
    (ok (get-user-balance user))
)

(define-read-only (get-event-result (event-id (string-ascii 64)))
    (map-get? event-results event-id)
)

(define-read-only (get-oracle)
    (ok (var-get oracle-address))
)

(define-read-only (get-platform-fee)
    (ok (var-get platform-fee-percent))
)

(define-read-only (get-next-bet-id)
    (ok (var-get bet-nonce))
)

(define-read-only (calculate-matcher-amount (bet-id uint))
    (let
        (
            (bet (unwrap! (map-get? bets bet-id) err-not-found))
        )
        (ok (calculate-payout
            (get amount bet)
            (get odds-numerator bet)
            (get odds-denominator bet)))
    )
)

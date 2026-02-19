;; StellarDEX - Decentralized Exchange Protocol
;; Constant-product AMM on Stacks with Bitcoin finality

;; Constants
(define-constant dex-admin tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-market-exists (err u306))
(define-constant err-market-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant fee-divisor u1000)
(define-constant trading-fee u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var market-sequence uint u0)

;; Storage Maps
(define-map stellar-markets
  { market-id: uint }
  {
    unit-x: principal,
    unit-y: principal,
    liquidity-x: uint,
    liquidity-y: uint,
    stellar-supply: uint
  }
)

(define-map stellar-balances
  { market-id: uint, provider: principal }
  { stellar-amount: uint }
)

(define-map market-index
  { controller: principal, unit-x: principal, unit-y: principal }
  { market-id: uint }
)

;; Read-only Functions

(define-read-only (get-market (market-id uint))
  (map-get? stellar-markets { market-id: market-id })
)

(define-read-only (get-stellar-balance (market-id uint) (provider principal))
  (default-to
    { stellar-amount: u0 }
    (map-get? stellar-balances { market-id: market-id, provider: provider })
  )
)

(define-read-only (find-market (unit-x principal) (unit-y principal))
  (map-get? market-index { controller: dex-admin, unit-x: unit-x, unit-y: unit-y })
)

(define-read-only (compute-output (amount-in uint) (liquidity-in uint) (liquidity-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- fee-divisor trading-fee)) u0))
      (numerator (* amount-in-with-fee liquidity-out))
      (denominator (+ (* liquidity-in fee-divisor) amount-in-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (preview-trade (market-id uint) (unit-in principal) (amount-in uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (unit-x (get unit-x market))
      (unit-y (get unit-y market))
      (liquidity-x (get liquidity-x market))
      (liquidity-y (get liquidity-y market))
    )
    (if (is-eq unit-in unit-x)
      (compute-output amount-in liquidity-x liquidity-y)
      (if (is-eq unit-in unit-y)
        (compute-output amount-in liquidity-y liquidity-x)
        err-market-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-of (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (establish-market (unit-x principal) (unit-y principal) (seed-x uint) (seed-y uint))
  (let
    (
      (market-id (var-get market-sequence))
      (initial-stellar (sqrti (* seed-x seed-y)))
    )
    (asserts! (> seed-x u0) err-zero-amount)
    (asserts! (> seed-y u0) err-zero-amount)
    (asserts! (is-none (find-market unit-x unit-y)) err-market-exists)

    ;; Store market state
    (map-set stellar-markets
      { market-id: market-id }
      {
        unit-x: unit-x,
        unit-y: unit-y,
        liquidity-x: seed-x,
        liquidity-y: seed-y,
        stellar-supply: initial-stellar
      }
    )

    ;; Register market
    (map-set market-index
      { controller: dex-admin, unit-x: unit-x, unit-y: unit-y }
      { market-id: market-id }
    )

    ;; Credit initial stellar tokens
    (map-set stellar-balances
      { market-id: market-id, provider: tx-sender }
      { stellar-amount: initial-stellar }
    )

    ;; Advance sequence
    (var-set market-sequence (+ market-id u1))

    (ok market-id)
  )
)

(define-public (provide-liquidity (market-id uint) (amount-x uint) (amount-y uint) (min-stellar uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (liquidity-x (get liquidity-x market))
      (liquidity-y (get liquidity-y market))
      (stellar-supply (get stellar-supply market))
      (stellar-minted (min-of
        (/ (* amount-x stellar-supply) liquidity-x)
        (/ (* amount-y stellar-supply) liquidity-y)
      ))
      (current-stellar (get stellar-amount (get-stellar-balance market-id tx-sender)))
    )
    (asserts! (> amount-x u0) err-zero-amount)
    (asserts! (> amount-y u0) err-zero-amount)
    (asserts! (>= stellar-minted min-stellar) err-slippage-exceeded)

    ;; Update liquidity
    (map-set stellar-markets
      { market-id: market-id }
      (merge market {
        liquidity-x: (+ liquidity-x amount-x),
        liquidity-y: (+ liquidity-y amount-y),
        stellar-supply: (+ stellar-supply stellar-minted)
      })
    )

    ;; Update stellar balance
    (map-set stellar-balances
      { market-id: market-id, provider: tx-sender }
      { stellar-amount: (+ current-stellar stellar-minted) }
    )

    (ok stellar-minted)
  )
)

(define-public (withdraw-liquidity (market-id uint) (stellar-burned uint) (min-x uint) (min-y uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (liquidity-x (get liquidity-x market))
      (liquidity-y (get liquidity-y market))
      (stellar-supply (get stellar-supply market))
      (current-stellar (get stellar-amount (get-stellar-balance market-id tx-sender)))
      (out-x (/ (* stellar-burned liquidity-x) stellar-supply))
      (out-y (/ (* stellar-burned liquidity-y) stellar-supply))
    )
    (asserts! (> stellar-burned u0) err-zero-amount)
    (asserts! (>= current-stellar stellar-burned) err-insufficient-balance)
    (asserts! (>= out-x min-x) err-slippage-exceeded)
    (asserts! (>= out-y min-y) err-slippage-exceeded)

    ;; Update liquidity
    (map-set stellar-markets
      { market-id: market-id }
      (merge market {
        liquidity-x: (- liquidity-x out-x),
        liquidity-y: (- liquidity-y out-y),
        stellar-supply: (- stellar-supply stellar-burned)
      })
    )

    ;; Update stellar balance
    (map-set stellar-balances
      { market-id: market-id, provider: tx-sender }
      { stellar-amount: (- current-stellar stellar-burned) }
    )

    (ok { out-x: out-x, out-y: out-y })
  )
)

(define-public (trade-x-for-y (market-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (liquidity-x (get liquidity-x market))
      (liquidity-y (get liquidity-y market))
      (amount-out (unwrap! (compute-output amount-in liquidity-x liquidity-y) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update liquidity
    (map-set stellar-markets
      { market-id: market-id }
      (merge market {
        liquidity-x: (+ liquidity-x amount-in),
        liquidity-y: (- liquidity-y amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (trade-y-for-x (market-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (liquidity-x (get liquidity-x market))
      (liquidity-y (get liquidity-y market))
      (amount-out (unwrap! (compute-output amount-in liquidity-y liquidity-x) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update liquidity
    (map-set stellar-markets
      { market-id: market-id }
      (merge market {
        liquidity-x: (- liquidity-x amount-out),
        liquidity-y: (+ liquidity-y amount-in)
      })
    )

    (ok amount-out)
  )
)
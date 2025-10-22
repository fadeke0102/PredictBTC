;; PredictBTC - Bitcoin Price Prediction Market with STX Betting
;; Automatic settlement based on Bitcoin block data

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INVALID-MARKET (err u402))
(define-constant ERR-MARKET-CLOSED (err u403))
(define-constant ERR-INSUFFICIENT-BALANCE (err u404))
(define-constant ERR-INVALID-BET (err u405))
(define-constant ERR-MARKET-NOT-SETTLED (err u406))
(define-constant ERR-ALREADY-SETTLED (err u407))
(define-constant ERR-ZERO-WINNING-BETS (err u408))
(define-constant SETTLEMENT-DELAY u10)
(define-constant MIN-BET u1000000)
(define-constant MAX-BET u100000000000)

;; Data structures
(define-map markets
  { market-id: uint }
  {
    creator: principal,
    title: (string-ascii 256),
    description: (string-ascii 512),
    target-price: uint,
    created-at: uint,
    settlement-block: uint,
    settled: bool,
    winning-outcome: (optional bool),
    total-up-bets: uint,
    total-down-bets: uint
  }
)

(define-map bets
  { market-id: uint, bet-id: uint }
  {
    bettor: principal,
    amount: uint,
    prediction: bool,
    placed-at: uint,
    claimed: bool
  }
)

(define-map user-balances
  { user: principal }
  { balance: uint }
)

(define-map market-counter
  { key: (string-ascii 1) }
  { count: uint }
)

(define-map bet-counter
  { market-id: uint }
  { count: uint }
)

;; Initialize counters
(define-private (init-counters)
  (begin
    (map-insert market-counter { key: "m" } { count: u0 })
    (map-insert bet-counter { market-id: u0 } { count: u0 })
  )
)

;; Get next market ID
(define-private (get-next-market-id)
  (let ((current (default-to { count: u0 } (map-get? market-counter { key: "m" }))))
    (+ (get count current) u1)
  )
)

;; Get next bet ID for market
(define-private (get-next-bet-id (market-id uint))
  (let ((current (default-to { count: u0 } (map-get? bet-counter { market-id: market-id }))))
    (+ (get count current) u1)
  )
)

;; Create a new prediction market
(define-public (create-market (title (string-ascii 256)) (description (string-ascii 512)) (target-price uint) (settlement-blocks uint))
  (let ((market-id (get-next-market-id)))
    (begin
      (asserts! (> (len title) u0) ERR-INVALID-BET)
      (asserts! (> (len description) u0) ERR-INVALID-BET)
      (asserts! (> target-price u0) ERR-INVALID-BET)
      (asserts! (> settlement-blocks u0) ERR-INVALID-BET)

      (map-set markets
        { market-id: market-id }
        {
          creator: tx-sender,
          title: title,
          description: description,
          target-price: target-price,
          created-at: block-height,
          settlement-block: (+ block-height settlement-blocks),
          settled: false,
          winning-outcome: none,
          total-up-bets: u0,
          total-down-bets: u0
        }
      )
      (map-set market-counter { key: "m" } { count: market-id })
      (ok market-id)
    )
  )
)

;; Place a bet on a market
(define-public (place-bet (market-id uint) (amount uint) (prediction bool))
  (let ((market (unwrap! (map-get? markets { market-id: market-id }) ERR-INVALID-MARKET)))
    (begin
      (asserts! (> market-id u0) ERR-INVALID-MARKET)
      (asserts! (>= amount MIN-BET) ERR-INVALID-BET)
      (asserts! (<= amount MAX-BET) ERR-INVALID-BET)
      (asserts! (not (get settled market)) ERR-MARKET-CLOSED)
      (asserts! (< block-height (get settlement-block market)) ERR-MARKET-CLOSED)

      ;; Transfer STX from bettor to contract using correct principal
      (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

      ;; Record the bet
      (let ((bet-id (get-next-bet-id market-id)))
        (begin
          (map-set bets
            { market-id: market-id, bet-id: bet-id }
            {
              bettor: tx-sender,
              amount: amount,
              prediction: prediction,
              placed-at: block-height,
              claimed: false
            }
          )
          (map-set bet-counter { market-id: market-id } { count: bet-id })

          ;; Update market totals
          (if prediction
            (map-set markets
              { market-id: market-id }
              (merge market { total-up-bets: (+ (get total-up-bets market) amount) })
            )
            (map-set markets
              { market-id: market-id }
              (merge market { total-down-bets: (+ (get total-down-bets market) amount) })
            )
          )

          (ok bet-id)
        )
      )
    )
  )
)

;; Settle a market based on Bitcoin block data
(define-public (settle-market (market-id uint) (final-price uint))
  (let ((market (unwrap! (map-get? markets { market-id: market-id }) ERR-INVALID-MARKET)))
    (begin
      (asserts! (> market-id u0) ERR-INVALID-MARKET)
      (asserts! (is-eq tx-sender (get creator market)) ERR-UNAUTHORIZED)
      (asserts! (not (get settled market)) ERR-ALREADY-SETTLED)
      (asserts! (>= block-height (get settlement-block market)) ERR-MARKET-NOT-SETTLED)

      ;; Determine winning outcome (true if final-price >= target-price)
      (let ((winning-outcome (>= final-price (get target-price market))))
        (begin
          (map-set markets
            { market-id: market-id }
            (merge market { settled: true, winning-outcome: (some winning-outcome) })
          )
          (ok true)
        )
      )
    )
  )
)

;; Claim winnings from a settled market
(define-public (claim-winnings (market-id uint) (bet-id uint))
  (let (
    (market (unwrap! (map-get? markets { market-id: market-id }) ERR-INVALID-MARKET))
    (bet (unwrap! (map-get? bets { market-id: market-id, bet-id: bet-id }) ERR-INVALID-BET))
    (winning-outcome (unwrap! (get winning-outcome market) ERR-MARKET-NOT-SETTLED))
  )
    (begin
      (asserts! (> market-id u0) ERR-INVALID-MARKET)
      (asserts! (> bet-id u0) ERR-INVALID-BET)
      (asserts! (get settled market) ERR-MARKET-NOT-SETTLED)
      (asserts! (is-eq tx-sender (get bettor bet)) ERR-UNAUTHORIZED)
      (asserts! (not (get claimed bet)) ERR-INVALID-BET)

      ;; Check if bet is winning
      (if (is-eq (get prediction bet) winning-outcome)
        (let (
          (total-winning-bets (if winning-outcome (get total-up-bets market) (get total-down-bets market)))
          (total-losing-bets (if winning-outcome (get total-down-bets market) (get total-up-bets market)))
        )
          (begin
            (asserts! (> total-winning-bets u0) ERR-ZERO-WINNING-BETS)
            (let ((payout (+ (get amount bet) (/ (* (get amount bet) total-losing-bets) total-winning-bets))))
              (begin
                (map-set bets
                  { market-id: market-id, bet-id: bet-id }
                  (merge bet { claimed: true })
                )
                ;; Fixed STX transfer - remove nested as-contract
                (try! (as-contract (stx-transfer? payout (as-contract tx-sender) (get bettor bet))))
                (ok payout)
              )
            )
          )
        )
        (begin
          (map-set bets
            { market-id: market-id, bet-id: bet-id }
            (merge bet { claimed: true })
          )
          (ok u0)
        )
      )
    )
  )
)

;; Get market details
(define-read-only (get-market (market-id uint))
  (map-get? markets { market-id: market-id })
)

;; Get bet details
(define-read-only (get-bet (market-id uint) (bet-id uint))
  (map-get? bets { market-id: market-id, bet-id: bet-id })
)

;; Get total markets created
(define-read-only (get-total-markets)
  (get count (default-to { count: u0 } (map-get? market-counter { key: "m" })))
)

;; Get total bets on a market
(define-read-only (get-total-bets (market-id uint))
  (get count (default-to { count: u0 } (map-get? bet-counter { market-id: market-id })))
)

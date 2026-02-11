;; Water Irrigation Rights Token System
;; Manages shared irrigation resources among farmers through tokenized water credits

;; Constants
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-farmer-not-registered (err u104))
(define-constant err-farmer-already-registered (err u105))
(define-constant err-transfer-failed (err u106))
(define-constant err-invalid-recipient (err u107))
(define-constant err-usage-exceeds-balance (err u108))
(define-constant err-season-not-active (err u109))
(define-constant err-invalid-season (err u110))
(define-constant err-already-initialized (err u111))
(define-constant err-not-initialized (err u112))

;; Data Variables
(define-data-var contract-administrator (optional principal) none)
(define-data-var total-water-credits-issued uint u0)
(define-data-var current-season uint u1)
(define-data-var season-active bool true)
(define-data-var total-registered-farmers uint u0)
(define-data-var total-credits-allocated uint u0)
(define-data-var total-credits-used uint u0)
(define-data-var total-transfers uint u0)
(define-data-var event-seq uint u0)

;; Data Maps
(define-map farmer-balances principal uint)
(define-map farmer-total-allocated principal uint)
(define-map farmer-total-used principal uint)
(define-map farmer-registered principal bool)
(define-map farmer-registration-block principal uint)
(define-map season-allocations { farmer: principal, season: uint } uint)
(define-map usage-history { farmer: principal, usage-id: uint } { amount: uint, block-height: uint, season: uint })
(define-map farmer-usage-count principal uint)
(define-map transfer-records { transfer-id: uint } { sender: principal, recipient: principal, amount: uint, block-height: uint })
(define-map season-info { season: uint } { start-block: uint, total-allocated: uint, active: bool })

;; Read-only functions

(define-read-only (get-balance (farmer principal))
  (ok (default-to u0 (map-get? farmer-balances farmer)))
)

(define-read-only (get-total-allocated (farmer principal))
  (ok (default-to u0 (map-get? farmer-total-allocated farmer)))
)

(define-read-only (get-total-used (farmer principal))
  (ok (default-to u0 (map-get? farmer-total-used farmer)))
)

(define-read-only (is-farmer-registered (farmer principal))
  (ok (default-to false (map-get? farmer-registered farmer)))
)

(define-read-only (get-farmer-registration-block (farmer principal))
  (ok (default-to u0 (map-get? farmer-registration-block farmer)))
)

(define-read-only (get-season-allocation (farmer principal) (season uint))
  (ok (default-to u0 (map-get? season-allocations { farmer: farmer, season: season })))
)

(define-read-only (get-usage-record (farmer principal) (usage-id uint))
  (ok (map-get? usage-history { farmer: farmer, usage-id: usage-id }))
)

(define-read-only (get-farmer-usage-count (farmer principal))
  (ok (default-to u0 (map-get? farmer-usage-count farmer)))
)

(define-read-only (get-transfer-record (transfer-id uint))
  (ok (map-get? transfer-records { transfer-id: transfer-id }))
)

(define-read-only (get-season-info (season uint))
  (ok (map-get? season-info { season: season }))
)

(define-read-only (get-contract-administrator)
  (ok (var-get contract-administrator))
)

(define-read-only (get-total-water-credits-issued)
  (ok (var-get total-water-credits-issued))
)

(define-read-only (get-current-season)
  (ok (var-get current-season))
)

(define-read-only (is-season-active)
  (ok (var-get season-active))
)

(define-read-only (get-total-registered-farmers)
  (ok (var-get total-registered-farmers))
)

(define-read-only (get-total-credits-allocated)
  (ok (var-get total-credits-allocated))
)

(define-read-only (get-total-credits-used)
  (ok (var-get total-credits-used))
)

(define-read-only (get-total-transfers)
  (ok (var-get total-transfers))
)

(define-read-only (get-available-credits (farmer principal))
  (let
    (
      (balance (default-to u0 (map-get? farmer-balances farmer)))
    )
    (ok balance)
  )
)

(define-read-only (get-farmer-statistics (farmer principal))
  (ok {
    balance: (default-to u0 (map-get? farmer-balances farmer)),
    total-allocated: (default-to u0 (map-get? farmer-total-allocated farmer)),
    total-used: (default-to u0 (map-get? farmer-total-used farmer)),
    registered: (default-to false (map-get? farmer-registered farmer)),
    usage-count: (default-to u0 (map-get? farmer-usage-count farmer))
  })
)

(define-read-only (get-system-statistics)
  (ok {
    total-credits-issued: (var-get total-water-credits-issued),
    current-season: (var-get current-season),
    season-active: (var-get season-active),
    total-farmers: (var-get total-registered-farmers),
    total-allocated: (var-get total-credits-allocated),
    total-used: (var-get total-credits-used),
    total-transfers: (var-get total-transfers)
  })
)

;; Private functions

(define-private (is-administrator (caller principal))
  (match (var-get contract-administrator)
    admin (is-eq caller admin)
    false)
)

;; Public functions

(define-public (initialize (admin principal))
  (begin
    (asserts! (is-none (var-get contract-administrator)) err-already-initialized)
    (var-set contract-administrator (some admin))
    (ok true)
  )
)

(define-public (set-administrator (new-admin principal))
  (begin
    (asserts! (is-some (var-get contract-administrator)) err-not-initialized)
    (asserts! (is-administrator tx-sender) err-owner-only)
    (ok (var-set contract-administrator (some new-admin)))
  )
)

(define-public (register-farmer (farmer principal))
  (begin
    (asserts! (is-some (var-get contract-administrator)) err-not-initialized)
    (asserts! (is-administrator tx-sender) err-owner-only)
    (asserts! (not (default-to false (map-get? farmer-registered farmer))) err-farmer-already-registered)
    (map-set farmer-registered farmer true)
    (map-set farmer-registration-block farmer (var-get event-seq))
    (var-set event-seq (+ (var-get event-seq) u1))
    (map-set farmer-balances farmer u0)
    (map-set farmer-total-allocated farmer u0)
    (map-set farmer-total-used farmer u0)
    (map-set farmer-usage-count farmer u0)
    (var-set total-registered-farmers (+ (var-get total-registered-farmers) u1))
    (ok true)
  )
)

(define-public (allocate-water-credits (farmer principal) (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? farmer-balances farmer)))
      (current-allocated (default-to u0 (map-get? farmer-total-allocated farmer)))
      (active-season (var-get current-season))
    )
    (asserts! (is-some (var-get contract-administrator)) err-not-initialized)
    (asserts! (is-administrator tx-sender) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (default-to false (map-get? farmer-registered farmer)) err-farmer-not-registered)
    (asserts! (var-get season-active) err-season-not-active)
    (map-set farmer-balances farmer (+ current-balance amount))
    (map-set farmer-total-allocated farmer (+ current-allocated amount))
    (map-set season-allocations { farmer: farmer, season: active-season } amount)
    (var-set total-water-credits-issued (+ (var-get total-water-credits-issued) amount))
    (var-set total-credits-allocated (+ (var-get total-credits-allocated) amount))
    (var-set event-seq (+ (var-get event-seq) u1))
    (ok true)
  )
)

(define-public (transfer-credits (recipient principal) (amount uint))
  (let
    (
      (sender-balance (default-to u0 (map-get? farmer-balances tx-sender)))
      (recipient-balance (default-to u0 (map-get? farmer-balances recipient)))
      (transfer-id (var-get total-transfers))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (not (is-eq tx-sender recipient)) err-invalid-recipient)
    (asserts! (default-to false (map-get? farmer-registered tx-sender)) err-farmer-not-registered)
    (asserts! (default-to false (map-get? farmer-registered recipient)) err-farmer-not-registered)
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (map-set farmer-balances tx-sender (- sender-balance amount))
    (map-set farmer-balances recipient (+ recipient-balance amount))
    (map-set transfer-records { transfer-id: transfer-id } {
      sender: tx-sender,
      recipient: recipient,
      amount: amount,
      block-height: (var-get event-seq)
    })
    (var-set total-transfers (+ transfer-id u1))
    (var-set event-seq (+ (var-get event-seq) u1))
    (ok true)
  )
)

(define-public (record-water-usage (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? farmer-balances tx-sender)))
      (current-used (default-to u0 (map-get? farmer-total-used tx-sender)))
      (usage-count (default-to u0 (map-get? farmer-usage-count tx-sender)))
      (active-season (var-get current-season))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (default-to false (map-get? farmer-registered tx-sender)) err-farmer-not-registered)
    (asserts! (>= current-balance amount) err-usage-exceeds-balance)
    (asserts! (var-get season-active) err-season-not-active)
    (map-set farmer-balances tx-sender (- current-balance amount))
    (map-set farmer-total-used tx-sender (+ current-used amount))
    (map-set usage-history { farmer: tx-sender, usage-id: usage-count } {
      amount: amount,
      block-height: (var-get event-seq),
      season: active-season
    })
    (map-set farmer-usage-count tx-sender (+ usage-count u1))
    (var-set total-credits-used (+ (var-get total-credits-used) amount))
    (var-set event-seq (+ (var-get event-seq) u1))
    (ok true)
  )
)

(define-public (start-new-season)
  (let
    (
      (current-season-num (var-get current-season))
      (new-season (+ current-season-num u1))
    )
    (asserts! (is-some (var-get contract-administrator)) err-not-initialized)
    (asserts! (is-administrator tx-sender) err-owner-only)
    (map-set season-info { season: current-season-num } {
      start-block: (var-get event-seq),
      total-allocated: (var-get total-credits-allocated),
      active: false
    })
    (var-set current-season new-season)
    (var-set season-active true)
    (map-set season-info { season: new-season } {
      start-block: (var-get event-seq),
      total-allocated: u0,
      active: true
    })
    (var-set event-seq (+ (var-get event-seq) u1))
    (ok new-season)
  )
)

(define-public (end-current-season)
  (let
    (
      (current-season-num (var-get current-season))
    )
    (asserts! (is-some (var-get contract-administrator)) err-not-initialized)
    (asserts! (is-administrator tx-sender) err-owner-only)
    (asserts! (var-get season-active) err-season-not-active)
    (map-set season-info { season: current-season-num } {
      start-block: (var-get event-seq),
      total-allocated: (var-get total-credits-allocated),
      active: false
    })
    (var-set season-active false)
    (var-set event-seq (+ (var-get event-seq) u1))
    (ok true)
  )
)

(define-public (batch-allocate-credits (farmers (list 10 principal)) (amounts (list 10 uint)))
  (begin
    (asserts! (is-some (var-get contract-administrator)) err-not-initialized)
    (asserts! (is-administrator tx-sender) err-owner-only)
    (asserts! (var-get season-active) err-season-not-active)
    (let ((results (map allocate-single-credit farmers amounts)))
      (var-set event-seq (+ (var-get event-seq) u1))
      (ok results))
  )
)

(define-private (allocate-single-credit (farmer principal) (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? farmer-balances farmer)))
      (current-allocated (default-to u0 (map-get? farmer-total-allocated farmer)))
    )
    (if (and (> amount u0) (default-to false (map-get? farmer-registered farmer)))
      (begin
        (map-set farmer-balances farmer (+ current-balance amount))
        (map-set farmer-total-allocated farmer (+ current-allocated amount))
        (var-set total-water-credits-issued (+ (var-get total-water-credits-issued) amount))
        (var-set total-credits-allocated (+ (var-get total-credits-allocated) amount))
        true
      )
      false
    )
  )
)

;; title: irrigation-rights
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;


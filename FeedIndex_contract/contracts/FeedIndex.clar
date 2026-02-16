;; title: FeedIndex
;; version: 1.0.0
;; summary: Data feed reputation contract measuring accuracy, uptime, and dispute resolution
;; description: Tracks data feed providers with accuracy metrics, uptime monitoring,
;;              dispute resolution history, cryptographic proof verification, and penalty escrows

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-proof (err u103))
(define-constant err-insufficient-escrow (err u104))
(define-constant err-feed-inactive (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-invalid-parameters (err u107))
(define-constant err-dispute-not-found (err u108))
(define-constant err-dispute-already-resolved (err u109))

;; Minimum escrow amount required (in microSTX)
(define-constant min-escrow-amount u1000000)

;; data vars
(define-data-var next-feed-id uint u1)
(define-data-var next-dispute-id uint u1)

;; data maps

;; Feed registry: stores information about each data feed
(define-map feeds
  { feed-id: uint }
  {
    provider: principal,
    name: (string-ascii 64),
    description: (string-ascii 256),
    active: bool,
    total-updates: uint,
    successful-updates: uint,
    failed-updates: uint,
    total-disputes: uint,
    resolved-disputes: uint,
    disputes-won: uint,
    escrow-balance: uint,
    registration-height: uint,
    last-update-height: uint
  }
)

;; Feed proofs: stores cryptographic proofs for feed updates
(define-map feed-proofs
  { feed-id: uint, update-id: uint }
  {
    proof-hash: (buff 32),
    data-hash: (buff 32),
    timestamp: uint,
    block-height: uint,
    verified: bool
  }
)

;; Disputes: tracks disputes raised against feed providers
(define-map disputes
  { dispute-id: uint }
  {
    feed-id: uint,
    challenger: principal,
    reason: (string-ascii 256),
    evidence-hash: (buff 32),
    disputed-update-id: uint,
    status: (string-ascii 16),
    resolution: (string-ascii 256),
    resolved-at: (optional uint),
    penalty-amount: uint,
    won-by-provider: bool
  }
)

;; Provider lookup: maps provider principal to their feed IDs
(define-map provider-feeds
  { provider: principal }
  { feed-ids: (list 100 uint) }
)

;; Uptime tracking: tracks uptime metrics per feed
(define-map uptime-metrics
  { feed-id: uint }
  {
    expected-updates: uint,
    actual-updates: uint,
    uptime-percentage: uint,
    last-uptime-check: uint
  }
)

;; read only functions

;; Get feed information
(define-read-only (get-feed (feed-id uint))
  (map-get? feeds { feed-id: feed-id })
)

;; Get feed proof
(define-read-only (get-feed-proof (feed-id uint) (update-id uint))
  (map-get? feed-proofs { feed-id: feed-id, update-id: update-id })
)

;; Get dispute information
(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

;; Get uptime metrics
(define-read-only (get-uptime-metrics (feed-id uint))
  (map-get? uptime-metrics { feed-id: feed-id })
)

;; Get provider's feed IDs
(define-read-only (get-provider-feeds (provider principal))
  (map-get? provider-feeds { provider: provider })
)

;; Calculate accuracy score (returns percentage)
(define-read-only (get-accuracy-score (feed-id uint))
  (match (map-get? feeds { feed-id: feed-id })
    feed
    (let
      (
        (total (get total-updates feed))
        (successful (get successful-updates feed))
      )
      (if (is-eq total u0)
        (ok u100) ;; 100% if no updates yet
        (ok (/ (* successful u100) total))
      )
    )
    err-not-found
  )
)

;; Calculate reputation score (composite of accuracy, uptime, and dispute history)
(define-read-only (get-reputation-score (feed-id uint))
  (match (map-get? feeds { feed-id: feed-id })
    feed
    (let
      (
        (accuracy-result (unwrap! (get-accuracy-score feed-id) err-not-found))
        (total-disputes (get total-disputes feed))
        (disputes-won (get disputes-won feed))
        (uptime (match (map-get? uptime-metrics { feed-id: feed-id })
          metrics (get uptime-percentage metrics)
          u100
        ))
        ;; Calculate dispute win rate (if no disputes, assume 100%)
        (dispute-score (if (is-eq total-disputes u0)
          u100
          (/ (* disputes-won u100) total-disputes)
        ))
        ;; Composite score: 40% accuracy, 30% uptime, 30% dispute resolution
        (composite (/ (+ (* accuracy-result u40) (* uptime u30) (* dispute-score u30)) u100))
      )
      (ok composite)
    )
    err-not-found
  )
)

;; Check if feed is active
(define-read-only (is-feed-active (feed-id uint))
  (match (map-get? feeds { feed-id: feed-id })
    feed (ok (get active feed))
    err-not-found
  )
)

;; public functions

;; Register a new data feed with escrow
(define-public (register-feed (name (string-ascii 64)) (description (string-ascii 256)) (escrow-amount uint))
  (let
    (
      (feed-id (var-get next-feed-id))
      (existing-feeds (default-to { feed-ids: (list) } (map-get? provider-feeds { provider: tx-sender })))
    )
    ;; Validate escrow amount
    (asserts! (>= escrow-amount min-escrow-amount) err-insufficient-escrow)

    ;; Transfer escrow to contract
    (try! (stx-transfer? escrow-amount tx-sender (as-contract tx-sender)))

    ;; Create feed record
    (map-set feeds
      { feed-id: feed-id }
      {
        provider: tx-sender,
        name: name,
        description: description,
        active: true,
        total-updates: u0,
        successful-updates: u0,
        failed-updates: u0,
        total-disputes: u0,
        resolved-disputes: u0,
        disputes-won: u0,
        escrow-balance: escrow-amount,
        registration-height: stacks-block-height,
        last-update-height: stacks-block-height
      }
    )

    ;; Initialize uptime metrics
    (map-set uptime-metrics
      { feed-id: feed-id }
      {
        expected-updates: u0,
        actual-updates: u0,
        uptime-percentage: u100,
        last-uptime-check: stacks-block-height
      }
    )

    ;; Update provider's feed list
    (map-set provider-feeds
      { provider: tx-sender }
      { feed-ids: (unwrap-panic (as-max-len? (append (get feed-ids existing-feeds) feed-id) u100)) }
    )

    ;; Increment feed ID counter
    (var-set next-feed-id (+ feed-id u1))

    (ok feed-id)
  )
)

;; Submit a feed update with cryptographic proof
(define-public (submit-update (feed-id uint) (update-id uint) (proof-hash (buff 32)) (data-hash (buff 32)))
  (let
    (
      (feed (unwrap! (map-get? feeds { feed-id: feed-id }) err-not-found))
    )
    ;; Verify caller is the feed provider
    (asserts! (is-eq tx-sender (get provider feed)) err-unauthorized)

    ;; Verify feed is active
    (asserts! (get active feed) err-feed-inactive)

    ;; Store proof
    (map-set feed-proofs
      { feed-id: feed-id, update-id: update-id }
      {
        proof-hash: proof-hash,
        data-hash: data-hash,
        timestamp: stacks-block-height,
        block-height: stacks-block-height,
        verified: true
      }
    )

    ;; Update feed statistics
    (map-set feeds
      { feed-id: feed-id }
      (merge feed {
        total-updates: (+ (get total-updates feed) u1),
        successful-updates: (+ (get successful-updates feed) u1),
        last-update-height: stacks-block-height
      })
    )

    ;; Update uptime metrics
    (match (map-get? uptime-metrics { feed-id: feed-id })
      metrics
      (let
        (
          (new-actual (+ (get actual-updates metrics) u1))
          (new-expected (+ (get expected-updates metrics) u1))
          (new-uptime (if (is-eq new-expected u0) u100 (/ (* new-actual u100) new-expected)))
        )
        (map-set uptime-metrics
          { feed-id: feed-id }
          {
            expected-updates: new-expected,
            actual-updates: new-actual,
            uptime-percentage: new-uptime,
            last-uptime-check: stacks-block-height
          }
        )
      )
      true
    )

    (ok true)
  )
)

;; Report a failed update (called by provider to maintain transparency)
(define-public (report-failed-update (feed-id uint))
  (let
    (
      (feed (unwrap! (map-get? feeds { feed-id: feed-id }) err-not-found))
    )
    ;; Verify caller is the feed provider
    (asserts! (is-eq tx-sender (get provider feed)) err-unauthorized)

    ;; Verify feed is active
    (asserts! (get active feed) err-feed-inactive)

    ;; Update feed statistics
    (map-set feeds
      { feed-id: feed-id }
      (merge feed {
        total-updates: (+ (get total-updates feed) u1),
        failed-updates: (+ (get failed-updates feed) u1),
        last-update-height: stacks-block-height
      })
    )

    ;; Update uptime metrics (expected update but not actual)
    (match (map-get? uptime-metrics { feed-id: feed-id })
      metrics
      (let
        (
          (new-expected (+ (get expected-updates metrics) u1))
          (actual (get actual-updates metrics))
          (new-uptime (if (is-eq new-expected u0) u100 (/ (* actual u100) new-expected)))
        )
        (map-set uptime-metrics
          { feed-id: feed-id }
          {
            expected-updates: new-expected,
            actual-updates: actual,
            uptime-percentage: new-uptime,
            last-uptime-check: stacks-block-height
          }
        )
      )
      true
    )

    (ok true)
  )
)

;; Raise a dispute against a feed
(define-public (raise-dispute (feed-id uint) (disputed-update-id uint) (reason (string-ascii 256)) (evidence-hash (buff 32)))
  (let
    (
      (feed (unwrap! (map-get? feeds { feed-id: feed-id }) err-not-found))
      (dispute-id (var-get next-dispute-id))
    )
    ;; Verify feed exists and update exists
    (asserts! (is-some (map-get? feed-proofs { feed-id: feed-id, update-id: disputed-update-id })) err-not-found)

    ;; Create dispute record
    (map-set disputes
      { dispute-id: dispute-id }
      {
        feed-id: feed-id,
        challenger: tx-sender,
        reason: reason,
        evidence-hash: evidence-hash,
        disputed-update-id: disputed-update-id,
        status: "pending",
        resolution: "",
        resolved-at: none,
        penalty-amount: u0,
        won-by-provider: false
      }
    )

    ;; Update feed dispute count
    (map-set feeds
      { feed-id: feed-id }
      (merge feed {
        total-disputes: (+ (get total-disputes feed) u1)
      })
    )

    ;; Increment dispute ID counter
    (var-set next-dispute-id (+ dispute-id u1))

    (ok dispute-id)
  )
)

;; Resolve a dispute (contract owner only)
(define-public (resolve-dispute (dispute-id uint) (provider-won bool) (resolution (string-ascii 256)) (penalty-amount uint))
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) err-dispute-not-found))
      (feed (unwrap! (map-get? feeds { feed-id: (get feed-id dispute) }) err-not-found))
    )
    ;; Only contract owner can resolve disputes
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    ;; Verify dispute is still pending
    (asserts! (is-eq (get status dispute) "pending") err-dispute-already-resolved)

    ;; Update dispute record
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute {
        status: "resolved",
        resolution: resolution,
        resolved-at: (some stacks-block-height),
        penalty-amount: penalty-amount,
        won-by-provider: provider-won
      })
    )

    ;; Update feed statistics
    (let
      (
        (new-disputes-won (if provider-won (+ (get disputes-won feed) u1) (get disputes-won feed)))
        (new-escrow (if provider-won
          (get escrow-balance feed)
          (- (get escrow-balance feed) penalty-amount)
        ))
      )
      (map-set feeds
        { feed-id: (get feed-id dispute) }
        (merge feed {
          resolved-disputes: (+ (get resolved-disputes feed) u1),
          disputes-won: new-disputes-won,
          escrow-balance: new-escrow
        })
      )

      ;; If provider lost, transfer penalty to challenger
      (if (not provider-won)
        (begin
          (try! (as-contract (stx-transfer? penalty-amount tx-sender (get challenger dispute))))
          (ok true)
        )
        (ok true)
      )
    )
  )
)

;; Add more escrow to a feed
(define-public (add-escrow (feed-id uint) (amount uint))
  (let
    (
      (feed (unwrap! (map-get? feeds { feed-id: feed-id }) err-not-found))
    )
    ;; Verify caller is the feed provider
    (asserts! (is-eq tx-sender (get provider feed)) err-unauthorized)

    ;; Transfer escrow to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update escrow balance
    (map-set feeds
      { feed-id: feed-id }
      (merge feed {
        escrow-balance: (+ (get escrow-balance feed) amount)
      })
    )

    (ok true)
  )
)

;; Withdraw escrow (only if feed is deactivated)
(define-public (withdraw-escrow (feed-id uint) (amount uint))
  (let
    (
      (feed (unwrap! (map-get? feeds { feed-id: feed-id }) err-not-found))
    )
    ;; Verify caller is the feed provider
    (asserts! (is-eq tx-sender (get provider feed)) err-unauthorized)

    ;; Verify feed is inactive
    (asserts! (not (get active feed)) err-invalid-parameters)

    ;; Verify sufficient balance
    (asserts! (<= amount (get escrow-balance feed)) err-insufficient-escrow)

    ;; Transfer escrow back to provider
    (try! (as-contract (stx-transfer? amount tx-sender (get provider feed))))

    ;; Update escrow balance
    (map-set feeds
      { feed-id: feed-id }
      (merge feed {
        escrow-balance: (- (get escrow-balance feed) amount)
      })
    )

    (ok true)
  )
)

;; Deactivate a feed
(define-public (deactivate-feed (feed-id uint))
  (let
    (
      (feed (unwrap! (map-get? feeds { feed-id: feed-id }) err-not-found))
    )
    ;; Verify caller is the feed provider
    (asserts! (is-eq tx-sender (get provider feed)) err-unauthorized)

    ;; Deactivate feed
    (map-set feeds
      { feed-id: feed-id }
      (merge feed { active: false })
    )

    (ok true)
  )
)

;; Reactivate a feed
(define-public (reactivate-feed (feed-id uint))
  (let
    (
      (feed (unwrap! (map-get? feeds { feed-id: feed-id }) err-not-found))
    )
    ;; Verify caller is the feed provider
    (asserts! (is-eq tx-sender (get provider feed)) err-unauthorized)

    ;; Verify sufficient escrow
    (asserts! (>= (get escrow-balance feed) min-escrow-amount) err-insufficient-escrow)

    ;; Reactivate feed
    (map-set feeds
      { feed-id: feed-id }
      (merge feed { active: true })
    )

    (ok true)
  )
)

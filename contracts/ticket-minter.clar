;; title: ticket-minter
;; version: 1.0.0
;; summary: Issues NFT tickets with fair distribution and anti-scalping controls
;; description: Manages ticket minting, metadata, purchase limits, and transferability rules

;; token definitions
(define-non-fungible-token event-ticket uint)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-sold-out (err u104))
(define-constant err-purchase-limit (err u105))
(define-constant err-invalid-tier (err u106))
(define-constant err-not-transferable (err u107))
(define-constant err-event-inactive (err u108))
(define-constant err-lottery-closed (err u109))
(define-constant err-invalid-price (err u110))

;; data vars
(define-data-var ticket-id-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5%

;; data maps
(define-map events
  { event-id: uint }
  {
    organizer: principal,
    name: (string-ascii 100),
    venue: (string-ascii 100),
    event-date: uint,
    total-supply: uint,
    sold-count: uint,
    base-price: uint,
    distribution-type: (string-ascii 20), ;; "lottery" or "queue"
    is-active: bool,
    purchase-limit: uint
  }
)

(define-map ticket-metadata
  { ticket-id: uint }
  {
    event-id: uint,
    tier: (string-ascii 20),
    seat-section: (string-ascii 50),
    seat-number: (string-ascii 20),
    price-paid: uint,
    mint-block: uint,
    is-transferable: bool,
    transferred-count: uint
  }
)

(define-map user-purchase-count
  { event-id: uint, buyer: principal }
  { count: uint }
)

(define-map ticket-tiers
  { event-id: uint, tier: (string-ascii 20) }
  {
    price: uint,
    supply: uint,
    sold: uint,
    benefits: (string-ascii 200)
  }
)

(define-map lottery-entries
  { event-id: uint, participant: principal }
  { entered: bool, won: bool }
)

(define-map group-bookings
  { booking-id: uint }
  {
    event-id: uint,
    buyer: principal,
    ticket-count: uint,
    tickets: (list 10 uint)
  }
)

;; private functions
(define-private (mint-ticket-nft (event-id uint) (buyer principal) (tier (string-ascii 20)) (seat-section (string-ascii 50)) (seat-number (string-ascii 20)) (price uint) (transferable bool))
  (let
    (
      (new-ticket-id (+ (var-get ticket-id-nonce) u1))
    )
    (try! (nft-mint? event-ticket new-ticket-id buyer))
    (map-set ticket-metadata
      { ticket-id: new-ticket-id }
      {
        event-id: event-id,
        tier: tier,
        seat-section: seat-section,
        seat-number: seat-number,
        price-paid: price,
        mint-block: stacks-block-height,
        is-transferable: transferable,
        transferred-count: u0
      }
    )
    (var-set ticket-id-nonce new-ticket-id)
    (ok new-ticket-id)
  )
)

;; public functions
(define-public (create-event (event-id uint) (name (string-ascii 100)) (venue (string-ascii 100)) (event-date uint) (total-supply uint) (base-price uint) (distribution-type (string-ascii 20)) (purchase-limit uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? events { event-id: event-id })) err-already-exists)
    (asserts! (> base-price u0) err-invalid-price)
    (ok (map-set events
      { event-id: event-id }
      {
        organizer: tx-sender,
        name: name,
        venue: venue,
        event-date: event-date,
        total-supply: total-supply,
        sold-count: u0,
        base-price: base-price,
        distribution-type: distribution-type,
        is-active: true,
        purchase-limit: purchase-limit
      }
    ))
  )
)

(define-public (create-ticket-tier (event-id uint) (tier (string-ascii 20)) (price uint) (supply uint) (benefits (string-ascii 200)))
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer event)) err-unauthorized)
    (asserts! (> price u0) err-invalid-price)
    (ok (map-set ticket-tiers
      { event-id: event-id, tier: tier }
      {
        price: price,
        supply: supply,
        sold: u0,
        benefits: benefits
      }
    ))
  )
)

(define-public (purchase-ticket (event-id uint) (tier (string-ascii 20)) (seat-section (string-ascii 50)) (seat-number (string-ascii 20)))
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) err-not-found))
      (tier-info (unwrap! (map-get? ticket-tiers { event-id: event-id, tier: tier }) err-invalid-tier))
      (user-purchases (default-to { count: u0 } (map-get? user-purchase-count { event-id: event-id, buyer: tx-sender })))
    )
    (asserts! (get is-active event) err-event-inactive)
    (asserts! (< (get sold-count event) (get total-supply event)) err-sold-out)
    (asserts! (< (get sold tier-info) (get supply tier-info)) err-sold-out)
    (asserts! (< (get count user-purchases) (get purchase-limit event)) err-purchase-limit)
    
    (try! (stx-transfer? (get price tier-info) tx-sender (get organizer event)))
    
    (let
      (
        (ticket-id (unwrap! (mint-ticket-nft event-id tx-sender tier seat-section seat-number (get price tier-info) true) err-not-found))
      )
      (map-set events
        { event-id: event-id }
        (merge event { sold-count: (+ (get sold-count event) u1) })
      )
      (map-set ticket-tiers
        { event-id: event-id, tier: tier }
        (merge tier-info { sold: (+ (get sold tier-info) u1) })
      )
      (map-set user-purchase-count
        { event-id: event-id, buyer: tx-sender }
        { count: (+ (get count user-purchases) u1) }
      )
      (ok ticket-id)
    )
  )
)

(define-public (enter-lottery (event-id uint))
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) err-not-found))
    )
    (asserts! (get is-active event) err-event-inactive)
    (asserts! (is-eq (get distribution-type event) "lottery") err-lottery-closed)
    (ok (map-set lottery-entries
      { event-id: event-id, participant: tx-sender }
      { entered: true, won: false }
    ))
  )
)

(define-public (transfer-ticket (ticket-id uint) (sender principal) (recipient principal))
  (let
    (
      (ticket-meta (unwrap! (map-get? ticket-metadata { ticket-id: ticket-id }) err-not-found))
      (ticket-owner (unwrap! (nft-get-owner? event-ticket ticket-id) err-not-found))
    )
    (asserts! (is-eq ticket-owner sender) err-unauthorized)
    (asserts! (get is-transferable ticket-meta) err-not-transferable)
    (try! (nft-transfer? event-ticket ticket-id sender recipient))
    (ok (map-set ticket-metadata
      { ticket-id: ticket-id }
      (merge ticket-meta { transferred-count: (+ (get transferred-count ticket-meta) u1) })
    ))
  )
)

(define-public (create-group-booking (booking-id uint) (event-id uint) (ticket-count uint) (tier (string-ascii 20)))
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) err-not-found))
      (tier-info (unwrap! (map-get? ticket-tiers { event-id: event-id, tier: tier }) err-invalid-tier))
      (total-price (* (get price tier-info) ticket-count))
    )
    (asserts! (get is-active event) err-event-inactive)
    (asserts! (<= ticket-count u10) err-purchase-limit)
    (try! (stx-transfer? total-price tx-sender (get organizer event)))
    (ok booking-id)
  )
)

(define-public (toggle-event-status (event-id uint))
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer event)) err-unauthorized)
    (ok (map-set events
      { event-id: event-id }
      (merge event { is-active: (not (get is-active event)) })
    ))
  )
)

;; read only functions
(define-read-only (get-event (event-id uint))
  (ok (map-get? events { event-id: event-id }))
)

(define-read-only (get-ticket-metadata (ticket-id uint))
  (ok (map-get? ticket-metadata { ticket-id: ticket-id }))
)

(define-read-only (get-ticket-owner (ticket-id uint))
  (ok (nft-get-owner? event-ticket ticket-id))
)

(define-read-only (get-user-purchase-count (event-id uint) (buyer principal))
  (ok (default-to { count: u0 } (map-get? user-purchase-count { event-id: event-id, buyer: buyer })))
)

(define-read-only (get-tier-info (event-id uint) (tier (string-ascii 20)))
  (ok (map-get? ticket-tiers { event-id: event-id, tier: tier }))
)

(define-read-only (get-lottery-entry (event-id uint) (participant principal))
  (ok (map-get? lottery-entries { event-id: event-id, participant: participant }))
)

(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-percentage))
)


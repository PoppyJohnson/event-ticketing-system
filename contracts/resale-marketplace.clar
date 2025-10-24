;; title: resale-marketplace
;; version: 1.0.0
;; summary: Secondary marketplace for ticket transfers with anti-scalping price controls
;; description: Manages legitimate resales, enforces price ceilings, collects royalties, and validates authenticity

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-listed (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-price-too-high (err u204))
(define-constant err-listing-inactive (err u205))
(define-constant err-self-purchase (err u206))
(define-constant err-invalid-price (err u207))
(define-constant err-payment-failed (err u208))
(define-constant err-not-authentic (err u209))
(define-constant err-blacklisted (err u210))

;; data vars
(define-data-var listing-id-nonce uint u0)
(define-data-var max-markup-percentage uint u120) ;; 20% markup allowed
(define-data-var royalty-percentage uint u500) ;; 5% royalty
(define-data-var platform-fee uint u250) ;; 2.5% platform fee

;; data maps
(define-map listings
  { listing-id: uint }
  {
    seller: principal,
    ticket-id: uint,
    original-price: uint,
    asking-price: uint,
    is-active: bool,
    listed-at: uint,
    event-organizer: principal
  }
)

(define-map ticket-listings
  { ticket-id: uint }
  { listing-id: uint, is-listed: bool }
)

(define-map resale-history
  { ticket-id: uint, transaction-id: uint }
  {
    from: principal,
    to: principal,
    price: uint,
    timestamp: uint,
    royalty-paid: uint
  }
)

(define-map ticket-authenticity
  { ticket-id: uint }
  {
    is-authentic: bool,
    verified-at: uint,
    verifier: principal
  }
)

(define-map price-caps
  { event-id: uint }
  { max-resale-price: uint }
)

(define-map blacklisted-tickets
  { ticket-id: uint }
  { blacklisted: bool, reason: (string-ascii 100) }
)

(define-map sales-metrics
  { event-id: uint }
  {
    total-resales: uint,
    total-volume: uint,
    average-price: uint,
    total-royalties: uint
  }
)

(define-map seller-stats
  { seller: principal }
  {
    total-sales: uint,
    total-earned: uint,
    active-listings: uint
  }
)

;; private functions
(define-private (calculate-royalty (price uint))
  (/ (* price (var-get royalty-percentage)) u10000)
)

(define-private (calculate-platform-fee (price uint))
  (/ (* price (var-get platform-fee)) u10000)
)

(define-private (validate-price-cap (original-price uint) (asking-price uint))
  (let
    (
      (max-allowed-price (/ (* original-price (var-get max-markup-percentage)) u100))
    )
    (<= asking-price max-allowed-price)
  )
)

;; public functions
(define-public (list-ticket (ticket-id uint) (original-price uint) (asking-price uint) (event-organizer principal))
  (let
    (
      (new-listing-id (+ (var-get listing-id-nonce) u1))
      (existing-listing (map-get? ticket-listings { ticket-id: ticket-id }))
      (authenticity (default-to { is-authentic: true, verified-at: stacks-block-height, verifier: contract-owner } 
                     (map-get? ticket-authenticity { ticket-id: ticket-id })))
      (blacklist-status (map-get? blacklisted-tickets { ticket-id: ticket-id }))
    )
    (asserts! (is-none blacklist-status) err-blacklisted)
    (asserts! (get is-authentic authenticity) err-not-authentic)
    (asserts! (or (is-none existing-listing) (not (get is-listed (unwrap! existing-listing err-already-listed)))) err-already-listed)
    (asserts! (> asking-price u0) err-invalid-price)
    (asserts! (validate-price-cap original-price asking-price) err-price-too-high)
    
    (map-set listings
      { listing-id: new-listing-id }
      {
        seller: tx-sender,
        ticket-id: ticket-id,
        original-price: original-price,
        asking-price: asking-price,
        is-active: true,
        listed-at: stacks-block-height,
        event-organizer: event-organizer
      }
    )
    
    (map-set ticket-listings
      { ticket-id: ticket-id }
      { listing-id: new-listing-id, is-listed: true }
    )
    
    (let
      (
        (seller-data (default-to { total-sales: u0, total-earned: u0, active-listings: u0 } 
                      (map-get? seller-stats { seller: tx-sender })))
      )
      (map-set seller-stats
        { seller: tx-sender }
        (merge seller-data { active-listings: (+ (get active-listings seller-data) u1) })
      )
    )
    
    (var-set listing-id-nonce new-listing-id)
    (ok new-listing-id)
  )
)

(define-public (purchase-listed-ticket (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? listings { listing-id: listing-id }) err-not-found))
      (asking-price (get asking-price listing))
      (seller (get seller listing))
      (organizer (get event-organizer listing))
      (royalty-amount (calculate-royalty asking-price))
      (platform-fee-amount (calculate-platform-fee asking-price))
      (seller-amount (- (- asking-price royalty-amount) platform-fee-amount))
    )
    (asserts! (get is-active listing) err-listing-inactive)
    (asserts! (not (is-eq tx-sender seller)) err-self-purchase)
    
    (try! (stx-transfer? seller-amount tx-sender seller))
    (try! (stx-transfer? royalty-amount tx-sender organizer))
    (try! (stx-transfer? platform-fee-amount tx-sender contract-owner))
    
    (map-set listings
      { listing-id: listing-id }
      (merge listing { is-active: false })
    )
    
    (map-set ticket-listings
      { ticket-id: (get ticket-id listing) }
      { listing-id: listing-id, is-listed: false }
    )
    
    (let
      (
        (seller-data (default-to { total-sales: u0, total-earned: u0, active-listings: u0 } 
                      (map-get? seller-stats { seller: seller })))
      )
      (map-set seller-stats
        { seller: seller }
        {
          total-sales: (+ (get total-sales seller-data) u1),
          total-earned: (+ (get total-earned seller-data) seller-amount),
          active-listings: (- (get active-listings seller-data) u1)
        }
      )
    )
    
    (ok true)
  )
)

(define-public (cancel-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? listings { listing-id: listing-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get seller listing)) err-unauthorized)
    (asserts! (get is-active listing) err-listing-inactive)
    
    (map-set listings
      { listing-id: listing-id }
      (merge listing { is-active: false })
    )
    
    (map-set ticket-listings
      { ticket-id: (get ticket-id listing) }
      { listing-id: listing-id, is-listed: false }
    )
    
    (let
      (
        (seller-data (default-to { total-sales: u0, total-earned: u0, active-listings: u0 } 
                      (map-get? seller-stats { seller: tx-sender })))
      )
      (map-set seller-stats
        { seller: tx-sender }
        (merge seller-data { active-listings: (- (get active-listings seller-data) u1) })
      )
    )
    
    (ok true)
  )
)

(define-public (verify-ticket-authenticity (ticket-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set ticket-authenticity
      { ticket-id: ticket-id }
      {
        is-authentic: true,
        verified-at: stacks-block-height,
        verifier: tx-sender
      }
    ))
  )
)

(define-public (blacklist-ticket (ticket-id uint) (reason (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let
      (
        (ticket-listing (map-get? ticket-listings { ticket-id: ticket-id }))
      )
      (match ticket-listing
        listing-info
        (if (get is-listed listing-info)
          (map-set listings
            { listing-id: (get listing-id listing-info) }
            (merge (unwrap! (map-get? listings { listing-id: (get listing-id listing-info) }) err-not-found)
                   { is-active: false })
          )
          true
        )
        true
      )
      (ok (map-set blacklisted-tickets
        { ticket-id: ticket-id }
        { blacklisted: true, reason: reason }
      ))
    )
  )
)

(define-public (set-price-cap (event-id uint) (max-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set price-caps
      { event-id: event-id }
      { max-resale-price: max-price }
    ))
  )
)

(define-public (update-max-markup (new-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set max-markup-percentage new-percentage))
  )
)

(define-public (update-royalty-percentage (new-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set royalty-percentage new-percentage))
  )
)

;; read only functions
(define-read-only (get-listing (listing-id uint))
  (ok (map-get? listings { listing-id: listing-id }))
)

(define-read-only (get-ticket-listing-status (ticket-id uint))
  (ok (map-get? ticket-listings { ticket-id: ticket-id }))
)

(define-read-only (get-authenticity-status (ticket-id uint))
  (ok (map-get? ticket-authenticity { ticket-id: ticket-id }))
)

(define-read-only (get-blacklist-status (ticket-id uint))
  (ok (map-get? blacklisted-tickets { ticket-id: ticket-id }))
)

(define-read-only (get-price-cap (event-id uint))
  (ok (map-get? price-caps { event-id: event-id }))
)

(define-read-only (get-seller-stats (seller principal))
  (ok (map-get? seller-stats { seller: seller }))
)

(define-read-only (get-sales-metrics (event-id uint))
  (ok (map-get? sales-metrics { event-id: event-id }))
)

(define-read-only (get-current-fees)
  (ok {
    max-markup: (var-get max-markup-percentage),
    royalty: (var-get royalty-percentage),
    platform-fee: (var-get platform-fee)
  })
)

(define-read-only (calculate-total-cost (asking-price uint))
  (ok asking-price)
)

(define-read-only (calculate-seller-proceeds (asking-price uint))
  (let
    (
      (royalty-amount (calculate-royalty asking-price))
      (platform-fee-amount (calculate-platform-fee asking-price))
    )
    (ok (- (- asking-price royalty-amount) platform-fee-amount))
  )
)


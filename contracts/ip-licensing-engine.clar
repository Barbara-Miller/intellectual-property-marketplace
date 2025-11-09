;; title: ip-licensing-engine
;; version: 1.0.0
;; summary: Manages intellectual property licensing and royalty distribution

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_LICENSED (err u102))
(define-constant ERR_INVALID_TERMS (err u103))

(define-constant IP_TYPE_PATENT u1)
(define-constant IP_TYPE_TRADEMARK u2)
(define-constant IP_TYPE_COPYRIGHT u3)
(define-constant IP_TYPE_TRADE_SECRET u4)

(define-data-var total-ip-assets uint u0)
(define-data-var total-licenses uint u0)
(define-data-var total-royalty-payments uint u0)

(define-map ip-assets
  uint
  {
    ip-id: uint,
    owner: principal,
    ip-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 200),
    registration-hash: (buff 32),
    registered-at: uint,
    expires-at: uint,
    available-for-licensing: bool,
    royalty-rate: uint
  }
)

(define-map licenses
  uint
  {
    license-id: uint,
    ip-id: uint,
    licensor: principal,
    licensee: principal,
    royalty-rate: uint,
    start-date: uint,
    end-date: uint,
    exclusive: bool,
    territory: (string-ascii 100),
    active: bool
  }
)

(define-map royalty-payments
  uint
  {
    payment-id: uint,
    license-id: uint,
    payer: principal,
    payee: principal,
    amount: uint,
    period: (string-ascii 50),
    paid-at: uint
  }
)

(define-map ip-ownership-history
  { ip-id: uint, transfer-id: uint }
  {
    from: principal,
    to: principal,
    transferred-at: uint,
    consideration: uint
  }
)

(define-public (register-ip
    (ip-type uint)
    (title (string-ascii 100))
    (description (string-ascii 200))
    (registration-hash (buff 32))
    (duration uint)
    (royalty-rate uint)
  )
  (let
    (
      (owner tx-sender)
      (ip-id (+ (var-get total-ip-assets) u1))
      (expires-at (+ burn-block-height duration))
    )
    (map-set ip-assets ip-id {
      ip-id: ip-id,
      owner: owner,
      ip-type: ip-type,
      title: title,
      description: description,
      registration-hash: registration-hash,
      registered-at: burn-block-height,
      expires-at: expires-at,
      available-for-licensing: true,
      royalty-rate: royalty-rate
    })
    (var-set total-ip-assets ip-id)
    (ok ip-id)
  )
)

(define-public (create-license
    (ip-id uint)
    (licensee principal)
    (duration uint)
    (exclusive bool)
    (territory (string-ascii 100))
  )
  (let
    (
      (ip-asset (unwrap! (map-get? ip-assets ip-id) ERR_NOT_FOUND))
      (licensor tx-sender)
      (license-id (+ (var-get total-licenses) u1))
      (end-date (+ burn-block-height duration))
    )
    (asserts! (is-eq (get owner ip-asset) licensor) ERR_UNAUTHORIZED)
    (asserts! (get available-for-licensing ip-asset) ERR_NOT_FOUND)
    
    (map-set licenses license-id {
      license-id: license-id,
      ip-id: ip-id,
      licensor: licensor,
      licensee: licensee,
      royalty-rate: (get royalty-rate ip-asset),
      start-date: burn-block-height,
      end-date: end-date,
      exclusive: exclusive,
      territory: territory,
      active: true
    })
    (var-set total-licenses license-id)
    (ok license-id)
  )
)

(define-public (pay-royalty
    (license-id uint)
    (amount uint)
    (period (string-ascii 50))
  )
  (let
    (
      (license (unwrap! (map-get? licenses license-id) ERR_NOT_FOUND))
      (payer tx-sender)
      (payment-id (+ (var-get total-royalty-payments) u1))
    )
    (asserts! (is-eq (get licensee license) payer) ERR_UNAUTHORIZED)
    (asserts! (get active license) ERR_NOT_FOUND)
    
    (map-set royalty-payments payment-id {
      payment-id: payment-id,
      license-id: license-id,
      payer: payer,
      payee: (get licensor license),
      amount: amount,
      period: period,
      paid-at: burn-block-height
    })
    (var-set total-royalty-payments payment-id)
    (ok payment-id)
  )
)

(define-public (transfer-ip-ownership
    (ip-id uint)
    (new-owner principal)
    (transfer-id uint)
    (consideration uint)
  )
  (let
    (
      (ip-asset (unwrap! (map-get? ip-assets ip-id) ERR_NOT_FOUND))
      (current-owner tx-sender)
    )
    (asserts! (is-eq (get owner ip-asset) current-owner) ERR_UNAUTHORIZED)
    
    (map-set ip-assets ip-id
      (merge ip-asset { owner: new-owner }))
    
    (map-set ip-ownership-history { ip-id: ip-id, transfer-id: transfer-id } {
      from: current-owner,
      to: new-owner,
      transferred-at: burn-block-height,
      consideration: consideration
    })
    (ok true)
  )
)

(define-public (revoke-license (license-id uint))
  (let
    (
      (license (unwrap! (map-get? licenses license-id) ERR_NOT_FOUND))
      (licensor tx-sender)
    )
    (asserts! (is-eq (get licensor license) licensor) ERR_UNAUTHORIZED)
    (map-set licenses license-id
      (merge license { active: false }))
    (ok true)
  )
)

(define-read-only (get-ip-asset (ip-id uint))
  (ok (map-get? ip-assets ip-id))
)

(define-read-only (get-license (license-id uint))
  (ok (map-get? licenses license-id))
)

(define-read-only (get-royalty-payment (payment-id uint))
  (ok (map-get? royalty-payments payment-id))
)

(define-read-only (get-ownership-history (ip-id uint) (transfer-id uint))
  (ok (map-get? ip-ownership-history { ip-id: ip-id, transfer-id: transfer-id }))
)

(define-read-only (get-statistics)
  (ok {
    total-ip-assets: (var-get total-ip-assets),
    total-licenses: (var-get total-licenses),
    total-royalty-payments: (var-get total-royalty-payments)
  })
)

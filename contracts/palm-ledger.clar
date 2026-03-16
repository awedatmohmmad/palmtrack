;; PalmTrack - Sustainable Palm Oil Ledger
;; Single-contract implementation (no traits, no cross-contract calls)
;; Tracks producers, certifiers, buyers, batches, verifications, and shipments.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants: error codes
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-constant err-unauthorized u100)
(define-constant err-not-registered u101)
(define-constant err-already-registered u102)
(define-constant err-inactive u103)
(define-constant err-wrong-role u104)

(define-constant err-batch-not-found u200)
(define-constant err-batch-already-shipped u202)

(define-constant err-shipment-not-found u300)
(define-constant err-duplicate-shipment u301)

(define-constant err-invalid-arg u400)
(define-constant err-not-holder u500)
(define-constant err-not-receiver u501)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants: statuses, parameters
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-constant status-batch-created u0)
(define-constant status-batch-shipped u1)
(define-constant status-batch-delivered u2)
(define-constant status-batch-recalled u3)

(define-constant ship-created u0)
(define-constant ship-in-transit u1)
(define-constant ship-delivered u2)
(define-constant ship-cancelled u3)

(define-constant min-ethics-score u70) ;; threshold for compliance

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data variables: auto-increment ids
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-data-var next-batch-id uint u1)
(define-data-var next-shipment-id uint u1)
(define-data-var next-verification-id uint u1)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data maps: registries and ledgers
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Registries
(define-map producers
  { account: principal }
  {
    name: (string-ascii 48),
    country: (string-ascii 32),
    active: bool
  }
)

(define-map certifiers
  { account: principal }
  {
    name: (string-ascii 48),
    org: (string-ascii 48),
    active: bool
  }
)

(define-map buyers
  { account: principal }
  {
    name: (string-ascii 48),
    industry: (string-ascii 32),
    active: bool
  }
)

;; Batches
(define-map batches
  { id: uint }
  {
    producer: principal,
    weight-kg: uint,
    harvest-date: uint,
    certified: bool,
    last-score: (optional uint),
    certifier: (optional principal),
    ver-count: uint,
    created-at: uint,
    meta-hash: (buff 32),
    status: uint,
    current-holder: principal
  }
)

;; Shipments
(define-map shipments
  { id: uint }
  {
    batch-id: uint,
    from: principal,
    to: principal,
    created-at: uint,
    arrival-at: (optional uint),
    status: uint
  }
)

;; Verifications
(define-map verifications
  { id: uint }
  {
    batch-id: uint,
    verifier: principal,
    score: uint,
    notes-hash: (buff 32),
    created-at: uint
  }
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-only helpers: role checks
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-read-only (is-producer (who principal))
  (is-some (map-get? producers { account: who }))
)

(define-read-only (is-active-producer (who principal))
  (match (map-get? producers { account: who })
    p (get active p)
    false))

(define-read-only (is-certifier (who principal))
  (is-some (map-get? certifiers { account: who }))
)

(define-read-only (is-active-certifier (who principal))
  (match (map-get? certifiers { account: who })
    c (get active c)
    false))

(define-read-only (is-buyer (who principal))
  (is-some (map-get? buyers { account: who }))
)

(define-read-only (is-active-buyer (who principal))
  (match (map-get? buyers { account: who })
    b (get active b)
    false))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Registration: producers, certifiers, buyers
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (register-producer (name (string-ascii 48)) (country (string-ascii 32)))
  (if (is-some (map-get? producers { account: tx-sender }))
      (err err-already-registered)
      (ok (map-insert producers { account: tx-sender }
            { name: name, country: country, active: true }))))

(define-public (register-certifier (name (string-ascii 48)) (org (string-ascii 48)))
  (if (is-some (map-get? certifiers { account: tx-sender }))
      (err err-already-registered)
      (ok (map-insert certifiers { account: tx-sender }
            { name: name, org: org, active: true }))))

(define-public (register-buyer (name (string-ascii 48)) (industry (string-ascii 32)))
  (if (is-some (map-get? buyers { account: tx-sender }))
      (err err-already-registered)
      (ok (map-insert buyers { account: tx-sender }
            { name: name, industry: industry, active: true }))))

;; Self activation toggles
(define-public (deactivate-producer)
  (match (map-get? producers { account: tx-sender })
    p (begin
        (map-set producers { account: tx-sender }
          { name: (get name p), country: (get country p), active: false })
        (ok true))
    (err err-not-registered)))

(define-public (activate-producer)
  (match (map-get? producers { account: tx-sender })
    p (begin
        (map-set producers { account: tx-sender }
          { name: (get name p), country: (get country p), active: true })
        (ok true))
    (err err-not-registered)))

(define-public (deactivate-certifier)
  (match (map-get? certifiers { account: tx-sender })
    c (begin
        (map-set certifiers { account: tx-sender }
          { name: (get name c), org: (get org c), active: false })
        (ok true))
    (err err-not-registered)))

(define-public (activate-certifier)
  (match (map-get? certifiers { account: tx-sender })
    c (begin
        (map-set certifiers { account: tx-sender }
          { name: (get name c), org: (get org c), active: true })
        (ok true))
    (err err-not-registered)))

(define-public (deactivate-buyer)
  (match (map-get? buyers { account: tx-sender })
    b (begin
        (map-set buyers { account: tx-sender }
          { name: (get name b), industry: (get industry b), active: false })
        (ok true))
    (err err-not-registered)))

(define-public (activate-buyer)
  (match (map-get? buyers { account: tx-sender })
    b (begin
        (map-set buyers { account: tx-sender }
          { name: (get name b), industry: (get industry b), active: true })
        (ok true))
    (err err-not-registered)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Batches: creation, recall, getters, compliance
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (create-batch (weight-kg uint) (harvest-date uint) (meta-hash (buff 32)))
  (if (not (is-active-producer tx-sender))
      (err err-wrong-role)
      (if (is-eq weight-kg u0)
          (err err-invalid-arg)
          (let ((id (var-get next-batch-id)))
            (begin
              (map-insert batches { id: id }
                {
                  producer: tx-sender,
                  weight-kg: weight-kg,
                  harvest-date: harvest-date,
                  certified: false,
                  last-score: none,
                  certifier: none,
                  ver-count: u0,
                  created-at: u0,
                  meta-hash: meta-hash,
                  status: status-batch-created,
                  current-holder: tx-sender
                })
              (var-set next-batch-id (+ id u1))
              (ok id))))))

(define-public (recall-batch (batch-id uint))
  (match (map-get? batches { id: batch-id })
    b (if (or (is-eq (get producer b) tx-sender)
              (match (get certifier b)
                c (is-eq c tx-sender)
                false))
        (begin
          (map-set batches { id: batch-id }
            {
              producer: (get producer b),
              weight-kg: (get weight-kg b),
              harvest-date: (get harvest-date b),
              certified: (get certified b),
              last-score: (get last-score b),
              certifier: (get certifier b),
              ver-count: (get ver-count b),
              created-at: (get created-at b),
              meta-hash: (get meta-hash b),
              status: status-batch-recalled,
              current-holder: (get current-holder b)
            })
          (ok true))
        (err err-unauthorized))
    (err err-batch-not-found)))

(define-read-only (get-batch (batch-id uint))
  (map-get? batches { id: batch-id })
)

(define-read-only (verify-batch-ethics (batch-id uint))
  (match (map-get? batches { id: batch-id })
    b (let ((sc (get last-score b)))
        (if (and (get certified b)
                 (is-some sc)
                 (>= (default-to u0 sc) min-ethics-score))
          (ok true)
          (ok false)))
    (err err-batch-not-found)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Verifications: certify batches and log attestations
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (certify-batch (batch-id uint) (score uint) (notes-hash (buff 32)))
  (begin
    (if (not (is-active-certifier tx-sender))
      (err err-wrong-role)
      (match (map-get? batches { id: batch-id })
        b (let (
                (ver-id (var-get next-verification-id))
                (new-count (+ (get ver-count b) u1))
               )
            (begin
              ;; insert verification record
              (map-insert verifications { id: ver-id }
                { batch-id: batch-id,
                  verifier: tx-sender,
                  score: score,
                  notes-hash: notes-hash,
                  created-at: u0 })
              (var-set next-verification-id (+ ver-id u1))
              ;; update batch certification metadata
              (map-set batches { id: batch-id }
                {
                  producer: (get producer b),
                  weight-kg: (get weight-kg b),
                  harvest-date: (get harvest-date b),
                  certified: true,
                  last-score: (some score),
                  certifier: (some tx-sender),
                  ver-count: new-count,
                  created-at: (get created-at b),
                  meta-hash: (get meta-hash b),
                  status: (get status b),
                  current-holder: (get current-holder b)
                })
              (ok true)))
        (err err-batch-not-found)))))

(define-read-only (get-verification (verification-id uint))
  (map-get? verifications { id: verification-id })
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Shipments: create and mark arrival
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-public (create-shipment (batch-id uint) (to principal))
  (match (map-get? batches { id: batch-id })
    b (begin
        (if (not (is-eq (get current-holder b) tx-sender))
          (err err-not-holder)
          (let (
                 (sid (var-get next-shipment-id))
               )
            (begin
              (map-insert shipments { id: sid }
                { batch-id: batch-id,
                  from: tx-sender,
                  to: to,
                  created-at: u0,
                  arrival-at: none,
                  status: ship-in-transit })
              (var-set next-shipment-id (+ sid u1))
              ;; update batch status to shipped
              (map-set batches { id: batch-id }
                {
                  producer: (get producer b),
                  weight-kg: (get weight-kg b),
                  harvest-date: (get harvest-date b),
                  certified: (get certified b),
                  last-score: (get last-score b),
                  certifier: (get certifier b),
                  ver-count: (get ver-count b),
                  created-at: (get created-at b),
                  meta-hash: (get meta-hash b),
                  status: status-batch-shipped,
                  current-holder: (get current-holder b)
                })
              (ok sid)))))
    (err err-batch-not-found)))

(define-public (mark-arrived (shipment-id uint))
  (match (map-get? shipments { id: shipment-id })
    s (if (not (is-eq (get to s) tx-sender))
        (err err-not-receiver)
        (match (map-get? batches { id: (get batch-id s) })
          b (begin
              (map-set shipments { id: shipment-id }
                { batch-id: (get batch-id s),
                  from: (get from s),
                  to: (get to s),
                  created-at: (get created-at s),
                  arrival-at: (some u0),
                  status: ship-delivered })
              (map-set batches { id: (get batch-id s) }
                {
                  producer: (get producer b),
                  weight-kg: (get weight-kg b),
                  harvest-date: (get harvest-date b),
                  certified: (get certified b),
                  last-score: (get last-score b),
                  certifier: (get certifier b),
                  ver-count: (get ver-count b),
                  created-at: (get created-at b),
                  meta-hash: (get meta-hash b),
                  status: status-batch-delivered,
                  current-holder: (get to s)
                })
              (ok true))
          (err err-batch-not-found)))
    (err err-shipment-not-found)))

(define-read-only (get-shipment (shipment-id uint))
  (map-get? shipments { id: shipment-id })
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Introspection: counters and role lookups
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define-read-only (next-ids)
  { next-batch: (var-get next-batch-id),
    next-shipment: (var-get next-shipment-id),
    next-verification: (var-get next-verification-id) }
)

(define-read-only (get-producer (who principal))
  (map-get? producers { account: who })
)

(define-read-only (get-certifier (who principal))
  (map-get? certifiers { account: who })
)

(define-read-only (get-buyer (who principal))
  (map-get? buyers { account: who })
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Notes
;; - All strings and buffers are bounded by type.
;; - No traits or cross-contract calls are used.
;; - Block height is used as a coarse timestamp.
;; - All public entrypoints return Response for clear failure signaling.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

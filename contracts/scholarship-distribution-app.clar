(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_ALREADY_EXISTS (err u104))
(define-constant ERR_INVALID_STATUS (err u105))
(define-constant ERR_ALREADY_ALLOCATED (err u106))
(define-constant ERR_NOT_ELIGIBLE (err u107))

(define-data-var next-scholarship-id uint u1)
(define-data-var next-recipient-id uint u1)

(define-map scholarships
  { scholarship-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    total-amount: uint,
    allocated-amount: uint,
    creator: principal,
    is-active: bool,
    application-deadline: uint,
    max-recipients: uint,
    current-recipients: uint
  }
)

(define-map recipients
  { recipient-id: uint }
  {
    wallet: principal,
    name: (string-ascii 50),
    gpa: uint,
    financial-need-score: uint,
    is-verified: bool,
    status: (string-ascii 20)
  }
)

(define-map scholarship-allocations
  { scholarship-id: uint, recipient-id: uint }
  {
    amount: uint,
    allocated-at: uint,
    is-distributed: bool,
    distributed-at: (optional uint)
  }
)

(define-map scholarship-applications
  { scholarship-id: uint, recipient-id: uint }
  {
    applied-at: uint,
    status: (string-ascii 20),
    eligibility-score: uint
  }
)

(define-map admin-permissions
  { admin: principal }
  { can-verify: bool, can-allocate: bool }
)

(define-public (create-scholarship (name (string-ascii 50)) (description (string-ascii 200)) (total-amount uint) (application-deadline uint) (max-recipients uint))
  (let ((scholarship-id (var-get next-scholarship-id)))
    (asserts! (> total-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> max-recipients u0) ERR_INVALID_AMOUNT)
    (asserts! (> application-deadline stacks-block-height) ERR_INVALID_STATUS)
    
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    
    (map-set scholarships
      { scholarship-id: scholarship-id }
      {
        name: name,
        description: description,
        total-amount: total-amount,
        allocated-amount: u0,
        creator: tx-sender,
        is-active: true,
        application-deadline: application-deadline,
        max-recipients: max-recipients,
        current-recipients: u0
      }
    )
    
    (var-set next-scholarship-id (+ scholarship-id u1))
    (ok scholarship-id)
  )
)

(define-public (register-recipient (name (string-ascii 50)) (gpa uint) (financial-need-score uint))
  (let ((recipient-id (var-get next-recipient-id)))
    (asserts! (and (>= gpa u0) (<= gpa u400)) ERR_INVALID_AMOUNT)
    (asserts! (and (>= financial-need-score u1) (<= financial-need-score u10)) ERR_INVALID_AMOUNT)
    
    (map-set recipients
      { recipient-id: recipient-id }
      {
        wallet: tx-sender,
        name: name,
        gpa: gpa,
        financial-need-score: financial-need-score,
        is-verified: false,
        status: "pending"
      }
    )
    
    (var-set next-recipient-id (+ recipient-id u1))
    (ok recipient-id)
  )
)

(define-public (verify-recipient (recipient-id uint))
  (let ((recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND)))
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (default-to false (get can-verify (map-get? admin-permissions { admin: tx-sender })))) ERR_UNAUTHORIZED)
    
    (map-set recipients
      { recipient-id: recipient-id }
      (merge recipient { is-verified: true, status: "verified" })
    )
    (ok true)
  )
)

(define-public (apply-for-scholarship (scholarship-id uint) (recipient-id uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq (get wallet recipient) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (get is-verified recipient) ERR_NOT_ELIGIBLE)
    (asserts! (get is-active scholarship) ERR_INVALID_STATUS)
    (asserts! (<= stacks-block-height (get application-deadline scholarship)) ERR_INVALID_STATUS)
    (asserts! (is-none (map-get? scholarship-applications { scholarship-id: scholarship-id, recipient-id: recipient-id })) ERR_ALREADY_EXISTS)
    
    (let ((eligibility-score (calculate-eligibility-score (get gpa recipient) (get financial-need-score recipient))))
      (map-set scholarship-applications
        { scholarship-id: scholarship-id, recipient-id: recipient-id }
        {
          applied-at: stacks-block-height,
          status: "pending",
          eligibility-score: eligibility-score
        }
      )
      (ok true)
    )
  )
)

(define-public (allocate-scholarship (scholarship-id uint) (recipient-id uint) (amount uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
    (application (unwrap! (map-get? scholarship-applications { scholarship-id: scholarship-id, recipient-id: recipient-id }) ERR_NOT_FOUND))
  )
    (asserts! (or (is-eq tx-sender (get creator scholarship)) (is-eq tx-sender CONTRACT_OWNER) (default-to false (get can-allocate (map-get? admin-permissions { admin: tx-sender })))) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= (+ (get allocated-amount scholarship) amount) (get total-amount scholarship)) ERR_INSUFFICIENT_FUNDS)
    (asserts! (< (get current-recipients scholarship) (get max-recipients scholarship)) ERR_INVALID_STATUS)
    (asserts! (is-none (map-get? scholarship-allocations { scholarship-id: scholarship-id, recipient-id: recipient-id })) ERR_ALREADY_ALLOCATED)
    
    (map-set scholarship-allocations
      { scholarship-id: scholarship-id, recipient-id: recipient-id }
      {
        amount: amount,
        allocated-at: stacks-block-height,
        is-distributed: false,
        distributed-at: none
      }
    )
    
    (map-set scholarships
      { scholarship-id: scholarship-id }
      (merge scholarship {
        allocated-amount: (+ (get allocated-amount scholarship) amount),
        current-recipients: (+ (get current-recipients scholarship) u1)
      })
    )
    
    (map-set scholarship-applications
      { scholarship-id: scholarship-id, recipient-id: recipient-id }
      (merge application { status: "approved" })
    )
    
    (ok true)
  )
)

(define-public (distribute-scholarship (scholarship-id uint) (recipient-id uint))
  (let (
    (allocation (unwrap! (map-get? scholarship-allocations { scholarship-id: scholarship-id, recipient-id: recipient-id }) ERR_NOT_FOUND))
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
  )
    (asserts! (not (get is-distributed allocation)) ERR_INVALID_STATUS)
    
    (try! (as-contract (stx-transfer? (get amount allocation) tx-sender (get wallet recipient))))
    
    (map-set scholarship-allocations
      { scholarship-id: scholarship-id, recipient-id: recipient-id }
      (merge allocation {
        is-distributed: true,
        distributed-at: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

(define-public (add-admin (admin principal) (can-verify bool) (can-allocate bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set admin-permissions
      { admin: admin }
      { can-verify: can-verify, can-allocate: can-allocate }
    )
    (ok true)
  )
)

(define-public (deactivate-scholarship (scholarship-id uint))
  (let ((scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get creator scholarship)) ERR_UNAUTHORIZED)
    
    (map-set scholarships
      { scholarship-id: scholarship-id }
      (merge scholarship { is-active: false })
    )
    (ok true)
  )
)

(define-read-only (get-scholarship (scholarship-id uint))
  (map-get? scholarships { scholarship-id: scholarship-id })
)

(define-read-only (get-recipient (recipient-id uint))
  (map-get? recipients { recipient-id: recipient-id })
)

(define-read-only (get-allocation (scholarship-id uint) (recipient-id uint))
  (map-get? scholarship-allocations { scholarship-id: scholarship-id, recipient-id: recipient-id })
)

(define-read-only (get-application (scholarship-id uint) (recipient-id uint))
  (map-get? scholarship-applications { scholarship-id: scholarship-id, recipient-id: recipient-id })
)

(define-read-only (get-scholarship-stats (scholarship-id uint))
  (let ((scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND)))
    (ok {
      total-amount: (get total-amount scholarship),
      allocated-amount: (get allocated-amount scholarship),
      remaining-amount: (- (get total-amount scholarship) (get allocated-amount scholarship)),
      current-recipients: (get current-recipients scholarship),
      max-recipients: (get max-recipients scholarship),
      is-active: (get is-active scholarship)
    })
  )
)

(define-private (calculate-eligibility-score (gpa uint) (financial-need-score uint))
  (+ (* gpa u25) (* financial-need-score u10))
)

(define-read-only (get-recipient-eligibility (recipient-id uint))
  (let ((recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND)))
    (ok (calculate-eligibility-score (get gpa recipient) (get financial-need-score recipient)))
  )
)

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_ALREADY_EXISTS (err u104))
(define-constant ERR_INVALID_STATUS (err u105))
(define-constant ERR_ALREADY_ALLOCATED (err u106))
(define-constant ERR_NOT_ELIGIBLE (err u107))
(define-constant ERR_NO_MATCHES (err u108))
(define-constant ERR_MILESTONE_NOT_MET (err u109))
(define-constant ERR_MILESTONE_ALREADY_CLAIMED (err u110))
(define-constant ERR_INVALID_MILESTONE (err u111))
(define-constant ERR_DEADLINE_NOT_PASSED (err u112))
(define-constant ERR_FUNDS_ALREADY_WITHDRAWN (err u113))
(define-constant ERR_SCHOLARSHIP_NOT_EXPIRED (err u114))

(define-data-var next-scholarship-id uint u1)
(define-data-var next-recipient-id uint u1)
(define-data-var next-milestone-id uint u1)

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
    current-recipients: uint,
    min-gpa: uint,
    max-financial-need: uint,
    field-of-study: (string-ascii 30),
    priority-weight: uint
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
    status: (string-ascii 20),
    field-of-study: (string-ascii 30)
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

(define-map scholarship-milestones
  { scholarship-id: uint, milestone-id: uint }
  {
    title: (string-ascii 50),
    description: (string-ascii 100),
    required-gpa: uint,
    percentage-of-funds: uint,
    deadline-blocks: uint,
    is-active: bool
  }
)

(define-map milestone-claims
  { scholarship-id: uint, recipient-id: uint, milestone-id: uint }
  {
    current-gpa: uint,
    submitted-at: uint,
    verified-by: (optional principal),
    is-approved: bool,
    distributed-amount: uint,
    distributed-at: (optional uint)
  }
)

(define-map recipient-progress
  { scholarship-id: uint, recipient-id: uint }
  {
    total-milestones: uint,
    completed-milestones: uint,
    total-earned: uint,
    current-gpa: uint,
    last-update: uint
  }
)

(define-map scholarship-withdrawals
  { scholarship-id: uint }
  {
    withdrawn-amount: uint,
    withdrawn-at: (optional uint),
    withdrawn-by: (optional principal),
    reason: (string-ascii 50),
    is-expired: bool
  }
)

(define-map allocation-forfeitures
  { scholarship-id: uint, recipient-id: uint }
  {
    forfeited-amount: uint,
    forfeited-at: uint,
    reason: (string-ascii 100),
    returned-to-pool: bool
  }
)

(define-public (create-scholarship (name (string-ascii 50)) (description (string-ascii 200)) (total-amount uint) (application-deadline uint) (max-recipients uint) (min-gpa uint) (max-financial-need uint) (field-of-study (string-ascii 30)) (priority-weight uint))
  (let ((scholarship-id (var-get next-scholarship-id)))
    (asserts! (> total-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> max-recipients u0) ERR_INVALID_AMOUNT)
    (asserts! (> application-deadline stacks-block-height) ERR_INVALID_STATUS)
    (asserts! (<= min-gpa u400) ERR_INVALID_AMOUNT)
    (asserts! (and (>= max-financial-need u1) (<= max-financial-need u10)) ERR_INVALID_AMOUNT)
    (asserts! (and (>= priority-weight u1) (<= priority-weight u10)) ERR_INVALID_AMOUNT)
    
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
        current-recipients: u0,
        min-gpa: min-gpa,
        max-financial-need: max-financial-need,
        field-of-study: field-of-study,
        priority-weight: priority-weight
      }
    )
    
    (var-set next-scholarship-id (+ scholarship-id u1))
    (ok scholarship-id)
  )
)

(define-public (register-recipient (name (string-ascii 50)) (gpa uint) (financial-need-score uint) (field-of-study (string-ascii 30)))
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
        status: "pending",
        field-of-study: field-of-study
      }
    )
    
    (var-set next-recipient-id (+ recipient-id u1))
    (ok recipient-id)
  )
)

(define-public (update-recipient-profile (recipient-id uint) (name (string-ascii 50)) (gpa uint) (financial-need-score uint) (field-of-study (string-ascii 30)))
  (let ((recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND)))
    (asserts! (is-eq (get wallet recipient) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (and (>= gpa u0) (<= gpa u400)) ERR_INVALID_AMOUNT)
    (asserts! (and (>= financial-need-score u1) (<= financial-need-score u10)) ERR_INVALID_AMOUNT)
    (map-set recipients
      { recipient-id: recipient-id }
      (merge recipient {
        name: name,
        gpa: gpa,
        financial-need-score: financial-need-score,
        field-of-study: field-of-study
      })
    )
    (ok true)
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

(define-private (calculate-match-score (scholarship-id uint) (recipient-id uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) u0))
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) u0))
  )
    (let (
      (gpa-score (if (>= (get gpa recipient) (get min-gpa scholarship)) u100 u0))
      (financial-score (if (<= (get financial-need-score recipient) (get max-financial-need scholarship)) u100 u0))
      (field-match (if (is-eq (get field-of-study recipient) (get field-of-study scholarship)) u200 u0))
      (priority-bonus (* (get priority-weight scholarship) u10))
      (deadline-bonus (if (> (get application-deadline scholarship) stacks-block-height) u50 u0))
    )
      (+ gpa-score financial-score field-match priority-bonus deadline-bonus)
    )
  )
)

(define-read-only (get-scholarship-match-score (scholarship-id uint) (recipient-id uint))
  (ok (calculate-match-score scholarship-id recipient-id))
)

(define-read-only (find-matching-scholarships (recipient-id uint))
  (let ((recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND)))
    (ok (list 
      {
        scholarship-id: u1,
        match-score: (calculate-match-score u1 recipient-id),
        is-eligible: (>= (calculate-match-score u1 recipient-id) u150)
      }
      {
        scholarship-id: u2,
        match-score: (calculate-match-score u2 recipient-id),
        is-eligible: (>= (calculate-match-score u2 recipient-id) u150)
      }
      {
        scholarship-id: u3,
        match-score: (calculate-match-score u3 recipient-id),
        is-eligible: (>= (calculate-match-score u3 recipient-id) u150)
      }
      {
        scholarship-id: u4,
        match-score: (calculate-match-score u4 recipient-id),
        is-eligible: (>= (calculate-match-score u4 recipient-id) u150)
      }
      {
        scholarship-id: u5,
        match-score: (calculate-match-score u5 recipient-id),
        is-eligible: (>= (calculate-match-score u5 recipient-id) u150)
      }
    ))
  )
)

(define-private (get-max (a uint) (b uint))
  (if (>= a b) a b)
)

(define-read-only (get-best-scholarship-match (recipient-id uint))
  (let (
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
    (score1 (calculate-match-score u1 recipient-id))
    (score2 (calculate-match-score u2 recipient-id))
    (score3 (calculate-match-score u3 recipient-id))
    (score4 (calculate-match-score u4 recipient-id))
    (score5 (calculate-match-score u5 recipient-id))
  )
    (let ((max-score (get-max (get-max (get-max (get-max score1 score2) score3) score4) score5)))
      (if (is-eq max-score score1)
        (ok { scholarship-id: u1, match-score: score1 })
        (if (is-eq max-score score2)
          (ok { scholarship-id: u2, match-score: score2 })
          (if (is-eq max-score score3)
            (ok { scholarship-id: u3, match-score: score3 })
            (if (is-eq max-score score4)
              (ok { scholarship-id: u4, match-score: score4 })
              (ok { scholarship-id: u5, match-score: score5 })
            )
          )
        )
      )
    )
  )
)

(define-read-only (check-scholarship-eligibility (scholarship-id uint) (recipient-id uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
  )
    (ok {
      meets-gpa: (>= (get gpa recipient) (get min-gpa scholarship)),
      meets-financial-need: (<= (get financial-need-score recipient) (get max-financial-need scholarship)),
      field-matches: (is-eq (get field-of-study recipient) (get field-of-study scholarship)),
      is-verified: (get is-verified recipient),
      deadline-valid: (> (get application-deadline scholarship) stacks-block-height),
      overall-eligible: (and 
        (>= (get gpa recipient) (get min-gpa scholarship))
        (<= (get financial-need-score recipient) (get max-financial-need scholarship))
        (get is-verified recipient)
        (> (get application-deadline scholarship) stacks-block-height)
      )
    })
  )
)

(define-read-only (get-scholarship-recommendations (recipient-id uint))
  (let ((recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND)))
    (asserts! (get is-verified recipient) ERR_NOT_ELIGIBLE)
    (ok (filter eligible-scholarship 
      (list 
        {scholarship-id: u1, score: (calculate-match-score u1 recipient-id)}
        {scholarship-id: u2, score: (calculate-match-score u2 recipient-id)}
        {scholarship-id: u3, score: (calculate-match-score u3 recipient-id)}
        {scholarship-id: u4, score: (calculate-match-score u4 recipient-id)}
        {scholarship-id: u5, score: (calculate-match-score u5 recipient-id)}
      )
    ))
  )
)

(define-private (eligible-scholarship (item {scholarship-id: uint, score: uint}))
  (>= (get score item) u150)
)

(define-public (create-milestone (scholarship-id uint) (title (string-ascii 50)) (description (string-ascii 100)) (required-gpa uint) (percentage-of-funds uint) (deadline-blocks uint))
  (let (
    (milestone-id (var-get next-milestone-id))
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
  )
    (asserts! (or (is-eq tx-sender (get creator scholarship)) (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
    (asserts! (<= required-gpa u400) ERR_INVALID_AMOUNT)
    (asserts! (and (> percentage-of-funds u0) (<= percentage-of-funds u100)) ERR_INVALID_AMOUNT)
    (asserts! (> deadline-blocks stacks-block-height) ERR_INVALID_STATUS)
    
    (map-set scholarship-milestones
      { scholarship-id: scholarship-id, milestone-id: milestone-id }
      {
        title: title,
        description: description,
        required-gpa: required-gpa,
        percentage-of-funds: percentage-of-funds,
        deadline-blocks: deadline-blocks,
        is-active: true
      }
    )
    
    (var-set next-milestone-id (+ milestone-id u1))
    (ok milestone-id)
  )
)

(define-public (submit-milestone-claim (scholarship-id uint) (recipient-id uint) (milestone-id uint) (current-gpa uint))
  (let (
    (milestone (unwrap! (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: milestone-id }) ERR_NOT_FOUND))
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
    (allocation (unwrap! (map-get? scholarship-allocations { scholarship-id: scholarship-id, recipient-id: recipient-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq (get wallet recipient) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (get is-active milestone) ERR_INVALID_STATUS)
    (asserts! (<= stacks-block-height (get deadline-blocks milestone)) ERR_INVALID_STATUS)
    (asserts! (>= current-gpa (get required-gpa milestone)) ERR_MILESTONE_NOT_MET)
    (asserts! (is-none (map-get? milestone-claims { scholarship-id: scholarship-id, recipient-id: recipient-id, milestone-id: milestone-id })) ERR_MILESTONE_ALREADY_CLAIMED)
    
    (map-set milestone-claims
      { scholarship-id: scholarship-id, recipient-id: recipient-id, milestone-id: milestone-id }
      {
        current-gpa: current-gpa,
        submitted-at: stacks-block-height,
        verified-by: none,
        is-approved: false,
        distributed-amount: u0,
        distributed-at: none
      }
    )
    (ok true)
  )
)

(define-public (verify-milestone-claim (scholarship-id uint) (recipient-id uint) (milestone-id uint))
  (let (
    (claim (unwrap! (map-get? milestone-claims { scholarship-id: scholarship-id, recipient-id: recipient-id, milestone-id: milestone-id }) ERR_NOT_FOUND))
    (milestone (unwrap! (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: milestone-id }) ERR_NOT_FOUND))
    (allocation (unwrap! (map-get? scholarship-allocations { scholarship-id: scholarship-id, recipient-id: recipient-id }) ERR_NOT_FOUND))
  )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (default-to false (get can-verify (map-get? admin-permissions { admin: tx-sender })))) ERR_UNAUTHORIZED)
    (asserts! (not (get is-approved claim)) ERR_MILESTONE_ALREADY_CLAIMED)
    
    (let ((distribution-amount (/ (* (get amount allocation) (get percentage-of-funds milestone)) u100)))
      (map-set milestone-claims
        { scholarship-id: scholarship-id, recipient-id: recipient-id, milestone-id: milestone-id }
        (merge claim {
          verified-by: (some tx-sender),
          is-approved: true,
          distributed-amount: distribution-amount
        })
      )
      (ok distribution-amount)
    )
  )
)

(define-public (distribute-milestone-reward (scholarship-id uint) (recipient-id uint) (milestone-id uint))
  (let (
    (claim (unwrap! (map-get? milestone-claims { scholarship-id: scholarship-id, recipient-id: recipient-id, milestone-id: milestone-id }) ERR_NOT_FOUND))
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
  )
    (asserts! (get is-approved claim) ERR_MILESTONE_NOT_MET)
    (asserts! (is-none (get distributed-at claim)) ERR_MILESTONE_ALREADY_CLAIMED)
    
    (try! (as-contract (stx-transfer? (get distributed-amount claim) tx-sender (get wallet recipient))))
    
    (map-set milestone-claims
      { scholarship-id: scholarship-id, recipient-id: recipient-id, milestone-id: milestone-id }
      (merge claim { distributed-at: (some stacks-block-height) })
    )
    
    (let ((progress (default-to 
      { total-milestones: u1, completed-milestones: u0, total-earned: u0, current-gpa: u0, last-update: stacks-block-height }
      (map-get? recipient-progress { scholarship-id: scholarship-id, recipient-id: recipient-id }))))
      
      (map-set recipient-progress
        { scholarship-id: scholarship-id, recipient-id: recipient-id }
        {
          total-milestones: (get total-milestones progress),
          completed-milestones: (+ (get completed-milestones progress) u1),
          total-earned: (+ (get total-earned progress) (get distributed-amount claim)),
          current-gpa: (get current-gpa claim),
          last-update: stacks-block-height
        }
      )
    )
    (ok true)
  )
)

(define-public (deactivate-milestone (scholarship-id uint) (milestone-id uint))
  (let (
    (milestone (unwrap! (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: milestone-id }) ERR_NOT_FOUND))
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get creator scholarship)) ERR_UNAUTHORIZED)
    
    (map-set scholarship-milestones
      { scholarship-id: scholarship-id, milestone-id: milestone-id }
      (merge milestone { is-active: false })
    )
    (ok true)
  )
)

(define-read-only (get-milestone (scholarship-id uint) (milestone-id uint))
  (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: milestone-id })
)

(define-read-only (get-milestone-claim (scholarship-id uint) (recipient-id uint) (milestone-id uint))
  (map-get? milestone-claims { scholarship-id: scholarship-id, recipient-id: recipient-id, milestone-id: milestone-id })
)

(define-read-only (get-recipient-progress (scholarship-id uint) (recipient-id uint))
  (map-get? recipient-progress { scholarship-id: scholarship-id, recipient-id: recipient-id })
)

(define-read-only (get-milestone-status (scholarship-id uint) (recipient-id uint) (milestone-id uint))
  (let (
    (milestone (unwrap! (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: milestone-id }) ERR_NOT_FOUND))
    (claim (map-get? milestone-claims { scholarship-id: scholarship-id, recipient-id: recipient-id, milestone-id: milestone-id }))
  )
    (ok {
      milestone-active: (get is-active milestone),
      deadline-valid: (> (get deadline-blocks milestone) stacks-block-height),
      claim-submitted: (is-some claim),
      is-approved: (if (is-some claim) (get is-approved (unwrap-panic claim)) false),
      is-distributed: (if (is-some claim) (is-some (get distributed-at (unwrap-panic claim))) false),
      required-gpa: (get required-gpa milestone),
      reward-percentage: (get percentage-of-funds milestone)
    })
  )
)

(define-read-only (get-available-milestones (scholarship-id uint))
  (ok (list
    {
      milestone-id: u1,
      is-active: (default-to false (get is-active (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: u1 }))),
      title: (default-to "" (get title (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: u1 })))
    }
    {
      milestone-id: u2,
      is-active: (default-to false (get is-active (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: u2 }))),
      title: (default-to "" (get title (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: u2 })))
    }
    {
      milestone-id: u3,
      is-active: (default-to false (get is-active (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: u3 }))),
      title: (default-to "" (get title (map-get? scholarship-milestones { scholarship-id: scholarship-id, milestone-id: u3 })))
    }
  ))
)

(define-public (withdraw-unallocated-funds (scholarship-id uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
    (withdrawal (map-get? scholarship-withdrawals { scholarship-id: scholarship-id }))
  )
    (asserts! (is-eq tx-sender (get creator scholarship)) ERR_UNAUTHORIZED)
    (asserts! (> stacks-block-height (get application-deadline scholarship)) ERR_DEADLINE_NOT_PASSED)
    (asserts! (is-none (get withdrawn-at withdrawal)) ERR_FUNDS_ALREADY_WITHDRAWN)
    
    (let ((unallocated-funds (- (get total-amount scholarship) (get allocated-amount scholarship))))
      (asserts! (> unallocated-funds u0) ERR_INSUFFICIENT_FUNDS)
      
      (try! (as-contract (stx-transfer? unallocated-funds tx-sender (get creator scholarship))))
      
      (map-set scholarship-withdrawals
        { scholarship-id: scholarship-id }
        {
          withdrawn-amount: unallocated-funds,
          withdrawn-at: (some stacks-block-height),
          withdrawn-by: (some tx-sender),
          reason: "unallocated-after-deadline",
          is-expired: false
        }
      )
      (ok unallocated-funds)
    )
  )
)

(define-public (forfeit-allocation (scholarship-id uint) (recipient-id uint) (reason (string-ascii 100)))
  (let (
    (allocation (unwrap! (map-get? scholarship-allocations { scholarship-id: scholarship-id, recipient-id: recipient-id }) ERR_NOT_FOUND))
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get wallet recipient)) ERR_UNAUTHORIZED)
    (asserts! (not (get is-distributed allocation)) ERR_INVALID_STATUS)
    (asserts! (is-none (map-get? allocation-forfeitures { scholarship-id: scholarship-id, recipient-id: recipient-id })) ERR_ALREADY_EXISTS)
    
    (map-set allocation-forfeitures
      { scholarship-id: scholarship-id, recipient-id: recipient-id }
      {
        forfeited-amount: (get amount allocation),
        forfeited-at: stacks-block-height,
        reason: reason,
        returned-to-pool: false
      }
    )
    
    (map-set scholarships
      { scholarship-id: scholarship-id }
      (merge scholarship {
        allocated-amount: (- (get allocated-amount scholarship) (get amount allocation)),
        current-recipients: (- (get current-recipients scholarship) u1)
      })
    )
    (ok true)
  )
)

(define-public (recover-expired-funds (scholarship-id uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
    (withdrawal (map-get? scholarship-withdrawals { scholarship-id: scholarship-id }))
  )
    (asserts! (is-eq tx-sender (get creator scholarship)) ERR_UNAUTHORIZED)
    (asserts! (> stacks-block-height (+ (get application-deadline scholarship) u4320)) ERR_SCHOLARSHIP_NOT_EXPIRED)
    (asserts! (is-none (get withdrawn-at withdrawal)) ERR_FUNDS_ALREADY_WITHDRAWN)
    
    (let ((remaining-funds (- (get total-amount scholarship) (get allocated-amount scholarship))))
      (asserts! (> remaining-funds u0) ERR_INSUFFICIENT_FUNDS)
      
      (try! (as-contract (stx-transfer? remaining-funds tx-sender (get creator scholarship))))
      
      (map-set scholarship-withdrawals
        { scholarship-id: scholarship-id }
        {
          withdrawn-amount: remaining-funds,
          withdrawn-at: (some stacks-block-height),
          withdrawn-by: (some tx-sender),
          reason: "expired-scholarship",
          is-expired: true
        }
      )
      
      (map-set scholarships
        { scholarship-id: scholarship-id }
        (merge scholarship { is-active: false })
      )
      (ok remaining-funds)
    )
  )
)

(define-public (reclaim-forfeited-funds (scholarship-id uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get creator scholarship)) ERR_UNAUTHORIZED)
    
    (let (
      (forfeiture1 (map-get? allocation-forfeitures { scholarship-id: scholarship-id, recipient-id: u1 }))
      (forfeiture2 (map-get? allocation-forfeitures { scholarship-id: scholarship-id, recipient-id: u2 }))
      (forfeiture3 (map-get? allocation-forfeitures { scholarship-id: scholarship-id, recipient-id: u3 }))
    )
      (let (
        (total-forfeited (+ 
          (if (is-some forfeiture1) 
            (if (not (get returned-to-pool (unwrap-panic forfeiture1))) (get forfeited-amount (unwrap-panic forfeiture1)) u0) 
            u0)
          (+ 
            (if (is-some forfeiture2) 
              (if (not (get returned-to-pool (unwrap-panic forfeiture2))) (get forfeited-amount (unwrap-panic forfeiture2)) u0) 
              u0)
            (if (is-some forfeiture3) 
              (if (not (get returned-to-pool (unwrap-panic forfeiture3))) (get forfeited-amount (unwrap-panic forfeiture3)) u0) 
              u0)
          )
        ))
      )
        (asserts! (> total-forfeited u0) ERR_INSUFFICIENT_FUNDS)
        
        (try! (as-contract (stx-transfer? total-forfeited tx-sender (get creator scholarship))))
        
        (if (is-some forfeiture1)
          (map-set allocation-forfeitures
            { scholarship-id: scholarship-id, recipient-id: u1 }
            (merge (unwrap-panic forfeiture1) { returned-to-pool: true }))
          true)
        
        (if (is-some forfeiture2)
          (map-set allocation-forfeitures
            { scholarship-id: scholarship-id, recipient-id: u2 }
            (merge (unwrap-panic forfeiture2) { returned-to-pool: true }))
          true)
        
        (if (is-some forfeiture3)
          (map-set allocation-forfeitures
            { scholarship-id: scholarship-id, recipient-id: u3 }
            (merge (unwrap-panic forfeiture3) { returned-to-pool: true }))
          true)
        
        (ok total-forfeited)
      )
    )
  )
)

(define-public (emergency-withdraw (scholarship-id uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
    (withdrawal (map-get? scholarship-withdrawals { scholarship-id: scholarship-id }))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-none (get withdrawn-at withdrawal)) ERR_FUNDS_ALREADY_WITHDRAWN)
    
    (let ((contract-balance (- (get total-amount scholarship) (get allocated-amount scholarship))))
      (asserts! (> contract-balance u0) ERR_INSUFFICIENT_FUNDS)
      
      (try! (as-contract (stx-transfer? contract-balance tx-sender (get creator scholarship))))
      
      (map-set scholarship-withdrawals
        { scholarship-id: scholarship-id }
        {
          withdrawn-amount: contract-balance,
          withdrawn-at: (some stacks-block-height),
          withdrawn-by: (some tx-sender),
          reason: "emergency-owner-withdrawal",
          is-expired: false
        }
      )
      
      (map-set scholarships
        { scholarship-id: scholarship-id }
        (merge scholarship { is-active: false })
      )
      (ok contract-balance)
    )
  )
)

(define-read-only (get-withdrawal-info (scholarship-id uint))
  (map-get? scholarship-withdrawals { scholarship-id: scholarship-id })
)

(define-read-only (get-forfeiture-info (scholarship-id uint) (recipient-id uint))
  (map-get? allocation-forfeitures { scholarship-id: scholarship-id, recipient-id: recipient-id })
)

(define-read-only (calculate-withdrawable-amount (scholarship-id uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
    (withdrawal (map-get? scholarship-withdrawals { scholarship-id: scholarship-id }))
  )
    (ok {
      total-amount: (get total-amount scholarship),
      allocated-amount: (get allocated-amount scholarship),
      withdrawable: (- (get total-amount scholarship) (get allocated-amount scholarship)),
      already-withdrawn: (if (is-some withdrawal) (get withdrawn-amount (unwrap-panic withdrawal)) u0),
      can-withdraw-now: (> stacks-block-height (get application-deadline scholarship)),
      is-expired: (> stacks-block-height (+ (get application-deadline scholarship) u4320))
    })
  )
)

(define-read-only (get-scholarship-fund-status (scholarship-id uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
    (withdrawal (map-get? scholarship-withdrawals { scholarship-id: scholarship-id }))
  )
    (ok {
      is-active: (get is-active scholarship),
      deadline-passed: (> stacks-block-height (get application-deadline scholarship)),
      is-expired: (> stacks-block-height (+ (get application-deadline scholarship) u4320)),
      has-withdrawals: (is-some (get withdrawn-at withdrawal)),
      unallocated-funds: (- (get total-amount scholarship) (get allocated-amount scholarship)),
      allocation-rate: (/ (* (get allocated-amount scholarship) u100) (get total-amount scholarship))
    })
  )
)

(define-public (top-up-scholarship (scholarship-id uint) (amount uint))
  (let (
    (scholarship (unwrap! (map-get? scholarships { scholarship-id: scholarship-id }) ERR_NOT_FOUND))
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (or (is-eq tx-sender (get creator scholarship)) (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
    (asserts! (get is-active scholarship) ERR_INVALID_STATUS)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set scholarships
      { scholarship-id: scholarship-id }
      (merge scholarship { total-amount: (+ (get total-amount scholarship) amount) })
    )
    (ok true)
  )
)

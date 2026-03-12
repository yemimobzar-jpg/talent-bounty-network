;; Talent Bounty Network - Decentralized Skill-Based Task Marketplace
;; A platform connecting companies with skilled contributors through blockchain-powered bounties

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-bounty-expired (err u107))
(define-constant err-bounty-not-expired (err u108))
(define-constant err-already-accepted (err u109))
(define-constant err-not-accepted (err u110))
(define-constant err-minimum-amount (err u111))
(define-constant err-too-early-to-cancel (err u112))
(define-constant err-cannot-self-accept (err u113))

;; Configuration constants
(define-constant minimum-bounty-amount u1000000) ;; 1 STX in micro-STX
(define-constant cancellation-lock-period u144) ;; ~24 hours in blocks
(define-constant platform-fee-basis-points u250) ;; 2.5% fee

;; Data Variables
(define-data-var bounty-counter uint u0)
(define-data-var submission-counter uint u0)
(define-data-var platform-treasury principal contract-owner)
(define-data-var total-bounties-created uint u0)
(define-data-var total-bounties-completed uint u0)
(define-data-var total-volume-processed uint u0)
(define-data-var paused bool false)

;; Bounty Status Types
(define-constant status-open "open")
(define-constant status-accepted "accepted")
(define-constant status-submitted "submitted")
(define-constant status-completed "completed")
(define-constant status-cancelled "cancelled")
(define-constant status-disputed "disputed")

;; Data Maps

;; Bounty structure with comprehensive tracking
(define-map bounties
  { bounty-id: uint }
  {
    company: principal,
    title: (string-ascii 256),
    description: (string-utf8 1024),
    reward-amount: uint,
    creation-height: uint,
    expiration-height: (optional uint),
    status: (string-ascii 16),
    accepted-by: (optional principal),
    acceptance-height: (optional uint),
    submission-id: (optional uint),
    completion-height: (optional uint),
    category: (string-ascii 64),
    required-skills: (string-ascii 256)
  }
)

;; Contributor profile with reputation metrics
(define-map contributors
  { contributor: principal }
  {
    registration-height: uint,
    total-submissions: uint,
    approved-submissions: uint,
    total-earnings: uint,
    reputation-score: uint,
    active-bounty-count: uint,
    bio: (string-utf8 512),
    skills: (string-ascii 256)
  }
)

;; Company profile with performance tracking
(define-map companies
  { company: principal }
  {
    registration-height: uint,
    total-bounties-posted: uint,
    total-bounties-completed: uint,
    total-amount-paid: uint,
    reputation-score: uint,
    active-bounty-count: uint,
    company-name: (string-ascii 128),
    description: (string-utf8 512)
  }
)

;; Submission structure for work proposals
(define-map submissions
  { submission-id: uint }
  {
    bounty-id: uint,
    contributor: principal,
    submission-height: uint,
    details: (string-utf8 2048),
    proof-url: (string-ascii 512),
    status: (string-ascii 16),
    review-notes: (optional (string-utf8 1024)),
    reviewed-height: (optional uint)
  }
)

;; Dispute tracking
(define-map disputes
  { bounty-id: uint }
  {
    initiator: principal,
    reason: (string-utf8 1024),
    creation-height: uint,
    resolved: bool,
    resolution: (optional (string-utf8 1024))
  }
)

;; Track contributor bounty participation
(define-map contributor-bounties
  { contributor: principal, bounty-id: uint }
  { accepted: bool, submitted: bool }
)

;; Public Functions

;; Register as a contributor
(define-public (register-contributor (bio (string-utf8 512)) (skills (string-ascii 256)))
  (let
    (
      (contributor-data (map-get? contributors { contributor: tx-sender }))
    )
    (asserts! (is-none contributor-data) err-already-exists)
    (ok (map-set contributors
      { contributor: tx-sender }
      {
        registration-height: stacks-block-height,
        total-submissions: u0,
        approved-submissions: u0,
        total-earnings: u0,
        reputation-score: u100,
        active-bounty-count: u0,
        bio: bio,
        skills: skills
      }
    ))
  )
)

;; Register as a company
(define-public (register-company (company-name (string-ascii 128)) (description (string-utf8 512)))
  (let
    (
      (company-data (map-get? companies { company: tx-sender }))
    )
    (asserts! (is-none company-data) err-already-exists)
    (ok (map-set companies
      { company: tx-sender }
      {
        registration-height: stacks-block-height,
        total-bounties-posted: u0,
        total-bounties-completed: u0,
        total-amount-paid: u0,
        reputation-score: u100,
        active-bounty-count: u0,
        company-name: company-name,
        description: description
      }
    ))
  )
)

;; Create a new bounty
(define-public (create-bounty 
    (title (string-ascii 256)) 
    (description (string-utf8 1024))
    (reward-amount uint)
    (expiration-height (optional uint))
    (category (string-ascii 64))
    (required-skills (string-ascii 256))
  )
  (let
    (
      (bounty-id (+ (var-get bounty-counter) u1))
      (company-info (default-to 
        {
          registration-height: stacks-block-height,
          total-bounties-posted: u0,
          total-bounties-completed: u0,
          total-amount-paid: u0,
          reputation-score: u100,
          active-bounty-count: u0,
          company-name: "",
          description: u""
        }
        (map-get? companies { company: tx-sender })
      ))
    )
    (asserts! (not (var-get paused)) err-unauthorized)
    (asserts! (>= reward-amount minimum-bounty-amount) err-minimum-amount)
    (try! (stx-transfer? reward-amount tx-sender (as-contract tx-sender)))
    
    (map-set bounties
      { bounty-id: bounty-id }
      {
        company: tx-sender,
        title: title,
        description: description,
        reward-amount: reward-amount,
        creation-height: stacks-block-height,
        expiration-height: expiration-height,
        status: status-open,
        accepted-by: none,
        acceptance-height: none,
        submission-id: none,
        completion-height: none,
        category: category,
        required-skills: required-skills
      }
    )
    
    (map-set companies
      { company: tx-sender }
      (merge company-info {
        total-bounties-posted: (+ (get total-bounties-posted company-info) u1),
        active-bounty-count: (+ (get active-bounty-count company-info) u1)
      })
    )
    
    (var-set bounty-counter bounty-id)
    (var-set total-bounties-created (+ (var-get total-bounties-created) u1))
    (ok bounty-id)
  )
)

;; Accept a bounty as a contributor
(define-public (accept-bounty (bounty-id uint))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) err-not-found))
      (contributor-info (unwrap! (map-get? contributors { contributor: tx-sender }) err-unauthorized))
    )
    (asserts! (not (var-get paused)) err-unauthorized)
    (asserts! (is-eq (get status bounty) status-open) err-invalid-status)
    (asserts! (not (is-eq tx-sender (get company bounty))) err-cannot-self-accept)
    
    (if (is-some (get expiration-height bounty))
      (asserts! (< stacks-block-height (unwrap-panic (get expiration-height bounty))) err-bounty-expired)
      true
    )
    
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty {
        status: status-accepted,
        accepted-by: (some tx-sender),
        acceptance-height: (some stacks-block-height)
      })
    )
    
    (map-set contributors
      { contributor: tx-sender }
      (merge contributor-info {
        active-bounty-count: (+ (get active-bounty-count contributor-info) u1)
      })
    )
    
    (map-set contributor-bounties
      { contributor: tx-sender, bounty-id: bounty-id }
      { accepted: true, submitted: false }
    )
    
    (ok true)
  )
)

;; Submit completed work for a bounty
(define-public (submit-work 
    (bounty-id uint) 
    (details (string-utf8 2048))
    (proof-url (string-ascii 512))
  )
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) err-not-found))
      (contributor-info (unwrap! (map-get? contributors { contributor: tx-sender }) err-unauthorized))
      (submission-id (+ (var-get submission-counter) u1))
    )
    (asserts! (not (var-get paused)) err-unauthorized)
    (asserts! (is-eq (get status bounty) status-accepted) err-invalid-status)
    (asserts! (is-eq (some tx-sender) (get accepted-by bounty)) err-unauthorized)
    
    (map-set submissions
      { submission-id: submission-id }
      {
        bounty-id: bounty-id,
        contributor: tx-sender,
        submission-height: stacks-block-height,
        details: details,
        proof-url: proof-url,
        status: "pending",
        review-notes: none,
        reviewed-height: none
      }
    )
    
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty {
        status: status-submitted,
        submission-id: (some submission-id)
      })
    )
    
    (map-set contributors
      { contributor: tx-sender }
      (merge contributor-info {
        total-submissions: (+ (get total-submissions contributor-info) u1)
      })
    )
    
    (map-set contributor-bounties
      { contributor: tx-sender, bounty-id: bounty-id }
      { accepted: true, submitted: true }
    )
    
    (var-set submission-counter submission-id)
    (ok submission-id)
  )
)

;; Approve submission and release payment
(define-public (approve-submission (bounty-id uint) (review-notes (optional (string-utf8 1024))))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) err-not-found))
      (submission-id (unwrap! (get submission-id bounty) err-not-found))
      (submission (unwrap! (map-get? submissions { submission-id: submission-id }) err-not-found))
      (contributor (get contributor submission))
      (contributor-info (unwrap! (map-get? contributors { contributor: contributor }) err-not-found))
      (company-info (unwrap! (map-get? companies { company: tx-sender }) err-not-found))
      (platform-fee (/ (* (get reward-amount bounty) platform-fee-basis-points) u10000))
      (contributor-payment (- (get reward-amount bounty) platform-fee))
    )
    (asserts! (not (var-get paused)) err-unauthorized)
    (asserts! (is-eq tx-sender (get company bounty)) err-unauthorized)
    (asserts! (is-eq (get status bounty) status-submitted) err-invalid-status)
    
    ;; Transfer payment to contributor
    (try! (as-contract (stx-transfer? contributor-payment tx-sender contributor)))
    
    ;; Transfer platform fee
    (try! (as-contract (stx-transfer? platform-fee tx-sender (var-get platform-treasury))))
    
    ;; Update submission
    (map-set submissions
      { submission-id: submission-id }
      (merge submission {
        status: "approved",
        review-notes: review-notes,
        reviewed-height: (some stacks-block-height)
      })
    )
    
    ;; Update bounty
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty {
        status: status-completed,
        completion-height: (some stacks-block-height)
      })
    )
    
    ;; Update contributor stats
    (map-set contributors
      { contributor: contributor }
      (merge contributor-info {
        approved-submissions: (+ (get approved-submissions contributor-info) u1),
        total-earnings: (+ (get total-earnings contributor-info) contributor-payment),
        reputation-score: (+ (get reputation-score contributor-info) u10),
        active-bounty-count: (- (get active-bounty-count contributor-info) u1)
      })
    )
    
    ;; Update company stats
    (map-set companies
      { company: tx-sender }
      (merge company-info {
        total-bounties-completed: (+ (get total-bounties-completed company-info) u1),
        total-amount-paid: (+ (get total-amount-paid company-info) (get reward-amount bounty)),
        reputation-score: (+ (get reputation-score company-info) u5),
        active-bounty-count: (- (get active-bounty-count company-info) u1)
      })
    )
    
    ;; Update global stats
    (var-set total-bounties-completed (+ (var-get total-bounties-completed) u1))
    (var-set total-volume-processed (+ (var-get total-volume-processed) (get reward-amount bounty)))
    
    (ok true)
  )
)

;; Reject submission with feedback
(define-public (reject-submission (bounty-id uint) (review-notes (string-utf8 1024)))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) err-not-found))
      (submission-id (unwrap! (get submission-id bounty) err-not-found))
      (submission (unwrap! (map-get? submissions { submission-id: submission-id }) err-not-found))
    )
    (asserts! (not (var-get paused)) err-unauthorized)
    (asserts! (is-eq tx-sender (get company bounty)) err-unauthorized)
    (asserts! (is-eq (get status bounty) status-submitted) err-invalid-status)
    
    (map-set submissions
      { submission-id: submission-id }
      (merge submission {
        status: "rejected",
        review-notes: (some review-notes),
        reviewed-height: (some stacks-block-height)
      })
    )
    
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty {
        status: status-accepted
      })
    )
    
    (ok true)
  )
)

;; Cancel a bounty and refund
(define-public (cancel-bounty (bounty-id uint))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) err-not-found))
      (company-info (unwrap! (map-get? companies { company: tx-sender }) err-not-found))
    )
    (asserts! (not (var-get paused)) err-unauthorized)
    (asserts! (is-eq tx-sender (get company bounty)) err-unauthorized)
    (asserts! (or 
      (is-eq (get status bounty) status-open)
      (is-eq (get status bounty) status-accepted)
    ) err-invalid-status)
    
    ;; Ensure minimum lock period has passed
    (asserts! (>= stacks-block-height (+ (get creation-height bounty) cancellation-lock-period)) err-too-early-to-cancel)
    
    ;; Refund to company
    (try! (as-contract (stx-transfer? (get reward-amount bounty) tx-sender (get company bounty))))
    
    ;; If accepted, update contributor stats
    (match (get accepted-by bounty)
      accepted-contributor
        (let
          (
            (contributor-info (unwrap! (map-get? contributors { contributor: accepted-contributor }) err-not-found))
          )
          (map-set contributors
            { contributor: accepted-contributor }
            (merge contributor-info {
              active-bounty-count: (- (get active-bounty-count contributor-info) u1)
            })
          )
        )
      true
    )
    
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty {
        status: status-cancelled
      })
    )
    
    (map-set companies
      { company: tx-sender }
      (merge company-info {
        active-bounty-count: (- (get active-bounty-count company-info) u1)
      })
    )
    
    (ok true)
  )
)

;; Open a dispute
(define-public (open-dispute (bounty-id uint) (reason (string-utf8 1024)))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) err-not-found))
    )
    (asserts! (not (var-get paused)) err-unauthorized)
    (asserts! (or 
      (is-eq tx-sender (get company bounty))
      (is-eq (some tx-sender) (get accepted-by bounty))
    ) err-unauthorized)
    
    (map-set disputes
      { bounty-id: bounty-id }
      {
        initiator: tx-sender,
        reason: reason,
        creation-height: stacks-block-height,
        resolved: false,
        resolution: none
      }
    )
    
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty {
        status: status-disputed
      })
    )
    
    (ok true)
  )
)

;; Administrative Functions

;; Resolve dispute (admin only)
(define-public (resolve-dispute 
    (bounty-id uint) 
    (award-to-contributor bool)
    (resolution (string-utf8 1024))
  )
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) err-not-found))
      (dispute (unwrap! (map-get? disputes { bounty-id: bounty-id }) err-not-found))
      (contributor (unwrap! (get accepted-by bounty) err-not-found))
      (contributor-info (unwrap! (map-get? contributors { contributor: contributor }) err-not-found))
      (company-info (unwrap! (map-get? companies { company: (get company bounty) }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status bounty) status-disputed) err-invalid-status)
    
    (if award-to-contributor
      (begin
        (try! (as-contract (stx-transfer? (get reward-amount bounty) tx-sender contributor)))
        (map-set contributors
          { contributor: contributor }
          (merge contributor-info {
            total-earnings: (+ (get total-earnings contributor-info) (get reward-amount bounty)),
            active-bounty-count: (- (get active-bounty-count contributor-info) u1)
          })
        )
      )
      (begin
        (try! (as-contract (stx-transfer? (get reward-amount bounty) tx-sender (get company bounty))))
        (map-set contributors
          { contributor: contributor }
          (merge contributor-info {
            active-bounty-count: (- (get active-bounty-count contributor-info) u1)
          })
        )
      )
    )
    
    (map-set disputes
      { bounty-id: bounty-id }
      (merge dispute {
        resolved: true,
        resolution: (some resolution)
      })
    )
    
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty {
        status: (if award-to-contributor status-completed status-cancelled),
        completion-height: (some stacks-block-height)
      })
    )
    
    (map-set companies
      { company: (get company bounty) }
      (merge company-info {
        active-bounty-count: (- (get active-bounty-count company-info) u1)
      })
    )
    
    (ok true)
  )
)

;; Update platform treasury address
(define-public (set-platform-treasury (new-treasury principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set platform-treasury new-treasury))
  )
)

;; Pause/unpause contract
(define-public (set-paused (new-paused bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set paused new-paused))
  )
)

;; Read-Only Functions

;; Get bounty details
(define-read-only (get-bounty (bounty-id uint))
  (map-get? bounties { bounty-id: bounty-id })
)

;; Get contributor profile
(define-read-only (get-contributor (contributor principal))
  (map-get? contributors { contributor: contributor })
)

;; Get company profile
(define-read-only (get-company (company principal))
  (map-get? companies { company: company })
)

;; Get submission details
(define-read-only (get-submission (submission-id uint))
  (map-get? submissions { submission-id: submission-id })
)

;; Get dispute information
(define-read-only (get-dispute (bounty-id uint))
  (map-get? disputes { bounty-id: bounty-id })
)

;; Get contributor bounty participation
(define-read-only (get-contributor-bounty-status (contributor principal) (bounty-id uint))
  (map-get? contributor-bounties { contributor: contributor, bounty-id: bounty-id })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  (ok {
    total-bounties-created: (var-get total-bounties-created),
    total-bounties-completed: (var-get total-bounties-completed),
    total-volume-processed: (var-get total-volume-processed),
    bounty-counter: (var-get bounty-counter),
    submission-counter: (var-get submission-counter),
    paused: (var-get paused)
  })
)

;; Get contract configuration
(define-read-only (get-config)
  (ok {
    minimum-bounty-amount: minimum-bounty-amount,
    cancellation-lock-period: cancellation-lock-period,
    platform-fee-basis-points: platform-fee-basis-points,
    platform-treasury: (var-get platform-treasury)
  })
)

;; Calculate contributor success rate
(define-read-only (get-contributor-success-rate (contributor principal))
  (match (map-get? contributors { contributor: contributor })
    contributor-data
      (let
        (
          (total (get total-submissions contributor-data))
          (approved (get approved-submissions contributor-data))
        )
        (if (> total u0)
          (ok (/ (* approved u100) total))
          (ok u0)
        )
      )
    err-not-found
  )
)

;; Calculate company completion rate
(define-read-only (get-company-completion-rate (company principal))
  (match (map-get? companies { company: company })
    company-data
      (let
        (
          (posted (get total-bounties-posted company-data))
          (completed (get total-bounties-completed company-data))
        )
        (if (> posted u0)
          (ok (/ (* completed u100) posted))
          (ok u0)
        )
      )
    err-not-found
  )
)

;; title: talent-bounty-core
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


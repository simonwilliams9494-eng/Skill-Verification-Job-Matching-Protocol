;; Career Development Pool Contract
;; Community-funded skill development and training programs with income-based repayment
;; Creates funding pools for individual skill development with transparent ROI tracking

;; Constants and Error Codes
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-POOL-NOT-FOUND (err u301))
(define-constant ERR-INSUFFICIENT-FUNDS (err u302))
(define-constant ERR-INVALID-CONTRIBUTION (err u303))
(define-constant ERR-APPLICATION-NOT-FOUND (err u304))
(define-constant ERR-REPAYMENT-NOT-DUE (err u305))
(define-constant ERR-POOL-ALREADY-EXISTS (err u306))
(define-constant ERR-INVALID-REPAYMENT-RATE (err u307))
(define-constant ERR-POOL-EXPIRED (err u308))
(define-constant ERR-FUNDING-LIMIT_EXCEEDED (err u309))

;; Pool and funding constants
(define-constant MIN-CONTRIBUTION u1000000) ;; 1 STX minimum
(define-constant MAX-FUNDING-AMOUNT u50000000000) ;; 50,000 STX maximum per pool
(define-constant MIN-REPAYMENT-RATE u5) ;; 5% minimum income share
(define-constant MAX-REPAYMENT-RATE u20) ;; 20% maximum income share
(define-constant REPAYMENT-PERIOD-MONTHS u60) ;; 5 years maximum repayment period

;; Data Structures
;; Funding pools for specific skill development programs
(define-map funding-pools
  { pool-id: uint }
  {
    creator: principal,
    skill-category: (string-ascii 50),
    program-name: (string-ascii 100),
    program-description: (string-ascii 1000),
    target-amount: uint,
    current-funding: uint,
    contributor-count: uint,
    funding-deadline: uint,
    program-duration-months: uint,
    expected-salary-increase: uint,
    repayment-rate: uint,
    pool-status: (string-ascii 20),
    creation-date: uint,
    funded-applications: uint,
    max-applicants: uint,
    success-rate: uint
  }
)

;; Community contributions to funding pools
(define-map pool-contributions
  { pool-id: uint, contributor: principal }
  {
    contribution-amount: uint,
    contribution-date: uint,
    expected-return: uint,
    return-received: uint,
    is-active: bool,
    contribution-percentage: uint,
    withdrawal-date: uint
  }
)

;; Funding applications from skill seekers
(define-map funding-applications
  { pool-id: uint, applicant: principal }
  {
    application-date: uint,
    requested-amount: uint,
    current-skill-level: uint,
    target-skill-level: uint,
    learning-plan: (string-ascii 1000),
    expected-completion: uint,
    application-status: (string-ascii 20),
    approved-amount: uint,
    disbursement-schedule: (list 12 uint),
    milestones-completed: uint,
    total-milestones: uint,
    mentor-assigned: principal,
    progress-reports: uint
  }
)

;; Training progress tracking and milestone validation
(define-map training-progress
  { pool-id: uint, applicant: principal, milestone-id: uint }
  {
    milestone-description: (string-ascii 200),
    target-date: uint,
    completion-date: uint,
    verification-method: (string-ascii 50),
    verification-data: (string-ascii 200),
    validator: principal,
    completion-score: uint,
    is-completed: bool,
    reward-amount: uint
  }
)

;; Income-based repayment tracking
(define-map repayment-schedules
  { pool-id: uint, recipient: principal }
  {
    total-funded: uint,
    income-share-rate: uint,
    repayment-start-date: uint,
    total-repaid: uint,
    current-monthly-income: uint,
    last-income-report: uint,
    repayment-status: (string-ascii 20),
    months-remaining: uint,
    income-reports-count: uint,
    default-strikes: uint
  }
)

;; ROI distribution for contributors
(define-map contributor-returns
  { pool-id: uint, contributor: principal, month: uint }
  {
    repayment-amount: uint,
    distribution-date: uint,
    source-recipient: principal,
    roi-percentage: uint,
    cumulative-return: uint,
    is-distributed: bool
  }
)

;; Mentorship assignments and tracking
(define-map mentorship-programs
  { pool-id: uint, mentee: principal }
  {
    mentor: principal,
    mentorship-start: uint,
    mentorship-duration: uint,
    sessions-completed: uint,
    total-sessions-planned: uint,
    mentor-rating: uint,
    mentee-progress-score: uint,
    is-active: bool,
    completion-bonus: uint
  }
)

;; Counter for generating unique pool IDs
(define-data-var pool-counter uint u0)
(define-data-var total-funds-distributed uint u0)
(define-data-var total-amount-repaid uint u0)

;; Authorized training providers and validators
(define-map authorized-providers
  { provider: principal }
  { is-authorized: bool, programs-offered: uint, success-rate: uint }
)

;; Public Functions

;; Create new skill development funding pool
(define-public (create-funding-pool
    (skill-category (string-ascii 50))
    (program-name (string-ascii 100))
    (program-description (string-ascii 1000))
    (target-amount uint)
    (funding-deadline-days uint)
    (program-duration uint)
    (expected-salary-increase uint)
    (repayment-rate uint)
    (max-applicants uint))
  (let (
    (creator tx-sender)
    (pool-id (var-get pool-counter))
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    (deadline (+ current-time (* funding-deadline-days u86400)))
  )
    ;; Validate input parameters
    (asserts! (> target-amount MIN-CONTRIBUTION) ERR-INVALID-CONTRIBUTION)
    (asserts! (<= target-amount MAX-FUNDING-AMOUNT) ERR-FUNDING-LIMIT_EXCEEDED)
    (asserts! (>= repayment-rate MIN-REPAYMENT-RATE) ERR-INVALID-REPAYMENT-RATE)
    (asserts! (<= repayment-rate MAX-REPAYMENT-RATE) ERR-INVALID-REPAYMENT-RATE)
    (asserts! (> max-applicants u0) (err u310))
    
    ;; Create funding pool
    (map-set funding-pools
      { pool-id: pool-id }
      {
        creator: creator,
        skill-category: skill-category,
        program-name: program-name,
        program-description: program-description,
        target-amount: target-amount,
        current-funding: u0,
        contributor-count: u0,
        funding-deadline: deadline,
        program-duration-months: program-duration,
        expected-salary-increase: expected-salary-increase,
        repayment-rate: repayment-rate,
        pool-status: "funding",
        creation-date: current-time,
        funded-applications: u0,
        max-applicants: max-applicants,
        success-rate: u0
      }
    )
    
    ;; Increment pool counter
    (var-set pool-counter (+ pool-id u1))
    
    (ok pool-id)
  )
)

;; Contribute funds to a skill development pool
(define-public (contribute-to-pool (pool-id uint) (contribution-amount uint))
  (let (
    (contributor tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    ;; Validate contribution amount
    (asserts! (>= contribution-amount MIN-CONTRIBUTION) ERR-INVALID-CONTRIBUTION)
    
    ;; Verify pool exists and is accepting funding
    (match (map-get? funding-pools { pool-id: pool-id })
      pool-data
      (begin
        ;; Check pool is still in funding phase
        (asserts! (is-eq (get pool-status pool-data) "funding") ERR-POOL-EXPIRED)
        (asserts! (< current-time (get funding-deadline pool-data)) ERR-POOL-EXPIRED)
        
        ;; Check funding won't exceed target
        (let (
          (new-total (+ (get current-funding pool-data) contribution-amount))
        )
          (asserts! (<= new-total (get target-amount pool-data)) ERR-FUNDING-LIMIT_EXCEEDED)
          
          ;; Transfer funds to contract
          (try! (stx-transfer? contribution-amount contributor (as-contract tx-sender)))
          
          ;; Calculate contribution percentage
          (let (
            (contribution-percentage (/ (* contribution-amount u10000) (get target-amount pool-data)))
          )
            ;; Record contribution
            (map-set pool-contributions
              { pool-id: pool-id, contributor: contributor }
              {
                contribution-amount: contribution-amount,
                contribution-date: current-time,
                expected-return: (calculate-expected-return contribution-amount pool-data),
                return-received: u0,
                is-active: true,
                contribution-percentage: contribution-percentage,
                withdrawal-date: u0
              }
            )
            
            ;; Update pool funding status
            (map-set funding-pools
              { pool-id: pool-id }
              (merge pool-data {
                current-funding: new-total,
                contributor-count: (+ (get contributor-count pool-data) u1),
                pool-status: (if (>= new-total (get target-amount pool-data)) "funded" "funding")
              })
            )
            
            (ok contribution-percentage)
          )
        )
      )
      ERR-POOL-NOT-FOUND
    )
  )
)

;; Apply for skill development funding
(define-public (apply-for-funding
    (pool-id uint)
    (requested-amount uint)
    (current-skill-level uint)
    (target-skill-level uint)
    (learning-plan (string-ascii 1000))
    (expected-completion-months uint))
  (let (
    (applicant tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    (expected-completion (+ current-time (* expected-completion-months u2592000))) ;; months to seconds
  )
    ;; Verify pool exists and is funded
    (match (map-get? funding-pools { pool-id: pool-id })
      pool-data
      (begin
        ;; Check pool is funded and has capacity
        (asserts! (is-eq (get pool-status pool-data) "funded") ERR-POOL-EXPIRED)
        (asserts! (< (get funded-applications pool-data) (get max-applicants pool-data)) ERR-FUNDING-LIMIT_EXCEEDED)
        (asserts! (<= requested-amount (get current-funding pool-data)) ERR-INSUFFICIENT-FUNDS)
        
        ;; Check if application already exists
        (match (map-get? funding-applications { pool-id: pool-id, applicant: applicant })
          existing-app ERR-APPLICATION-NOT-FOUND ;; Actually means already exists
          (begin
            ;; Create funding application
            (map-set funding-applications
              { pool-id: pool-id, applicant: applicant }
              {
                application-date: current-time,
                requested-amount: requested-amount,
                current-skill-level: current-skill-level,
                target-skill-level: target-skill-level,
                learning-plan: learning-plan,
                expected-completion: expected-completion,
                application-status: "pending",
                approved-amount: u0,
                disbursement-schedule: (list u0 u0 u0 u0 u0 u0 u0 u0 u0 u0 u0 u0),
                milestones-completed: u0,
                total-milestones: u6, ;; Default 6 milestones
                mentor-assigned: (get creator pool-data), ;; Default to pool creator
                progress-reports: u0
              }
            )
            
            ;; Auto-approve if meets criteria (simplified logic)
            (if (and (>= current-skill-level u300) (<= requested-amount u10000000000))
              (approve-funding-application pool-id applicant requested-amount)
              (ok true)
            )
          )
        )
      )
      ERR-POOL-NOT-FOUND
    )
  )
)

;; Track training progress and validate milestones
(define-public (track-progress
    (pool-id uint)
    (milestone-id uint)
    (milestone-description (string-ascii 200))
    (verification-data (string-ascii 200))
    (completion-score uint))
  (let (
    (trainee tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    ;; Verify funding application exists
    (match (map-get? funding-applications { pool-id: pool-id, applicant: trainee })
      app-data
      (begin
        ;; Ensure application is approved
        (asserts! (is-eq (get application-status app-data) "approved") ERR-NOT-AUTHORIZED)
        
        ;; Record milestone progress
        (map-set training-progress
          { pool-id: pool-id, applicant: trainee, milestone-id: milestone-id }
          {
            milestone-description: milestone-description,
            target-date: (get expected-completion app-data),
            completion-date: current-time,
            verification-method: "self-reported",
            verification-data: verification-data,
            validator: trainee,
            completion-score: completion-score,
            is-completed: true,
            reward-amount: (/ (get approved-amount app-data) (get total-milestones app-data))
          }
        )
        
        ;; Update application progress
        (map-set funding-applications
          { pool-id: pool-id, applicant: trainee }
          (merge app-data {
            milestones-completed: (+ (get milestones-completed app-data) u1),
            progress-reports: (+ (get progress-reports app-data) u1)
          })
        )
        
        ;; Check if program is completed
        (let (
          (new-completed (+ (get milestones-completed app-data) u1))
        )
          (if (>= new-completed (get total-milestones app-data))
            (complete-training-program pool-id trainee)
            (ok true)
          )
        )
      )
      ERR-APPLICATION-NOT-FOUND
    )
  )
)

;; Process income-based repayments
(define-public (process-repayment
    (pool-id uint)
    (monthly-income uint)
    (repayment-amount uint))
  (let (
    (recipient tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    ;; Verify repayment schedule exists
    (match (map-get? repayment-schedules { pool-id: pool-id, recipient: recipient })
      repayment-data
      (begin
        ;; Verify repayment is due and amount is correct
        (asserts! (is-eq (get repayment-status repayment-data) "active") ERR-REPAYMENT-NOT-DUE)
        (let (
          (expected-payment (/ (* monthly-income (get income-share-rate repayment-data)) u100))
        )
          (asserts! (>= repayment-amount expected-payment) (err u311))
          
          ;; Process repayment
          (try! (stx-transfer? repayment-amount recipient (as-contract tx-sender)))
          
          ;; Update repayment tracking
          (map-set repayment-schedules
            { pool-id: pool-id, recipient: recipient }
            (merge repayment-data {
              total-repaid: (+ (get total-repaid repayment-data) repayment-amount),
              current-monthly-income: monthly-income,
              last-income-report: current-time,
              income-reports-count: (+ (get income-reports-count repayment-data) u1),
              months-remaining: (- (get months-remaining repayment-data) u1)
            })
          )
          
          ;; Distribute returns to contributors
          (distribute-returns pool-id repayment-amount)
          
          ;; Update global repayment tracking
          (var-set total-amount-repaid (+ (var-get total-amount-repaid) repayment-amount))
          
          (ok repayment-amount)
        )
      )
      ERR-APPLICATION-NOT-FOUND
    )
  )
)

;; Authorize training provider
(define-public (authorize-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set authorized-providers
      { provider: provider }
      { is-authorized: true, programs-offered: u0, success-rate: u800 }
    )
    (ok true)
  )
)

;; Private Helper Functions

;; Calculate expected return for contributors
(define-private (calculate-expected-return (contribution uint) (pool-data (tuple 
    (creator principal) (skill-category (string-ascii 50)) (program-name (string-ascii 100))
    (program-description (string-ascii 1000)) (target-amount uint) (current-funding uint)
    (contributor-count uint) (funding-deadline uint) (program-duration-months uint)
    (expected-salary-increase uint) (repayment-rate uint) (pool-status (string-ascii 20))
    (creation-date uint) (funded-applications uint) (max-applicants uint) (success-rate uint))))
  ;; Simplified ROI calculation based on expected salary increase and repayment rate
  (let (
    (contribution-share (/ (* contribution u100) (get target-amount pool-data)))
    (expected-total-repayment (* (get expected-salary-increase pool-data) (get repayment-rate pool-data)))
  )
    (/ (* expected-total-repayment contribution-share) u10000)
  )
)

;; Approve funding application (simplified auto-approval)
(define-private (approve-funding-application (pool-id uint) (applicant principal) (amount uint))
  (match (map-get? funding-applications { pool-id: pool-id, applicant: applicant })
    app-data
    (begin
      ;; Update application status
      (map-set funding-applications
        { pool-id: pool-id, applicant: applicant }
        (merge app-data {
          application-status: "approved",
          approved-amount: amount
        })
      )
      
      ;; Create repayment schedule
      (create-repayment-schedule pool-id applicant amount)
      
      ;; Update pool statistics
      (match (map-get? funding-pools { pool-id: pool-id })
        pool-data
        (map-set funding-pools
          { pool-id: pool-id }
          (merge pool-data {
            funded-applications: (+ (get funded-applications pool-data) u1)
          })
        )
        false
      )
      
      ;; Update global tracking
      (var-set total-funds-distributed (+ (var-get total-funds-distributed) amount))
      
      (ok true)
    )
    (err u312)
  )
)

;; Create repayment schedule for approved applicant
(define-private (create-repayment-schedule (pool-id uint) (recipient principal) (funded-amount uint))
  (let (
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    (match (map-get? funding-pools { pool-id: pool-id })
      pool-data
      (begin
        (map-set repayment-schedules
          { pool-id: pool-id, recipient: recipient }
          {
            total-funded: funded-amount,
            income-share-rate: (get repayment-rate pool-data),
            repayment-start-date: (+ current-time (* (get program-duration-months pool-data) u2592000)),
            total-repaid: u0,
            current-monthly-income: u0,
            last-income-report: u0,
            repayment-status: "pending",
            months-remaining: REPAYMENT-PERIOD-MONTHS,
            income-reports-count: u0,
            default-strikes: u0
          }
        )
        true
      )
      false
    )
  )
)

;; Complete training program and activate repayment
(define-private (complete-training-program (pool-id uint) (trainee principal))
  (begin
    ;; Update application status to completed
    (match (map-get? funding-applications { pool-id: pool-id, applicant: trainee })
      app-data
      (map-set funding-applications
        { pool-id: pool-id, applicant: trainee }
        (merge app-data {
          application-status: "completed"
        })
      )
      false
    )
    
    ;; Activate repayment schedule
    (match (map-get? repayment-schedules { pool-id: pool-id, recipient: trainee })
      repayment-data
      (map-set repayment-schedules
        { pool-id: pool-id, recipient: trainee }
        (merge repayment-data {
          repayment-status: "active"
        })
      )
      false
    )
    
    (ok true)
  )
)

;; Distribute repayment returns to contributors
(define-private (distribute-returns (pool-id uint) (total-repayment uint))
  ;; Simplified distribution - would iterate through all contributors in practice
  (var-set total-amount-repaid (+ (var-get total-amount-repaid) total-repayment))
)

;; Read-Only Functions

;; Get funding pool details
(define-read-only (get-funding-pool (pool-id uint))
  (map-get? funding-pools { pool-id: pool-id })
)

;; Get contribution details
(define-read-only (get-contribution (pool-id uint) (contributor principal))
  (map-get? pool-contributions { pool-id: pool-id, contributor: contributor })
)

;; Get funding application status
(define-read-only (get-funding-application (pool-id uint) (applicant principal))
  (map-get? funding-applications { pool-id: pool-id, applicant: applicant })
)

;; Get training progress
(define-read-only (get-training-progress (pool-id uint) (applicant principal) (milestone-id uint))
  (map-get? training-progress { pool-id: pool-id, applicant: applicant, milestone-id: milestone-id })
)

;; Get repayment schedule
(define-read-only (get-repayment-schedule (pool-id uint) (recipient principal))
  (map-get? repayment-schedules { pool-id: pool-id, recipient: recipient })
)

;; Get contributor returns
(define-read-only (get-contributor-returns (pool-id uint) (contributor principal) (month uint))
  (map-get? contributor-returns { pool-id: pool-id, contributor: contributor, month: month })
)

;; Get current pool counter
(define-read-only (get-pool-counter)
  (var-get pool-counter)
)

;; Get total funds distributed
(define-read-only (get-total-funds-distributed)
  (var-get total-funds-distributed)
)

;; Get total amount repaid
(define-read-only (get-total-repaid)
  (var-get total-amount-repaid)
)

;; title: career-development-pool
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


;; Skill Assessment Oracle Contract
;; Integration with coding platforms, certification bodies, and project completion tracking
;; Provides tamper-proof skill verification and competency assessment

;; Constants and Error Codes
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-SCORE (err u101))
(define-constant ERR-SKILL-NOT-FOUND (err u102))
(define-constant ERR-INVALID-CERTIFICATION (err u103))
(define-constant ERR-DUPLICATE-ASSESSMENT (err u104))
(define-constant ERR-INSUFFICIENT-VERIFICATIONS (err u105))
(define-constant ERR-INVALID-PLATFORM (err u106))

;; Minimum required verifications for skill validation
(define-constant MIN-VERIFICATIONS u3)
(define-constant MAX-SKILL-SCORE u1000)

;; Data Structures
;; User skill profile containing all verified skills
(define-map user-skills
  { user: principal }
  {
    total-skills: uint,
    verified-skills: uint,
    average-score: uint,
    last-updated: uint
  }
)

;; Individual skill assessments with detailed tracking
(define-map skill-assessments
  { user: principal, skill-name: (string-ascii 50) }
  {
    skill-type: (string-ascii 50),
    current-score: uint,
    verification-count: uint,
    certification-status: (string-ascii 20),
    assessment-date: uint,
    last-verification: uint,
    is-verified: bool,
    platform-sources: (list 5 (string-ascii 30))
  }
)

;; Certification registry for external validations
(define-map certifications
  { cert-id: (string-ascii 100) }
  {
    user: principal,
    skill-name: (string-ascii 50),
    issuing-authority: (string-ascii 100),
    issue-date: uint,
    expiry-date: uint,
    is-valid: bool,
    verification-hash: (string-ascii 64)
  }
)

;; Platform integration tracking
(define-map verified-platforms
  { platform-name: (string-ascii 30) }
  {
    is-active: bool,
    trust-score: uint,
    total-assessments: uint,
    last-updated: uint
  }
)

;; Assessment history for tracking progress
(define-map assessment-history
  { user: principal, skill-name: (string-ascii 50), assessment-id: uint }
  {
    previous-score: uint,
    new-score: uint,
    platform: (string-ascii 30),
    assessment-type: (string-ascii 20),
    timestamp: uint,
    verified-by: principal
  }
)

;; Verification counter for assessment IDs
(define-data-var assessment-counter uint u0)

;; Authorized verifiers list
(define-map authorized-verifiers
  { verifier: principal }
  { is-authorized: bool, verification-count: uint }
)

;; Public Functions

;; Register a new skill assessment with comprehensive validation
(define-public (register-skill-assessment 
    (skill-name (string-ascii 50))
    (skill-type (string-ascii 50))
    (initial-score uint)
    (platform (string-ascii 30))
    (certification-status (string-ascii 20)))
  (let (
    (user tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    ;; Validate input parameters
    (asserts! (> (len skill-name) u0) (err u107))
    (asserts! (<= initial-score MAX-SKILL-SCORE) ERR-INVALID-SCORE)
    
    ;; Check if skill assessment already exists
    (match (map-get? skill-assessments { user: user, skill-name: skill-name })
      existing-assessment ERR-DUPLICATE-ASSESSMENT
      (begin
        ;; Create new skill assessment
        (map-set skill-assessments
          { user: user, skill-name: skill-name }
          {
            skill-type: skill-type,
            current-score: initial-score,
            verification-count: u1,
            certification-status: certification-status,
            assessment-date: current-time,
            last-verification: current-time,
            is-verified: false,
            platform-sources: (list platform)
          }
        )
        
        ;; Update user skill profile
        (update-user-skill-profile user)
        
        ;; Update platform statistics
        (update-platform-stats platform)
        
        (ok true)
      )
    )
  )
)

;; Verify user competency through multiple validation sources
(define-public (verify-competency 
    (user principal)
    (skill-name (string-ascii 50))
    (verification-score uint)
    (platform (string-ascii 30))
    (verification-hash (string-ascii 64)))
  (let (
    (verifier tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    ;; Ensure verifier is authorized
    (asserts! (is-authorized-verifier verifier) ERR-NOT-AUTHORIZED)
    
    ;; Validate verification parameters
    (asserts! (<= verification-score MAX-SKILL-SCORE) ERR-INVALID-SCORE)
    
    ;; Get existing skill assessment
    (match (map-get? skill-assessments { user: user, skill-name: skill-name })
      existing-assessment
      (let (
        (new-verification-count (+ (get verification-count existing-assessment) u1))
        (updated-score (calculate-weighted-score 
          (get current-score existing-assessment)
          verification-score
          (get verification-count existing-assessment)))
        (updated-platforms (unwrap-panic (as-max-len? 
          (append (get platform-sources existing-assessment) platform) u5)))
      )
        ;; Update skill assessment with new verification
        (map-set skill-assessments
          { user: user, skill-name: skill-name }
          (merge existing-assessment {
            current-score: updated-score,
            verification-count: new-verification-count,
            last-verification: current-time,
            is-verified: (>= new-verification-count MIN-VERIFICATIONS),
            platform-sources: updated-platforms
          })
        )
        
        ;; Record assessment history
        (record-assessment-history user skill-name 
          (get current-score existing-assessment) updated-score platform verifier)
        
        ;; Update user profile
        (update-user-skill-profile user)
        
        (ok true)
      )
      ERR-SKILL-NOT-FOUND
    )
  )
)

;; Update skill proficiency score with validation
(define-public (update-skill-score 
    (user principal)
    (skill-name (string-ascii 50))
    (new-score uint)
    (platform (string-ascii 30)))
  (let (
    (updater tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    ;; Validate authorization and score
    (asserts! (or (is-eq updater user) (is-authorized-verifier updater)) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-score MAX-SKILL-SCORE) ERR-INVALID-SCORE)
    
    ;; Update skill assessment
    (match (map-get? skill-assessments { user: user, skill-name: skill-name })
      existing-assessment
      (begin
        (map-set skill-assessments
          { user: user, skill-name: skill-name }
          (merge existing-assessment {
            current-score: new-score,
            last-verification: current-time
          })
        )
        
        ;; Record the score update
        (record-assessment-history user skill-name 
          (get current-score existing-assessment) new-score platform updater)
        
        ;; Update user profile
        (update-user-skill-profile user)
        
        (ok true)
      )
      ERR-SKILL-NOT-FOUND
    )
  )
)

;; Validate external certification with comprehensive checks
(define-public (validate-certification 
    (cert-id (string-ascii 100))
    (user principal)
    (skill-name (string-ascii 50))
    (issuing-authority (string-ascii 100))
    (issue-date uint)
    (expiry-date uint)
    (verification-hash (string-ascii 64)))
  (let (
    (validator tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    ;; Ensure validator is authorized
    (asserts! (is-authorized-verifier validator) ERR-NOT-AUTHORIZED)
    
    ;; Validate certification parameters
    (asserts! (< issue-date expiry-date) ERR-INVALID-CERTIFICATION)
    (asserts! (> expiry-date current-time) ERR-INVALID-CERTIFICATION)
    
    ;; Check for duplicate certification
    (match (map-get? certifications { cert-id: cert-id })
      existing-cert ERR-DUPLICATE-ASSESSMENT
      (begin
        ;; Register new certification
        (map-set certifications
          { cert-id: cert-id }
          {
            user: user,
            skill-name: skill-name,
            issuing-authority: issuing-authority,
            issue-date: issue-date,
            expiry-date: expiry-date,
            is-valid: true,
            verification-hash: verification-hash
          }
        )
        
        ;; Update corresponding skill assessment
        (match (map-get? skill-assessments { user: user, skill-name: skill-name })
          existing-skill
          (map-set skill-assessments
            { user: user, skill-name: skill-name }
            (merge existing-skill {
              certification-status: "certified",
              is-verified: true,
              last-verification: current-time
            })
          )
          ;; Create new skill assessment if it doesn't exist
          (map-set skill-assessments
            { user: user, skill-name: skill-name }
            {
              skill-type: "certified",
              current-score: u800, ;; Default high score for certified skills
              verification-count: u1,
              certification-status: "certified",
              assessment-date: current-time,
              last-verification: current-time,
              is-verified: true,
              platform-sources: (list "certification")
            }
          )
        )
        
        ;; Update user profile
        (update-user-skill-profile user)
        
        (ok true)
      )
    )
  )
)

;; Authorize new verifier
(define-public (authorize-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set authorized-verifiers
      { verifier: verifier }
      { is-authorized: true, verification-count: u0 }
    )
    (ok true)
  )
)

;; Private Helper Functions

;; Calculate weighted average score for skill assessments
(define-private (calculate-weighted-score (current-score uint) (new-score uint) (verification-count uint))
  (/ (+ (* current-score verification-count) new-score) (+ verification-count u1))
)

;; Update user skill profile statistics
(define-private (update-user-skill-profile (user principal))
  (let (
    (current-profile (default-to 
      { total-skills: u0, verified-skills: u0, average-score: u0, last-updated: u0 }
      (map-get? user-skills { user: user })))
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    ;; This would typically involve complex aggregation - simplified for demo
    (map-set user-skills
      { user: user }
      (merge current-profile {
        last-updated: current-time
      })
    )
  )
)

;; Update platform statistics and trust scores
(define-private (update-platform-stats (platform (string-ascii 30)))
  (let (
    (current-stats (default-to
      { is-active: true, trust-score: u500, total-assessments: u0, last-updated: u0 }
      (map-get? verified-platforms { platform-name: platform })))
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    (map-set verified-platforms
      { platform-name: platform }
      (merge current-stats {
        total-assessments: (+ (get total-assessments current-stats) u1),
        last-updated: current-time
      })
    )
  )
)

;; Record assessment history for audit trail
(define-private (record-assessment-history 
    (user principal) 
    (skill-name (string-ascii 50)) 
    (old-score uint) 
    (new-score uint) 
    (platform (string-ascii 30)) 
    (verifier principal))
  (let (
    (assessment-id (var-get assessment-counter))
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    (map-set assessment-history
      { user: user, skill-name: skill-name, assessment-id: assessment-id }
      {
        previous-score: old-score,
        new-score: new-score,
        platform: platform,
        assessment-type: "verification",
        timestamp: current-time,
        verified-by: verifier
      }
    )
    (var-set assessment-counter (+ assessment-id u1))
  )
)

;; Check if principal is an authorized verifier
(define-private (is-authorized-verifier (verifier principal))
  (match (map-get? authorized-verifiers { verifier: verifier })
    verifier-info (get is-authorized verifier-info)
    false
  )
)

;; Read-Only Functions

;; Get complete user skill profile
(define-read-only (get-user-skills (user principal))
  (map-get? user-skills { user: user })
)

;; Get specific skill assessment details
(define-read-only (get-skill-assessment (user principal) (skill-name (string-ascii 50)))
  (map-get? skill-assessments { user: user, skill-name: skill-name })
)

;; Get certification details
(define-read-only (get-certification (cert-id (string-ascii 100)))
  (map-get? certifications { cert-id: cert-id })
)

;; Get platform verification statistics
(define-read-only (get-platform-stats (platform (string-ascii 30)))
  (map-get? verified-platforms { platform-name: platform })
)

;; Get assessment history for skill tracking
(define-read-only (get-assessment-history (user principal) (skill-name (string-ascii 50)) (assessment-id uint))
  (map-get? assessment-history { user: user, skill-name: skill-name, assessment-id: assessment-id })
)

;; Check if user has verified skill above threshold
(define-read-only (is-skill-verified (user principal) (skill-name (string-ascii 50)) (min-score uint))
  (match (map-get? skill-assessments { user: user, skill-name: skill-name })
    skill-data
    (and 
      (get is-verified skill-data)
      (>= (get current-score skill-data) min-score)
    )
    false
  )
)

;; title: skill-assessment-oracle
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


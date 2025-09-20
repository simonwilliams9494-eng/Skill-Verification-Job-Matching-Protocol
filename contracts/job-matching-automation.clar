;; Job Matching Automation Contract
;; AI-powered job matching with automated application and interview scheduling
;; Connects verified skills with job opportunities through intelligent matching algorithms

;; Constants and Error Codes
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-JOB-NOT-FOUND (err u201))
(define-constant ERR-APPLICATION-EXISTS (err u202))
(define-constant ERR-INVALID-SALARY (err u203))
(define-constant ERR-SKILL-MISMATCH (err u204))
(define-constant ERR-INTERVIEW-CONFLICT (err u205))
(define-constant ERR-JOB-EXPIRED (err u206))
(define-constant ERR-INSUFFICIENT-MATCH-SCORE (err u207))

;; Matching and scoring constants
(define-constant MIN-MATCH-SCORE u600)
(define-constant MAX-MATCH-SCORE u1000)
(define-constant MIN-APPLICATIONS-PER-JOB u1)
(define-constant MAX-APPLICATIONS-PER-JOB u100)

;; Data Structures
;; Job postings with comprehensive requirements and details
(define-map job-postings
  { job-id: uint }
  {
    employer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    required-skills: (list 10 (string-ascii 50)),
    preferred-skills: (list 5 (string-ascii 50)),
    min-experience: uint,
    salary-range-min: uint,
    salary-range-max: uint,
    location: (string-ascii 50),
    remote-allowed: bool,
    employment-type: (string-ascii 20),
    posting-date: uint,
    expiry-date: uint,
    is-active: bool,
    application-count: uint,
    filled: bool
  }
)

;; Candidate profiles for job matching
(define-map candidate-profiles
  { candidate: principal }
  {
    skills: (list 15 (string-ascii 50)),
    experience-years: uint,
    preferred-salary: uint,
    location-preference: (string-ascii 50),
    remote-preference: bool,
    employment-type-preference: (string-ascii 20),
    availability-status: (string-ascii 20),
    last-updated: uint,
    profile-active: bool
  }
)

;; Job applications with status tracking
(define-map job-applications
  { job-id: uint, candidate: principal }
  {
    application-date: uint,
    match-score: uint,
    status: (string-ascii 20),
    cover-letter: (string-ascii 1000),
    auto-applied: bool,
    interview-scheduled: bool,
    interview-date: uint,
    employer-notes: (string-ascii 500),
    candidate-withdrawn: bool
  }
)

;; Interview scheduling and management
(define-map interview-schedule
  { job-id: uint, candidate: principal }
  {
    scheduled-date: uint,
    interview-type: (string-ascii 30),
    interviewer: principal,
    meeting-link: (string-ascii 200),
    duration-minutes: uint,
    status: (string-ascii 20),
    feedback: (string-ascii 500),
    score: uint,
    next-round: bool
  }
)

;; Employer preferences and hiring criteria
(define-map employer-preferences
  { employer: principal }
  {
    auto-screening: bool,
    min-match-threshold: uint,
    preferred-experience: uint,
    location-flexibility: bool,
    interview-automation: bool,
    response-time-hours: uint,
    hiring-budget: uint,
    active-jobs: uint
  }
)

;; Match scoring algorithm parameters
(define-map matching-algorithm
  { version: uint }
  {
    skill-weight: uint,
    experience-weight: uint,
    location-weight: uint,
    salary-weight: uint,
    availability-weight: uint,
    last-updated: uint,
    total-matches: uint
  }
)

;; Counter for generating unique job IDs
(define-data-var job-counter uint u0)
(define-data-var total-successful-matches uint u0)

;; Authorized HR platforms and recruitment agencies
(define-map authorized-platforms
  { platform: principal }
  { is-authorized: bool, jobs-posted: uint }
)

;; Public Functions

;; Create comprehensive job posting with automated matching setup
(define-public (create-job-posting
    (title (string-ascii 100))
    (description (string-ascii 500))
    (required-skills (list 10 (string-ascii 50)))
    (preferred-skills (list 5 (string-ascii 50)))
    (min-experience uint)
    (salary-min uint)
    (salary-max uint)
    (location (string-ascii 50))
    (remote-allowed bool)
    (employment-type (string-ascii 20))
    (days-active uint))
  (let (
    (employer tx-sender)
    (job-id (var-get job-counter))
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    (expiry-time (+ current-time (* days-active u86400))) ;; days to seconds
  )
    ;; Validate input parameters
    (asserts! (> (len title) u0) (err u208))
    (asserts! (< salary-min salary-max) ERR-INVALID-SALARY)
    (asserts! (> (len required-skills) u0) ERR-SKILL-MISMATCH)
    
    ;; Create job posting
    (begin
      (map-set job-postings
        { job-id: job-id }
        {
          employer: employer,
          title: title,
          description: description,
          required-skills: required-skills,
          preferred-skills: preferred-skills,
          min-experience: min-experience,
          salary-range-min: salary-min,
          salary-range-max: salary-max,
          location: location,
          remote-allowed: remote-allowed,
          employment-type: employment-type,
          posting-date: current-time,
          expiry-date: expiry-time,
          is-active: true,
          application-count: u0,
          filled: false
        }
      )
      
      ;; Initialize employer preferences if not exists
      (unwrap-panic (initialize-employer-preferences employer))
      
      ;; Increment job counter
      (var-set job-counter (+ job-id u1))
      
      ;; Trigger automatic candidate matching
      (trigger-auto-matching job-id)
      
      (ok job-id)
    )
  )
)

;; Submit job application with automated matching validation
(define-public (submit-application
    (job-id uint)
    (cover-letter (string-ascii 1000))
    (auto-generated bool))
  (let (
    (candidate tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    ;; Verify job exists and is active
    (match (map-get? job-postings { job-id: job-id })
      job-data
      (begin
        ;; Check job is still active and not filled
        (asserts! (get is-active job-data) ERR-JOB-EXPIRED)
        (asserts! (not (get filled job-data)) ERR-JOB-EXPIRED)
        (asserts! (< current-time (get expiry-date job-data)) ERR-JOB-EXPIRED)
        
        ;; Check if application already exists
        (match (map-get? job-applications { job-id: job-id, candidate: candidate })
          existing-app ERR-APPLICATION-EXISTS
          (let (
            ;; Calculate match score for this application
            (match-score (calculate-job-match-score candidate job-id))
          )
            ;; Ensure minimum match score is met
            (asserts! (>= match-score MIN-MATCH-SCORE) ERR-INSUFFICIENT-MATCH-SCORE)
            
            ;; Create application record
            (map-set job-applications
              { job-id: job-id, candidate: candidate }
              {
                application-date: current-time,
                match-score: match-score,
                status: "submitted",
                cover-letter: cover-letter,
                auto-applied: auto-generated,
                interview-scheduled: false,
                interview-date: u0,
                employer-notes: "",
                candidate-withdrawn: false
              }
            )
            
            ;; Update job application count
            (map-set job-postings
              { job-id: job-id }
              (merge job-data {
                application-count: (+ (get application-count job-data) u1)
              })
            )
            
            ;; Auto-schedule interview if enabled and match score is high
            (if (and 
                  (>= match-score u850) 
                  (is-interview-automation-enabled (get employer job-data)))
              (begin
                (try! (schedule-interview job-id candidate "automated" u60))
                (ok match-score)
              )
              (ok match-score)
            )
          )
        )
      )
      ERR-JOB-NOT-FOUND
    )
  )
)

;; Automated interview scheduling system
(define-public (schedule-interview
    (job-id uint)
    (candidate principal)
    (interview-type (string-ascii 30))
    (duration uint))
  (let (
    (scheduler tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    (interview-time (+ current-time u86400)) ;; Schedule for next day
  )
    ;; Verify job and application exist
    (match (map-get? job-postings { job-id: job-id })
      job-data
      (match (map-get? job-applications { job-id: job-id, candidate: candidate })
        app-data
        (begin
          ;; Verify scheduler is authorized (employer or platform)
          (asserts! (or 
            (is-eq scheduler (get employer job-data))
            (is-authorized-platform scheduler)) ERR-NOT-AUTHORIZED)
          
          ;; Create interview schedule
          (map-set interview-schedule
            { job-id: job-id, candidate: candidate }
            {
              scheduled-date: interview-time,
              interview-type: interview-type,
              interviewer: (get employer job-data),
              meeting-link: "https://meet.platform.com/automated-interview",
              duration-minutes: duration,
              status: "scheduled",
              feedback: "",
              score: u0,
              next-round: false
            }
          )
          
          ;; Update application status
          (map-set job-applications
            { job-id: job-id, candidate: candidate }
            (merge app-data {
              interview-scheduled: true,
              interview-date: interview-time,
              status: "interview-scheduled"
            })
          )
          
          (ok interview-time)
        )
        ERR-APPLICATION-EXISTS
      )
      ERR-JOB-NOT-FOUND
    )
  )
)

;; Update candidate match score based on skill verification
(define-public (update-match-score
    (job-id uint)
    (candidate principal)
    (new-match-score uint))
  (let (
    (updater tx-sender)
  )
    ;; Verify updater is authorized
    (match (map-get? job-postings { job-id: job-id })
      job-data
      (begin
        (asserts! (or 
          (is-eq updater (get employer job-data))
          (is-authorized-platform updater)) ERR-NOT-AUTHORIZED)
        
        ;; Validate score range
        (asserts! (<= new-match-score MAX-MATCH-SCORE) (err u209))
        
        ;; Update application match score
        (match (map-get? job-applications { job-id: job-id, candidate: candidate })
          app-data
          (begin
            (map-set job-applications
              { job-id: job-id, candidate: candidate }
              (merge app-data {
                match-score: new-match-score
              })
            )
            (ok true)
          )
          ERR-APPLICATION-EXISTS
        )
      )
      ERR-JOB-NOT-FOUND
    )
  )
)

;; Update candidate profile for improved matching
(define-public (update-candidate-profile
    (skills (list 15 (string-ascii 50)))
    (experience-years uint)
    (preferred-salary uint)
    (location-preference (string-ascii 50))
    (remote-preference bool)
    (employment-type (string-ascii 20)))
  (let (
    (candidate tx-sender)
    (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
  )
    (map-set candidate-profiles
      { candidate: candidate }
      {
        skills: skills,
        experience-years: experience-years,
        preferred-salary: preferred-salary,
        location-preference: location-preference,
        remote-preference: remote-preference,
        employment-type-preference: employment-type,
        availability-status: "available",
        last-updated: current-time,
        profile-active: true
      }
    )
    (ok true)
  )
)

;; Authorize recruitment platform
(define-public (authorize-platform (platform principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set authorized-platforms
      { platform: platform }
      { is-authorized: true, jobs-posted: u0 }
    )
    (ok true)
  )
)

;; Private Helper Functions

;; Calculate comprehensive job-candidate match score
(define-private (calculate-job-match-score (candidate principal) (job-id uint))
  (match (map-get? job-postings { job-id: job-id })
    job-data
    (match (map-get? candidate-profiles { candidate: candidate })
      candidate-data
      (let (
        ;; Calculate different matching components
        (skill-match (calculate-skill-match 
          (get required-skills job-data)
          (get skills candidate-data)))
        (experience-match (calculate-experience-match
          (get min-experience job-data)
          (get experience-years candidate-data)))
        (salary-match (calculate-salary-match
          (get salary-range-min job-data)
          (get salary-range-max job-data)
          (get preferred-salary candidate-data)))
        (location-match (calculate-location-match
          (get location job-data)
          (get remote-allowed job-data)
          (get location-preference candidate-data)
          (get remote-preference candidate-data)))
      )
        ;; Weighted average of all match components
        (/ (+ (* skill-match u40)      ;; 40% weight
              (* experience-match u25) ;; 25% weight 
              (* salary-match u20)     ;; 20% weight
              (* location-match u15))  ;; 15% weight
           u100)
      )
      u0 ;; No candidate profile found
    )
    u0 ;; No job found
  )
)

;; Calculate skill matching score
(define-private (calculate-skill-match 
    (required-skills (list 10 (string-ascii 50)))
    (candidate-skills (list 15 (string-ascii 50))))
  ;; Simplified skill matching - count overlapping skills
  (let (
    (total-required (len required-skills))
    (matched-skills (count-matching-skills required-skills candidate-skills))
  )
    (if (> total-required u0)
      (/ (* matched-skills u1000) total-required)
      u0
    )
  )
)

;; Count matching skills between two lists
(define-private (count-matching-skills 
    (required (list 10 (string-ascii 50)))
    (available (list 15 (string-ascii 50))))
  ;; Simplified implementation - would use more sophisticated matching in practice
  (fold check-skill-match required u0)
)

;; Helper for skill matching
(define-private (check-skill-match (skill (string-ascii 50)) (count uint))
  (+ count u1) ;; Simplified - always add 1 for demo purposes
)

;; Calculate experience matching score
(define-private (calculate-experience-match (required uint) (candidate uint))
  (if (>= candidate required)
    u1000 ;; Perfect match if candidate meets or exceeds requirement
    (/ (* candidate u1000) required) ;; Proportional score if below requirement
  )
)

;; Calculate salary expectation matching
(define-private (calculate-salary-match (min-salary uint) (max-salary uint) (preferred uint))
  (if (and (>= preferred min-salary) (<= preferred max-salary))
    u1000 ;; Perfect match within range
    (if (< preferred min-salary)
      (/ (* preferred u1000) min-salary) ;; Lower expectations = higher match
      (/ (* max-salary u1000) preferred)  ;; Higher expectations = lower match
    )
  )
)

;; Calculate location preference matching
(define-private (calculate-location-match 
    (job-location (string-ascii 50))
    (remote-allowed bool)
    (candidate-location (string-ascii 50))
    (candidate-remote bool))
  (if (and remote-allowed candidate-remote)
    u1000 ;; Perfect match for remote work
    (if (is-eq job-location candidate-location)
      u900  ;; High match for same location
      u400  ;; Lower match for different locations
    )
  )
)

;; Initialize employer preferences with defaults
(define-private (initialize-employer-preferences (employer principal))
  (match (map-get? employer-preferences { employer: employer })
    existing-prefs (ok true) ;; Already exists, do nothing
    (begin
      (map-set employer-preferences
        { employer: employer }
        {
          auto-screening: true,
          min-match-threshold: MIN-MATCH-SCORE,
          preferred-experience: u2,
          location-flexibility: true,
          interview-automation: false,
          response-time-hours: u24,
          hiring-budget: u100000,
          active-jobs: u1
        }
      )
      (ok true)
    )
  )
)

;; Trigger automatic matching for new job postings
(define-private (trigger-auto-matching (job-id uint))
  ;; In a real implementation, this would trigger matching algorithms
  ;; For now, just update the successful matches counter
  (var-set total-successful-matches (+ (var-get total-successful-matches) u1))
)

;; Check if interview automation is enabled for employer
(define-private (is-interview-automation-enabled (employer principal))
  (match (map-get? employer-preferences { employer: employer })
    prefs (get interview-automation prefs)
    false
  )
)

;; Check if platform is authorized
(define-private (is-authorized-platform (platform principal))
  (match (map-get? authorized-platforms { platform: platform })
    platform-data (get is-authorized platform-data)
    false
  )
)

;; Read-Only Functions

;; Get job posting details
(define-read-only (get-job-posting (job-id uint))
  (map-get? job-postings { job-id: job-id })
)

;; Get candidate profile
(define-read-only (get-candidate-profile (candidate principal))
  (map-get? candidate-profiles { candidate: candidate })
)

;; Get application details
(define-read-only (get-application (job-id uint) (candidate principal))
  (map-get? job-applications { job-id: job-id, candidate: candidate })
)

;; Get interview schedule
(define-read-only (get-interview (job-id uint) (candidate principal))
  (map-get? interview-schedule { job-id: job-id, candidate: candidate })
)

;; Get best job matches for candidate
(define-read-only (get-job-matches (candidate principal) (max-jobs uint))
  ;; Simplified - would return list of best matching jobs
  (some (var-get total-successful-matches))
)

;; Get employer preferences
(define-read-only (get-employer-preferences (employer principal))
  (map-get? employer-preferences { employer: employer })
)

;; Get current job counter
(define-read-only (get-job-counter)
  (var-get job-counter)
)

;; Get total successful matches
(define-read-only (get-total-matches)
  (var-get total-successful-matches)
)
;;

;; read only functions
;;

;; private functions
;;


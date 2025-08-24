;; Syndicated Loan Management System - Bank Participation Contract
;; Manages multi-bank participation in syndicated loans

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-LOAN-NOT-FOUND (err u201))
(define-constant ERR-BANK-NOT-FOUND (err u202))
(define-constant ERR-BANK-ALREADY-PARTICIPATING (err u203))
(define-constant ERR-INVALID-PARTICIPATION (err u204))
(define-constant ERR-INVALID-COMMITMENT (err u205))
(define-constant ERR-INSUFFICIENT-COMMITMENT (err u206))
(define-constant ERR-SYNDICATE-FULL (err u207))
(define-constant ERR-MINIMUM-PARTICIPATION (err u208))
(define-constant ERR-INVALID-ROLE (err u209))
(define-constant ERR-LEAD-ARRANGER-EXISTS (err u210))
(define-constant ERR-AGENT-BANK-EXISTS (err u211))
(define-constant ERR-CANNOT-REMOVE-LEAD (err u212))
(define-constant ERR-VOTING-PERIOD-EXPIRED (err u213))
(define-constant ERR-ALREADY-VOTED (err u214))
(define-constant ERR-INVALID-VOTE (err u215))

;; Bank Role Constants
(define-constant ROLE-LEAD-ARRANGER u1)
(define-constant ROLE-AGENT-BANK u2)
(define-constant ROLE-PARTICIPANT u3)
(define-constant ROLE-CO-ARRANGER u4)

;; Participation Status Constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-WITHDRAWN u2)
(define-constant STATUS-DEFAULTED u3)

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var minimum-participation-bps uint u100) ;; 1% minimum
(define-data-var maximum-participants uint u50)

;; Data Maps
(define-map bank-participations
  { loan-id: uint, bank: principal }
  {
    commitment-amount: uint,
    participation-bps: uint, ;; basis points (10000 = 100%)
    role: uint,
    entry-date: uint,
    status: uint,
    voting-power: uint,
    fees-earned: uint,
    last-payment-date: (optional uint)
  }
)

(define-map loan-syndicate-info
  { loan-id: uint }
  {
    total-commitment: uint,
    participant-count: uint,
    lead-arranger: (optional principal),
    agent-bank: (optional principal),
    syndicate-formed: bool,
    formation-date: (optional uint)
  }
)

(define-map bank-profiles
  { bank: principal }
  {
    bank-name: (string-ascii 100),
    regulatory-id: (string-ascii 50),
    credit-rating: (string-ascii 10),
    max-single-exposure: uint,
    total-exposure: uint,
    active-loans: uint,
    registration-date: uint,
    status: uint ;; 0=pending, 1=active, 2=suspended
  }
)

(define-map syndicate-votes
  { loan-id: uint, proposal-id: uint }
  {
    proposal-type: (string-ascii 50),
    description: (string-ascii 500),
    proposer: principal,
    creation-date: uint,
    voting-deadline: uint,
    votes-for: uint,
    votes-against: uint,
    total-voting-power: uint,
    status: uint ;; 0=active, 1=passed, 2=rejected, 3=expired
  }
)

(define-map bank-votes
  { loan-id: uint, proposal-id: uint, bank: principal }
  {
    vote: bool, ;; true=for, false=against
    voting-power: uint,
    vote-date: uint
  }
)

(define-map authorized-operators
  { operator: principal }
  { authorized: bool }
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-authorized-operator)
  (default-to false (get authorized (map-get? authorized-operators { operator: tx-sender })))
)

(define-private (is-authorized)
  (or (is-contract-owner) (is-authorized-operator))
)

(define-private (is-participating-bank (loan-id uint) (bank principal))
  (is-some (map-get? bank-participations { loan-id: loan-id, bank: bank }))
)

;; Read-only Functions
(define-read-only (get-bank-participation (loan-id uint) (bank principal))
  (map-get? bank-participations { loan-id: loan-id, bank: bank })
)

(define-read-only (get-syndicate-info (loan-id uint))
  (map-get? loan-syndicate-info { loan-id: loan-id })
)

(define-read-only (get-bank-profile (bank principal))
  (map-get? bank-profiles { bank: bank })
)

(define-read-only (get-syndicate-vote (loan-id uint) (proposal-id uint))
  (map-get? syndicate-votes { loan-id: loan-id, proposal-id: proposal-id })
)

(define-read-only (get-bank-vote (loan-id uint) (proposal-id uint) (bank principal))
  (map-get? bank-votes { loan-id: loan-id, proposal-id: proposal-id, bank: bank })
)

(define-read-only (calculate-total-commitment (loan-id uint))
  (match (get-syndicate-info loan-id)
    syndicate-data (ok (get total-commitment syndicate-data))
    (ok u0)
  )
)

(define-read-only (get-participation-percentage (loan-id uint) (bank principal))
  (match (get-bank-participation loan-id bank)
    participation-data (ok (get participation-bps participation-data))
    (ok u0)
  )
)

(define-read-only (is-syndicate-formed (loan-id uint))
  (match (get-syndicate-info loan-id)
    syndicate-data (get syndicate-formed syndicate-data)
    false
  )
)

;; Administrative Functions
(define-public (add-authorized-operator (operator principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-operators { operator: operator } { authorized: true }))
  )
)

(define-public (set-minimum-participation (bps uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= bps u1) (<= bps u1000)) ERR-INVALID-PARTICIPATION)
    (ok (var-set minimum-participation-bps bps))
  )
)

(define-public (set-maximum-participants (max-count uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= max-count u2) (<= max-count u100)) ERR-INVALID-PARTICIPATION)
    (ok (var-set maximum-participants max-count))
  )
)

;; Bank Registration Functions
(define-public (register-bank
  (bank-name (string-ascii 100))
  (regulatory-id (string-ascii 50))
  (credit-rating (string-ascii 10))
  (max-single-exposure uint)
)
  (let (
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (> max-single-exposure u0) ERR-INVALID-COMMITMENT)

    (map-set bank-profiles
      { bank: tx-sender }
      {
        bank-name: bank-name,
        regulatory-id: regulatory-id,
        credit-rating: credit-rating,
        max-single-exposure: max-single-exposure,
        total-exposure: u0,
        active-loans: u0,
        registration-date: current-time,
        status: u1
      }
    )
    (ok true)
  )
)

(define-public (update-bank-profile
  (max-single-exposure uint)
  (credit-rating (string-ascii 10))
)
  (match (get-bank-profile tx-sender)
    bank-data
      (begin
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (> max-single-exposure u0) ERR-INVALID-COMMITMENT)

        (map-set bank-profiles
          { bank: tx-sender }
          (merge bank-data {
            max-single-exposure: max-single-exposure,
            credit-rating: credit-rating
          })
        )
        (ok true)
      )
    ERR-BANK-NOT-FOUND
  )
)

;; Syndicate Participation Functions
(define-public (add-participant
  (loan-id uint)
  (bank principal)
  (commitment-amount uint)
  (participation-bps uint)
  (role uint)
)
  (let (
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    (syndicate-data (default-to
      {
        total-commitment: u0,
        participant-count: u0,
        lead-arranger: none,
        agent-bank: none,
        syndicate-formed: false,
        formation-date: none
      }
      (map-get? loan-syndicate-info { loan-id: loan-id })
    ))
    (bank-data (unwrap! (get-bank-profile bank) ERR-BANK-NOT-FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-participating-bank loan-id bank)) ERR-BANK-ALREADY-PARTICIPATING)
    (asserts! (> commitment-amount u0) ERR-INVALID-COMMITMENT)
    (asserts! (and (>= participation-bps (var-get minimum-participation-bps)) (<= participation-bps u10000)) ERR-INVALID-PARTICIPATION)
    (asserts! (and (>= role u1) (<= role u4)) ERR-INVALID-ROLE)
    (asserts! (< (get participant-count syndicate-data) (var-get maximum-participants)) ERR-SYNDICATE-FULL)
    (asserts! (<= commitment-amount (get max-single-exposure bank-data)) ERR-INSUFFICIENT-COMMITMENT)

    ;; Check role-specific constraints
    (asserts! (or (not (is-eq role ROLE-LEAD-ARRANGER)) (is-none (get lead-arranger syndicate-data))) ERR-LEAD-ARRANGER-EXISTS)
    (asserts! (or (not (is-eq role ROLE-AGENT-BANK)) (is-none (get agent-bank syndicate-data))) ERR-AGENT-BANK-EXISTS)

    ;; Add bank participation
    (map-set bank-participations
      { loan-id: loan-id, bank: bank }
      {
        commitment-amount: commitment-amount,
        participation-bps: participation-bps,
        role: role,
        entry-date: current-time,
        status: STATUS-ACTIVE,
        voting-power: participation-bps,
        fees-earned: u0,
        last-payment-date: none
      }
    )

    ;; Update syndicate info
    (map-set loan-syndicate-info
      { loan-id: loan-id }
      (merge syndicate-data {
        total-commitment: (+ (get total-commitment syndicate-data) commitment-amount),
        participant-count: (+ (get participant-count syndicate-data) u1),
        lead-arranger: (if (is-eq role ROLE-LEAD-ARRANGER) (some bank) (get lead-arranger syndicate-data)),
        agent-bank: (if (is-eq role ROLE-AGENT-BANK) (some bank) (get agent-bank syndicate-data))
      })
    )

    ;; Update bank profile
    (map-set bank-profiles
      { bank: bank }
      (merge bank-data {
        total-exposure: (+ (get total-exposure bank-data) commitment-amount),
        active-loans: (+ (get active-loans bank-data) u1)
      })
    )

    (ok true)
  )
)

(define-public (remove-participant (loan-id uint) (bank principal))
  (match (get-bank-participation loan-id bank)
    participation-data
      (let (
        (syndicate-data (unwrap! (get-syndicate-info loan-id) ERR-LOAN-NOT-FOUND))
        (bank-data (unwrap! (get-bank-profile bank) ERR-BANK-NOT-FOUND))
        (commitment (get commitment-amount participation-data))
        (role (get role participation-data))
      )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq role ROLE-LEAD-ARRANGER)) ERR-CANNOT-REMOVE-LEAD)
        (asserts! (not (get syndicate-formed syndicate-data)) ERR-NOT-AUTHORIZED)

        ;; Update participation status
        (map-set bank-participations
          { loan-id: loan-id, bank: bank }
          (merge participation-data { status: STATUS-WITHDRAWN })
        )

        ;; Update syndicate info
        (map-set loan-syndicate-info
          { loan-id: loan-id }
          (merge syndicate-data {
            total-commitment: (- (get total-commitment syndicate-data) commitment),
            participant-count: (- (get participant-count syndicate-data) u1),
            agent-bank: (if (is-eq role ROLE-AGENT-BANK) none (get agent-bank syndicate-data))
          })
        )

        ;; Update bank profile
        (map-set bank-profiles
          { bank: bank }
          (merge bank-data {
            total-exposure: (- (get total-exposure bank-data) commitment),
            active-loans: (- (get active-loans bank-data) u1)
          })
        )

        (ok true)
      )
    ERR-BANK-NOT-FOUND
  )
)

(define-public (form-syndicate (loan-id uint))
  (match (get-syndicate-info loan-id)
    syndicate-data
      (let (
        (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
      )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
        (asserts! (not (get syndicate-formed syndicate-data)) ERR-NOT-AUTHORIZED)
        (asserts! (is-some (get lead-arranger syndicate-data)) ERR-LEAD-ARRANGER-EXISTS)
        (asserts! (>= (get participant-count syndicate-data) u2) ERR-MINIMUM-PARTICIPATION)

        (map-set loan-syndicate-info
          { loan-id: loan-id }
          (merge syndicate-data {
            syndicate-formed: true,
            formation-date: (some current-time)
          })
        )
        (ok true)
      )
    ERR-LOAN-NOT-FOUND
  )
)

;; Voting Functions
(define-public (create-proposal
  (loan-id uint)
  (proposal-id uint)
  (proposal-type (string-ascii 50))
  (description (string-ascii 500))
  (voting-period-days uint)
)
  (let (
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    (voting-deadline (+ current-time (* voting-period-days u86400)))
    (syndicate-data (unwrap! (get-syndicate-info loan-id) ERR-LOAN-NOT-FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (is-participating-bank loan-id tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get syndicate-formed syndicate-data) ERR-NOT-AUTHORIZED)
    (asserts! (> voting-period-days u0) ERR-INVALID-VOTE)

    (map-set syndicate-votes
      { loan-id: loan-id, proposal-id: proposal-id }
      {
        proposal-type: proposal-type,
        description: description,
        proposer: tx-sender,
        creation-date: current-time,
        voting-deadline: voting-deadline,
        votes-for: u0,
        votes-against: u0,
        total-voting-power: u0,
        status: u0
      }
    )
    (ok true)
  )
)

(define-public (cast-vote (loan-id uint) (proposal-id uint) (vote bool))
  (match (get-syndicate-vote loan-id proposal-id)
    vote-data
      (match (get-bank-participation loan-id tx-sender)
        participation-data
          (let (
            (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
            (voting-power (get voting-power participation-data))
          )
            (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
            (asserts! (< current-time (get voting-deadline vote-data)) ERR-VOTING-PERIOD-EXPIRED)
            (asserts! (is-none (get-bank-vote loan-id proposal-id tx-sender)) ERR-ALREADY-VOTED)
            (asserts! (is-eq (get status vote-data) u0) ERR-INVALID-VOTE)

            ;; Record the vote
            (map-set bank-votes
              { loan-id: loan-id, proposal-id: proposal-id, bank: tx-sender }
              {
                vote: vote,
                voting-power: voting-power,
                vote-date: current-time
              }
            )

            ;; Update vote tallies
            (map-set syndicate-votes
              { loan-id: loan-id, proposal-id: proposal-id }
              (merge vote-data {
                votes-for: (if vote (+ (get votes-for vote-data) voting-power) (get votes-for vote-data)),
                votes-against: (if vote (get votes-against vote-data) (+ (get votes-against vote-data) voting-power)),
                total-voting-power: (+ (get total-voting-power vote-data) voting-power)
              })
            )

            (ok true)
          )
        ERR-BANK-NOT-FOUND
      )
    ERR-LOAN-NOT-FOUND
  )
)

(define-public (finalize-vote (loan-id uint) (proposal-id uint))
  (match (get-syndicate-vote loan-id proposal-id)
    vote-data
      (let (
        (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (votes-for (get votes-for vote-data))
        (votes-against (get votes-against vote-data))
        (total-votes (+ votes-for votes-against))
        (majority-threshold (/ (* (get total-voting-power vote-data) u5000) u10000)) ;; 50%
        (new-status (if (>= votes-for majority-threshold) u1 u2)) ;; 1=passed, 2=rejected
      )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (or (>= current-time (get voting-deadline vote-data)) (is-authorized)) ERR-VOTING-PERIOD-EXPIRED)
        (asserts! (is-eq (get status vote-data) u0) ERR-INVALID-VOTE)

        (map-set syndicate-votes
          { loan-id: loan-id, proposal-id: proposal-id }
          (merge vote-data { status: new-status })
        )

        (ok new-status)
      )
    ERR-LOAN-NOT-FOUND
  )
)

;; Utility Functions
(define-public (get-active-participants (loan-id uint))
  (ok (get-participants-by-status loan-id STATUS-ACTIVE))
)

(define-private (get-participants-by-status (loan-id uint) (target-status uint))
  ;; This would need to be implemented with a more complex iteration pattern
  ;; For now, returning a placeholder
  (list)
)

(define-public (calculate-voting-power (loan-id uint) (bank principal))
  (match (get-bank-participation loan-id bank)
    participation-data
      (if (is-eq (get status participation-data) STATUS-ACTIVE)
        (ok (get voting-power participation-data))
        (ok u0)
      )
    (ok u0)
  )
)

;; Emergency Functions
(define-public (emergency-suspend-bank (bank principal))
  (match (get-bank-profile bank)
    bank-data
      (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-set bank-profiles
          { bank: bank }
          (merge bank-data { status: u2 })
        )
        (ok true)
      )
    ERR-BANK-NOT-FOUND
  )
)

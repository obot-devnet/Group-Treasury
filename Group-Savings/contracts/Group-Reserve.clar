;; title: community-savings-vault
;; version: 1.0.0
;; summary: A decentralized savings pool platform enabling groups to collectively save and democratically manage fund withdrawals
;; description: This smart contract facilitates community-based savings groups where members can contribute funds to a shared pool and vote on withdrawal proposals. Each group operates independently with democratic governance, requiring majority approval for fund disbursements. Members track individual contributions while maintaining collective ownership of pooled resources.

(define-constant contract-deployer tx-sender)
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-GROUP-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-MEMBER (err u102))
(define-constant ERR-NOT-MEMBER (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))
(define-constant ERR-DUPLICATE-VOTE (err u106))
(define-constant ERR-NO-ACTIVE-PROPOSAL (err u107))
(define-constant ERR-PROPOSAL-EXPIRED (err u108))
(define-constant ERR-PROPOSAL-STILL-ACTIVE (err u109))
(define-constant ERR-PROPOSAL-REJECTED (err u110))
(define-constant ERR-INVALID-GROUP-NAME (err u111))
(define-constant PROPOSAL-DURATION-BLOCKS u144)

(define-data-var next-group-id-counter uint u0)

(define-map group-registry
  { group-id: uint }
  {
    group-name: (string-ascii 50),
    pooled-balance: uint,
    total-members: uint,
    pending-proposal: (optional {
      requested-by: principal,
      withdrawal-amount: uint,
      proposal-reason: (string-ascii 100),
      affirmative-votes: uint,
      negative-votes: uint,
      voting-deadline: uint
    })
  }
)

(define-map membership-records
  { group-id: uint, member-address: principal }
  { enrollment-block: uint, total-contributed: uint }
)

(define-map proposal-vote-records
  { group-id: uint, member-address: principal }
  { has-voted: bool, vote-choice: bool }
)

;; Helper function to validate group name
(define-private (is-valid-group-name (name (string-ascii 50)))
  (> (len name) u0)
)

;; Helper function to validate group ID exists
(define-private (is-valid-group-id (group-id uint))
  (and 
    (> group-id u0)
    (<= group-id (var-get next-group-id-counter))
  )
)

(define-public (initialize-savings-group (group-name (string-ascii 50)))
  (let
    (
      (assigned-group-id (+ (var-get next-group-id-counter) u1))
    )
    ;; Validate group name is not empty
    (asserts! (is-valid-group-name group-name) ERR-INVALID-GROUP-NAME)
    
    (map-set membership-records
      { group-id: assigned-group-id, member-address: tx-sender }
      { enrollment-block: stacks-block-height, total-contributed: u0 }
    )
    (map-set group-registry
      { group-id: assigned-group-id }
      {
        group-name: group-name,
        pooled-balance: u0,
        total-members: u1,
        pending-proposal: none
      }
    )
    (var-set next-group-id-counter assigned-group-id)
    (ok assigned-group-id)
  )
)

(define-public (enroll-in-group (target-group-id uint))
  (begin
    ;; Validate group ID is in valid range
    (asserts! (is-valid-group-id target-group-id) ERR-GROUP-NOT-FOUND)
    (let
      (
        (group-data (unwrap! (map-get? group-registry { group-id: target-group-id }) ERR-GROUP-NOT-FOUND))
        (existing-membership (map-get? membership-records { group-id: target-group-id, member-address: tx-sender }))
      )
      (asserts! (is-none existing-membership) ERR-ALREADY-MEMBER)
      (map-set membership-records
        { group-id: target-group-id, member-address: tx-sender }
        { enrollment-block: stacks-block-height, total-contributed: u0 }
      )
      (map-set group-registry
        { group-id: target-group-id }
        (merge group-data { total-members: (+ (get total-members group-data) u1) })
      )
      (ok true)
    )
  )
)

(define-public (deposit-to-pool (target-group-id uint) (deposit-amount uint))
  (begin
    ;; Validate group ID is in valid range
    (asserts! (is-valid-group-id target-group-id) ERR-GROUP-NOT-FOUND)
    (asserts! (> deposit-amount u0) ERR-INVALID-AMOUNT)
    (let
      (
        (group-data (unwrap! (map-get? group-registry { group-id: target-group-id }) ERR-GROUP-NOT-FOUND))
        (member-data (unwrap! (map-get? membership-records { group-id: target-group-id, member-address: tx-sender }) ERR-NOT-MEMBER))
      )
      (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
      (map-set group-registry
        { group-id: target-group-id }
        (merge group-data { pooled-balance: (+ (get pooled-balance group-data) deposit-amount) })
      )
      (map-set membership-records
        { group-id: target-group-id, member-address: tx-sender }
        (merge member-data { total-contributed: (+ (get total-contributed member-data) deposit-amount) })
      )
      (ok true)
    )
  )
)

(define-public (submit-withdrawal-proposal (target-group-id uint) (withdrawal-amount uint) (proposal-reason (string-ascii 100)))
  (begin
    ;; Validate group ID is in valid range
    (asserts! (is-valid-group-id target-group-id) ERR-GROUP-NOT-FOUND)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT)
    (let
      (
        (group-data (unwrap! (map-get? group-registry { group-id: target-group-id }) ERR-GROUP-NOT-FOUND))
        (member-data (unwrap! (map-get? membership-records { group-id: target-group-id, member-address: tx-sender }) ERR-NOT-MEMBER))
      )
      (asserts! (is-none (get pending-proposal group-data)) ERR-DUPLICATE-VOTE)
      (asserts! (<= withdrawal-amount (get pooled-balance group-data)) ERR-INSUFFICIENT-FUNDS)
      (map-set group-registry
        { group-id: target-group-id }
        (merge group-data {
          pending-proposal: (some {
            requested-by: tx-sender,
            withdrawal-amount: withdrawal-amount,
            proposal-reason: proposal-reason,
            affirmative-votes: u0,
            negative-votes: u0,
            voting-deadline: (+ stacks-block-height PROPOSAL-DURATION-BLOCKS)
          })
        })
      )
      (ok true)
    )
  )
)

(define-public (cast-vote (target-group-id uint) (approve-proposal bool))
  (begin
    ;; Validate group ID is in valid range
    (asserts! (is-valid-group-id target-group-id) ERR-GROUP-NOT-FOUND)
    (let
      (
        (group-data (unwrap! (map-get? group-registry { group-id: target-group-id }) ERR-GROUP-NOT-FOUND))
        (active-proposal (unwrap! (get pending-proposal group-data) ERR-NO-ACTIVE-PROPOSAL))
        (member-data (unwrap! (map-get? membership-records { group-id: target-group-id, member-address: tx-sender }) ERR-NOT-MEMBER))
        (existing-vote (default-to { has-voted: false, vote-choice: false } (map-get? proposal-vote-records { group-id: target-group-id, member-address: tx-sender })))
      )
      (asserts! (< stacks-block-height (get voting-deadline active-proposal)) ERR-PROPOSAL-EXPIRED)
      (asserts! (not (get has-voted existing-vote)) ERR-DUPLICATE-VOTE)
      (map-set proposal-vote-records
        { group-id: target-group-id, member-address: tx-sender }
        { has-voted: true, vote-choice: approve-proposal }
      )
      (map-set group-registry
        { group-id: target-group-id }
        (merge group-data {
          pending-proposal: (some (merge active-proposal {
            affirmative-votes: (if approve-proposal (+ (get affirmative-votes active-proposal) u1) (get affirmative-votes active-proposal)),
            negative-votes: (if (not approve-proposal) (+ (get negative-votes active-proposal) u1) (get negative-votes active-proposal))
          }))
        })
      )
      (ok true)
    )
  )
)

(define-public (finalize-proposal (target-group-id uint))
  (begin
    ;; Validate group ID is in valid range
    (asserts! (is-valid-group-id target-group-id) ERR-GROUP-NOT-FOUND)
    (let
      (
        (group-data (unwrap! (map-get? group-registry { group-id: target-group-id }) ERR-GROUP-NOT-FOUND))
        (active-proposal (unwrap! (get pending-proposal group-data) ERR-NO-ACTIVE-PROPOSAL))
      )
      (asserts! (>= stacks-block-height (get voting-deadline active-proposal)) ERR-PROPOSAL-STILL-ACTIVE)
      (asserts! (> (get affirmative-votes active-proposal) (get negative-votes active-proposal)) ERR-PROPOSAL-REJECTED)
      (try! (as-contract (stx-transfer? (get withdrawal-amount active-proposal) tx-sender (get requested-by active-proposal))))
      (map-set group-registry
        { group-id: target-group-id }
        (merge group-data {
          pooled-balance: (- (get pooled-balance group-data) (get withdrawal-amount active-proposal)),
          pending-proposal: none
        })
      )
      (ok true)
    )
  )
)

(define-read-only (retrieve-group-info (target-group-id uint))
  (map-get? group-registry { group-id: target-group-id })
)

(define-read-only (retrieve-member-info (target-group-id uint) (member-address principal))
  (map-get? membership-records { group-id: target-group-id, member-address: member-address })
)

(define-read-only (retrieve-vote-status (target-group-id uint) (member-address principal))
  (map-get? proposal-vote-records { group-id: target-group-id, member-address: member-address })
)
;; Proposal Executor Contract
;; Manages proposal submission, voting, discussion, and execution with time-locks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-insufficient-deposit (err u203))
(define-constant err-invalid-state (err u204))
(define-constant err-quorum-not-met (err u205))
(define-constant err-already-voted (err u206))
(define-constant err-timelock-active (err u207))
(define-constant err-voting-closed (err u208))
(define-constant err-invalid-vote (err u209))

;; Proposal states
(define-constant state-pending u0)
(define-constant state-active u1)
(define-constant state-passed u2)
(define-constant state-rejected u3)
(define-constant state-executed u4)
(define-constant state-cancelled u5)

;; Voting mechanisms
(define-constant vote-simple-majority u1)
(define-constant vote-supermajority u2)
(define-constant vote-quadratic u3)

;; Configuration
(define-constant min-proposal-deposit u500)
(define-constant discussion-period u144) ;; ~1 day in blocks
(define-constant voting-period u1008) ;; ~1 week in blocks
(define-constant timelock-period u288) ;; ~2 days in blocks
(define-constant quorum-percentage u20) ;; 20% of total voting power

;; Data Variables
(define-data-var next-proposal-id uint u1)
(define-data-var total-voting-power uint u0)
(define-data-var next-comment-id uint u1)

;; Data Maps
(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    voting-mechanism: uint,
    state: uint,
    submitted-at: uint,
    discussion-end: uint,
    voting-end: uint,
    execution-after: uint,
    deposit: uint,
    yes-votes: uint,
    no-votes: uint,
    total-votes-cast: uint,
    required-majority: uint
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  {
    vote-weight: uint,
    support: bool,
    timestamp: uint
  }
)

(define-map comments
  uint
  {
    proposal-id: uint,
    commenter: principal,
    content: (string-utf8 280),
    timestamp: uint,
    parent-comment: (optional uint)
  }
)

(define-map proposal-execution
  uint
  {
    executed: bool,
    execution-timestamp: uint,
    execution-result: (string-ascii 100)
  }
)

(define-map voter-participation
  principal
  {
    proposals-voted: uint,
    total-weight-cast: uint
  }
)

;; Read-only functions

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-proposal-state (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data (ok (get state proposal-data))
    err-not-found
  )
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-comment (comment-id uint))
  (map-get? comments comment-id)
)

(define-read-only (check-quorum (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      (let
        (
          (total-votes (get total-votes-cast proposal-data))
          (required-votes (/ (* (var-get total-voting-power) quorum-percentage) u100))
        )
        (ok (>= total-votes required-votes))
      )
    err-not-found
  )
)

(define-read-only (calculate-result (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      (let
        (
          (yes (get yes-votes proposal-data))
          (no (get no-votes proposal-data))
          (mechanism (get voting-mechanism proposal-data))
          (required-majority (get required-majority proposal-data))
          (total (+ yes no))
        )
        (if (is-eq mechanism vote-supermajority)
          (ok (>= (* yes u100) (* total required-majority)))
          (ok (> yes no))
        )
      )
    err-not-found
  )
)

(define-read-only (get-voter-stats (voter principal))
  (ok (map-get? voter-participation voter))
)

(define-read-only (is-voting-active (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      (ok (and 
        (>= stacks-block-height (get discussion-end proposal-data))
        (<= stacks-block-height (get voting-end proposal-data))
        (is-eq (get state proposal-data) state-active)
      ))
    err-not-found
  )
)

(define-read-only (can-execute (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      (ok (and
        (is-eq (get state proposal-data) state-passed)
        (>= stacks-block-height (get execution-after proposal-data))
      ))
    err-not-found
  )
)

;; Public functions

(define-public (submit-proposal 
  (title (string-ascii 100)) 
  (description (string-utf8 500)) 
  (voting-mechanism uint)
  (required-majority uint)
  (deposit uint))
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (proposer tx-sender)
    )
    (asserts! (>= deposit min-proposal-deposit) err-insufficient-deposit)
    (asserts! (or (is-eq voting-mechanism vote-simple-majority) 
                  (is-eq voting-mechanism vote-supermajority)
                  (is-eq voting-mechanism vote-quadratic)) err-invalid-vote)
    
    (map-set proposals proposal-id {
      proposer: proposer,
      title: title,
      description: description,
      voting-mechanism: voting-mechanism,
      state: state-pending,
      submitted-at: stacks-block-height,
      discussion-end: (+ stacks-block-height discussion-period),
      voting-end: (+ stacks-block-height (+ discussion-period voting-period)),
      execution-after: (+ stacks-block-height (+ discussion-period (+ voting-period timelock-period))),
      deposit: deposit,
      yes-votes: u0,
      no-votes: u0,
      total-votes-cast: u0,
      required-majority: required-majority
    })
    
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (activate-proposal (proposal-id uint))
  (let
    (
      (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get state proposal-data) state-pending) err-invalid-state)
    (asserts! (>= stacks-block-height (get discussion-end proposal-data)) err-invalid-state)
    
    (map-set proposals proposal-id (merge proposal-data { state: state-active }))
    (ok true)
  )
)

(define-public (cast-vote (proposal-id uint) (support bool) (vote-weight uint))
  (let
    (
      (voter tx-sender)
      (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
      (existing-vote (map-get? votes { proposal-id: proposal-id, voter: voter }))
    )
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (unwrap! (is-voting-active proposal-id) err-voting-closed) err-voting-closed)
    
    (map-set votes { proposal-id: proposal-id, voter: voter } {
      vote-weight: vote-weight,
      support: support,
      timestamp: stacks-block-height
    })
    
    (if support
      (map-set proposals proposal-id 
        (merge proposal-data { 
          yes-votes: (+ (get yes-votes proposal-data) vote-weight),
          total-votes-cast: (+ (get total-votes-cast proposal-data) vote-weight)
        }))
      (map-set proposals proposal-id 
        (merge proposal-data { 
          no-votes: (+ (get no-votes proposal-data) vote-weight),
          total-votes-cast: (+ (get total-votes-cast proposal-data) vote-weight)
        }))
    )
    
    (let
      (
        (current-stats (default-to { proposals-voted: u0, total-weight-cast: u0 } (map-get? voter-participation voter)))
      )
      (map-set voter-participation voter {
        proposals-voted: (+ (get proposals-voted current-stats) u1),
        total-weight-cast: (+ (get total-weight-cast current-stats) vote-weight)
      })
    )
    
    (ok true)
  )
)

(define-public (finalize-proposal (proposal-id uint))
  (let
    (
      (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
      (quorum-met (unwrap! (check-quorum proposal-id) err-not-found))
      (passed (unwrap! (calculate-result proposal-id) err-not-found))
    )
    (asserts! (is-eq (get state proposal-data) state-active) err-invalid-state)
    (asserts! (> stacks-block-height (get voting-end proposal-data)) err-invalid-state)
    (asserts! quorum-met err-quorum-not-met)
    
    (if passed
      (map-set proposals proposal-id (merge proposal-data { state: state-passed }))
      (map-set proposals proposal-id (merge proposal-data { state: state-rejected }))
    )
    
    (ok passed)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
    )
    (asserts! (unwrap! (can-execute proposal-id) err-timelock-active) err-timelock-active)
    
    (map-set proposals proposal-id (merge proposal-data { state: state-executed }))
    
    (map-set proposal-execution proposal-id {
      executed: true,
      execution-timestamp: stacks-block-height,
      execution-result: "executed-successfully"
    })
    
    (ok true)
  )
)

(define-public (add-comment (proposal-id uint) (content (string-utf8 280)) (parent (optional uint)))
  (let
    (
      (comment-id (var-get next-comment-id))
      (commenter tx-sender)
    )
    (asserts! (is-some (map-get? proposals proposal-id)) err-not-found)
    
    (map-set comments comment-id {
      proposal-id: proposal-id,
      commenter: commenter,
      content: content,
      timestamp: stacks-block-height,
      parent-comment: parent
    })
    
    (var-set next-comment-id (+ comment-id u1))
    (ok comment-id)
  )
)

(define-public (cancel-proposal (proposal-id uint))
  (let
    (
      (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get proposer proposal-data)) (is-eq tx-sender contract-owner)) err-unauthorized)
    (asserts! (not (is-eq (get state proposal-data) state-executed)) err-invalid-state)
    
    (map-set proposals proposal-id (merge proposal-data { state: state-cancelled }))
    (ok true)
  )
)

(define-public (set-total-voting-power (new-power uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set total-voting-power new-power)
    (ok true)
  )
)

;; Private functions

(define-private (calculate-quadratic-weight (token-amount uint))
  (sqrti token-amount)
)


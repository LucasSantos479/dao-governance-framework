;; Membership Registry Contract
;; Manages member identities, governance tokens, reputation, and voting power delegation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-insufficient-stake (err u104))
(define-constant err-invalid-tier (err u105))
(define-constant err-cannot-delegate-self (err u106))

;; Membership tier levels
(define-constant tier-basic u1)
(define-constant tier-standard u2)
(define-constant tier-premium u3)

;; Minimum stake requirements per tier
(define-constant min-stake-basic u1000)
(define-constant min-stake-standard u5000)
(define-constant min-stake-premium u10000)

;; Data Variables
(define-data-var total-members uint u0)
(define-data-var total-supply uint u0)

;; Data Maps
(define-map members
  principal
  {
    reputation: uint,
    tier: uint,
    stake: uint,
    joined-at: uint,
    proposals-created: uint,
    votes-cast: uint,
    is-active: bool
  }
)

(define-map governance-tokens
  principal
  {
    balance: uint,
    vested-amount: uint,
    vesting-start: uint,
    vesting-duration: uint
  }
)

(define-map delegations
  principal
  {
    delegate: (optional principal),
    delegated-power: uint
  }
)

(define-map delegated-to
  principal
  uint
)

(define-map participation-history
  { member: principal, action-id: uint }
  {
    action-type: (string-ascii 20),
    timestamp: uint,
    reputation-impact: int
  }
)

(define-map nft-ownership
  uint
  principal
)

(define-data-var next-nft-id uint u1)
(define-data-var next-action-id uint u1)

;; Read-only functions

(define-read-only (get-member (member principal))
  (map-get? members member)
)

(define-read-only (get-member-reputation (member principal))
  (match (map-get? members member)
    member-data (ok (get reputation member-data))
    err-not-found
  )
)

(define-read-only (get-governance-balance (member principal))
  (match (map-get? governance-tokens member)
    token-data (ok (get balance token-data))
    (ok u0)
  )
)

(define-read-only (get-voting-power (member principal))
  (let
    (
      (token-data (map-get? governance-tokens member))
      (base-power (match token-data 
        data (get balance data)
        u0))
      (delegated-power (default-to u0 (map-get? delegated-to member)))
    )
    (ok (+ base-power delegated-power))
  )
)

(define-read-only (get-delegation (member principal))
  (map-get? delegations member)
)

(define-read-only (get-total-members)
  (ok (var-get total-members))
)

(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

(define-read-only (get-vested-amount (member principal))
  (match (map-get? governance-tokens member)
    token-data
      (let
        (
          (vested (get vested-amount token-data))
          (start (get vesting-start token-data))
          (duration (get vesting-duration token-data))
          (elapsed (- stacks-block-height start))
        )
        (if (>= elapsed duration)
          (ok vested)
          (ok (/ (* vested elapsed) duration))
        )
      )
    (ok u0)
  )
)

(define-read-only (get-nft-owner (token-id uint))
  (ok (map-get? nft-ownership token-id))
)

;; Public functions

(define-public (register-member (stake-amount uint))
  (let
    (
      (member tx-sender)
      (tier-level (calculate-tier stake-amount))
    )
    (asserts! (is-none (map-get? members member)) err-already-exists)
    (asserts! (>= stake-amount min-stake-basic) err-insufficient-stake)
    
    (map-set members member {
      reputation: u100,
      tier: tier-level,
      stake: stake-amount,
      joined-at: stacks-block-height,
      proposals-created: u0,
      votes-cast: u0,
      is-active: true
    })
    
    (var-set total-members (+ (var-get total-members) u1))
    (ok true)
  )
)

(define-public (issue-governance-token (recipient principal) (amount uint) (vesting-duration uint))
  (let
    (
      (current-balance (default-to { balance: u0, vested-amount: u0, vesting-start: u0, vesting-duration: u0 } (map-get? governance-tokens recipient)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? members recipient)) err-not-found)
    
    (map-set governance-tokens recipient {
      balance: (+ (get balance current-balance) amount),
      vested-amount: amount,
      vesting-start: stacks-block-height,
      vesting-duration: vesting-duration
    })
    
    (var-set total-supply (+ (var-get total-supply) amount))
    (ok true)
  )
)

(define-public (delegate-votes (delegate-to principal))
  (let
    (
      (delegator tx-sender)
      (voting-power (unwrap! (get-voting-power delegator) err-not-found))
    )
    (asserts! (is-some (map-get? members delegator)) err-not-found)
    (asserts! (is-some (map-get? members delegate-to)) err-not-found)
    (asserts! (not (is-eq delegator delegate-to)) err-cannot-delegate-self)
    
    (map-set delegations delegator {
      delegate: (some delegate-to),
      delegated-power: voting-power
    })
    
    (map-set delegated-to delegate-to 
      (+ (default-to u0 (map-get? delegated-to delegate-to)) voting-power)
    )
    
    (ok true)
  )
)

(define-public (revoke-delegation)
  (let
    (
      (delegator tx-sender)
      (delegation-data (unwrap! (map-get? delegations delegator) err-not-found))
      (delegate-to (unwrap! (get delegate delegation-data) err-not-found))
      (delegated-power (get delegated-power delegation-data))
    )
    (map-set delegations delegator {
      delegate: none,
      delegated-power: u0
    })
    
    (map-set delegated-to delegate-to 
      (- (default-to u0 (map-get? delegated-to delegate-to)) delegated-power)
    )
    
    (ok true)
  )
)

(define-public (update-reputation (member principal) (reputation-change int))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-found))
      (current-reputation (get reputation member-data))
      (new-reputation (if (> reputation-change 0)
        (+ current-reputation (to-uint reputation-change))
        (if (> current-reputation (to-uint (* reputation-change -1)))
          (- current-reputation (to-uint (* reputation-change -1)))
          u0
        )
      ))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set members member (merge member-data { reputation: new-reputation }))
    
    (map-set participation-history 
      { member: member, action-id: (var-get next-action-id) }
      {
        action-type: "reputation-update",
        timestamp: stacks-block-height,
        reputation-impact: reputation-change
      }
    )
    
    (var-set next-action-id (+ (var-get next-action-id) u1))
    (ok true)
  )
)

(define-public (increment-proposals-created (member principal))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set members member 
      (merge member-data { proposals-created: (+ (get proposals-created member-data) u1) })
    )
    (ok true)
  )
)

(define-public (increment-votes-cast (member principal))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set members member 
      (merge member-data { votes-cast: (+ (get votes-cast member-data) u1) })
    )
    (ok true)
  )
)

(define-public (mint-membership-nft (recipient principal))
  (let
    (
      (token-id (var-get next-nft-id))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? members recipient)) err-not-found)
    
    (map-set nft-ownership token-id recipient)
    (var-set next-nft-id (+ token-id u1))
    
    (ok token-id)
  )
)

(define-public (upgrade-tier (new-stake uint))
  (let
    (
      (member tx-sender)
      (member-data (unwrap! (map-get? members member) err-not-found))
      (new-tier (calculate-tier new-stake))
    )
    (asserts! (> new-tier (get tier member-data)) err-invalid-tier)
    (asserts! (>= new-stake (get-min-stake-for-tier new-tier)) err-insufficient-stake)
    
    (map-set members member (merge member-data { tier: new-tier, stake: new-stake }))
    (ok true)
  )
)

;; Private functions

(define-private (calculate-tier (stake uint))
  (if (>= stake min-stake-premium)
    tier-premium
    (if (>= stake min-stake-standard)
      tier-standard
      tier-basic
    )
  )
)

(define-private (get-min-stake-for-tier (tier uint))
  (if (is-eq tier tier-premium)
    min-stake-premium
    (if (is-eq tier tier-standard)
      min-stake-standard
      min-stake-basic
    )
  )
)


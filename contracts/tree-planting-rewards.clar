;; Tokenized Community Tree-Planting Initiative
;; A smart contract that rewards verified tree planting with GREEN tokens

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-validator (err u101))
(define-constant err-already-validator (err u102))
(define-constant err-submission-not-found (err u103))
(define-constant err-already-verified (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-insufficient-balance (err u106))
(define-constant err-invalid-coordinates (err u107))
(define-constant err-reward-already-claimed (err u108))
(define-constant err-not-verified (err u109))
(define-constant err-submission-rejected (err u110))
(define-constant err-invalid-amount (err u111))
(define-constant err-self-transfer (err u112))
(define-constant err-duplicate-proof (err u113))

;; Data Variables
(define-data-var total-trees-planted uint u0)
(define-data-var submission-counter uint u0)
(define-data-var reward-per-tree uint u100)
(define-data-var min-validators-required uint u2)
(define-data-var total-validators uint u0)

;; Data Maps

;; Validator registry
(define-map validators principal bool)

;; Validator statistics
(define-map validator-stats
  principal
  {
    verifications-completed: uint,
    joined-at-block: uint
  }
)

;; Token balances
(define-map token-balances principal uint)

;; Tree planting submissions
(define-map submissions
  uint
  {
    planter: principal,
    latitude: int,
    longitude: int,
    tree-count: uint,
    proof-hash: (string-ascii 64),
    timestamp: uint,
    status: (string-ascii 10),
    approvals: uint,
    rejections: uint,
    reward-claimed: bool
  }
)

;; Track validator votes on submissions
(define-map submission-votes
  { submission-id: uint, validator: principal }
  bool
)

;; Planter statistics
(define-map planter-stats
  principal
  {
    total-trees: uint,
    verified-submissions: uint,
    total-rewards: uint,
    first-planting: uint
  }
)

;; Proof hash registry to prevent duplicates
(define-map proof-registry (string-ascii 64) bool)

;; Geographic zones tracking
(define-map zone-stats
  { lat-zone: int, lon-zone: int }
  uint
)

;; Private Functions

(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (validate-coordinates (lat int) (lon int))
  (and
    (>= lat -90)
    (<= lat 90)
    (>= lon -180)
    (<= lon 180)
  )
)

(define-private (get-zone-coords (lat int) (lon int))
  {
    lat-zone: (/ lat 10),
    lon-zone: (/ lon 10)
  }
)

(define-private (update-zone-stats (lat int) (lon int) (tree-count uint))
  (let
    (
      (zone (get-zone-coords lat lon))
      (current-count (default-to u0 (map-get? zone-stats zone)))
    )
    (map-set zone-stats zone (+ current-count tree-count))
  )
)

(define-private (mint-tokens (recipient principal) (amount uint))
  (begin
    (let
      (
        (current-balance (default-to u0 (map-get? token-balances recipient)))
      )
      (map-set token-balances recipient (+ current-balance amount))
    )
    true
  )
)

(define-private (burn-tokens (holder principal) (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? token-balances holder)))
    )
    (asserts! (>= current-balance amount) err-insufficient-balance)
    (map-set token-balances holder (- current-balance amount))
    (ok true)
  )
)

(define-private (update-planter-stats-on-verification (planter principal) (tree-count uint) (reward-amount uint) (current-block uint))
  (let
    (
      (current-stats (map-get? planter-stats planter))
    )
    (if (is-some current-stats)
      (let
        (
          (stats (unwrap-panic current-stats))
        )
        (map-set planter-stats planter {
          total-trees: (+ (get total-trees stats) tree-count),
          verified-submissions: (+ (get verified-submissions stats) u1),
          total-rewards: (+ (get total-rewards stats) reward-amount),
          first-planting: (get first-planting stats)
        })
      )
      (map-set planter-stats planter {
        total-trees: tree-count,
        verified-submissions: u1,
        total-rewards: reward-amount,
        first-planting: current-block
      })
    )
  )
)

;; Public Functions

;; Submit a tree planting with geotagged proof
(define-public (submit-tree-planting (latitude int) (longitude int) (tree-count uint) (proof-hash (string-ascii 64)))
  (let
    (
      (submission-id (+ (var-get submission-counter) u1))
    )
    (asserts! (validate-coordinates latitude longitude) err-invalid-coordinates)
    (asserts! (> tree-count u0) err-invalid-amount)
    (asserts! (is-none (map-get? proof-registry proof-hash)) err-duplicate-proof)
    
    (map-set submissions submission-id {
      planter: tx-sender,
      latitude: latitude,
      longitude: longitude,
      tree-count: tree-count,
      proof-hash: proof-hash,
      timestamp: stacks-block-height,
      status: "pending",
      approvals: u0,
      rejections: u0,
      reward-claimed: false
    })
    
    (map-set proof-registry proof-hash true)
    (var-set submission-counter submission-id)
    
    (ok submission-id)
  )
)

;; Validator verifies a submission
(define-public (verify-submission (submission-id uint) (approve bool))
  (let
    (
      (submission (unwrap! (map-get? submissions submission-id) err-submission-not-found))
      (vote-key { submission-id: submission-id, validator: tx-sender })
    )
    (asserts! (default-to false (map-get? validators tx-sender)) err-not-validator)
    (asserts! (is-eq (get status submission) "pending") err-already-verified)
    (asserts! (is-none (map-get? submission-votes vote-key)) err-already-voted)
    
    (map-set submission-votes vote-key true)
    
    (let
      (
        (new-approvals (if approve (+ (get approvals submission) u1) (get approvals submission)))
        (new-rejections (if approve (get rejections submission) (+ (get rejections submission) u1)))
        (min-required (var-get min-validators-required))
        (new-status
          (if (>= new-approvals min-required)
            "verified"
            (if (>= new-rejections min-required)
              "rejected"
              "pending"
            )
          )
        )
      )
      
      (map-set submissions submission-id (merge submission {
        approvals: new-approvals,
        rejections: new-rejections,
        status: new-status
      }))
      
      ;; Update validator stats
      (let
        (
          (current-validator-stat (map-get? validator-stats tx-sender))
        )
        (if (is-some current-validator-stat)
          (let
            (
              (validator-stat (unwrap-panic current-validator-stat))
            )
            (map-set validator-stats tx-sender {
              verifications-completed: (+ (get verifications-completed validator-stat) u1),
              joined-at-block: (get joined-at-block validator-stat)
            })
          )
          (map-set validator-stats tx-sender {
            verifications-completed: u1,
            joined-at-block: stacks-block-height
          })
        )
      )
      
      ;; If verified, update global stats and zone stats
      (if (is-eq new-status "verified")
        (begin
          (var-set total-trees-planted (+ (var-get total-trees-planted) (get tree-count submission)))
          (update-zone-stats (get latitude submission) (get longitude submission) (get tree-count submission))
          (ok true)
        )
        (ok true)
      )
    )
  )
)

;; Claim reward for verified submission
(define-public (claim-reward (submission-id uint))
  (let
    (
      (submission (unwrap! (map-get? submissions submission-id) err-submission-not-found))
    )
    (asserts! (is-eq (get planter submission) tx-sender) err-owner-only)
    (asserts! (is-eq (get status submission) "verified") err-not-verified)
    (asserts! (not (get reward-claimed submission)) err-reward-already-claimed)
    
    (let
      (
        (reward-amount (* (get tree-count submission) (var-get reward-per-tree)))
        (current-balance (default-to u0 (map-get? token-balances tx-sender)))
      )
      (map-set token-balances tx-sender (+ current-balance reward-amount))
      
      (map-set submissions submission-id (merge submission {
        reward-claimed: true
      }))
      
      (update-planter-stats-on-verification tx-sender (get tree-count submission) reward-amount stacks-block-height)
      
      (ok reward-amount)
    )
  )
)

;; Transfer tokens between addresses
(define-public (transfer-tokens (amount uint) (recipient principal))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (not (is-eq tx-sender recipient)) err-self-transfer)
    
    (try! (burn-tokens tx-sender amount))
    (mint-tokens recipient amount)
    
    (ok true)
  )
)

;; Admin: Add a validator
(define-public (add-validator (validator principal))
  (begin
    (asserts! (is-owner) err-owner-only)
    (asserts! (is-none (map-get? validators validator)) err-already-validator)
    
    (map-set validators validator true)
    (map-set validator-stats validator {
      verifications-completed: u0,
      joined-at-block: stacks-block-height
    })
    
    (var-set total-validators (+ (var-get total-validators) u1))
    
    (ok true)
  )
)

;; Admin: Remove a validator
(define-public (remove-validator (validator principal))
  (begin
    (asserts! (is-owner) err-owner-only)
    (asserts! (default-to false (map-get? validators validator)) err-not-validator)
    
    (map-delete validators validator)
    (var-set total-validators (- (var-get total-validators) u1))
    
    (ok true)
  )
)

;; Admin: Update reward amount per tree
(define-public (update-reward-amount (new-amount uint))
  (begin
    (asserts! (is-owner) err-owner-only)
    (asserts! (> new-amount u0) err-invalid-amount)
    
    (var-set reward-per-tree new-amount)
    
    (ok true)
  )
)

;; Admin: Set minimum validators required for verification
(define-public (set-min-validators-required (new-min uint))
  (begin
    (asserts! (is-owner) err-owner-only)
    (asserts! (> new-min u0) err-invalid-amount)
    
    (var-set min-validators-required new-min)
    
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-submission-details (submission-id uint))
  (map-get? submissions submission-id)
)

(define-read-only (get-planter-stats (planter principal))
  (map-get? planter-stats planter)
)

(define-read-only (get-validator-stats (validator principal))
  (map-get? validator-stats validator)
)

(define-read-only (get-total-trees-planted)
  (var-get total-trees-planted)
)

(define-read-only (get-token-balance (holder principal))
  (default-to u0 (map-get? token-balances holder))
)

(define-read-only (is-validator (address principal))
  (default-to false (map-get? validators address))
)

(define-read-only (get-reward-per-tree)
  (var-get reward-per-tree)
)

(define-read-only (get-min-validators-required)
  (var-get min-validators-required)
)

(define-read-only (get-total-validators)
  (var-get total-validators)
)

(define-read-only (get-submission-count)
  (var-get submission-counter)
)

(define-read-only (has-voted (submission-id uint) (validator principal))
  (is-some (map-get? submission-votes { submission-id: submission-id, validator: validator }))
)

(define-read-only (get-zone-tree-count (lat-zone int) (lon-zone int))
  (default-to u0 (map-get? zone-stats { lat-zone: lat-zone, lon-zone: lon-zone }))
)

(define-read-only (is-proof-used (proof-hash (string-ascii 64)))
  (default-to false (map-get? proof-registry proof-hash))
)

(define-read-only (get-contract-owner)
  contract-owner
)

;; title: tree-planting-rewards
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


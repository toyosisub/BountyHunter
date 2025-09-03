;; BountyHunter Smart Contract
;; A decentralized quest and bounty management system for hunters

;; Error constants
(define-constant ERR-FORBIDDEN-ACTION (err u300))
(define-constant ERR-INVALID-BOUNTY-VALUE (err u301))
(define-constant ERR-QUEST-NOT-EXISTS (err u302))
(define-constant ERR-BOUNTY-ALREADY-CLAIMED (err u303))
(define-constant ERR-QUEST-TIME-EXPIRED (err u304))
(define-constant ERR-INSUFFICIENT-TREASURY (err u305))
(define-constant ERR-INVALID-QUEST-STATE (err u306))
(define-constant ERR-ALREADY-VALIDATED (err u307))
(define-constant ERR-VALIDATION-WINDOW-EXPIRED (err u308))

;; Contract constants
(define-constant GUILD-MASTER tx-sender)
(define-constant QUEST-DURATION u432) ;; 72 hours in blocks (assuming 10 min blocks)
(define-constant MIN-BOUNTY-REWARD u2000000) ;; 2 STX minimum

;; Data variables
(define-data-var next-quest-id uint u1)
(define-data-var guild-treasury uint u0)
(define-data-var total-bounties-paid uint u0)

;; Quest status enumeration
(define-constant STATE-POSTED u0)
(define-constant STATE-VALIDATED u1)
(define-constant STATE-FAILED u2)
(define-constant STATE-COMPLETED u3)
(define-constant STATE-ABANDONED u4)

;; Data maps
(define-map bounty-quests
  { quest-id: uint }
  {
    hunter: principal,
    reward-amount: uint,
    quest-description: (string-ascii 256),
    posted-at: uint,
    expires-at: uint,
    quest-state: uint,
    validator: (optional principal),
    completion-time: (optional uint)
  }
)

(define-map hunter-achievements
  { hunter: principal }
  {
    quests-completed: uint,
    total-earnings: uint,
    last-quest-id: uint
  }
)

(define-map guild-validators
  { validator: principal }
  { is-active: bool }
)

;; Initialize guild master as validator
(map-set guild-validators { validator: GUILD-MASTER } { is-active: true })

;; Private helper functions
(define-private (is-active-validator (user principal))
  (default-to false
    (get is-active (map-get? guild-validators { validator: user }))
  )
)

(define-private (manage-treasury (amount uint) (is-deposit bool))
  (let ((current-treasury (var-get guild-treasury)))
    (if is-deposit
      (var-set guild-treasury (+ current-treasury amount))
      (var-set guild-treasury (- current-treasury amount))
    )
  )
)

(define-private (record-achievement (hunter principal) (quest-id uint) (amount uint))
  (let ((current-achievements (default-to 
                               { quests-completed: u0, total-earnings: u0, last-quest-id: u0 }
                               (map-get? hunter-achievements { hunter: hunter }))))
    (map-set hunter-achievements 
      { hunter: hunter }
      {
        quests-completed: (+ (get quests-completed current-achievements) u1),
        total-earnings: (+ (get total-earnings current-achievements) amount),
        last-quest-id: quest-id
      }
    )
  )
)

;; Public functions

;; Fund the guild treasury
(define-public (fund-treasury (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-BOUNTY-VALUE)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (manage-treasury amount true)
    (ok amount)
  )
)

;; Post a new bounty quest
(define-public (post-quest (reward-amount uint) (quest-description (string-ascii 256)))
  (let ((quest-id (var-get next-quest-id))
        (current-block stacks-block-height)
        (expiry-block (+ current-block QUEST-DURATION)))
    (begin
      (asserts! (>= reward-amount MIN-BOUNTY-REWARD) ERR-INVALID-BOUNTY-VALUE)
      (asserts! (<= (var-get guild-treasury) reward-amount) ERR-INSUFFICIENT-TREASURY)
      
      (map-set bounty-quests
        { quest-id: quest-id }
        {
          hunter: tx-sender,
          reward-amount: reward-amount,
          quest-description: quest-description,
          posted-at: current-block,
          expires-at: expiry-block,
          quest-state: STATE-POSTED,
          validator: none,
          completion-time: none
        }
      )
      
      (var-set next-quest-id (+ quest-id u1))
      (ok quest-id)
    )
  )
)

;; Validate a completed quest (only guild validators)
(define-public (validate-quest (quest-id uint))
  (let ((quest-data (unwrap! (map-get? bounty-quests { quest-id: quest-id }) ERR-QUEST-NOT-EXISTS)))
    (begin
      (asserts! (is-active-validator tx-sender) ERR-FORBIDDEN-ACTION)
      (asserts! (is-eq (get quest-state quest-data) STATE-POSTED) ERR-INVALID-QUEST-STATE)
      (asserts! (<= stacks-block-height (get expires-at quest-data)) ERR-VALIDATION-WINDOW-EXPIRED)
      
      (map-set bounty-quests
        { quest-id: quest-id }
        (merge quest-data {
          quest-state: STATE-VALIDATED,
          validator: (some tx-sender)
        })
      )
      
      (ok true)
    )
  )
)

;; Reject a quest submission (only guild validators)
(define-public (reject-quest (quest-id uint))
  (let ((quest-data (unwrap! (map-get? bounty-quests { quest-id: quest-id }) ERR-QUEST-NOT-EXISTS)))
    (begin
      (asserts! (is-active-validator tx-sender) ERR-FORBIDDEN-ACTION)
      (asserts! (is-eq (get quest-state quest-data) STATE-POSTED) ERR-INVALID-QUEST-STATE)
      (asserts! (<= stacks-block-height (get expires-at quest-data)) ERR-VALIDATION-WINDOW-EXPIRED)
      
      (map-set bounty-quests
        { quest-id: quest-id }
        (merge quest-data {
          quest-state: STATE-FAILED,
          validator: (some tx-sender)
        })
      )
      
      (ok true)
    )
  )
)

;; Claim bounty for validated quest
(define-public (claim-bounty (quest-id uint))
  (let ((quest-data (unwrap! (map-get? bounty-quests { quest-id: quest-id }) ERR-QUEST-NOT-EXISTS)))
    (begin
      (asserts! (is-eq (get quest-state quest-data) STATE-VALIDATED) ERR-INVALID-QUEST-STATE)
      (asserts! (>= (var-get guild-treasury) (get reward-amount quest-data)) ERR-INSUFFICIENT-TREASURY)
      
      (try! (as-contract (stx-transfer? (get reward-amount quest-data) tx-sender (get hunter quest-data))))
      
      (map-set bounty-quests
        { quest-id: quest-id }
        (merge quest-data {
          quest-state: STATE-COMPLETED,
          completion-time: (some stacks-block-height)
        })
      )
      
      (manage-treasury (get reward-amount quest-data) false)
      (record-achievement (get hunter quest-data) quest-id (get reward-amount quest-data))
      (var-set total-bounties-paid (+ (var-get total-bounties-paid) u1))
      
      (ok (get reward-amount quest-data))
    )
  )
)

;; Mark abandoned quests
(define-public (mark-abandoned-quest (quest-id uint))
  (let ((quest-data (unwrap! (map-get? bounty-quests { quest-id: quest-id }) ERR-QUEST-NOT-EXISTS)))
    (begin
      (asserts! (is-eq (get quest-state quest-data) STATE-POSTED) ERR-INVALID-QUEST-STATE)
      (asserts! (> stacks-block-height (get expires-at quest-data)) ERR-QUEST-TIME-EXPIRED)
      
      (map-set bounty-quests
        { quest-id: quest-id }
        (merge quest-data { quest-state: STATE-ABANDONED })
      )
      
      (ok true)
    )
  )
)

;; Appoint new guild validator (only guild master)
(define-public (appoint-validator (new-validator principal))
  (begin
    (asserts! (is-eq tx-sender GUILD-MASTER) ERR-FORBIDDEN-ACTION)
    (map-set guild-validators { validator: new-validator } { is-active: true })
    (ok true)
  )
)

;; Remove guild validator (only guild master)
(define-public (dismiss-validator (validator principal))
  (begin
    (asserts! (is-eq tx-sender GUILD-MASTER) ERR-FORBIDDEN-ACTION)
    (map-set guild-validators { validator: validator } { is-active: false })
    (ok true)
  )
)

;; Emergency treasury drain (only guild master)
(define-public (emergency-drain (amount uint))
  (begin
    (asserts! (is-eq tx-sender GUILD-MASTER) ERR-FORBIDDEN-ACTION)
    (asserts! (>= (var-get guild-treasury) amount) ERR-INSUFFICIENT-TREASURY)
    
    (try! (as-contract (stx-transfer? amount tx-sender GUILD-MASTER)))
    (manage-treasury amount false)
    (ok amount)
  )
)

;; Read-only functions

;; Get quest information
(define-read-only (get-quest-info (quest-id uint))
  (map-get? bounty-quests { quest-id: quest-id })
)

;; Get hunter achievements
(define-read-only (get-hunter-achievements (hunter principal))
  (map-get? hunter-achievements { hunter: hunter })
)

;; Check validator status
(define-read-only (is-validator-active (user principal))
  (is-active-validator user)
)

;; Get guild treasury balance
(define-read-only (get-guild-treasury)
  (var-get guild-treasury)
)

;; Get total bounties paid
(define-read-only (get-total-bounties-paid)
  (var-get total-bounties-paid)
)

;; Get next quest ID
(define-read-only (get-next-quest-id)
  (var-get next-quest-id)
)

;; Get guild master
(define-read-only (get-guild-master)
  GUILD-MASTER
)

;; Check if quest is abandoned
(define-read-only (is-quest-abandoned (quest-id uint))
  (match (map-get? bounty-quests { quest-id: quest-id })
    quest-data (> stacks-block-height (get expires-at quest-data))
    false
  )
)

;; Get quest state description
(define-read-only (get-state-description (state uint))
  (if (is-eq state STATE-POSTED)
    "POSTED"
    (if (is-eq state STATE-VALIDATED)
      "VALIDATED"
      (if (is-eq state STATE-FAILED)
        "FAILED"
        (if (is-eq state STATE-COMPLETED)
          "COMPLETED"
          "ABANDONED"
        )
      )
    )
  )
)
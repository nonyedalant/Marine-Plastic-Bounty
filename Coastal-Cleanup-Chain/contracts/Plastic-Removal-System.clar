;; Marine Debris Removal Incentive Contract
;; A decentralized incentive system that rewards verified ocean plastic cleanup activities
;; with cryptocurrency tokens, creating economic motivation for environmental conservation

;; Define the contract administrator who has special privileges
(define-constant contract-administrator tx-sender)

;; Error codes for various failure conditions
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-QUANTITY (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-PARTICIPANT-NOT-REGISTERED (err u103))
(define-constant ERR-CLEANUP-RECORD-NOT-FOUND (err u104))
(define-constant ERR-VERIFICATION-ALREADY-COMPLETED (err u105))
(define-constant ERR-INVALID-GEOGRAPHIC-DATA (err u106))
(define-constant ERR-REWARD-COMPUTATION-FAILED (err u107))
(define-constant ERR-TOKEN-TRANSFER-FAILED (err u108))
(define-constant ERR-INVALID-VERIFIER-CREDENTIALS (err u109))
(define-constant ERR-SUBMISSION-WINDOW-EXPIRED (err u110))

;; Validation thresholds and limits for cleanup submissions
(define-constant minimum-plastic-kilograms u1)
(define-constant maximum-plastic-kilograms u10000)
(define-constant base-tokens-per-kilogram u100)
(define-constant verified-cleanup-bonus-percentage u150)
(define-constant verification-deadline-blocks u144)
(define-constant maximum-location-string-length u100)
(define-constant minimum-proof-hash-length u32)
(define-constant maximum-proof-hash-length u64)

;; Contract state variables for tracking system-wide metrics
(define-data-var system-operational-status bool true)
(define-data-var cumulative-plastic-removed-kilograms uint u0)
(define-data-var cumulative-tokens-awarded uint u0)
(define-data-var available-reward-pool-balance uint u1000000)
(define-data-var required-verifier-stake-amount uint u10000)

;; Stores comprehensive information about each cleanup submission
(define-map cleanup-submission-registry
    uint
    {
        submitter-address: principal,
        cleanup-geographic-location: (string-ascii 100),
        collected-plastic-kilograms: uint,
        submission-block-height: uint,
        verification-status: bool,
        verifying-authority: (optional principal),
        awarded-token-amount: uint,
        evidence-photo-ipfs-hash: (string-ascii 64)
    }
)

;; Tracks individual participant performance and engagement metrics
(define-map participant-activity-records
    principal
    {
        completed-cleanup-count: uint,
        total-plastic-collected-kilograms: uint,
        total-tokens-earned: uint,
        participant-reputation-score: uint,
        registration-block-height: uint
    }
)

;; Registry of authorized verifiers who validate cleanup submissions
(define-map authorized-verifier-registry
    principal
    {
        staked-token-amount: uint,
        completed-verification-count: uint,
        verifier-reputation-score: uint,
        current-active-status: bool
    }
)

;; Aggregated statistics for cleanup activities by geographic location
(define-map geographic-location-metrics
    (string-ascii 100)
    {
        location-cleanup-count: uint,
        location-total-plastic-kilograms: uint,
        most-recent-cleanup-block: uint
    }
)

;; Sequential identifier generator for cleanup submissions
(define-data-var next-available-cleanup-identifier uint u1)

;; Participant token wallet balances for reward distribution
(define-map participant-wallet-balances principal uint)

;; Allows contract administrator to enable or disable contract operations
(define-public (toggle-system-operational-state)
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (var-set system-operational-status (not (var-get system-operational-status)))
        (ok (var-get system-operational-status))
    )
)

;; Enables contract administrator to adjust the reward pool funding
(define-public (adjust-reward-pool-balance (new-pool-amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> new-pool-amount u0) ERR-INVALID-QUANTITY)
        (var-set available-reward-pool-balance new-pool-amount)
        (ok new-pool-amount)
    )
)

;; Allows qualified participants to become cleanup verifiers by staking tokens
(define-public (enroll-as-cleanup-verifier (stake-token-amount uint))
    (let ((verifier-current-balance (default-to u0 (map-get? participant-wallet-balances tx-sender))))
        (asserts! (var-get system-operational-status) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (>= stake-token-amount (var-get required-verifier-stake-amount)) ERR-INVALID-QUANTITY)
        (asserts! (>= verifier-current-balance stake-token-amount) ERR-INSUFFICIENT-BALANCE)
        
        (map-set participant-wallet-balances tx-sender (- verifier-current-balance stake-token-amount))
        
        (map-set authorized-verifier-registry tx-sender {
            staked-token-amount: stake-token-amount,
            completed-verification-count: u0,
            verifier-reputation-score: u100,
            current-active-status: true
        })
        (ok true)
    )
)

;; Primary function for submitting cleanup activities with supporting evidence
(define-public (register-cleanup-activity (geographic-location (string-ascii 100)) (plastic-kilograms uint) (evidence-ipfs-hash (string-ascii 64)))
    (let ((assigned-cleanup-id (var-get next-available-cleanup-identifier))
          (hash-string-length (len evidence-ipfs-hash)))
        (asserts! (var-get system-operational-status) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (and (>= plastic-kilograms minimum-plastic-kilograms) (<= plastic-kilograms maximum-plastic-kilograms)) ERR-INVALID-QUANTITY)
        (asserts! (and (> (len geographic-location) u0) (<= (len geographic-location) maximum-location-string-length)) ERR-INVALID-GEOGRAPHIC-DATA)
        (asserts! (and (>= hash-string-length minimum-proof-hash-length) (<= hash-string-length maximum-proof-hash-length)) ERR-INVALID-QUANTITY)
        
        (map-set cleanup-submission-registry assigned-cleanup-id {
            submitter-address: tx-sender,
            cleanup-geographic-location: geographic-location,
            collected-plastic-kilograms: plastic-kilograms,
            submission-block-height: block-height,
            verification-status: false,
            verifying-authority: none,
            awarded-token-amount: u0,
            evidence-photo-ipfs-hash: evidence-ipfs-hash
        })
        
        (record-participant-activity tx-sender plastic-kilograms u0)
        (record-location-activity geographic-location plastic-kilograms)
        
        (var-set next-available-cleanup-identifier (+ assigned-cleanup-id u1))
        (var-set cumulative-plastic-removed-kilograms (+ (var-get cumulative-plastic-removed-kilograms) plastic-kilograms))
        
        (ok assigned-cleanup-id)
    )
)

;; Enables authorized verifiers to validate cleanup submissions and trigger rewards
(define-public (process-cleanup-verification (cleanup-identifier uint) (verification-approved bool))
    (let (
        (cleanup-data (unwrap! (map-get? cleanup-submission-registry cleanup-identifier) ERR-CLEANUP-RECORD-NOT-FOUND))
        (verifier-credentials (unwrap! (map-get? authorized-verifier-registry tx-sender) ERR-INVALID-VERIFIER-CREDENTIALS))
    )
        (asserts! (var-get system-operational-status) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (get current-active-status verifier-credentials) ERR-INVALID-VERIFIER-CREDENTIALS)
        (asserts! (is-eq (get verification-status cleanup-data) false) ERR-VERIFICATION-ALREADY-COMPLETED)
        (asserts! (<= (- block-height (get submission-block-height cleanup-data)) verification-deadline-blocks) ERR-SUBMISSION-WINDOW-EXPIRED)
        
        (map-set cleanup-submission-registry cleanup-identifier (merge cleanup-data {
            verification-status: verification-approved,
            verifying-authority: (some tx-sender)
        }))
        
        (if verification-approved
            (let ((calculated-reward-tokens (compute-cleanup-reward (get collected-plastic-kilograms cleanup-data) true)))
                (if (is-ok (transfer-reward-tokens (get submitter-address cleanup-data) calculated-reward-tokens cleanup-identifier))
                    (begin
                        (increment-verifier-statistics tx-sender)
                        (ok true)
                    )
                    ERR-REWARD-COMPUTATION-FAILED
                )
            )
            (begin
                (increment-verifier-statistics tx-sender)
                (ok false)
            )
        )
    )
)

;; Calculates reward tokens based on plastic quantity and verification status
(define-private (compute-cleanup-reward (plastic-kilograms uint) (is-verified bool))
    (let ((base-reward-amount (* plastic-kilograms base-tokens-per-kilogram)))
        (if is-verified
            (/ (* base-reward-amount verified-cleanup-bonus-percentage) u100)
            base-reward-amount
        )
    )
)

;; Handles the distribution of reward tokens from pool to participant
(define-private (transfer-reward-tokens (recipient-address principal) (token-amount uint) (cleanup-identifier uint))
    (let (
        (recipient-current-balance (default-to u0 (map-get? participant-wallet-balances recipient-address)))
        (current-pool-balance (var-get available-reward-pool-balance))
    )
        (asserts! (>= current-pool-balance token-amount) ERR-INSUFFICIENT-BALANCE)
        
        (map-set participant-wallet-balances recipient-address (+ recipient-current-balance token-amount))
        (var-set available-reward-pool-balance (- current-pool-balance token-amount))
        (var-set cumulative-tokens-awarded (+ (var-get cumulative-tokens-awarded) token-amount))
        
        (let ((cleanup-data (unwrap! (map-get? cleanup-submission-registry cleanup-identifier) ERR-CLEANUP-RECORD-NOT-FOUND)))
            (map-set cleanup-submission-registry cleanup-identifier (merge cleanup-data {
                awarded-token-amount: token-amount
            }))
        )
        
        (record-participant-activity recipient-address u0 token-amount)
        (ok token-amount)
    )
)

;; Updates participant performance metrics and reputation scoring
(define-private (record-participant-activity (participant-address principal) (plastic-added-kilograms uint) (tokens-awarded uint))
    (let ((existing-activity-data (default-to 
            {completed-cleanup-count: u0, total-plastic-collected-kilograms: u0, total-tokens-earned: u0, participant-reputation-score: u50, registration-block-height: block-height}
            (map-get? participant-activity-records participant-address)
        )))
        (map-set participant-activity-records participant-address {
            completed-cleanup-count: (+ (get completed-cleanup-count existing-activity-data) (if (> plastic-added-kilograms u0) u1 u0)),
            total-plastic-collected-kilograms: (+ (get total-plastic-collected-kilograms existing-activity-data) plastic-added-kilograms),
            total-tokens-earned: (+ (get total-tokens-earned existing-activity-data) tokens-awarded),
            participant-reputation-score: (derive-reputation-score 
                (+ (get completed-cleanup-count existing-activity-data) (if (> plastic-added-kilograms u0) u1 u0))
                (+ (get total-plastic-collected-kilograms existing-activity-data) plastic-added-kilograms)
            ),
            registration-block-height: (get registration-block-height existing-activity-data)
        })
    )
)

;; Updates geographic location statistics for cleanup tracking
(define-private (record-location-activity (geographic-location (string-ascii 100)) (plastic-kilograms uint))
    (let ((existing-location-data (default-to 
            {location-cleanup-count: u0, location-total-plastic-kilograms: u0, most-recent-cleanup-block: u0}
            (map-get? geographic-location-metrics geographic-location)
        )))
        (map-set geographic-location-metrics geographic-location {
            location-cleanup-count: (+ (get location-cleanup-count existing-location-data) u1),
            location-total-plastic-kilograms: (+ (get location-total-plastic-kilograms existing-location-data) plastic-kilograms),
            most-recent-cleanup-block: block-height
        })
    )
)

;; Updates verifier performance metrics after completing verification
(define-private (increment-verifier-statistics (verifier-address principal))
    (let ((existing-verifier-data (unwrap-panic (map-get? authorized-verifier-registry verifier-address)))
          (updated-reputation-score (+ (get verifier-reputation-score existing-verifier-data) u5)))
        (map-set authorized-verifier-registry verifier-address (merge existing-verifier-data {
            completed-verification-count: (+ (get completed-verification-count existing-verifier-data) u1),
            verifier-reputation-score: (if (<= updated-reputation-score u1000) updated-reputation-score u1000)
        }))
    )
)

;; Calculates participant reputation based on cleanup history and volume
(define-private (derive-reputation-score (total-cleanups uint) (total-plastic-kilograms uint))
    (let ((cleanup-contribution-score (* total-cleanups u10))
          (plastic-contribution-score (/ total-plastic-kilograms u10))
          (combined-score (+ cleanup-contribution-score plastic-contribution-score)))
        (if (<= combined-score u1000) combined-score u1000)
    )
)

;; Retrieves complete information about a specific cleanup submission
(define-read-only (fetch-cleanup-submission-details (cleanup-identifier uint))
    (map-get? cleanup-submission-registry cleanup-identifier)
)

;; Retrieves performance statistics for a specific participant
(define-read-only (fetch-participant-activity-summary (participant-address principal))
    (map-get? participant-activity-records participant-address)
)

;; Retrieves credentials and statistics for a specific verifier
(define-read-only (fetch-verifier-credentials (verifier-address principal))
    (map-get? authorized-verifier-registry verifier-address)
)

;; Retrieves aggregated cleanup statistics for a geographic location
(define-read-only (fetch-location-cleanup-summary (geographic-location (string-ascii 100)))
    (map-get? geographic-location-metrics geographic-location)
)

;; Retrieves current token balance for a participant
(define-read-only (fetch-participant-token-balance (participant-address principal))
    (default-to u0 (map-get? participant-wallet-balances participant-address))
)

;; Retrieves system-wide statistics and operational status
(define-read-only (fetch-system-statistics)
    {
        total-plastic-removed: (var-get cumulative-plastic-removed-kilograms),
        total-rewards-distributed: (var-get cumulative-tokens-awarded),
        reward-pool: (var-get available-reward-pool-balance),
        contract-active: (var-get system-operational-status),
        next-cleanup-id: (var-get next-available-cleanup-identifier)
    }
)

;; Calculates potential reward for a given plastic amount before submission
(define-read-only (preview-potential-reward (plastic-kilograms uint) (assume-verified bool))
    (compute-cleanup-reward plastic-kilograms assume-verified)
)

;; Emergency function for administrator to recover remaining reward pool
(define-public (execute-emergency-pool-withdrawal)
    (let ((remaining-pool-balance (var-get available-reward-pool-balance)))
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> remaining-pool-balance u0) ERR-INSUFFICIENT-BALANCE)
        
        (map-set participant-wallet-balances contract-administrator 
            (+ (default-to u0 (map-get? participant-wallet-balances contract-administrator)) remaining-pool-balance))
        (var-set available-reward-pool-balance u0)
        (ok remaining-pool-balance)
    )
)

;; Allows verifiers to withdraw staked tokens and deactivate verifier status
(define-public (withdraw-verifier-stake-and-deactivate)
    (let (
        (verifier-credentials (unwrap! (map-get? authorized-verifier-registry tx-sender) ERR-INVALID-VERIFIER-CREDENTIALS))
        (staked-amount (get staked-token-amount verifier-credentials))
    )
        (asserts! (get current-active-status verifier-credentials) ERR-INVALID-VERIFIER-CREDENTIALS)
        
        (map-set authorized-verifier-registry tx-sender (merge verifier-credentials {current-active-status: false}))
        
        (map-set participant-wallet-balances tx-sender 
            (+ (default-to u0 (map-get? participant-wallet-balances tx-sender)) staked-amount))
        
        (ok staked-amount)
    )
)
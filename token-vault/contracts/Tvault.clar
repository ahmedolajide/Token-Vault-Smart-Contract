;; Token Vault Smart Contract

;; SIP-010 Token Trait Definition
(define-trait fungible-token-trait
  (
    (transfer (uint principal principal (optional (buff 34)) ) (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 12) uint))
    (get-decimals () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

;; Comprehensive Error Constants
(define-constant ERR-UNAUTHORIZED (err u1))
(define-constant ERR-BALANCE-TOO-LOW (err u2))
(define-constant ERR-DEPOSIT-NOT-FOUND (err u3))
(define-constant ERR-WITHDRAWAL-BLOCKED (err u4))
(define-constant ERR-ALREADY-DEPOSITED (err u5))
(define-constant ERR-INVALID-VALUE (err u6))
(define-constant ERR-EARNINGS-COMPUTATION (err u7))
(define-constant ERR-INVALID-TOKEN-TRAIT (err u8))
(define-constant ERR-TRANSACTION-ERROR (err u9))

;; Validation Functions
(define-private (is-valid-token-trait (token-trait <fungible-token-trait>))
  (begin
    ;; Attempt to get token name to validate contract
    (match (contract-call? token-trait get-name)
      name true
      error false
    )
  )
)

(define-private (is-valid-value (value uint))
  (and (> value u0) (<= value MAXIMUM-DEPOSIT))
)

;; Storage Maps
(define-map vault-deposits 
  { depositor: principal }
  {
    value: uint,
    creation-block: uint,
    term: uint,
    claimed-earnings: uint
  }
)

;; Tracks total deposited amount
(define-data-var total-deposits uint u0)

;; Deposit parameters
(define-constant MINIMUM-DEPOSIT u100)  ;; Minimum deposit of 100 tokens
(define-constant MAXIMUM-DEPOSIT u10000)  ;; Maximum deposit of 10,000 tokens
(define-constant BASE-EARNING-RATE u5)  ;; 5% base earning rate
(define-constant MAX-TERM u52560)  ;; Approximately 1 year (52560 blocks)

;; Deposit tokens with enhanced validation
(define-public (deposit 
  (token-trait <fungible-token-trait>) 
  (value uint) 
  (term uint)
)
  (begin
    ;; Validate token trait
    (asserts! (is-valid-token-trait token-trait) ERR-INVALID-TOKEN-TRAIT)
    
    ;; Validate input parameters
    (asserts! (is-valid-value value) ERR-INVALID-VALUE)
    (asserts! (<= term MAX-TERM) ERR-INVALID-VALUE)
    
    ;; Check if already deposited
    (asserts! 
      (is-none (map-get? vault-deposits { depositor: tx-sender })) 
      ERR-ALREADY-DEPOSITED
    )
    
    ;; Verify user has sufficient balance
    (let ((user-balance (unwrap! 
          (contract-call? token-trait get-balance tx-sender)
          ERR-BALANCE-TOO-LOW
        )))
      (asserts! (>= user-balance value) ERR-BALANCE-TOO-LOW)
    )
    
    ;; Transfer tokens to contract
    (let ((transfer-result 
            (contract-call? token-trait transfer 
              value 
              tx-sender 
              (as-contract tx-sender) 
              none
            )))
      (asserts! (is-ok transfer-result) ERR-TRANSACTION-ERROR)
    )
    
    ;; Record deposit
    (map-set vault-deposits 
      { depositor: tx-sender }
      {
        value: value,
        creation-block: block-height,
        term: term,
        claimed-earnings: u0
      }
    )
    
    ;; Update total deposited amount
    (var-set total-deposits (+ (var-get total-deposits) value))
    
    (ok true)
  )
)

;; Calculate earnings with additional safety checks
(define-private (calculate-earnings (deposit-info {
  value: uint, 
  creation-block: uint, 
  term: uint, 
  claimed-earnings: uint
}))
  (let 
    (
      (current-block block-height)
      (blocks-active (- current-block (get creation-block deposit-info)))
      (earning-rate BASE-EARNING-RATE)
      (max-earnings (/ (* (get value deposit-info) earning-rate blocks-active) u100))
    )
    (if (> blocks-active (get term deposit-info))
      max-earnings
      (/ (* (get value deposit-info) earning-rate blocks-active) u100)
    )
  )
)

;; Claim accumulated earnings with enhanced validation
(define-public (claim-earnings (token-trait <fungible-token-trait>))
  (begin
    ;; Validate token trait
    (asserts! (is-valid-token-trait token-trait) ERR-INVALID-TOKEN-TRAIT)
    
    (let 
      (
        (deposit-info (unwrap! 
          (map-get? vault-deposits { depositor: tx-sender }) 
          ERR-DEPOSIT-NOT-FOUND
        ))
        (unclaimed-earnings (- 
          (calculate-earnings deposit-info)
          (get claimed-earnings deposit-info)
        ))
      )
      ;; Validate earnings calculation
      (asserts! (> unclaimed-earnings u0) ERR-EARNINGS-COMPUTATION)
      
      ;; Transfer earnings
      (let ((transfer-result 
              (as-contract (contract-call? token-trait transfer 
                unclaimed-earnings 
                (as-contract tx-sender) 
                tx-sender 
                none
              ))))
        (asserts! (is-ok transfer-result) ERR-TRANSACTION-ERROR)
      )
      
      ;; Update claimed earnings
      (map-set vault-deposits 
        { depositor: tx-sender }
        (merge deposit-info { 
          claimed-earnings: (+ (get claimed-earnings deposit-info) unclaimed-earnings) 
        })
      )
      
      (ok unclaimed-earnings)
    )
  )
)

;; Withdraw tokens with enhanced validation and penalty mechanism
(define-public (withdraw (token-trait <fungible-token-trait>))
  (begin
    ;; Validate token trait
    (asserts! (is-valid-token-trait token-trait) ERR-INVALID-TOKEN-TRAIT)
    
    (let 
      (
        (deposit-info (unwrap! 
          (map-get? vault-deposits { depositor: tx-sender }) 
          ERR-DEPOSIT-NOT-FOUND
        ))
        (current-block block-height)
        (blocks-active (- current-block (get creation-block deposit-info)))
        (penalty-rate (if (< blocks-active (get term deposit-info)) u10 u0))
        (penalty-amount (/ (* (get value deposit-info) penalty-rate) u100))
        (final-amount (- (get value deposit-info) penalty-amount))
      )
      ;; Validate withdrawal conditions
      (asserts! 
        (>= blocks-active (/ (get term deposit-info) u2)) 
        ERR-WITHDRAWAL-BLOCKED
      )
      
      ;; Claim any pending earnings
      (try! (claim-earnings token-trait))
      
      ;; Transfer tokens back to user
      (let ((transfer-result 
              (as-contract (contract-call? token-trait transfer 
                final-amount 
                (as-contract tx-sender) 
                tx-sender 
                none
              ))))
        (asserts! (is-ok transfer-result) ERR-TRANSACTION-ERROR)
      )
      
      ;; Remove deposit entry
      (map-delete vault-deposits { depositor: tx-sender })
      
      ;; Update total deposited amount
      (var-set total-deposits (- (var-get total-deposits) (get value deposit-info)))
      
      (ok final-amount)
    )
  )
)

;; View functions
(define-read-only (get-deposit-info (depositor principal))
  (map-get? vault-deposits { depositor: depositor })
)

(define-read-only (get-total-deposits)
  (var-get total-deposits)
)

;; Admin functions with enhanced security
(define-public (update-earning-rate 
  (token-trait <fungible-token-trait>) 
  (new-rate uint)
)
  (begin
    ;; Validate token trait and authorization
    (asserts! (is-valid-token-trait token-trait) ERR-INVALID-TOKEN-TRAIT)
    (asserts! (is-eq tx-sender CONTRACT-MANAGER) ERR-UNAUTHORIZED)
    
    ;; Placeholder for earning rate update logic
    ;; Additional implementation would go here
    (ok true)
  )
)

;; Initialization
(define-constant CONTRACT-MANAGER tx-sender)

;; Earnings pool management with additional validation
(define-public (fund-earnings-pool 
  (token-trait <fungible-token-trait>) 
  (value uint)
)
  (begin
    ;; Validate token trait
    (asserts! (is-valid-token-trait token-trait) ERR-INVALID-TOKEN-TRAIT)
    
    ;; Validate value
    (asserts! (is-valid-value value) ERR-INVALID-VALUE)
    
    ;; Transfer tokens to earnings pool
    (let ((transfer-result 
            (contract-call? token-trait transfer 
              value 
              tx-sender 
              (as-contract tx-sender) 
              none
            )))
      (asserts! (is-ok transfer-result) ERR-TRANSACTION-ERROR)
    )
    
    ;; Update earnings pool
    (var-set earnings-fund 
      (+ (var-get earnings-fund) 
         (unwrap! 
           (contract-call? token-trait get-balance (as-contract tx-sender)) 
           ERR-BALANCE-TOO-LOW
         )
      )
    )
    
    (ok true)
  )
)

;; Earnings fund tracking
(define-data-var earnings-fund uint u0)
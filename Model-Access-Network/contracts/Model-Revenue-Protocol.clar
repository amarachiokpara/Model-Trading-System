;; DECENTRALIZED AI MODEL MARKETPLACE CONTRACT
;; A comprehensive marketplace for AI model access management with secure swapping,
;; fee distribution, and decentralized ownership. Users can register AI models,
;; purchase access rights, and seamlessly switch between different models
;; while maintaining transparent pricing and revenue sharing.

;; CONTRACT CONFIGURATION & CONSTANTS
;; Core contract settings
(define-constant CONTRACT-DEPLOYER-ADDRESS tx-sender)
(define-constant MAXIMUM-FEE-BASIS-POINTS u1000) ;; 10% maximum platform fee
(define-constant MINIMUM-MODEL-COST-MICRO-STX u100000) ;; 0.1 STX minimum cost
(define-constant MAXIMUM-BATCH-OPERATIONS-LIMIT u10)
(define-constant DEFAULT-PLATFORM-FEE-BASIS-POINTS u250) ;; 2.5% default fee

;; ERROR CONSTANTS
;; Authorization & Access Errors
(define-constant ERR-UNAUTHORIZED-ACCESS-DENIED (err u100))
(define-constant ERR-MODEL-OWNER-PERMISSION-REQUIRED (err u111))

;; Model State Errors
(define-constant ERR-MODEL-NOT-FOUND-IN-REGISTRY (err u101))
(define-constant ERR-MODEL-ALREADY-EXISTS-IN-REGISTRY (err u104))
(define-constant ERR-MODEL-INACTIVE-CANNOT-SWAP (err u108))
(define-constant ERR-IDENTICAL-MODEL-SWAP-ATTEMPTED (err u105))

;; Financial Errors
(define-constant ERR-INSUFFICIENT-FUNDS-FOR-TRANSACTION (err u102))
(define-constant ERR-INVALID-AMOUNT-PROVIDED (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE-FOR-WITHDRAWAL (err u110))
(define-constant ERR-FEE-PERCENTAGE-EXCEEDS-MAXIMUM (err u112))

;; Contract State Errors
(define-constant ERR-CONTRACT-SUSPENDED-NO-OPERATIONS (err u106))

;; Validation Errors
(define-constant ERR-INVALID-MODEL-IDENTIFIER-PROVIDED (err u107))
(define-constant ERR-BATCH-LIMIT-EXCEEDED-MAXIMUM (err u109))
(define-constant ERR-INVALID-INPUT-DATA-PROVIDED (err u113))

;; STATE VARIABLES
;; Global contract operational state
(define-data-var is-marketplace-suspended bool false)
(define-data-var next-available-model-identifier uint u1)
(define-data-var platform-fee-percentage-basis-points uint DEFAULT-PLATFORM-FEE-BASIS-POINTS)
(define-data-var accumulated-platform-revenue-micro-stx uint u0)
(define-data-var total-marketplace-transactions-count uint u0)

;; DATA STRUCTURES & MAPS
;; AI Model Registry - Complete model metadata and configuration
(define-map ai-model-registry-map
  { model-id: uint }
  {
    model-display-name: (string-ascii 50),
    model-full-description: (string-ascii 200),
    swap-access-cost-micro-stx: uint,
    model-creator-owner-address: principal,
    is-model-active-for-swapping: bool,
    total-swap-transactions-count: uint,
    model-creation-block-height: uint,
    model-last-updated-block-height: uint,
    model-total-revenue-earned-micro-stx: uint
  }
)

;; User Financial Balances - Track deposits, spending, and available funds
(define-map user-financial-balances-map
  { user-wallet-address: principal }
  { 
    current-available-balance-micro-stx: uint,
    lifetime-total-deposited-micro-stx: uint,
    lifetime-total-spent-micro-stx: uint,
    last-transaction-block-height: uint
  }
)

;; User Active Model Assignments - Current model selection per user
(define-map user-current-model-assignment-map
  { user-wallet-address: principal }
  { 
    active-assigned-model-identifier: uint,
    assignment-block-height-timestamp: uint,
    previously-assigned-model-identifier: (optional uint)
  }
)

;; User Model Access Permissions - Purchase history and access rights
(define-map user-model-access-permissions-map
  { user-wallet-address: principal, model-id: uint }
  { 
    has-valid-access-permission: bool,
    first-purchase-block-height: uint,
    most-recent-access-block-height: uint,
    total-swaps-to-this-model-count: uint
  }
)

;; Model Usage Analytics - Performance metrics and statistics
(define-map model-performance-analytics-map
  { model-id: uint }
  {
    total-unique-users-count: uint,
    cumulative-revenue-generated-micro-stx: uint,
    calculated-average-daily-swaps: uint,
    most-recent-swap-block-height: uint
  }
)

;; READ-ONLY FUNCTIONS - DATA RETRIEVAL
;; Retrieve complete model details from registry
(define-read-only (get-model-complete-details (model-id uint))
  (map-get? ai-model-registry-map { model-id: model-id })
)

;; Get user's current available balance
(define-read-only (get-user-current-available-balance (user-wallet-address principal))
  (default-to u0 
    (get current-available-balance-micro-stx 
      (map-get? user-financial-balances-map { user-wallet-address: user-wallet-address })))
)

;; Get user's lifetime total deposits
(define-read-only (get-user-lifetime-total-deposits (user-wallet-address principal))
  (default-to u0 
    (get lifetime-total-deposited-micro-stx 
      (map-get? user-financial-balances-map { user-wallet-address: user-wallet-address })))
)

;; Get user's currently assigned model ID
(define-read-only (get-user-currently-assigned-model-id (user-wallet-address principal))
  (get active-assigned-model-identifier 
    (map-get? user-current-model-assignment-map { user-wallet-address: user-wallet-address }))
)

;; Check if user has access permission to specific model
(define-read-only (check-user-has-model-access-permission 
  (user-wallet-address principal) 
  (model-id uint))
  (default-to false 
    (get has-valid-access-permission 
      (map-get? user-model-access-permissions-map 
        { user-wallet-address: user-wallet-address, model-id: model-id })))
)

;; Get current platform fee percentage in basis points
(define-read-only (get-current-platform-fee-basis-points)
  (var-get platform-fee-percentage-basis-points)
)

;; Check if marketplace is currently suspended
(define-read-only (get-marketplace-suspension-status)
  (var-get is-marketplace-suspended)
)

;; Get the next available model identifier for registration
(define-read-only (get-next-model-identifier-for-registration)
  (var-get next-available-model-identifier)
)

;; Calculate platform fee amount from transaction cost
(define-read-only (calculate-platform-fee-from-amount (transaction-amount-micro-stx uint))
  (/ (* transaction-amount-micro-stx (var-get platform-fee-percentage-basis-points)) u10000)
)

;; Get comprehensive marketplace statistics
(define-read-only (get-comprehensive-marketplace-statistics)
  {
    total-platform-revenue-micro-stx: (var-get accumulated-platform-revenue-micro-stx),
    total-transactions-processed: (var-get total-marketplace-transactions-count),
    total-active-models-count: (- (var-get next-available-model-identifier) u1),
    is-marketplace-suspended: (var-get is-marketplace-suspended)
  }
)

;; Get detailed model performance analytics
(define-read-only (get-model-detailed-performance-analytics (model-id uint))
  (map-get? model-performance-analytics-map { model-id: model-id })
)

;; PRIVATE UTILITY FUNCTIONS
;; Verify if caller is the contract deployer
(define-private (verify-caller-is-contract-deployer)
  (is-eq tx-sender CONTRACT-DEPLOYER-ADDRESS)
)

;; Validate model exists and is currently active
(define-private (validate-model-exists-and-is-active (model-id uint))
  (match (map-get? ai-model-registry-map { model-id: model-id })
    retrieved-model-data (get is-model-active-for-swapping retrieved-model-data)
    false
  )
)

;; Retrieve model owner's principal address
(define-private (get-model-owner-principal-address (model-id uint))
  (get model-creator-owner-address 
    (unwrap-panic (map-get? ai-model-registry-map { model-id: model-id })))
)

;; Increment global transaction counter
(define-private (increment-global-transaction-counter)
  (var-set total-marketplace-transactions-count 
    (+ (var-get total-marketplace-transactions-count) u1))
)

;; Update user's balance record with new values
(define-private (update-user-financial-balance-record 
  (user-wallet-address principal) 
  (updated-available-balance-micro-stx uint) 
  (transaction-spent-amount-micro-stx uint))
  (let
    (
      (existing-balance-record (default-to 
        { 
          current-available-balance-micro-stx: u0, 
          lifetime-total-deposited-micro-stx: u0, 
          lifetime-total-spent-micro-stx: u0, 
          last-transaction-block-height: u0 
        }
        (map-get? user-financial-balances-map { user-wallet-address: user-wallet-address })))
    )
    (map-set user-financial-balances-map
      { user-wallet-address: user-wallet-address }
      (merge existing-balance-record {
        current-available-balance-micro-stx: updated-available-balance-micro-stx,
        lifetime-total-spent-micro-stx: (+ (get lifetime-total-spent-micro-stx existing-balance-record) transaction-spent-amount-micro-stx),
        last-transaction-block-height: stacks-block-height
      })
    )
  )
)

;; Validate string input length (1-50 characters)
(define-private (validate-model-name-string-input (input-string (string-ascii 50)))
  (and (> (len input-string) u0) (<= (len input-string) u50))
)

;; Validate description input length (1-200 characters)
(define-private (validate-model-description-string-input (input-string (string-ascii 200)))
  (and (> (len input-string) u0) (<= (len input-string) u200))
)

;; Validate model identifier is within valid range
(define-private (validate-model-identifier-in-range (model-id uint))
  (and (> model-id u0) (< model-id (var-get next-available-model-identifier)))
)

;; ADMINISTRATIVE FUNCTIONS
;; Suspend all marketplace operations (emergency use)
(define-public (admin-suspend-marketplace-operations)
  (begin
    (asserts! (verify-caller-is-contract-deployer) ERR-UNAUTHORIZED-ACCESS-DENIED)
    (var-set is-marketplace-suspended true)
    (ok true)
  )
)

;; Resume marketplace operations after suspension
(define-public (admin-resume-marketplace-operations)
  (begin
    (asserts! (verify-caller-is-contract-deployer) ERR-UNAUTHORIZED-ACCESS-DENIED)
    (var-set is-marketplace-suspended false)
    (ok true)
  )
)

;; Update platform fee percentage (in basis points)
(define-public (admin-update-platform-fee-percentage (new-fee-basis-points uint))
  (begin
    (asserts! (verify-caller-is-contract-deployer) ERR-UNAUTHORIZED-ACCESS-DENIED)
    (asserts! (<= new-fee-basis-points MAXIMUM-FEE-BASIS-POINTS) ERR-FEE-PERCENTAGE-EXCEEDS-MAXIMUM)
    (var-set platform-fee-percentage-basis-points new-fee-basis-points)
    (ok true)
  )
)

;; Withdraw accumulated platform revenue
(define-public (admin-withdraw-accumulated-platform-revenue (withdrawal-amount-micro-stx uint))
  (let
    (
      (current-accumulated-revenue (var-get accumulated-platform-revenue-micro-stx))
    )
    (asserts! (verify-caller-is-contract-deployer) ERR-UNAUTHORIZED-ACCESS-DENIED)
    (asserts! (<= withdrawal-amount-micro-stx current-accumulated-revenue) ERR-INSUFFICIENT-FUNDS-FOR-TRANSACTION)
    
    (var-set accumulated-platform-revenue-micro-stx (- current-accumulated-revenue withdrawal-amount-micro-stx))
    (try! (as-contract (stx-transfer? withdrawal-amount-micro-stx tx-sender CONTRACT-DEPLOYER-ADDRESS)))
    (ok withdrawal-amount-micro-stx)
  )
)

;; MODEL LIFECYCLE MANAGEMENT
;; Register a new AI model in the marketplace
(define-public (register-new-ai-model-in-marketplace 
    (model-display-name (string-ascii 50)) 
    (model-full-description (string-ascii 200)) 
    (swap-access-cost-micro-stx uint))
  (let
    (
      (assigned-model-identifier (var-get next-available-model-identifier))
      (validated-model-name model-display-name)
      (validated-model-description model-full-description)
    )
    (asserts! (not (var-get is-marketplace-suspended)) ERR-CONTRACT-SUSPENDED-NO-OPERATIONS)
    (asserts! (>= swap-access-cost-micro-stx MINIMUM-MODEL-COST-MICRO-STX) ERR-INVALID-AMOUNT-PROVIDED)
    (asserts! (validate-model-name-string-input model-display-name) ERR-INVALID-INPUT-DATA-PROVIDED)
    (asserts! (validate-model-description-string-input model-full-description) ERR-INVALID-INPUT-DATA-PROVIDED)
    
    ;; Register the new AI model with validated inputs
    (map-set ai-model-registry-map
      { model-id: assigned-model-identifier }
      {
        model-display-name: validated-model-name,
        model-full-description: validated-model-description,
        swap-access-cost-micro-stx: swap-access-cost-micro-stx,
        model-creator-owner-address: tx-sender,
        is-model-active-for-swapping: true,
        total-swap-transactions-count: u0,
        model-creation-block-height: stacks-block-height,
        model-last-updated-block-height: stacks-block-height,
        model-total-revenue-earned-micro-stx: u0
      }
    )
    
    ;; Initialize performance analytics for the new model
    (map-set model-performance-analytics-map
      { model-id: assigned-model-identifier }
      {
        total-unique-users-count: u0,
        cumulative-revenue-generated-micro-stx: u0,
        calculated-average-daily-swaps: u0,
        most-recent-swap-block-height: stacks-block-height
      }
    )
    
    (var-set next-available-model-identifier (+ assigned-model-identifier u1))
    (ok assigned-model-identifier)
  )
)

;; Update existing AI model configuration and metadata
(define-public (update-existing-ai-model-configuration 
    (model-id uint) 
    (updated-model-display-name (string-ascii 50)) 
    (updated-model-full-description (string-ascii 200)) 
    (updated-swap-access-cost-micro-stx uint) 
    (updated-is-model-active bool))
  (let
    (
      (validated-model-identifier model-id)
      (existing-model-record (unwrap! (map-get? ai-model-registry-map { model-id: validated-model-identifier }) ERR-MODEL-NOT-FOUND-IN-REGISTRY))
      (validated-updated-name updated-model-display-name)
      (validated-updated-description updated-model-full-description)
    )
    (asserts! (not (var-get is-marketplace-suspended)) ERR-CONTRACT-SUSPENDED-NO-OPERATIONS)
    (asserts! (validate-model-identifier-in-range model-id) ERR-INVALID-MODEL-IDENTIFIER-PROVIDED)
    (asserts! (is-eq tx-sender (get model-creator-owner-address existing-model-record)) ERR-MODEL-OWNER-PERMISSION-REQUIRED)
    (asserts! (>= updated-swap-access-cost-micro-stx MINIMUM-MODEL-COST-MICRO-STX) ERR-INVALID-AMOUNT-PROVIDED)
    (asserts! (validate-model-name-string-input updated-model-display-name) ERR-INVALID-INPUT-DATA-PROVIDED)
    (asserts! (validate-model-description-string-input updated-model-full-description) ERR-INVALID-INPUT-DATA-PROVIDED)
    
    (map-set ai-model-registry-map
      { model-id: validated-model-identifier }
      (merge existing-model-record {
        model-display-name: validated-updated-name,
        model-full-description: validated-updated-description,
        swap-access-cost-micro-stx: updated-swap-access-cost-micro-stx,
        is-model-active-for-swapping: updated-is-model-active,
        model-last-updated-block-height: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; USER FINANCIAL OPERATIONS
;; Deposit funds into user's marketplace balance
(define-public (user-deposit-funds-to-marketplace-balance (deposit-amount-micro-stx uint))
  (let
    (
      (current-user-available-balance (get-user-current-available-balance tx-sender))
      (existing-user-balance-record (default-to 
        { 
          current-available-balance-micro-stx: u0, 
          lifetime-total-deposited-micro-stx: u0, 
          lifetime-total-spent-micro-stx: u0, 
          last-transaction-block-height: u0 
        }
        (map-get? user-financial-balances-map { user-wallet-address: tx-sender })))
      (calculated-new-available-balance (+ current-user-available-balance deposit-amount-micro-stx))
      (calculated-new-total-deposited (+ (get lifetime-total-deposited-micro-stx existing-user-balance-record) deposit-amount-micro-stx))
    )
    (asserts! (not (var-get is-marketplace-suspended)) ERR-CONTRACT-SUSPENDED-NO-OPERATIONS)
    (asserts! (> deposit-amount-micro-stx u0) ERR-INVALID-AMOUNT-PROVIDED)
    
    ;; Transfer STX from user wallet to contract
    (try! (stx-transfer? deposit-amount-micro-stx tx-sender (as-contract tx-sender)))
    
    ;; Update user's financial balance record
    (map-set user-financial-balances-map
      { user-wallet-address: tx-sender }
      (merge existing-user-balance-record {
        current-available-balance-micro-stx: calculated-new-available-balance,
        lifetime-total-deposited-micro-stx: calculated-new-total-deposited,
        last-transaction-block-height: stacks-block-height
      })
    )
    
    (ok calculated-new-available-balance)
  )
)

;; Withdraw funds from user's marketplace balance
(define-public (user-withdraw-funds-from-marketplace-balance (withdrawal-amount-micro-stx uint))
  (let
    (
      (current-user-available-balance (get-user-current-available-balance tx-sender))
    )
    (asserts! (not (var-get is-marketplace-suspended)) ERR-CONTRACT-SUSPENDED-NO-OPERATIONS)
    (asserts! (> withdrawal-amount-micro-stx u0) ERR-INVALID-AMOUNT-PROVIDED)
    (asserts! (>= current-user-available-balance withdrawal-amount-micro-stx) ERR-INSUFFICIENT-BALANCE-FOR-WITHDRAWAL)
    
    ;; Update user's available balance
    (update-user-financial-balance-record tx-sender (- current-user-available-balance withdrawal-amount-micro-stx) u0)
    
    ;; Transfer STX from contract back to user wallet
    (try! (as-contract (stx-transfer? withdrawal-amount-micro-stx tx-sender tx-sender)))
    
    (ok (- current-user-available-balance withdrawal-amount-micro-stx))
  )
)

;; CORE MODEL SWAPPING FUNCTIONALITY
;; Execute model swap transaction for user
(define-public (execute-user-model-swap-transaction (target-model-id uint))
  (let
    (
      (validated-target-model-identifier target-model-id)
      (target-model-complete-data (unwrap! (map-get? ai-model-registry-map { model-id: validated-target-model-identifier }) ERR-MODEL-NOT-FOUND-IN-REGISTRY))
      (user-currently-assigned-model-id (get-user-currently-assigned-model-id tx-sender))
      (user-current-available-balance (get-user-current-available-balance tx-sender))
      (swap-transaction-total-cost (get swap-access-cost-micro-stx target-model-complete-data))
      (calculated-platform-fee-amount (calculate-platform-fee-from-amount swap-transaction-total-cost))
      (calculated-model-owner-payment (- swap-transaction-total-cost calculated-platform-fee-amount))
      (target-model-owner-address (get model-creator-owner-address target-model-complete-data))
    )
    (asserts! (not (var-get is-marketplace-suspended)) ERR-CONTRACT-SUSPENDED-NO-OPERATIONS)
    (asserts! (validate-model-identifier-in-range target-model-id) ERR-INVALID-MODEL-IDENTIFIER-PROVIDED)
    (asserts! (get is-model-active-for-swapping target-model-complete-data) ERR-MODEL-INACTIVE-CANNOT-SWAP)
    (asserts! (not (is-eq (some validated-target-model-identifier) user-currently-assigned-model-id)) ERR-IDENTICAL-MODEL-SWAP-ATTEMPTED)
    (asserts! (>= user-current-available-balance swap-transaction-total-cost) ERR-INSUFFICIENT-FUNDS-FOR-TRANSACTION)
    
    ;; Process payment and update user's balance
    (update-user-financial-balance-record tx-sender (- user-current-available-balance swap-transaction-total-cost) swap-transaction-total-cost)
    
    ;; Update user's active model assignment
    (map-set user-current-model-assignment-map
      { user-wallet-address: tx-sender }
      { 
        active-assigned-model-identifier: validated-target-model-identifier,
        assignment-block-height-timestamp: stacks-block-height,
        previously-assigned-model-identifier: user-currently-assigned-model-id
      }
    )
    
    ;; Grant or update model access permissions for user
    (let
      (
        (existing-access-permission-record (default-to 
          { 
            has-valid-access-permission: false, 
            first-purchase-block-height: u0, 
            most-recent-access-block-height: u0, 
            total-swaps-to-this-model-count: u0 
          }
          (map-get? user-model-access-permissions-map { user-wallet-address: tx-sender, model-id: validated-target-model-identifier })))
      )
      (map-set user-model-access-permissions-map
        { user-wallet-address: tx-sender, model-id: validated-target-model-identifier }
        (merge existing-access-permission-record {
          has-valid-access-permission: true,
          first-purchase-block-height: (if (get has-valid-access-permission existing-access-permission-record) 
            (get first-purchase-block-height existing-access-permission-record) 
            stacks-block-height),
          most-recent-access-block-height: stacks-block-height,
          total-swaps-to-this-model-count: (+ (get total-swaps-to-this-model-count existing-access-permission-record) u1)
        })
      )
    )
    
    ;; Update model statistics and revenue tracking
    (map-set ai-model-registry-map
      { model-id: validated-target-model-identifier }
      (merge target-model-complete-data { 
        total-swap-transactions-count: (+ (get total-swap-transactions-count target-model-complete-data) u1),
        model-total-revenue-earned-micro-stx: (+ (get model-total-revenue-earned-micro-stx target-model-complete-data) calculated-model-owner-payment)
      })
    )
    
    ;; Accumulate platform revenue
    (var-set accumulated-platform-revenue-micro-stx (+ (var-get accumulated-platform-revenue-micro-stx) calculated-platform-fee-amount))
    
    ;; Transfer payment to model owner (if different from contract deployer)
    (if (not (is-eq target-model-owner-address CONTRACT-DEPLOYER-ADDRESS))
      (try! (as-contract (stx-transfer? calculated-model-owner-payment tx-sender target-model-owner-address)))
      true
    )
    
    ;; Increment global transaction counter
    (increment-global-transaction-counter)
    
    (ok validated-target-model-identifier)
  )
)

;; Execute multiple model swaps in a single transaction (batch operation)
(define-public (execute-batch-model-swap-transactions (target-model-identifiers-list (list 10 uint)))
  (let
    (
      (batch-operation-size (len target-model-identifiers-list))
    )
    (asserts! (not (var-get is-marketplace-suspended)) ERR-CONTRACT-SUSPENDED-NO-OPERATIONS)
    (asserts! (<= batch-operation-size MAXIMUM-BATCH-OPERATIONS-LIMIT) ERR-BATCH-LIMIT-EXCEEDED-MAXIMUM)
    
    (ok (map execute-user-model-swap-transaction target-model-identifiers-list))
  )
)

;; EMERGENCY RECOVERY FUNCTIONS
;; Emergency fund recovery (only available when marketplace is suspended)
(define-public (emergency-user-fund-recovery-withdrawal)
  (let
    (
      (user-emergency-available-balance (get-user-current-available-balance tx-sender))
    )
    (asserts! (var-get is-marketplace-suspended) ERR-UNAUTHORIZED-ACCESS-DENIED)
    (asserts! (> user-emergency-available-balance u0) ERR-INSUFFICIENT-FUNDS-FOR-TRANSACTION)
    
    ;; Reset user's balance to zero
    (update-user-financial-balance-record tx-sender u0 u0)
    
    ;; Transfer all available funds back to user
    (try! (as-contract (stx-transfer? user-emergency-available-balance tx-sender tx-sender)))
    (ok user-emergency-available-balance)
  )
)

;; CONTRACT INITIALIZATION
;; Initialize marketplace with default AI models
(define-public (initialize-marketplace-with-default-ai-models)
  (begin
    (asserts! (verify-caller-is-contract-deployer) ERR-UNAUTHORIZED-ACCESS-DENIED)
    
    ;; Create foundational AI models for marketplace
    (try! (register-new-ai-model-in-marketplace 
      "GPT-4 Advanced" 
      "State-of-the-art language model for complex reasoning tasks and analysis" 
      u2000000))
    (try! (register-new-ai-model-in-marketplace 
      "Claude Sonnet" 
      "Balanced AI model optimized for general-purpose applications and workflows" 
      u1500000))
    (try! (register-new-ai-model-in-marketplace 
      "Llama 3 Open" 
      "Open-source large language model designed for developers and researchers" 
      u1000000))
    
    (ok true)
  )
)
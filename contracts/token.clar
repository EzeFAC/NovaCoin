;; NovaCoin: A Fungible Token Standard Implementation on Stacks

;; SIP-010 Trait Definition
(define-trait ft-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 32) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

;; Error Constants
(define-constant ERR_OWNER_ONLY (err u200))
(define-constant ERR_INSUFFICIENT_BALANCE (err u201))
(define-constant ERR_INVALID_RECIPIENT (err u202))
(define-constant ERR_ZERO_AMOUNT (err u203))
(define-constant ERR_NOT_AUTHORIZED (err u204))
(define-constant ERR_OVERFLOW (err u205))
(define-constant ERR_ALLOWANCE_EXCEEDED (err u206))
(define-constant ERR_ALREADY_INITIALIZED (err u207))

;; Token Configuration
(define-constant TOKEN_NAME "NovaCoin")
(define-constant TOKEN_SYMBOL "NOVA")
(define-constant TOKEN_DECIMALS u6)
(define-constant MAX_SUPPLY u1000000000000000)

;; Storage
(define-fungible-token nova-coin MAX_SUPPLY)

(define-data-var contract-owner principal tx-sender)
(define-data-var token-uri (optional (string-utf8 256)) none)
(define-data-var is-initialized bool false)
(define-data-var mint-cap uint u0)

(define-map allowances
  { owner: principal, spender: principal }
  { amount: uint }
)

(define-map frozen-accounts
  { account: principal }
  { frozen: bool }
)

;; Private Helpers

(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

(define-private (account-is-frozen (account principal))
  (default-to false (get frozen (map-get? frozen-accounts { account: account })))
)

(define-private (safe-add (a uint) (b uint))
  (let ((result (+ a b)))
    (asserts! (>= result a) ERR_OVERFLOW)
    (ok result)
  )
)

;; Initialization

(define-public (initialize (initial-supply uint) (cap uint))
  (begin
    (asserts! (not (var-get is-initialized)) ERR_ALREADY_INITIALIZED)
    (asserts! (is-contract-owner) ERR_OWNER_ONLY)
    (asserts! (<= initial-supply MAX_SUPPLY) ERR_OVERFLOW)
    (asserts! (>= cap initial-supply) ERR_INVALID_RECIPIENT)
    (var-set mint-cap cap)
    (var-set is-initialized true)
    (ft-mint? nova-coin initial-supply tx-sender)
  )
)

;; SIP-010 Public Functions

(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (> amount u0) ERR_ZERO_AMOUNT)
    (asserts! (is-eq tx-sender sender) ERR_NOT_AUTHORIZED)
    (asserts! (not (account-is-frozen sender)) ERR_NOT_AUTHORIZED)
    (asserts! (not (account-is-frozen recipient)) ERR_INVALID_RECIPIENT)
    (asserts! (not (is-eq sender recipient)) ERR_INVALID_RECIPIENT)
    (match memo to-print (print to-print) 0x)
    (ft-transfer? nova-coin amount sender recipient)
  )
)

(define-public (transfer-from (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (let (
    (current-allowance (get-allowance sender tx-sender))
  )
    (asserts! (> amount u0) ERR_ZERO_AMOUNT)
    (asserts! (not (account-is-frozen sender)) ERR_NOT_AUTHORIZED)
    (asserts! (not (account-is-frozen recipient)) ERR_INVALID_RECIPIENT)
    (asserts! (>= current-allowance amount) ERR_ALLOWANCE_EXCEEDED)
    (map-set allowances
      { owner: sender, spender: tx-sender }
      { amount: (- current-allowance amount) }
    )
    (match memo to-print (print to-print) 0x)
    (ft-transfer? nova-coin amount sender recipient)
  )
)

(define-public (approve (spender principal) (amount uint))
  (begin
    (asserts! (not (account-is-frozen tx-sender)) ERR_NOT_AUTHORIZED)
    (map-set allowances
      { owner: tx-sender, spender: spender }
      { amount: amount }
    )
    (ok true)
  )
)

;; Admin Functions

(define-public (mint (recipient principal) (amount uint))
  (begin
    (asserts! (is-contract-owner) ERR_OWNER_ONLY)
    (asserts! (> amount u0) ERR_ZERO_AMOUNT)
    (asserts! (<= (+ (ft-get-supply nova-coin) amount) (var-get mint-cap)) ERR_OVERFLOW)
    (ft-mint? nova-coin amount recipient)
  )
)

(define-public (burn (amount uint))
  (begin
    (asserts! (> amount u0) ERR_ZERO_AMOUNT)
    (asserts! (not (account-is-frozen tx-sender)) ERR_NOT_AUTHORIZED)
    (ft-burn? nova-coin amount tx-sender)
  )
)

(define-public (burn-from (account principal) (amount uint))
  (let ((allowance (get-allowance account tx-sender)))
    (asserts! (is-contract-owner) ERR_OWNER_ONLY)
    (asserts! (> amount u0) ERR_ZERO_AMOUNT)
    (ft-burn? nova-coin amount account)
  )
)

(define-public (freeze-account (account principal))
  (begin
    (asserts! (is-contract-owner) ERR_OWNER_ONLY)
    (map-set frozen-accounts { account: account } { frozen: true })
    (ok true)
  )
)

(define-public (unfreeze-account (account principal))
  (begin
    (asserts! (is-contract-owner) ERR_OWNER_ONLY)
    (map-set frozen-accounts { account: account } { frozen: false })
    (ok true)
  )
)

(define-public (set-token-uri (new-uri (optional (string-utf8 256))))
  (begin
    (asserts! (is-contract-owner) ERR_OWNER_ONLY)
    (var-set token-uri new-uri)
    (ok true)
  )
)

(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-contract-owner) ERR_OWNER_ONLY)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-name)
  (ok TOKEN_NAME)
)

(define-read-only (get-symbol)
  (ok TOKEN_SYMBOL)
)

(define-read-only (get-decimals)
  (ok TOKEN_DECIMALS)
)

(define-read-only (get-balance (account principal))
  (ok (ft-get-balance nova-coin account))
)

(define-read-only (get-total-supply)
  (ok (ft-get-supply nova-coin))
)

(define-read-only (get-token-uri)
  (ok (var-get token-uri))
)

(define-read-only (get-allowance (owner principal) (spender principal))
  (default-to u0 (get amount (map-get? allowances { owner: owner, spender: spender })))
)

(define-read-only (is-account-frozen (account principal))
  (account-is-frozen account)
)

(define-read-only (get-mint-cap)
  (var-get mint-cap)
)

(define-read-only (get-owner)
  (var-get contract-owner)
)
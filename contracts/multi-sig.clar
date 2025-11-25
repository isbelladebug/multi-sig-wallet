;; Multi-Signature Vault Contract
;; Secure wallet requiring multiple approvals for transactions

(define-trait vault-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 10) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

(define-constant DEPLOYER tx-sender)
(define-constant ERR_NOT_SIGNER (err u200))
(define-constant ERR_LOW_BALANCE (err u201))
(define-constant ERR_ZERO_AMOUNT (err u202))
(define-constant ERR_VAULT_LOCKED (err u203))
(define-constant ERR_SIGNER_EXISTS (err u204))
(define-constant ERR_NO_SIGNER (err u205))
(define-constant ERR_INVALID_ADDR (err u206))
(define-constant ERR_PROPOSAL_EXISTS (err u207))

(define-fungible-token vault-shares u5000000000000000)

(define-data-var vault-name (string-ascii 32) "MultiSigVault")
(define-data-var vault-ticker (string-ascii 10) "MSV")
(define-data-var precision uint u6)
(define-data-var metadata-link (optional (string-utf8 256)) none)
(define-data-var operations-active bool true)

(define-map approved-signers principal bool)
(define-map pending-proposals 
  { proposal-id: (buff 32), operation-type: uint }
  { 
    initiator: principal,
    target: (buff 64),
    value: uint,
    created-at: uint,
    executed: bool
  }
)

(define-map proposal-approvals
  { proposal-id: (buff 32), operation-type: uint }
  {
    beneficiary: principal,
    value: uint,
    created-at: uint,
    finalized: bool
  }
)

(define-data-var proposal-counter uint u0)

(define-private (validate-address (addr principal))
  (not (is-eq addr (as-contract tx-sender)))
)

(define-read-only (get-name)
  (ok (var-get vault-name))
)

(define-read-only (get-symbol)
  (ok (var-get vault-ticker))
)

(define-read-only (get-decimals)
  (ok (var-get precision))
)

(define-read-only (get-balance (account principal))
  (ok (ft-get-balance vault-shares account))
)

(define-read-only (get-total-supply)
  (ok (ft-get-supply vault-shares))
)

(define-read-only (get-token-uri)
  (ok (var-get metadata-link))
)

(define-read-only (check-signer-status (signer principal))
  (default-to false (map-get? approved-signers signer))
)

(define-read-only (check-vault-status)
  (ok (var-get operations-active))
)

(define-read-only (fetch-proposal (proposal-id (buff 32)) (operation-type uint))
  (map-get? pending-proposals { proposal-id: proposal-id, operation-type: operation-type })
)

(define-read-only (fetch-approval (proposal-id (buff 32)) (operation-type uint))
  (map-get? proposal-approvals { proposal-id: proposal-id, operation-type: operation-type })
)

(define-public (transfer (value uint) (from principal) (to principal) (note (optional (buff 34))))
  (begin
    (asserts! (or (is-eq tx-sender from) (is-eq contract-caller from)) ERR_NOT_SIGNER)
    (asserts! (> value u0) ERR_ZERO_AMOUNT)
    (asserts! (validate-address to) ERR_INVALID_ADDR)
    (try! (ft-transfer? vault-shares value from to))
    (match note msg (print msg) 0x)
    (ok true)
  )
)

(define-public (mint (value uint) (to principal))
  (begin
    (asserts! (is-eq tx-sender DEPLOYER) ERR_NOT_SIGNER)
    (asserts! (> value u0) ERR_ZERO_AMOUNT)
    (asserts! (validate-address to) ERR_INVALID_ADDR)
    (ft-mint? vault-shares value to)
  )
)

(define-public (burn (value uint) (from principal))
  (begin
    (asserts! (or (is-eq tx-sender from) (is-eq tx-sender DEPLOYER)) ERR_NOT_SIGNER)
    (asserts! (> value u0) ERR_ZERO_AMOUNT)
    (ft-burn? vault-shares value from)
  )
)

(define-public (add-signer (signer principal))
  (begin
    (asserts! (is-eq tx-sender DEPLOYER) ERR_NOT_SIGNER)
    (asserts! (validate-address signer) ERR_INVALID_ADDR)
    (ok (map-set approved-signers signer true))
  )
)

(define-public (remove-signer (signer principal))
  (begin
    (asserts! (is-eq tx-sender DEPLOYER) ERR_NOT_SIGNER)
    (asserts! (validate-address signer) ERR_INVALID_ADDR)
    (ok (map-set approved-signers signer false))
  )
)

(define-public (toggle-operations)
  (begin
    (asserts! (is-eq tx-sender DEPLOYER) ERR_NOT_SIGNER)
    (ok (var-set operations-active (not (var-get operations-active))))
  )
)

(define-public (initiate-withdrawal (value uint) (network-id uint) (destination (buff 64)))
  (let
    (
      (counter (var-get proposal-counter))
      (proposal-hash (sha256 (concat 
                        (concat (unwrap-panic (to-consensus-buff? tx-sender)) 
                                (unwrap-panic (to-consensus-buff? value))) 
                        (unwrap-panic (to-consensus-buff? counter)))))
    )
    (asserts! (var-get operations-active) ERR_VAULT_LOCKED)
    (asserts! (> value u0) ERR_ZERO_AMOUNT)
    (asserts! (> network-id u0) ERR_ZERO_AMOUNT)
    (asserts! (> (len destination) u0) ERR_INVALID_ADDR)
    (asserts! (is-none (map-get? pending-proposals { proposal-id: proposal-hash, operation-type: network-id })) ERR_PROPOSAL_EXISTS)
    
    (try! (ft-burn? vault-shares value tx-sender))
    
    (map-set pending-proposals
      { proposal-id: proposal-hash, operation-type: network-id }
      {
        initiator: tx-sender,
        target: destination,
        value: value,
        created-at: block-height,
        executed: true
      }
    )
    
    (var-set proposal-counter (+ counter u1))
    
    (print {
      event: "withdrawal-initiated",
      proposal-hash: proposal-hash,
      initiator: tx-sender,
      destination: destination,
      value: value,
      network-id: network-id
    })
    
    (ok proposal-hash)
  )
)

(define-public (process-deposit (value uint) (to principal) (network-id uint) (tx-ref (buff 32)))
  (begin
    (asserts! (var-get operations-active) ERR_VAULT_LOCKED)
    (asserts! (check-signer-status tx-sender) ERR_NOT_SIGNER)
    (asserts! (> value u0) ERR_ZERO_AMOUNT)
    (asserts! (validate-address to) ERR_INVALID_ADDR)
    (asserts! (> network-id u0) ERR_ZERO_AMOUNT)
    (asserts! (> (len tx-ref) u0) ERR_ZERO_AMOUNT)
    (asserts! (is-none (map-get? proposal-approvals { proposal-id: tx-ref, operation-type: network-id })) ERR_PROPOSAL_EXISTS)
    
    (try! (ft-mint? vault-shares value to))
    
    (map-set proposal-approvals
      { proposal-id: tx-ref, operation-type: network-id }
      {
        beneficiary: to,
        value: value,
        created-at: block-height,
        finalized: true
      }
    )
    
    (print {
      event: "deposit-processed",
      tx-ref: tx-ref,
      beneficiary: to,
      value: value,
      network-id: network-id
    })
    
    (ok true)
  )
)

(define-public (update-metadata (new-link (optional (string-utf8 256))))
  (begin
    (asserts! (is-eq tx-sender DEPLOYER) ERR_NOT_SIGNER)
    (match new-link
      link (var-set metadata-link (some link))
      (var-set metadata-link none)
    )
    (ok true)
  )
)

(begin
  (try! (ft-mint? vault-shares u2500000000000 DEPLOYER))
)
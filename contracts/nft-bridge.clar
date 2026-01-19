(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_BRIDGE_LOCKED (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_INVALID_DESTINATION (err u106))

(define-data-var bridge-fee uint u1000000)
(define-data-var bridge-enabled bool true)
(define-data-var next-bridge-id uint u1)
(define-data-var fee-balance uint u0)

(define-map bridge-requests uint {
    depositor: principal,
    nft-contract: principal,
    token-id: uint,
    destination-chain: (string-ascii 32),
    destination-address: (string-ascii 64),
    amount-stx: uint,
    fee-amount: uint,
    status: (string-ascii 16),
    created-at: uint,
    claimed-at: (optional uint)
})

(define-map user-deposits principal (list 50 uint))
(define-map nft-ownership {contract: principal, token-id: uint} principal)
(define-map bridge-validators principal bool)
(define-map validated-claims uint (list 10 principal))

(define-public (set-bridge-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set bridge-fee new-fee)
        (ok true)
    )
)

(define-public (toggle-bridge (enabled bool))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set bridge-enabled enabled)
        (ok true)
    )
)

(define-public (add-validator (validator principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set bridge-validators validator true)
        (ok true)
    )
)

(define-public (remove-validator (validator principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-delete bridge-validators validator)
        (ok true)
    )
)

(define-public (bridge-nft (nft-contract <nft-trait>) (token-id uint) (destination-chain (string-ascii 32)) (destination-address (string-ascii 64)) (stx-amount uint))
    (let (
        (bridge-id (var-get next-bridge-id))
        (fee (var-get bridge-fee))
        (current-deposits (default-to (list) (map-get? user-deposits tx-sender)))
    )
        (asserts! (var-get bridge-enabled) ERR_BRIDGE_LOCKED)
        (asserts! (>= stx-amount fee) ERR_INSUFFICIENT_FUNDS)
        (asserts! (> (len destination-chain) u0) ERR_INVALID_DESTINATION)
        (asserts! (> (len destination-address) u0) ERR_INVALID_DESTINATION)
        
        (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))
        (try! (contract-call? nft-contract transfer token-id tx-sender (as-contract tx-sender)))
        
        (map-set bridge-requests bridge-id {
            depositor: tx-sender,
            nft-contract: (contract-of nft-contract),
            token-id: token-id,
            destination-chain: destination-chain,
            destination-address: destination-address,
            amount-stx: stx-amount,
            fee-amount: fee,
            status: "pending",
            created-at: block-height,
            claimed-at: none
        })
        
        (map-set nft-ownership {contract: (contract-of nft-contract), token-id: token-id} tx-sender)
        (map-set user-deposits tx-sender (unwrap! (as-max-len? (append current-deposits bridge-id) u50) ERR_INVALID_AMOUNT))
        (var-set next-bridge-id (+ bridge-id u1))
        
        (ok bridge-id)
    )
)

(define-public (validate-claim (bridge-id uint))
    (let (
        (bridge-request (unwrap! (map-get? bridge-requests bridge-id) ERR_NOT_FOUND))
        (current-validators (default-to (list) (map-get? validated-claims bridge-id)))
    )
        (asserts! (default-to false (map-get? bridge-validators tx-sender)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status bridge-request) "pending") ERR_ALREADY_EXISTS)
        
        (map-set validated-claims bridge-id (unwrap! (as-max-len? (append current-validators tx-sender) u10) ERR_INVALID_AMOUNT))
        (ok true)
    )
)

(define-public (claim-bridged-nft (bridge-id uint))
    (let (
        (bridge-request (unwrap! (map-get? bridge-requests bridge-id) ERR_NOT_FOUND))
        (validators (default-to (list) (map-get? validated-claims bridge-id)))
        (nft-contract (get nft-contract bridge-request))
        (token-id (get token-id bridge-request))
        (original-owner (unwrap! (map-get? nft-ownership {contract: nft-contract, token-id: token-id}) ERR_NOT_FOUND))
        (fee (get fee-amount bridge-request))
        (amount (get amount-stx bridge-request))
    )
        (asserts! (is-eq tx-sender original-owner) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status bridge-request) "pending") ERR_ALREADY_EXISTS)
        (asserts! (>= (len validators) u2) ERR_UNAUTHORIZED)
        
        (map-set bridge-requests bridge-id (merge bridge-request {
            status: "completed",
            claimed-at: (some block-height)
        }))
        
        (as-contract (stx-transfer? (- amount fee) tx-sender original-owner))
        (var-set fee-balance (+ (var-get fee-balance) fee))
        (ok true)
    )
)

(define-public (emergency-withdraw (bridge-id uint))
    (let (
        (bridge-request (unwrap! (map-get? bridge-requests bridge-id) ERR_NOT_FOUND))
        (nft-contract (get nft-contract bridge-request))
        (token-id (get token-id bridge-request))
    )
        (asserts! (is-eq tx-sender (get depositor bridge-request)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status bridge-request) "pending") ERR_ALREADY_EXISTS)
        (asserts! (> block-height (+ (get created-at bridge-request) u1000)) ERR_BRIDGE_LOCKED)
        
        (map-set bridge-requests bridge-id (merge bridge-request {status: "withdrawn"}))
        
        (as-contract (stx-transfer? (get amount-stx bridge-request) tx-sender (get depositor bridge-request)))
        (ok true)
    )
)

(define-public (withdraw-fees)
    (let (
        (amount (var-get fee-balance))
    )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (var-set fee-balance u0)
        (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER))
    )
)

(define-read-only (get-bridge-request (bridge-id uint))
    (map-get? bridge-requests bridge-id)
)

(define-read-only (get-user-deposits (user principal))
    (map-get? user-deposits user)
)

(define-read-only (get-bridge-fee)
    (var-get bridge-fee)
)

(define-read-only (is-bridge-enabled)
    (var-get bridge-enabled)
)

(define-read-only (get-fee-balance)
    (var-get fee-balance)
)

(define-read-only (get-nft-owner (nft-contract principal) (token-id uint))
    (map-get? nft-ownership {contract: nft-contract, token-id: token-id})
)

(define-read-only (is-validator (validator principal))
    (default-to false (map-get? bridge-validators validator))
)

(define-read-only (get-claim-validators (bridge-id uint))
    (map-get? validated-claims bridge-id)
)

(define-trait nft-trait
    (
        (transfer (uint principal principal) (response bool uint))
        (get-owner (uint) (response (optional principal) uint))
    )
)
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))

(define-data-var token-id-nonce uint u0)

(define-map token-by-id uint {
    owner: principal,
    token-uri: (optional (string-utf8 256))
})

(define-map tokens-by-owner principal (list 200 uint))
(define-map approved-operators {owner: principal, operator: principal} bool)

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
    (let (
        (token (unwrap! (map-get? token-by-id token-id) ERR_NOT_FOUND))
    )
        (asserts! (or (is-eq tx-sender sender) (is-eq tx-sender (get owner token))) ERR_UNAUTHORIZED)
        (asserts! (is-eq sender (get owner token)) ERR_UNAUTHORIZED)
        
        (try! (transfer-helper token-id sender recipient))
        (ok true)
    )
)

(define-public (mint (recipient principal) (token-uri (optional (string-utf8 256))))
    (let (
        (token-id (+ (var-get token-id-nonce) u1))
    )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        
        (map-set token-by-id token-id {
            owner: recipient,
            token-uri: token-uri
        })
        
        (var-set token-id-nonce token-id)
        (try! (add-token-to-owner recipient token-id))
        
        (ok token-id)
    )
)

(define-public (burn (token-id uint))
    (let (
        (token (unwrap! (map-get? token-by-id token-id) ERR_NOT_FOUND))
        (owner (get owner token))
    )
        (asserts! (or (is-eq tx-sender owner) (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
        
        (map-delete token-by-id token-id)
        (try! (remove-token-from-owner owner token-id))
        
        (ok true)
    )
)

(define-public (set-approved-operator (operator principal) (approved bool))
    (begin
        (map-set approved-operators {owner: tx-sender, operator: operator} approved)
        (ok true)
    )
)

(define-private (transfer-helper (token-id uint) (sender principal) (recipient principal))
    (begin
        (try! (remove-token-from-owner sender token-id))
        (try! (add-token-to-owner recipient token-id))
        
        (map-set token-by-id token-id {
            owner: recipient,
            token-uri: (get token-uri (unwrap-panic (map-get? token-by-id token-id)))
        })
        
        (ok true)
    )
)

(define-private (add-token-to-owner (owner principal) (token-id uint))
    (let (
        (current-tokens (default-to (list) (map-get? tokens-by-owner owner)))
    )
        (map-set tokens-by-owner owner (unwrap! (as-max-len? (append current-tokens token-id) u200) ERR_ALREADY_EXISTS))
        (ok true)
    )
)

(define-private (remove-token-from-owner (owner principal) (token-id uint))
    (let (
        (current-tokens (default-to (list) (map-get? tokens-by-owner owner)))
        (new-tokens (filter not-token-id current-tokens))
    )
        (map-set tokens-by-owner owner new-tokens)
        (ok true)
    )
)

(define-private (not-token-id (item uint))
    (not (is-eq item token-id))
)

(define-read-only (get-owner (token-id uint))
    (ok (get owner (map-get? token-by-id token-id)))
)

(define-read-only (get-token-uri (token-id uint))
    (ok (get token-uri (map-get? token-by-id token-id)))
)

(define-read-only (get-tokens-by-owner (owner principal))
    (map-get? tokens-by-owner owner)
)

(define-read-only (get-token-count)
    (var-get token-id-nonce)
)

(define-read-only (is-approved-operator (owner principal) (operator principal))
    (default-to false (map-get? approved-operators {owner: owner, operator: operator}))
)
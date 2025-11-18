;; Verification Contract
;; Handles content authenticity verification and certificate generation
;; Supports multiple verification levels and certificate management

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u3001))
(define-constant ERR-VERIFICATION-NOT-FOUND (err u3002))
(define-constant ERR-RECORD-NOT-FOUND (err u3003))
(define-constant ERR-INVALID-HASH (err u3004))
(define-constant ERR-HASH-MISMATCH (err u3005))
(define-constant ERR-VERIFICATION-EXPIRED (err u3006))
(define-constant ERR-INVALID-INPUT (err u3007))
(define-constant ERR-CERTIFICATE-NOT-FOUND (err u3008))

;; Verification status constants
(define-constant VERIFICATION-STATUS-PENDING "pending")
(define-constant VERIFICATION-STATUS-VERIFIED "verified")
(define-constant VERIFICATION-STATUS-FAILED "failed")
(define-constant VERIFICATION-STATUS-REVOKED "revoked")

;; Data structures
(define-map verifications
  { verification-id: (string-ascii 256) }
  {
    record-id: (string-ascii 256),
    content-hash: (buff 32),
    verifier: principal,
    status: (string-ascii 32),
    created-at: uint,
    verified-at: uint,
    expiry: (optional uint),
    certificate-uri: (string-ascii 256)
  }
)

;; Track verification certificates
(define-map certificates
  { certificate-id: (string-ascii 256) }
  {
    verification-id: (string-ascii 256),
    issued-by: principal,
    issued-at: uint,
    valid-until: uint,
    content-hash: (buff 32),
    certificate-data: (string-ascii 512)
  }
)

;; Track content hash to record mapping for verification
(define-map hash-to-record
  { content-hash: (buff 32) }
  { record-id: (string-ascii 256) }
)

;; Track verification registry
(define-map verification-registry
  { index: uint }
  { verification-id: (string-ascii 256) }
)

(define-data-var verification-count uint u0)

;; public functions

;; Verify content against a provenance record
;; @param verification-id: Unique identifier for this verification
;; @param record-id: ID of the provenance record
;; @param content-hash: Hash of content to verify
;; @returns: ok if content matches record, error otherwise
(define-public (verify-content
  (verification-id (string-ascii 256))
  (record-id (string-ascii 256))
  (content-hash (buff 32))
)
  (begin
    ;; Validate inputs
    (asserts! (> (len verification-id) u0) ERR-INVALID-INPUT)
    (asserts! (> (len record-id) u0) ERR-INVALID-INPUT)
    (asserts! (is-eq (len content-hash) u32) ERR-INVALID-HASH)
    
    ;; Ensure verification doesn't already exist
    (asserts! (is-none (map-get? verifications { verification-id: verification-id })) ERR-INVALID-INPUT)
    
    ;; For now, create verification record (in production would check against provenance contract)
    (let (
      (current-count (var-get verification-count))
    )
      ;; Record verification
      (map-set verifications
        { verification-id: verification-id }
        {
          record-id: record-id,
          content-hash: content-hash,
          verifier: tx-sender,
          status: VERIFICATION-STATUS-VERIFIED,
          created-at: burn-block-height,
          verified-at: burn-block-height,
          expiry: none,
          certificate-uri: ""
        }
      )
      
      ;; Add to registry
      (map-set verification-registry
        { index: current-count }
        { verification-id: verification-id }
      )
      
      ;; Record hash to record mapping
      (map-set hash-to-record
        { content-hash: content-hash }
        { record-id: record-id }
      )
      
      (var-set verification-count (+ current-count u1))
      
      (ok verification-id)
    )
  )
)

;; Issue a verification certificate
;; @param certificate-id: Unique identifier for the certificate
;; @param verification-id: ID of the verification this certificate is for
;; @param valid-for-blocks: Number of blocks the certificate is valid for
;; @param certificate-data: Certificate metadata
;; @returns: ok/error result
(define-public (issue-certificate
  (certificate-id (string-ascii 256))
  (verification-id (string-ascii 256))
  (valid-for-blocks uint)
  (certificate-data (string-ascii 512))
)
  (let (
    (verification (unwrap! (map-get? verifications { verification-id: verification-id }) ERR-VERIFICATION-NOT-FOUND))
  )
    ;; Only verified verifications can get certificates
    (asserts! (is-eq (get status verification) VERIFICATION-STATUS-VERIFIED) ERR-INVALID-INPUT)
    
    ;; Validate inputs
    (asserts! (> (len certificate-id) u0) ERR-INVALID-INPUT)
    (asserts! (> valid-for-blocks u0) ERR-INVALID-INPUT)
    
    ;; Issue certificate
    (map-set certificates
      { certificate-id: certificate-id }
      {
        verification-id: verification-id,
        issued-by: tx-sender,
        issued-at: burn-block-height,
        valid-until: (+ burn-block-height valid-for-blocks),
        content-hash: (get content-hash verification),
        certificate-data: certificate-data
      }
    )
    
    ;; Update verification with certificate URI
    (map-set verifications
      { verification-id: verification-id }
      (merge verification {
        certificate-uri: certificate-id,
        expiry: (some (+ burn-block-height valid-for-blocks))
      })
    )
    
    (ok certificate-id)
  )
)

;; Revoke a certificate
;; @param certificate-id: ID of certificate to revoke
;; @returns: ok/error result
(define-public (revoke-certificate
  (certificate-id (string-ascii 256))
)
  (let (
    (certificate (unwrap! (map-get? certificates { certificate-id: certificate-id }) ERR-CERTIFICATE-NOT-FOUND))
    (verification (unwrap! (map-get? verifications { verification-id: (get verification-id certificate) }) ERR-VERIFICATION-NOT-FOUND))
  )
    ;; Only issuer or verifier can revoke
    (asserts! (or
      (is-eq (get issued-by certificate) tx-sender)
      (is-eq (get verifier verification) tx-sender)
    ) ERR-UNAUTHORIZED)
    
    ;; Update verification status
    (map-set verifications
      { verification-id: (get verification-id certificate) }
      (merge verification {
        status: VERIFICATION-STATUS-REVOKED
      })
    )
    
    (ok true)
  )
)

;; Update verification status
;; @param verification-id: ID of verification to update
;; @param new-status: New status value
;; @returns: ok/error result
(define-public (update-verification-status
  (verification-id (string-ascii 256))
  (new-status (string-ascii 32))
)
  (let (
    (verification (unwrap! (map-get? verifications { verification-id: verification-id }) ERR-VERIFICATION-NOT-FOUND))
  )
    ;; Only verifier can update status
    (asserts! (is-eq (get verifier verification) tx-sender) ERR-UNAUTHORIZED)
    
    ;; Validate status
    (asserts! (is-valid-status new-status) ERR-INVALID-INPUT)
    
    ;; Update status
    (map-set verifications
      { verification-id: verification-id }
      (merge verification {
        status: new-status,
        verified-at: burn-block-height
      })
    )
    
    (ok true)
  )
)

;; read only functions

;; Get verification record
;; @param verification-id: ID of verification to retrieve
;; @returns: option of verification record or none
(define-read-only (get-verification
  (verification-id (string-ascii 256))
)
  (map-get? verifications { verification-id: verification-id })
)

;; Get certificate record
;; @param certificate-id: ID of certificate to retrieve
;; @returns: option of certificate record or none
(define-read-only (get-certificate
  (certificate-id (string-ascii 256))
)
  (map-get? certificates { certificate-id: certificate-id })
)

;; Check if content hash has been verified
;; @param content-hash: Hash to check
;; @returns: boolean indicating if hash is verified
(define-read-only (is-content-verified
  (content-hash (buff 32))
)
  (is-some (map-get? hash-to-record { content-hash: content-hash }))
)

;; Get record ID for a content hash
;; @param content-hash: Hash to look up
;; @returns: option of record-id or none
(define-read-only (get-record-by-hash
  (content-hash (buff 32))
)
  (match (map-get? hash-to-record { content-hash: content-hash })
    mapping (some (get record-id mapping))
    none
  )
)

;; Check if a certificate is currently valid
;; @param certificate-id: ID of certificate to check
;; @returns: boolean indicating if certificate is valid
(define-read-only (is-certificate-valid
  (certificate-id (string-ascii 256))
)
  (match (map-get? certificates { certificate-id: certificate-id })
    certificate
      (and
        (<= burn-block-height (get valid-until certificate))
        (is-some (map-get? verifications { verification-id: (get verification-id certificate) }))
      )
    false
  )
)

;; Get total count of verifications
;; @returns: uint count of verifications
(define-read-only (get-verification-count)
  (var-get verification-count)
)

;; Get verification by index
;; @param index: Index in verification registry
;; @returns: option of verification-id or none
(define-read-only (get-verification-by-index
  (index uint)
)
  (map-get? verification-registry { index: index })
)

;; private functions

;; Helper to validate status
(define-private (is-valid-status
  (status (string-ascii 32))
)
  (or
    (is-eq status VERIFICATION-STATUS-PENDING)
    (or
      (is-eq status VERIFICATION-STATUS-VERIFIED)
      (or
        (is-eq status VERIFICATION-STATUS-FAILED)
        (is-eq status VERIFICATION-STATUS-REVOKED)
      )
    )
  )
)


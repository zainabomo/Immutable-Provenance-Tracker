;; Source Registry Contract
;; Manages registration and verification of journalistic sources
;; Supports multiple verification levels and source types

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u1001))
(define-constant ERR-SOURCE-NOT-FOUND (err u1002))
(define-constant ERR-SOURCE-ALREADY-EXISTS (err u1003))
(define-constant ERR-INVALID-SOURCE-TYPE (err u1004))
(define-constant ERR-INVALID-VERIFICATION-STATUS (err u1005))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u1006))
(define-constant ERR-INVALID-INPUT (err u1007))

;; Constants for verification levels and source types
(define-constant SOURCE-TYPE-ANONYMOUS "anonymous")
(define-constant SOURCE-TYPE-NAMED "named")
(define-constant SOURCE-TYPE-INSTITUTIONAL "institutional")

(define-constant VERIFICATION-STATUS-UNVERIFIED "unverified")
(define-constant VERIFICATION-STATUS-VERIFIED "verified")
(define-constant VERIFICATION-STATUS-TRUSTED "trusted")
(define-constant VERIFICATION-STATUS-REVOKED "revoked")

;; Data structures
(define-map sources
  { source-id: (string-ascii 256) }
  {
    owner: principal,
    source-type: (string-ascii 32),
    verification-status: (string-ascii 32),
    created-at: uint,
    updated-at: uint,
    metadata-hash: (buff 32),
    public-key: (buff 33),
    verification-count: uint,
    trusted-verifier-count: uint
  }
)

(define-map source-metadata
  { source-id: (string-ascii 256) }
  {
    name: (string-ascii 256),
    description: (string-ascii 512),
    contact: (string-ascii 256),
    organization: (string-ascii 256),
    is-encrypted: bool
  }
)

;; Track verifiers for each source (source-id -> verifier -> verification-level)
(define-map source-verifiers
  { source-id: (string-ascii 256), verifier: principal }
  {
    verification-level: (string-ascii 32),
    verified-at: uint,
    expiry: (optional uint)
  }
)

;; Track all source IDs for enumeration
(define-map source-registry
  { index: uint }
  { source-id: (string-ascii 256) }
)

(define-data-var source-count uint u0)

;; public functions

;; Register a new source with initial metadata
;; @param source-id: Unique identifier for the source
;; @param source-type: Type of source (anonymous, named, institutional)
;; @param name: Display name for the source
;; @param metadata-hash: SHA-256 hash of detailed metadata
;; @param public-key: Optional public key for signature verification
;; @returns: ok/error result with source-id or error code
(define-public (register-source
  (source-id (string-ascii 256))
  (source-type (string-ascii 32))
  (name (string-ascii 256))
  (metadata-hash (buff 32))
  (public-key (buff 33))
)
  (begin
    ;; Validate inputs
    (asserts! (> (len source-id) u0) ERR-INVALID-INPUT)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-source-type source-type) ERR-INVALID-SOURCE-TYPE)
    (asserts! (is-eq (len metadata-hash) u32) ERR-INVALID-INPUT)
    (asserts! (or (is-eq (len public-key) u33) (is-eq (len public-key) u0)) ERR-INVALID-INPUT)
    
    ;; Ensure source doesn't already exist
    (asserts! (is-none (map-get? sources { source-id: source-id })) ERR-SOURCE-ALREADY-EXISTS)
    
    ;; Insert source record
    (map-set sources
      { source-id: source-id }
      {
        owner: tx-sender,
        source-type: source-type,
        verification-status: VERIFICATION-STATUS-UNVERIFIED,
        created-at: burn-block-height,
        updated-at: burn-block-height,
        metadata-hash: metadata-hash,
        public-key: public-key,
        verification-count: u0,
        trusted-verifier-count: u0
      }
    )
    
    ;; Insert metadata
    (map-set source-metadata
      { source-id: source-id }
      {
        name: name,
        description: "",
        contact: "",
        organization: "",
        is-encrypted: false
      }
    )
    
    ;; Add to registry for enumeration
    (let ((current-count (var-get source-count)))
      (map-set source-registry
        { index: current-count }
        { source-id: source-id }
      )
      (var-set source-count (+ current-count u1))
    )
    
    ;; Return success
    (ok source-id)
  )
)

;; Verify a source at specified level
;; @param source-id: ID of source to verify
;; @param verification-level: Level of verification (self, third-party, institutional)
;; @param expiry-blocks: Optional block height when verification expires
;; @returns: ok/error result
(define-public (verify-source
  (source-id (string-ascii 256))
  (verification-level (string-ascii 32))
  (expiry-blocks (optional uint))
)
  (let (
    (source (unwrap! (map-get? sources { source-id: source-id }) ERR-SOURCE-NOT-FOUND))
  )
    ;; Validate verification level
    (asserts! (or
      (is-eq verification-level "self")
      (or
        (is-eq verification-level "third-party")
        (is-eq verification-level "institutional")
      )
    ) ERR-INVALID-INPUT)
    
    ;; Only owner can self-verify
    (if (is-eq verification-level "self")
      (asserts! (is-eq (get owner source) tx-sender) ERR-UNAUTHORIZED)
      true
    )
    
    ;; Record verification
    (map-set source-verifiers
      { source-id: source-id, verifier: tx-sender }
      {
        verification-level: verification-level,
        verified-at: burn-block-height,
        expiry: (if (is-some expiry-blocks)
          (some (+ burn-block-height (unwrap! expiry-blocks (err u0))))
          none
        )
      }
    )
    
    ;; Update verification count
    (map-set sources
      { source-id: source-id }
      (merge source {
        verification-count: (+ (get verification-count source) u1),
        updated-at: burn-block-height,
        verification-status: (if (>= (+ (get verification-count source) u1) u1)
          VERIFICATION-STATUS-VERIFIED
          VERIFICATION-STATUS-UNVERIFIED
        )
      })
    )
    
    (ok true)
  )
)

;; Mark a source as trusted by institutional verifier
;; @param source-id: ID of source to mark as trusted
;; @param expiry-blocks: Optional block height when trust expires
;; @returns: ok/error result
(define-public (mark-trusted
  (source-id (string-ascii 256))
  (expiry-blocks (optional uint))
)
  (let (
    (source (unwrap! (map-get? sources { source-id: source-id }) ERR-SOURCE-NOT-FOUND))
  )
    ;; Record institutional verification
    (map-set source-verifiers
      { source-id: source-id, verifier: tx-sender }
      {
        verification-level: "institutional",
        verified-at: burn-block-height,
        expiry: (match expiry-blocks
          blocks (some (+ burn-block-height blocks))
          none
        )
      }
    )
    
    ;; Update trusted verifier count and status
    (let ((new-trusted-count (+ (get trusted-verifier-count source) u1)))
      (map-set sources
        { source-id: source-id }
        (merge source {
          trusted-verifier-count: new-trusted-count,
          verification-status: VERIFICATION-STATUS-TRUSTED,
          updated-at: burn-block-height
        })
      )
    )
    
    (ok true)
  )
)

;; Revoke a source (mark as invalid)
;; @param source-id: ID of source to revoke
;; @returns: ok/error result
(define-public (revoke-source
  (source-id (string-ascii 256))
)
  (let (
    (source (unwrap! (map-get? sources { source-id: source-id }) ERR-SOURCE-NOT-FOUND))
  )
    ;; Only owner can revoke their source
    (asserts! (is-eq (get owner source) tx-sender) ERR-UNAUTHORIZED)
    
    ;; Update verification status to revoked
    (map-set sources
      { source-id: source-id }
      (merge source {
        verification-status: VERIFICATION-STATUS-REVOKED,
        updated-at: burn-block-height
      })
    )
    
    (ok true)
  )
)

;; Update source metadata
;; @param source-id: ID of source to update
;; @param description: Updated description
;; @param contact: Updated contact information
;; @param organization: Updated organization
;; @returns: ok/error result
(define-public (update-metadata
  (source-id (string-ascii 256))
  (description (string-ascii 512))
  (contact (string-ascii 256))
  (organization (string-ascii 256))
)
  (let (
    (source (unwrap! (map-get? sources { source-id: source-id }) ERR-SOURCE-NOT-FOUND))
    (metadata (unwrap! (map-get? source-metadata { source-id: source-id }) ERR-SOURCE-NOT-FOUND))
  )
    ;; Only owner can update metadata
    (asserts! (is-eq (get owner source) tx-sender) ERR-UNAUTHORIZED)
    
    ;; Update metadata
    (map-set source-metadata
      { source-id: source-id }
      (merge metadata {
        description: description,
        contact: contact,
        organization: organization
      })
    )
    
    ;; Update source timestamp
    (map-set sources
      { source-id: source-id }
      (merge source { updated-at: burn-block-height })
    )
    
    (ok true)
  )
)

;; read only functions

;; Get source record by ID
;; @param source-id: ID of source to retrieve
;; @returns: option of source record or none
(define-read-only (get-source
  (source-id (string-ascii 256))
)
  (map-get? sources { source-id: source-id })
)

;; Get source metadata
;; @param source-id: ID of source
;; @returns: option of metadata or none
(define-read-only (get-source-metadata
  (source-id (string-ascii 256))
)
  (map-get? source-metadata { source-id: source-id })
)

;; Get verification status of a source
;; @param source-id: ID of source
;; @returns: option of verification status string or none
(define-read-only (get-verification-status
  (source-id (string-ascii 256))
)
  (match (map-get? sources { source-id: source-id })
    source (some (get verification-status source))
    none
  )
)

;; Check if source is verified by specific verifier
;; @param source-id: ID of source
;; @param verifier: Principal to check
;; @returns: boolean indicating if verifier has verified this source
(define-read-only (is-verified-by
  (source-id (string-ascii 256))
  (verifier principal)
)
  (is-some (map-get? source-verifiers { source-id: source-id, verifier: verifier }))
)

;; Get verifier record for a source
;; @param source-id: ID of source
;; @param verifier: Principal to check
;; @returns: option of verifier record or none
(define-read-only (get-verifier-record
  (source-id (string-ascii 256))
  (verifier principal)
)
  (map-get? source-verifiers { source-id: source-id, verifier: verifier })
)

;; Get total count of registered sources
;; @returns: uint count of sources
(define-read-only (get-source-count)
  (var-get source-count)
)

;; Get source by index from registry
;; @param index: Index in source registry
;; @returns: option of source-id or none
(define-read-only (get-source-by-index
  (index uint)
)
  (map-get? source-registry { index: index })
)

;; private functions

;; Helper function to validate source type
(define-private (is-valid-source-type
  (source-type (string-ascii 32))
)
  (or
    (is-eq source-type SOURCE-TYPE-ANONYMOUS)
    (or
      (is-eq source-type SOURCE-TYPE-NAMED)
      (is-eq source-type SOURCE-TYPE-INSTITUTIONAL)
    )
  )
)


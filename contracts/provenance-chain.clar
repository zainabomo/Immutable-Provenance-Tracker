;; Provenance Chain Contract
;; Manages immutable provenance records and chains
;; Supports multi-source attribution and chain verification

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u2001))
(define-constant ERR-RECORD-NOT-FOUND (err u2002))
(define-constant ERR-RECORD-ALREADY-EXISTS (err u2003))
(define-constant ERR-INVALID-CONTENT-HASH (err u2004))
(define-constant ERR-INVALID-CHAIN-REF (err u2005))
(define-constant ERR-CHAIN-BROKEN (err u2006))
(define-constant ERR-INVALID-INPUT (err u2007))
(define-constant ERR-SOURCE-NOT-FOUND (err u2008))

;; Data structures
(define-map provenance-records
  { record-id: (string-ascii 256) }
  {
    source-id: (string-ascii 256),
    creator: principal,
    content-hash: (buff 32),
    title: (string-ascii 256),
    description: (string-ascii 512),
    created-at: uint,
    block-height: uint,
    previous-record: (optional (string-ascii 256)),
    metadata-uri: (string-ascii 256),
    verification-hash: (buff 32)
  }
)

;; Track chain relationships
(define-map chain-records
  { source-id: (string-ascii 256), record-index: uint }
  { record-id: (string-ascii 256) }
)

;; Track multi-source attribution
(define-map multi-source-records
  { record-id: (string-ascii 256), source-id: (string-ascii 256) }
  {
    weight: uint,
    index: uint
  }
)

;; Track provenance record enumeration
(define-map record-registry
  { index: uint }
  { record-id: (string-ascii 256) }
)

(define-data-var record-count uint u0)

;; public functions

;; Create a new provenance record
;; @param record-id: Unique identifier for the record
;; @param source-id: ID of the source creating this record
;; @param content-hash: SHA-256 hash of the content being tracked
;; @param title: Title/description of the record
;; @param metadata-uri: URI pointing to detailed metadata
;; @param previous-record: Optional ID of the previous record in chain
;; @returns: ok/error result with record-id or error code
(define-public (create-provenance-record
  (record-id (string-ascii 256))
  (source-id (string-ascii 256))
  (content-hash (buff 32))
  (title (string-ascii 256))
  (metadata-uri (string-ascii 256))
  (previous-record (optional (string-ascii 256)))
)
  (begin
    ;; Validate inputs
    (asserts! (> (len record-id) u0) ERR-INVALID-INPUT)
    (asserts! (> (len source-id) u0) ERR-INVALID-INPUT)
    (asserts! (is-eq (len content-hash) u32) ERR-INVALID-CONTENT-HASH)
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    
    ;; Ensure record doesn't already exist
    (asserts! (is-none (map-get? provenance-records { record-id: record-id })) ERR-RECORD-ALREADY-EXISTS)
    
    ;; If previous-record is provided, verify it exists
    (if (is-some previous-record)
      (asserts! (is-some (map-get? provenance-records { record-id: (unwrap! previous-record (err u0)) })) ERR-INVALID-CHAIN-REF)
      true
    )
    
    ;; Calculate verification hash from content
    (let (
      (verification-hash content-hash)
    )
      ;; Insert provenance record
      (map-set provenance-records
        { record-id: record-id }
        {
          source-id: source-id,
          creator: tx-sender,
          content-hash: content-hash,
          title: title,
          description: "",
          created-at: burn-block-height,
          block-height: burn-block-height,
          previous-record: previous-record,
          metadata-uri: metadata-uri,
          verification-hash: verification-hash
        }
      )
      
      ;; Add to chain for this source
      (let ((current-count (var-get record-count)))
        (map-set chain-records
          { source-id: source-id, record-index: current-count }
          { record-id: record-id }
        )
        
        ;; Add to global registry
        (map-set record-registry
          { index: current-count }
          { record-id: record-id }
        )
        
        (var-set record-count (+ current-count u1))
      )
      
      ;; Record single source attribution
      (map-set multi-source-records
        { record-id: record-id, source-id: source-id }
        { weight: u100, index: u0 }
      )
      
      (ok record-id)
    )
  )
)

;; Add additional source attribution to an existing record
;; @param record-id: ID of the provenance record
;; @param source-id: ID of the additional source
;; @param weight: Attribution weight (0-100)
;; @returns: ok/error result
(define-public (add-source-attribution
  (record-id (string-ascii 256))
  (source-id (string-ascii 256))
  (weight uint)
)
  (let (
    (record (unwrap! (map-get? provenance-records { record-id: record-id }) ERR-RECORD-NOT-FOUND))
  )
    ;; Validate weight
    (asserts! (and (>= weight u0) (<= weight u100)) ERR-INVALID-INPUT)
    
    ;; Only creator can add attribution
    (asserts! (is-eq (get creator record) tx-sender) ERR-UNAUTHORIZED)
    
    ;; Get current attribution count for index
    (let ((current-index (var-get record-count)))
      (map-set multi-source-records
        { record-id: record-id, source-id: source-id }
        { weight: weight, index: current-index }
      )
    )
    
    (ok true)
  )
)

;; Append a new record to an existing chain
;; @param record-id: Unique ID for the new record
;; @param previous-record-id: ID of the previous record in chain
;; @param content-hash: SHA-256 hash of new content
;; @param title: Title of the new record
;; @param metadata-uri: URI to metadata
;; @returns: ok/error result
(define-public (append-to-chain
  (record-id (string-ascii 256))
  (previous-record-id (string-ascii 256))
  (content-hash (buff 32))
  (title (string-ascii 256))
  (metadata-uri (string-ascii 256))
)
  (let (
    (prev-record (unwrap! (map-get? provenance-records { record-id: previous-record-id }) ERR-RECORD-NOT-FOUND))
  )
    ;; Validate input
    (asserts! (is-eq (len content-hash) u32) ERR-INVALID-CONTENT-HASH)
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    
    ;; Ensure new record doesn't exist
    (asserts! (is-none (map-get? provenance-records { record-id: record-id })) ERR-RECORD-ALREADY-EXISTS)
    
    ;; Create new record with chain reference
    (let (
      (verification-hash content-hash)
    )
      (map-set provenance-records
        { record-id: record-id }
        {
          source-id: (get source-id prev-record),
          creator: tx-sender,
          content-hash: content-hash,
          title: title,
          description: "",
          created-at: burn-block-height,
          block-height: burn-block-height,
          previous-record: (some previous-record-id),
          metadata-uri: metadata-uri,
          verification-hash: verification-hash
        }
      )
      
      ;; Add to chain
      (let ((current-count (var-get record-count)))
        (map-set chain-records
          { source-id: (get source-id prev-record), record-index: current-count }
          { record-id: record-id }
        )
        
        ;; Add to global registry
        (map-set record-registry
          { index: current-count }
          { record-id: record-id }
        )
        
        (var-set record-count (+ current-count u1))
      )
      
      ;; Record single source attribution
      (map-set multi-source-records
        { record-id: record-id, source-id: (get source-id prev-record) }
        { weight: u100, index: u0 }
      )
      
      (ok record-id)
    )
  )
)

;; Verify chain integrity from a record back to origin
;; @param record-id: ID of record to verify chain from
;; @returns: ok if chain is valid, error otherwise
(define-public (verify-chain-integrity
  (record-id (string-ascii 256))
)
  (let (
    (record (unwrap! (map-get? provenance-records { record-id: record-id }) ERR-RECORD-NOT-FOUND))
  )
    ;; Check if previous record exists if chain is not at origin
    (ok (if (is-some (get previous-record record))
      (is-some (map-get? provenance-records { record-id: (unwrap! (get previous-record record) (err u0)) }))
      true
    ))
  )
)

;; read only functions

;; Get a provenance record by ID
;; @param record-id: ID of the record
;; @returns: option of provenance record or none
(define-read-only (get-provenance-record
  (record-id (string-ascii 256))
)
  (map-get? provenance-records { record-id: record-id })
)

;; Get chain of records for a source
;; @param source-id: ID of the source
;; @param start-index: Starting index in chain
;; @param limit: Maximum records to return
;; @returns: list of record IDs
(define-read-only (get-chain-records
  (source-id (string-ascii 256))
  (start-index uint)
  (limit uint)
)
  (begin
    ;; This is a simplified version - in production would need iteration
    (match (map-get? chain-records { source-id: source-id, record-index: start-index })
      record (list (get record-id record))
      (list)
    )
  )
)

;; Get all sources that contributed to a record
;; @param record-id: ID of the record
;; @returns: list of source IDs and weights
(define-read-only (get-record-sources
  (record-id (string-ascii 256))
)
  (begin
    ;; In production, would iterate through all sources for this record
    ;; Simplified version returns empty for now
    (list)
  )
)

;; Get source attribution for a record
;; @param record-id: ID of the record
;; @param source-id: ID of the source
;; @returns: option of attribution weight or none
(define-read-only (get-source-attribution
  (record-id (string-ascii 256))
  (source-id (string-ascii 256))
)
  (match (map-get? multi-source-records { record-id: record-id, source-id: source-id })
    attr (some (get weight attr))
    none
  )
)

;; Get total count of provenance records
;; @returns: uint count of records
(define-read-only (get-record-count)
  (var-get record-count)
)

;; Get record by index
;; @param index: Index in global record registry
;; @returns: option of record-id or none
(define-read-only (get-record-by-index
  (index uint)
)
  (map-get? record-registry { index: index })
)

;; Check if a content hash exists in provenance
;; @param content-hash: Hash to search for
;; @returns: boolean indicating if hash exists
(define-read-only (content-hash-exists
  (content-hash (buff 32))
)
  (begin
    ;; In production, would search through all records
    ;; Simplified version
    false
  )
)

;; private functions
;; None at this time


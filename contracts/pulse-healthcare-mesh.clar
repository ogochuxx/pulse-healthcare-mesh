;; pulse-healthcare-mesh
;; Designed for secure healthcare information storage and access control mechanisms

;; Protocol administrator designation
(define-constant registry-overseer tx-sender)

;; System operation response indicators
(define-constant ERR_OVERSIZED_PAYLOAD (err u304))
(define-constant ERR_INVALID_AUTH_TOKEN (err u305))
(define-constant ERR_UNKNOWN_MEDICAL_ENTITY (err u306))
(define-constant ERR_CORRUPTED_REFERENCE (err u303))
(define-constant ERR_FORBIDDEN_CLASSIFICATION (err u307))
(define-constant ERR_PERMISSION_DENIED (err u308))
(define-constant ERR_PRIVILEGED_OPERATION (err u300))
(define-constant ERR_RECORD_NOT_FOUND (err u301))
(define-constant ERR_DUPLICATE_ENTRY (err u302))

;; Sequential record enumeration tracker
(define-data-var global-record-index uint u0)

;; Core patient record repository structure
(define-map medical-record-vault
  { record-hash-key: uint }
  {
    patient-crypto-id: (string-ascii 64),
    healthcare-entity: principal,
    payload-byte-size: uint,
    blockchain-height: uint,
    medical-notation: (string-ascii 128),
    taxonomy-labels: (list 10 (string-ascii 32))
  }
)

;; Access control permissions matrix
(define-map access-permission-table
  { record-hash-key: uint, accessor-principal: principal }
  { granted-access: bool }
)

;; Individual taxonomy validation processor
(define-private (verify-single-taxonomy (single-label (string-ascii 32)))
  (and 
    (> (len single-label) u0)
    (< (len single-label) u33)
  )
)

;; Complete taxonomy collection verification engine
(define-private (verify-taxonomy-array (label-array (list 10 (string-ascii 32))))
  (and
    (> (len label-array) u0)
    (<= (len label-array) u10)
    (is-eq (len (filter verify-single-taxonomy label-array)) (len label-array))
  )
)

;; Record existence verification utility
(define-private (check-record-exists (record-hash-key uint))
  (is-some (map-get? medical-record-vault { record-hash-key: record-hash-key }))
)

;; Healthcare provider ownership validation mechanism
(define-private (confirm-provider-ownership (record-hash-key uint) (provider-principal principal))
  (match (map-get? medical-record-vault { record-hash-key: record-hash-key })
    record-data (is-eq (get healthcare-entity record-data) provider-principal)
    false
  )
)

;; Data size query function
(define-private (fetch-record-size (record-hash-key uint))
  (default-to u0
    (get payload-byte-size
      (map-get? medical-record-vault { record-hash-key: record-hash-key })
    )
  )
)

;; Primary record registration interface
(define-public (create-medical-record 
  (patient-crypto-id (string-ascii 64))
  (payload-byte-size uint)
  (medical-notation (string-ascii 128))
  (taxonomy-labels (list 10 (string-ascii 32)))
)
  (let
    (
      (record-hash-key (+ (var-get global-record-index) u1))
    )
    (asserts! (> (len patient-crypto-id) u0) ERR_CORRUPTED_REFERENCE)
    (asserts! (< (len patient-crypto-id) u65) ERR_CORRUPTED_REFERENCE)
    (asserts! (> payload-byte-size u0) ERR_OVERSIZED_PAYLOAD)
    (asserts! (< payload-byte-size u1000000000) ERR_OVERSIZED_PAYLOAD)
    (asserts! (> (len medical-notation) u0) ERR_CORRUPTED_REFERENCE)
    (asserts! (< (len medical-notation) u129) ERR_CORRUPTED_REFERENCE)
    (asserts! (verify-taxonomy-array taxonomy-labels) ERR_FORBIDDEN_CLASSIFICATION)

    (map-insert medical-record-vault
      { record-hash-key: record-hash-key }
      {
        patient-crypto-id: patient-crypto-id,
        healthcare-entity: tx-sender,
        payload-byte-size: payload-byte-size,
        blockchain-height: block-height,
        medical-notation: medical-notation,
        taxonomy-labels: taxonomy-labels
      }
    )

    (map-insert access-permission-table
      { record-hash-key: record-hash-key, accessor-principal: tx-sender }
      { granted-access: true }
    )

    (var-set global-record-index record-hash-key)
    (ok record-hash-key)
  )
)

;; Healthcare entity reassignment protocol
(define-public (transfer-record-ownership (record-hash-key uint) (target-healthcare-entity principal))
  (let
    (
      (existing-record-data (unwrap! (map-get? medical-record-vault { record-hash-key: record-hash-key }) ERR_RECORD_NOT_FOUND))
    )
    (asserts! (check-record-exists record-hash-key) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get healthcare-entity existing-record-data) tx-sender) ERR_INVALID_AUTH_TOKEN)

    (map-set medical-record-vault
      { record-hash-key: record-hash-key }
      (merge existing-record-data { healthcare-entity: target-healthcare-entity })
    )
    (ok true)
  )
)

;; Taxonomy classification retrieval system
(define-public (get-record-taxonomy (record-hash-key uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-record-vault { record-hash-key: record-hash-key }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get taxonomy-labels record-metadata))
  )
)

;; Healthcare entity information lookup
(define-public (fetch-healthcare-provider (record-hash-key uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-record-vault { record-hash-key: record-hash-key }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get healthcare-entity record-metadata))
  )
)

;; Blockchain timestamp retrieval function
(define-public (get-creation-timestamp (record-hash-key uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-record-vault { record-hash-key: record-hash-key }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get blockchain-height record-metadata))
  )
)

;; Global registry statistics query
(define-public (fetch-total-records)
  (ok (var-get global-record-index))
)

;; Record payload size information retrieval
(define-public (get-payload-dimensions (record-hash-key uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-record-vault { record-hash-key: record-hash-key }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get payload-byte-size record-metadata))
  )
)

;; Medical notation extraction interface
(define-public (extract-clinical-notes (record-hash-key uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-record-vault { record-hash-key: record-hash-key }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get medical-notation record-metadata))
  )
)

;; Access permission verification protocol
(define-public (check-access-rights (record-hash-key uint) (requesting-principal principal))
  (let
    (
      (permission-data (unwrap! (map-get? access-permission-table { record-hash-key: record-hash-key, accessor-principal: requesting-principal }) ERR_PERMISSION_DENIED))
    )
    (ok (get granted-access permission-data))
  )
)

;; Comprehensive record metadata modification system
(define-public (modify-record-attributes 
  (record-hash-key uint)
  (updated-patient-id (string-ascii 64))
  (updated-payload-size uint)
  (updated-medical-notes (string-ascii 128))
  (updated-taxonomy-set (list 10 (string-ascii 32)))
)
  (let
    (
      (current-record-state (unwrap! (map-get? medical-record-vault { record-hash-key: record-hash-key }) ERR_RECORD_NOT_FOUND))
    )
    (asserts! (check-record-exists record-hash-key) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get healthcare-entity current-record-state) tx-sender) ERR_INVALID_AUTH_TOKEN)
    (asserts! (> (len updated-patient-id) u0) ERR_CORRUPTED_REFERENCE)
    (asserts! (< (len updated-patient-id) u65) ERR_CORRUPTED_REFERENCE)
    (asserts! (> updated-payload-size u0) ERR_OVERSIZED_PAYLOAD)
    (asserts! (< updated-payload-size u1000000000) ERR_OVERSIZED_PAYLOAD)
    (asserts! (> (len updated-medical-notes) u0) ERR_CORRUPTED_REFERENCE)
    (asserts! (< (len updated-medical-notes) u129) ERR_CORRUPTED_REFERENCE)
    (asserts! (verify-taxonomy-array updated-taxonomy-set) ERR_FORBIDDEN_CLASSIFICATION)

    (map-set medical-record-vault
      { record-hash-key: record-hash-key }
      (merge current-record-state { 
        patient-crypto-id: updated-patient-id, 
        payload-byte-size: updated-payload-size, 
        medical-notation: updated-medical-notes, 
        taxonomy-labels: updated-taxonomy-set 
      })
    )
    (ok true)
  )
)


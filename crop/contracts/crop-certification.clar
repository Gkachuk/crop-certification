;; Agricultural Crop Health Certification Platform
;; Blockchain system for crop health tracking from cultivation to consumer

;; Renamed from food safety to agriculture with crop variables
(define-constant AGRICULTURE_AUTHORITY tx-sender)
(define-constant ERR_ACCESS_PROHIBITED (err u400))
(define-constant ERR_CROP_BATCH_MISSING (err u401))
(define-constant ERR_AGRONOMIST_INVALID (err u402))
(define-constant ERR_DATA_INVALID (err u403))
(define-constant ERR_HEALTH_FAILED (err u404))
(define-constant ERR_CERTIFICATION_VOID (err u405))
(define-constant ERR_ORGANIC_STATUS_INVALID (err u406))

(define-data-var next-crop-batch-id uint u1)
(define-data-var certification-tracking-active bool true)
(define-data-var minimum-health-score uint u84)
(define-data-var agronomist-credential-validity-blocks uint u4380)

(define-map crop-batches
  { crop-batch-id: uint }
  {
    crop-identifier: (buff 32),
    crop-variety: (string-ascii 90),
    farm-location: principal,
    growth-stage: (string-ascii 80),
    planting-date: uint,
    latest-assessment: uint,
    assessment-count: uint,
    health-score: uint
  }
)

(define-map health-assessments
  { crop-batch-id: uint, assessment-id: uint }
  {
    assessment-phase: (string-ascii 80),
    assessing-agronomist: principal,
    field-location: (string-ascii 140),
    assessment-date: uint,
    health-metric: uint,
    is-healthy: bool,
    crop-status-hash: (buff 32)
  }
)

(define-map certified-agronomists
  { agronomist: principal }
  {
    agronomist-affiliation: (string-ascii 140),
    specialization-crop: (string-ascii 80),
    credential-level: uint,
    is-certified: bool,
    assessments-completed: uint,
    certification-renewal-date: uint
  }
)

(define-map harvest-documentation
  { crop-batch-id: uint }
  {
    cultivation-origin: (string-ascii 140),
    planting-record-date: uint,
    harvest-destination: (string-ascii 140),
    harvest-date: uint,
    organic-certified: bool
  }
)

(define-private (validate-text-140 (input (string-ascii 140)))
  (and (> (len input) u0) (<= (len input) u140))
)

(define-private (validate-text-90 (input (string-ascii 90)))
  (and (> (len input) u0) (<= (len input) u90))
)

(define-private (validate-text-80 (input (string-ascii 80)))
  (and (> (len input) u0) (<= (len input) u80))
)

(define-private (validate-health-metric (metric uint))
  (and (>= metric u0) (<= metric u100))
)

(define-private (validate-agronomist-address (agronomist principal))
  (not (is-eq agronomist 'SP000000000000000000002Q6VF78))
)

(define-private (validate-crop-batch-registered (crop-batch-id uint))
  (is-some (map-get? crop-batches { crop-batch-id: crop-batch-id }))
)

(define-private (validate-certification-enabled)
  (var-get certification-tracking-active)
)

(define-private (validate-credential-level (level uint))
  (and (>= level u1) (<= level u5))
)

(define-private (validate-crop-identifier (id (buff 32)))
  (> (len id) u0)
)

(define-private (validate-harvest-date (date uint))
  (> date stacks-block-height)
)

(define-private (validate-crop-batch-id (crop-batch-id uint))
  (and (> crop-batch-id u0) (< crop-batch-id (var-get next-crop-batch-id)))
)

(define-public (certify-agronomist 
  (agronomist principal) 
  (agronomist-affiliation (string-ascii 140)) 
  (specialization-crop (string-ascii 80))
  (credential-level uint))
  (begin
    (asserts! (is-eq tx-sender AGRICULTURE_AUTHORITY) ERR_ACCESS_PROHIBITED)
    (asserts! (validate-certification-enabled) ERR_ACCESS_PROHIBITED)
    (asserts! (validate-agronomist-address agronomist) ERR_DATA_INVALID)
    (asserts! (validate-text-140 agronomist-affiliation) ERR_DATA_INVALID)
    (asserts! (validate-text-80 specialization-crop) ERR_DATA_INVALID)
    (asserts! (validate-credential-level credential-level) ERR_DATA_INVALID)
    
    (ok (map-set certified-agronomists
      { agronomist: agronomist }
      { 
        agronomist-affiliation: agronomist-affiliation, 
        specialization-crop: specialization-crop,
        credential-level: credential-level,
        is-certified: true,
        assessments-completed: u0,
        certification-renewal-date: stacks-block-height
      }
    ))
  )
)

(define-public (disable-certification-system)
  (begin
    (asserts! (is-eq tx-sender AGRICULTURE_AUTHORITY) ERR_ACCESS_PROHIBITED)
    (var-set certification-tracking-active false)
    (ok true)
  )
)

(define-public (enable-certification-system)
  (begin
    (asserts! (is-eq tx-sender AGRICULTURE_AUTHORITY) ERR_ACCESS_PROHIBITED)
    (var-set certification-tracking-active true)
    (ok true)
  )
)

(define-public (document-harvest-record 
  (crop-batch-id uint)
  (cultivation-origin (string-ascii 140))
  (harvest-destination (string-ascii 140))
  (harvest-date uint))
  (begin
    (asserts! (validate-certification-enabled) ERR_ACCESS_PROHIBITED)
    (asserts! (validate-crop-batch-registered crop-batch-id) ERR_CROP_BATCH_MISSING)
    (asserts! (is-certified-agronomist tx-sender) ERR_AGRONOMIST_INVALID)
    (asserts! (validate-text-140 cultivation-origin) ERR_DATA_INVALID)
    (asserts! (validate-text-140 harvest-destination) ERR_DATA_INVALID)
    (asserts! (validate-harvest-date harvest-date) ERR_DATA_INVALID)
    
    (ok (map-set harvest-documentation
      { crop-batch-id: crop-batch-id }
      {
        cultivation-origin: cultivation-origin,
        planting-record-date: stacks-block-height,
        harvest-destination: harvest-destination,
        harvest-date: harvest-date,
        organic-certified: false
      }
    ))
  )
)

(define-public (register-crop-batch 
  (crop-identifier (buff 32))
  (crop-variety (string-ascii 90))
  (health-score uint))
  (let ((crop-batch-id (var-get next-crop-batch-id)))
    (asserts! (validate-certification-enabled) ERR_ACCESS_PROHIBITED)
    (asserts! (is-certified-agronomist tx-sender) ERR_ACCESS_PROHIBITED)
    (asserts! (validate-crop-identifier crop-identifier) ERR_DATA_INVALID)
    (asserts! (validate-text-90 crop-variety) ERR_DATA_INVALID)
    (asserts! (validate-health-metric health-score) ERR_DATA_INVALID)
    (asserts! (>= health-score (var-get minimum-health-score)) ERR_HEALTH_FAILED)
    
    (map-set crop-batches
      { crop-batch-id: crop-batch-id }
      {
        crop-identifier: crop-identifier,
        crop-variety: crop-variety,
        farm-location: tx-sender,
        growth-stage: "seeding",
        planting-date: stacks-block-height,
        latest-assessment: stacks-block-height,
        assessment-count: u0,
        health-score: health-score
      }
    )
    
    (map-set health-assessments
      { crop-batch-id: crop-batch-id, assessment-id: u0 }
      {
        assessment-phase: "initial-health-check",
        assessing-agronomist: tx-sender,
        field-location: "Cultivation Site",
        assessment-date: stacks-block-height,
        health-metric: health-score,
        is-healthy: true,
        crop-status-hash: crop-identifier
      }
    )
    
    (var-set next-crop-batch-id (+ crop-batch-id u1))
    (ok crop-batch-id)
  )
)

(define-public (add-health-assessment 
  (crop-batch-id uint) 
  (assessment-phase (string-ascii 80)) 
  (field-location (string-ascii 140)) 
  (health-metric uint)
  (crop-status-hash (buff 32)))
  (let ((assessment-id (+ (get-assessment-total crop-batch-id) u1))
        (crop-data (unwrap! (map-get? crop-batches { crop-batch-id: crop-batch-id }) ERR_CROP_BATCH_MISSING)))
    (asserts! (validate-certification-enabled) ERR_ACCESS_PROHIBITED)
    (asserts! (is-certified-agronomist tx-sender) ERR_AGRONOMIST_INVALID)
    (asserts! (validate-crop-batch-id crop-batch-id) ERR_DATA_INVALID)
    (asserts! (validate-text-80 assessment-phase) ERR_DATA_INVALID)
    (asserts! (validate-text-140 field-location) ERR_DATA_INVALID)
    (asserts! (validate-health-metric health-metric) ERR_DATA_INVALID)
    (asserts! (>= health-metric (var-get minimum-health-score)) ERR_HEALTH_FAILED)
    (asserts! (validate-crop-identifier crop-status-hash) ERR_DATA_INVALID)
    
    (map-set health-assessments
      { crop-batch-id: crop-batch-id, assessment-id: assessment-id }
      {
        assessment-phase: assessment-phase,
        assessing-agronomist: tx-sender,
        field-location: field-location,
        assessment-date: stacks-block-height,
        health-metric: health-metric,
        is-healthy: (>= health-metric (var-get minimum-health-score)),
        crop-status-hash: crop-status-hash
      }
    )
    
    (map-set crop-batches
      { crop-batch-id: crop-batch-id }
      (merge crop-data
             { 
               growth-stage: assessment-phase,
               latest-assessment: stacks-block-height,
               assessment-count: (+ (get assessment-count crop-data) u1),
               health-score: health-metric
             })
    )
    
    (map-set certified-agronomists
      { agronomist: tx-sender }
      (merge (unwrap-panic (map-get? certified-agronomists { agronomist: tx-sender }))
             { assessments-completed: (+ (get assessments-completed (unwrap-panic (map-get? certified-agronomists { agronomist: tx-sender }))) u1) })
    )
    
    (ok assessment-id)
  )
)

(define-public (flag-crop-for-review (crop-batch-id uint) (review-reason (string-ascii 140)))
  (let ((crop-data (unwrap! (map-get? crop-batches { crop-batch-id: crop-batch-id }) ERR_CROP_BATCH_MISSING)))
    (asserts! (validate-certification-enabled) ERR_ACCESS_PROHIBITED)
    (asserts! (or (is-eq tx-sender AGRICULTURE_AUTHORITY) 
                  (is-eq tx-sender (get farm-location crop-data))) ERR_ACCESS_PROHIBITED)
    (asserts! (validate-crop-batch-id crop-batch-id) ERR_DATA_INVALID)
    (asserts! (validate-text-140 review-reason) ERR_DATA_INVALID)
    
    (map-set harvest-documentation
      { crop-batch-id: crop-batch-id }
      (merge (default-to 
               { cultivation-origin: "Unknown", planting-record-date: u0, harvest-destination: "Unknown", harvest-date: u0, organic-certified: false }
               (map-get? harvest-documentation { crop-batch-id: crop-batch-id }))
             { organic-certified: false })
    )
    
    (map-set crop-batches
      { crop-batch-id: crop-batch-id }
      (merge crop-data { growth-stage: "under-review" })
    )
    
    (ok true)
  )
)

(define-read-only (get-crop-batch (crop-batch-id uint))
  (map-get? crop-batches { crop-batch-id: crop-batch-id })
)

(define-read-only (get-health-assessment (crop-batch-id uint) (assessment-id uint))
  (map-get? health-assessments { crop-batch-id: crop-batch-id, assessment-id: assessment-id })
)

(define-read-only (get-harvest-record (crop-batch-id uint))
  (map-get? harvest-documentation { crop-batch-id: crop-batch-id })
)

(define-read-only (is-certified-agronomist (agronomist principal))
  (match (map-get? certified-agronomists { agronomist: agronomist })
    agro-data (and (get is-certified agro-data) 
                       (< (- stacks-block-height (get certification-renewal-date agro-data)) (var-get agronomist-credential-validity-blocks)))
    false
  )
)

(define-read-only (get-agronomist-profile (agronomist principal))
  (map-get? certified-agronomists { agronomist: agronomist })
)

(define-read-only (get-assessment-total (crop-batch-id uint))
  (match (map-get? crop-batches { crop-batch-id: crop-batch-id })
    crop-data (get assessment-count crop-data)
    u0
  )
)

(define-read-only (get-certification-status)
  {
    is-active: (var-get certification-tracking-active),
    next-crop-batch-id: (var-get next-crop-batch-id),
    minimum-health-score: (var-get minimum-health-score),
    agronomist-credential-validity: (var-get agronomist-credential-validity-blocks)
  }
)

(define-read-only (verify-crop-health (crop-batch-id uint))
  (let ((crop-data (map-get? crop-batches { crop-batch-id: crop-batch-id }))
        (harvest-data (map-get? harvest-documentation { crop-batch-id: crop-batch-id })))
    (match crop-data
      crop (and (>= (get health-score crop) (var-get minimum-health-score))
                (> (get assessment-count crop) u0)
                (< (- stacks-block-height (get latest-assessment crop)) (var-get agronomist-credential-validity-blocks))
                (match harvest-data
                  harvest (get organic-certified harvest)
                  true))
      false
    )
  )
)

(define-read-only (check-crop-health-status (crop-batch-id uint))
  (let ((crop-data (map-get? crop-batches { crop-batch-id: crop-batch-id })))
    (match crop-data
      crop (< (get health-score crop) (var-get minimum-health-score))
      true
    )
  )
)

(define-read-only (get-organic-certification-status (crop-batch-id uint))
  (match (map-get? harvest-documentation { crop-batch-id: crop-batch-id })
    harvest-data (get organic-certified harvest-data)
    false
  )
)

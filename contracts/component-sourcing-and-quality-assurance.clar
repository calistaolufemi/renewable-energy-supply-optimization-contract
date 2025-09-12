;; Component Sourcing and Quality Assurance Smart Contract
;; This contract manages renewable energy component sourcing, verification, and quality control

;; Error constants
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-supplier (err u103))
(define-constant err-invalid-rating (err u104))
(define-constant err-component-not-approved (err u105))
(define-constant err-insufficient-permissions (err u106))
(define-constant err-invalid-status (err u107))
(define-constant err-quality-check-failed (err u108))
(define-constant err-invalid-parameters (err u109))

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Component status constants
(define-constant status-pending u0)
(define-constant status-approved u1)
(define-constant status-rejected u2)
(define-constant status-installed u3)
(define-constant status-maintenance u4)
(define-constant status-retired u5)

;; Quality grade constants
(define-constant grade-a u5)  ;; Excellent
(define-constant grade-b u4)  ;; Good
(define-constant grade-c u3)  ;; Average
(define-constant grade-d u2)  ;; Below Average
(define-constant grade-f u1)  ;; Failed

;; Data structures
(define-map components
  { component-id: uint }
  {
    name: (string-ascii 100),
    component-type: (string-ascii 50),
    supplier: principal,
    manufacturer: (string-ascii 100),
    model-number: (string-ascii 50),
    specifications: (string-ascii 500),
    price: uint,
    warranty-period: uint,
    status: uint,
    quality-grade: uint,
    certification-level: uint,
    installation-date: (optional uint),
    last-maintenance: (optional uint),
    created-at: uint,
    updated-at: uint
  }
)

(define-map suppliers
  { supplier-id: principal }
  {
    name: (string-ascii 100),
    contact-info: (string-ascii 200),
    verification-status: bool,
    rating: uint,
    total-components-supplied: uint,
    successful-deliveries: uint,
    quality-score: uint,
    registered-at: uint,
    last-updated: uint
  }
)

(define-map quality-assessments
  { assessment-id: uint }
  {
    component-id: uint,
    assessor: principal,
    test-parameters: (string-ascii 300),
    test-results: (string-ascii 500),
    grade-assigned: uint,
    compliance-status: bool,
    recommendations: (string-ascii 300),
    assessment-date: uint
  }
)

(define-map compliance-standards
  { standard-id: uint }
  {
    standard-name: (string-ascii 100),
    description: (string-ascii 300),
    requirements: (string-ascii 500),
    validity-period: uint,
    created-by: principal,
    active: bool
  }
)

;; Data variables for counters
(define-data-var next-component-id uint u1)
(define-data-var next-assessment-id uint u1)
(define-data-var next-standard-id uint u1)
(define-data-var total-suppliers uint u0)
(define-data-var total-approved-components uint u0)

;; Authorization functions
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

(define-private (is-authorized-assessor (assessor principal))
  ;; For this implementation, we'll allow contract owner and registered suppliers
  (or (is-contract-owner)
      (is-some (map-get? suppliers { supplier-id: assessor }))
  )
)

;; Utility functions
(define-private (is-valid-status (status uint))
  (and (>= status status-pending) (<= status status-retired))
)

(define-private (is-valid-grade (grade uint))
  (and (>= grade grade-f) (<= grade grade-a))
)

(define-private (min-uint (a uint) (b uint))
  (if (<= a b) a b)
)

(define-private (max-uint (a uint) (b uint))
  (if (>= a b) a b)
)

(define-private (increment-component-counter)
  (let ((current-id (var-get next-component-id)))
    (var-set next-component-id (+ current-id u1))
    current-id
  )
)

(define-private (increment-assessment-counter)
  (let ((current-id (var-get next-assessment-id)))
    (var-set next-assessment-id (+ current-id u1))
    current-id
  )
)

(define-private (increment-standard-counter)
  (let ((current-id (var-get next-standard-id)))
    (var-set next-standard-id (+ current-id u1))
    current-id
  )
)

(define-private (update-supplier-stats (supplier principal) (success bool))
  (match (map-get? suppliers { supplier-id: supplier })
    supplier-data
    (let (
      (new-total (+ (get total-components-supplied supplier-data) u1))
      (new-successful (if success 
                        (+ (get successful-deliveries supplier-data) u1)
                        (get successful-deliveries supplier-data)))
      (new-quality-score (if success
                          (min-uint u100 (+ (get quality-score supplier-data) u5))
                          (max-uint u0 (- (get quality-score supplier-data) u2))))
    )
      (map-set suppliers 
        { supplier-id: supplier }
        (merge supplier-data {
          total-components-supplied: new-total,
          successful-deliveries: new-successful,
          quality-score: new-quality-score,
          last-updated: block-height
        })
      )
      true
    )
    false
  )
)

;; Public functions

;; Register a new supplier
(define-public (register-supplier (name (string-ascii 100)) (contact-info (string-ascii 200)))
  (let ((supplier-id tx-sender))
    (if (is-none (map-get? suppliers { supplier-id: supplier-id }))
      (begin
        (map-set suppliers
          { supplier-id: supplier-id }
          {
            name: name,
            contact-info: contact-info,
            verification-status: false,
            rating: u50,
            total-components-supplied: u0,
            successful-deliveries: u0,
            quality-score: u50,
            registered-at: block-height,
            last-updated: block-height
          }
        )
        (var-set total-suppliers (+ (var-get total-suppliers) u1))
        (ok supplier-id)
      )
      err-already-exists
    )
  )
)

;; Verify a supplier (only contract owner)
(define-public (verify-supplier (supplier-id principal) (verified bool))
  (if (is-contract-owner)
    (match (map-get? suppliers { supplier-id: supplier-id })
      supplier-data
      (begin
        (map-set suppliers
          { supplier-id: supplier-id }
          (merge supplier-data {
            verification-status: verified,
            last-updated: block-height
          })
        )
        (ok true)
      )
      err-not-found
    )
    err-owner-only
  )
)

;; Register a new component
(define-public (register-component 
  (name (string-ascii 100))
  (component-type (string-ascii 50))
  (manufacturer (string-ascii 100))
  (model-number (string-ascii 50))
  (specifications (string-ascii 500))
  (price uint)
  (warranty-period uint)
  (certification-level uint)
)
  (let ((component-id (increment-component-counter))
        (supplier tx-sender))
    (if (is-some (map-get? suppliers { supplier-id: supplier }))
      (begin
        (map-set components
          { component-id: component-id }
          {
            name: name,
            component-type: component-type,
            supplier: supplier,
            manufacturer: manufacturer,
            model-number: model-number,
            specifications: specifications,
            price: price,
            warranty-period: warranty-period,
            status: status-pending,
            quality-grade: u0,
            certification-level: certification-level,
            installation-date: none,
            last-maintenance: none,
            created-at: block-height,
            updated-at: block-height
          }
        )
        (ok component-id)
      )
      err-invalid-supplier
    )
  )
)

;; Update component status
(define-public (update-component-status (component-id uint) (new-status uint))
  (if (is-valid-status new-status)
    (match (map-get? components { component-id: component-id })
      component-data
      (if (or (is-contract-owner) 
              (is-eq tx-sender (get supplier component-data)))
        (begin
          (map-set components
            { component-id: component-id }
            (merge component-data {
              status: new-status,
              updated-at: block-height
            })
          )
          (if (is-eq new-status status-approved)
            (var-set total-approved-components 
                    (+ (var-get total-approved-components) u1))
            true
          )
          (ok true)
        )
        err-insufficient-permissions
      )
      err-not-found
    )
    err-invalid-status
  )
)

;; Conduct quality assessment
(define-public (conduct-quality-assessment
  (component-id uint)
  (test-parameters (string-ascii 300))
  (test-results (string-ascii 500))
  (grade-assigned uint)
  (compliance-status bool)
  (recommendations (string-ascii 300))
)
  (if (is-authorized-assessor tx-sender)
    (if (is-valid-grade grade-assigned)
      (match (map-get? components { component-id: component-id })
        component-data
        (let ((assessment-id (increment-assessment-counter)))
          ;; Record the assessment
          (map-set quality-assessments
            { assessment-id: assessment-id }
            {
              component-id: component-id,
              assessor: tx-sender,
              test-parameters: test-parameters,
              test-results: test-results,
              grade-assigned: grade-assigned,
              compliance-status: compliance-status,
              recommendations: recommendations,
              assessment-date: block-height
            }
          )
          ;; Update component with quality grade
          (map-set components
            { component-id: component-id }
            (merge component-data {
              quality-grade: grade-assigned,
              status: (if compliance-status status-approved status-rejected),
              updated-at: block-height
            })
          )
          ;; Update supplier statistics
          (update-supplier-stats 
            (get supplier component-data) 
            (>= grade-assigned grade-c)
          )
          (ok assessment-id)
        )
        err-not-found
      )
      err-invalid-rating
    )
    err-insufficient-permissions
  )
)

;; Add compliance standard
(define-public (add-compliance-standard
  (standard-name (string-ascii 100))
  (description (string-ascii 300))
  (requirements (string-ascii 500))
  (validity-period uint)
)
  (if (is-contract-owner)
    (let ((standard-id (increment-standard-counter)))
      (map-set compliance-standards
        { standard-id: standard-id }
        {
          standard-name: standard-name,
          description: description,
          requirements: requirements,
          validity-period: validity-period,
          created-by: tx-sender,
          active: true
        }
      )
      (ok standard-id)
    )
    err-owner-only
  )
)

;; Update installation date
(define-public (update-installation-date (component-id uint) (installation-date uint))
  (match (map-get? components { component-id: component-id })
    component-data
    (if (or (is-contract-owner)
            (is-eq tx-sender (get supplier component-data)))
      (begin
        (map-set components
          { component-id: component-id }
          (merge component-data {
            installation-date: (some installation-date),
            status: status-installed,
            updated-at: block-height
          })
        )
        (ok true)
      )
      err-insufficient-permissions
    )
    err-not-found
  )
)

;; Read-only functions

;; Get component information
(define-read-only (get-component-info (component-id uint))
  (map-get? components { component-id: component-id })
)

;; Get supplier information
(define-read-only (get-supplier-info (supplier-id principal))
  (map-get? suppliers { supplier-id: supplier-id })
)

;; Get quality assessment
(define-read-only (get-quality-assessment (assessment-id uint))
  (map-get? quality-assessments { assessment-id: assessment-id })
)

;; Get compliance standard
(define-read-only (get-compliance-standard (standard-id uint))
  (map-get? compliance-standards { standard-id: standard-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-components: (- (var-get next-component-id) u1),
    total-suppliers: (var-get total-suppliers),
    total-approved-components: (var-get total-approved-components),
    total-assessments: (- (var-get next-assessment-id) u1),
    total-standards: (- (var-get next-standard-id) u1)
  }
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

;; Check if component is approved
(define-read-only (is-component-approved (component-id uint))
  (match (map-get? components { component-id: component-id })
    component-data
    (is-eq (get status component-data) status-approved)
    false
  )
)

;; Get components by supplier
(define-read-only (get-supplier-component-count (supplier-id principal))
  (match (map-get? suppliers { supplier-id: supplier-id })
    supplier-data
    (get total-components-supplied supplier-data)
    u0
  )
)

;; Administrative functions

;; Transfer contract ownership (only current owner)
(define-public (transfer-ownership (new-owner principal))
  (if (is-contract-owner)
    (begin
      (var-set contract-owner new-owner)
      (ok new-owner)
    )
    err-owner-only
  )
)

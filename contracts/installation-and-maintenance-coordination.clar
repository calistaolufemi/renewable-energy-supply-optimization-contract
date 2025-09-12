;; Installation and Maintenance Coordination Smart Contract
;; This contract manages installation scheduling, maintenance protocols, and service coordination

;; Error constants
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-provider (err u203))
(define-constant err-invalid-schedule (err u204))
(define-constant err-insufficient-permissions (err u205))
(define-constant err-invalid-status (err u206))
(define-constant err-past-date (err u207))
(define-constant err-invalid-maintenance-type (err u208))
(define-constant err-service-unavailable (err u209))

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Installation status constants
(define-constant install-scheduled u0)
(define-constant install-in-progress u1)
(define-constant install-completed u2)
(define-constant install-delayed u3)
(define-constant install-cancelled u4)

;; Maintenance type constants
(define-constant maintenance-preventive u0)
(define-constant maintenance-corrective u1)
(define-constant maintenance-emergency u2)
(define-constant maintenance-upgrade u3)

;; Service status constants
(define-constant service-pending u0)
(define-constant service-assigned u1)
(define-constant service-in-progress u2)
(define-constant service-completed u3)
(define-constant service-cancelled u4)

;; Priority levels
(define-constant priority-low u1)
(define-constant priority-medium u2)
(define-constant priority-high u3)
(define-constant priority-critical u4)

;; Data structures
(define-map installations
  { installation-id: uint }
  {
    component-id: uint,
    site-location: (string-ascii 200),
    installer: principal,
    scheduled-date: uint,
    estimated-duration: uint,
    actual-start-date: (optional uint),
    completion-date: (optional uint),
    installation-status: uint,
    equipment-requirements: (string-ascii 300),
    safety-protocols: (string-ascii 400),
    installation-notes: (string-ascii 500),
    quality-check-passed: (optional bool),
    warranty-start-date: (optional uint),
    created-at: uint,
    updated-at: uint
  }
)

(define-map service-providers
  { provider-id: principal }
  {
    name: (string-ascii 100),
    specialization: (string-ascii 100),
    contact-info: (string-ascii 200),
    certification-level: uint,
    service-rating: uint,
    total-services-completed: uint,
    average-response-time: uint,
    availability-status: bool,
    service-area: (string-ascii 200),
    registered-at: uint,
    last-updated: uint
  }
)

(define-map maintenance-schedules
  { schedule-id: uint }
  {
    component-id: uint,
    installation-id: uint,
    maintenance-type: uint,
    service-provider: principal,
    scheduled-date: uint,
    estimated-duration: uint,
    priority-level: uint,
    maintenance-description: (string-ascii 400),
    required-parts: (string-ascii 300),
    service-status: uint,
    actual-start-date: (optional uint),
    completion-date: (optional uint),
    service-notes: (string-ascii 500),
    cost-estimate: uint,
    actual-cost: (optional uint),
    next-maintenance-due: (optional uint),
    created-at: uint,
    updated-at: uint
  }
)

(define-map service-agreements
  { agreement-id: uint }
  {
    component-id: uint,
    service-provider: principal,
    agreement-type: (string-ascii 50),
    start-date: uint,
    end-date: uint,
    service-frequency: uint,
    coverage-details: (string-ascii 400),
    cost-per-service: uint,
    total-agreement-value: uint,
    performance-metrics: (string-ascii 300),
    active: bool,
    created-by: principal,
    created-at: uint
  }
)

(define-map performance-metrics
  { metric-id: uint }
  {
    installation-id: uint,
    component-id: uint,
    metric-type: (string-ascii 50),
    metric-value: uint,
    measurement-unit: (string-ascii 20),
    measurement-date: uint,
    recorded-by: principal,
    benchmark-value: (optional uint),
    performance-status: (string-ascii 50),
    notes: (string-ascii 200)
  }
)

;; Data variables for counters
(define-data-var next-installation-id uint u1)
(define-data-var next-schedule-id uint u1)
(define-data-var next-agreement-id uint u1)
(define-data-var next-metric-id uint u1)
(define-data-var total-providers uint u0)
(define-data-var total-installations-completed uint u0)

;; Authorization functions
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

(define-private (is-authorized-installer (installer principal))
  (or (is-contract-owner)
      (is-some (map-get? service-providers { provider-id: installer }))
  )
)

(define-private (is-authorized-service-provider (provider principal))
  (match (map-get? service-providers { provider-id: provider })
    provider-data
    (get availability-status provider-data)
    false
  )
)

;; Utility functions
(define-private (is-valid-installation-status (status uint))
  (and (>= status install-scheduled) (<= status install-cancelled))
)

(define-private (is-valid-maintenance-type (mtype uint))
  (and (>= mtype maintenance-preventive) (<= mtype maintenance-upgrade))
)

(define-private (is-valid-service-status (status uint))
  (and (>= status service-pending) (<= status service-cancelled))
)

(define-private (is-valid-priority (priority uint))
  (and (>= priority priority-low) (<= priority priority-critical))
)

(define-private (is-future-date (date uint))
  (> date block-height)
)

(define-private (min-uint (a uint) (b uint))
  (if (<= a b) a b)
)

(define-private (increment-installation-counter)
  (let ((current-id (var-get next-installation-id)))
    (var-set next-installation-id (+ current-id u1))
    current-id
  )
)

(define-private (increment-schedule-counter)
  (let ((current-id (var-get next-schedule-id)))
    (var-set next-schedule-id (+ current-id u1))
    current-id
  )
)

(define-private (increment-agreement-counter)
  (let ((current-id (var-get next-agreement-id)))
    (var-set next-agreement-id (+ current-id u1))
    current-id
  )
)

(define-private (increment-metric-counter)
  (let ((current-id (var-get next-metric-id)))
    (var-set next-metric-id (+ current-id u1))
    current-id
  )
)

(define-private (update-provider-stats (provider principal) (service-successful bool))
  (match (map-get? service-providers { provider-id: provider })
    provider-data
    (if service-successful
      (let (
        (new-total (+ (get total-services-completed provider-data) u1))
        (new-rating (min-uint u100 (+ (get service-rating provider-data) u2)))
      )
        (map-set service-providers
          { provider-id: provider }
          (merge provider-data {
            total-services-completed: new-total,
            service-rating: new-rating,
            last-updated: block-height
          })
        )
        true
      )
      true
    )
    false
  )
)

;; Public functions

;; Register a new service provider
(define-public (register-service-provider
  (name (string-ascii 100))
  (specialization (string-ascii 100))
  (contact-info (string-ascii 200))
  (certification-level uint)
  (service-area (string-ascii 200))
)
  (let ((provider-id tx-sender))
    (if (is-none (map-get? service-providers { provider-id: provider-id }))
      (begin
        (map-set service-providers
          { provider-id: provider-id }
          {
            name: name,
            specialization: specialization,
            contact-info: contact-info,
            certification-level: certification-level,
            service-rating: u70,
            total-services-completed: u0,
            average-response-time: u24,
            availability-status: true,
            service-area: service-area,
            registered-at: block-height,
            last-updated: block-height
          }
        )
        (var-set total-providers (+ (var-get total-providers) u1))
        (ok provider-id)
      )
      err-already-exists
    )
  )
)

;; Schedule installation
(define-public (schedule-installation
  (component-id uint)
  (site-location (string-ascii 200))
  (installer principal)
  (scheduled-date uint)
  (estimated-duration uint)
  (equipment-requirements (string-ascii 300))
  (safety-protocols (string-ascii 400))
)
  (if (is-authorized-installer installer)
    (if (is-future-date scheduled-date)
      (let ((installation-id (increment-installation-counter)))
        (map-set installations
          { installation-id: installation-id }
          {
            component-id: component-id,
            site-location: site-location,
            installer: installer,
            scheduled-date: scheduled-date,
            estimated-duration: estimated-duration,
            actual-start-date: none,
            completion-date: none,
            installation-status: install-scheduled,
            equipment-requirements: equipment-requirements,
            safety-protocols: safety-protocols,
            installation-notes: "",
            quality-check-passed: none,
            warranty-start-date: none,
            created-at: block-height,
            updated-at: block-height
          }
        )
        (ok installation-id)
      )
      err-past-date
    )
    err-invalid-provider
  )
)

;; Update installation status
(define-public (update-installation-status
  (installation-id uint)
  (new-status uint)
  (installation-notes (string-ascii 500))
)
  (if (is-valid-installation-status new-status)
    (match (map-get? installations { installation-id: installation-id })
      installation-data
      (if (or (is-contract-owner)
              (is-eq tx-sender (get installer installation-data)))
        (let (
          (updated-data (merge installation-data {
            installation-status: new-status,
            installation-notes: installation-notes,
            updated-at: block-height
          }))
          (final-data (if (is-eq new-status install-in-progress)
                        (merge updated-data {
                          actual-start-date: (some block-height)
                        })
                        (if (is-eq new-status install-completed)
                          (merge updated-data {
                            completion-date: (some block-height),
                            warranty-start-date: (some block-height)
                          })
                          updated-data
                        )
                      ))
        )
          (map-set installations
            { installation-id: installation-id }
            final-data
          )
          (if (is-eq new-status install-completed)
            (var-set total-installations-completed 
                    (+ (var-get total-installations-completed) u1))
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

;; Schedule maintenance
(define-public (schedule-maintenance
  (component-id uint)
  (installation-id uint)
  (maintenance-type uint)
  (service-provider principal)
  (scheduled-date uint)
  (estimated-duration uint)
  (priority-level uint)
  (maintenance-description (string-ascii 400))
  (required-parts (string-ascii 300))
  (cost-estimate uint)
)
  (if (and (is-valid-maintenance-type maintenance-type)
           (is-valid-priority priority-level)
           (is-authorized-service-provider service-provider)
           (is-future-date scheduled-date))
    (let ((schedule-id (increment-schedule-counter)))
      (map-set maintenance-schedules
        { schedule-id: schedule-id }
        {
          component-id: component-id,
          installation-id: installation-id,
          maintenance-type: maintenance-type,
          service-provider: service-provider,
          scheduled-date: scheduled-date,
          estimated-duration: estimated-duration,
          priority-level: priority-level,
          maintenance-description: maintenance-description,
          required-parts: required-parts,
          service-status: service-pending,
          actual-start-date: none,
          completion-date: none,
          service-notes: "",
          cost-estimate: cost-estimate,
          actual-cost: none,
          next-maintenance-due: none,
          created-at: block-height,
          updated-at: block-height
        }
      )
      (ok schedule-id)
    )
    err-invalid-schedule
  )
)

;; Update maintenance status
(define-public (update-maintenance-status
  (schedule-id uint)
  (new-status uint)
  (service-notes (string-ascii 500))
  (actual-cost (optional uint))
  (next-maintenance-due (optional uint))
)
  (if (is-valid-service-status new-status)
    (match (map-get? maintenance-schedules { schedule-id: schedule-id })
      schedule-data
      (if (or (is-contract-owner)
              (is-eq tx-sender (get service-provider schedule-data)))
        (let (
          (updated-data (merge schedule-data {
            service-status: new-status,
            service-notes: service-notes,
            actual-cost: actual-cost,
            next-maintenance-due: next-maintenance-due,
            updated-at: block-height
          }))
          (final-data (if (is-eq new-status service-in-progress)
                        (merge updated-data {
                          actual-start-date: (some block-height)
                        })
                        (if (is-eq new-status service-completed)
                          (merge updated-data {
                            completion-date: (some block-height)
                          })
                          updated-data
                        )
                      ))
        )
          (map-set maintenance-schedules
            { schedule-id: schedule-id }
            final-data
          )
          (if (is-eq new-status service-completed)
            (update-provider-stats (get service-provider schedule-data) true)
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

;; Create service agreement
(define-public (create-service-agreement
  (component-id uint)
  (service-provider principal)
  (agreement-type (string-ascii 50))
  (start-date uint)
  (end-date uint)
  (service-frequency uint)
  (coverage-details (string-ascii 400))
  (cost-per-service uint)
  (performance-criteria (string-ascii 300))
)
  (if (and (is-authorized-service-provider service-provider)
           (> end-date start-date)
           (is-future-date start-date))
    (let ((agreement-id (increment-agreement-counter))
          (total-value (* cost-per-service service-frequency)))
      (map-set service-agreements
        { agreement-id: agreement-id }
        {
          component-id: component-id,
          service-provider: service-provider,
          agreement-type: agreement-type,
          start-date: start-date,
          end-date: end-date,
          service-frequency: service-frequency,
          coverage-details: coverage-details,
          cost-per-service: cost-per-service,
          total-agreement-value: total-value,
          performance-metrics: performance-criteria,
          active: true,
          created-by: tx-sender,
          created-at: block-height
        }
      )
      (ok agreement-id)
    )
    err-invalid-schedule
  )
)

;; Record performance metrics
(define-public (record-performance-metric
  (installation-id uint)
  (component-id uint)
  (metric-type (string-ascii 50))
  (metric-value uint)
  (measurement-unit (string-ascii 20))
  (benchmark-value (optional uint))
  (performance-status (string-ascii 50))
  (notes (string-ascii 200))
)
  (let ((metric-id (increment-metric-counter)))
    (map-set performance-metrics
      { metric-id: metric-id }
      {
        installation-id: installation-id,
        component-id: component-id,
        metric-type: metric-type,
        metric-value: metric-value,
        measurement-unit: measurement-unit,
        measurement-date: block-height,
        recorded-by: tx-sender,
        benchmark-value: benchmark-value,
        performance-status: performance-status,
        notes: notes
      }
    )
    (ok metric-id)
  )
)

;; Update provider availability
(define-public (update-provider-availability (available bool))
  (match (map-get? service-providers { provider-id: tx-sender })
    provider-data
    (begin
      (map-set service-providers
        { provider-id: tx-sender }
        (merge provider-data {
          availability-status: available,
          last-updated: block-height
        })
      )
      (ok true)
    )
    err-not-found
  )
)

;; Read-only functions

;; Get installation information
(define-read-only (get-installation-info (installation-id uint))
  (map-get? installations { installation-id: installation-id })
)

;; Get service provider information
(define-read-only (get-service-provider-info (provider-id principal))
  (map-get? service-providers { provider-id: provider-id })
)

;; Get maintenance schedule
(define-read-only (get-maintenance-schedule (schedule-id uint))
  (map-get? maintenance-schedules { schedule-id: schedule-id })
)

;; Get service agreement
(define-read-only (get-service-agreement (agreement-id uint))
  (map-get? service-agreements { agreement-id: agreement-id })
)

;; Get performance metrics
(define-read-only (get-performance-metric (metric-id uint))
  (map-get? performance-metrics { metric-id: metric-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-installations: (- (var-get next-installation-id) u1),
    total-installations-completed: (var-get total-installations-completed),
    total-providers: (var-get total-providers),
    total-maintenance-schedules: (- (var-get next-schedule-id) u1),
    total-service-agreements: (- (var-get next-agreement-id) u1),
    total-performance-metrics: (- (var-get next-metric-id) u1)
  }
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

;; Get installations by component
(define-read-only (get-installation-by-component (component-id uint))
  ;; This is a simplified version - in practice, you'd implement filtering
  (get-contract-stats)
)

;; Get upcoming maintenance
(define-read-only (get-upcoming-maintenance (provider-id principal))
  ;; This is a simplified version - in practice, you'd implement date filtering
  (get-service-provider-info provider-id)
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

;; Deactivate service agreement
(define-public (deactivate-service-agreement (agreement-id uint))
  (match (map-get? service-agreements { agreement-id: agreement-id })
    agreement-data
    (if (or (is-contract-owner)
            (is-eq tx-sender (get created-by agreement-data))
            (is-eq tx-sender (get service-provider agreement-data)))
      (begin
        (map-set service-agreements
          { agreement-id: agreement-id }
          (merge agreement-data { active: false })
        )
        (ok true)
      )
      err-insufficient-permissions
    )
    err-not-found
  )
)


;; title: installation-and-maintenance-coordination
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;


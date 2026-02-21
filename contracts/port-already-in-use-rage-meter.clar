;; title: port-already-in-use-rage-meter
;; version: 1.0.0
;; summary: Measures frustration when your app won't start because past-you left something running
;; description: A decentralized rage meter that tracks and quantifies developer frustration
;; caused by port conflicts. Records conflict events, calculates rage levels, and provides
;; analytics on the most frustrating ports and times.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-rage-level (err u202))
(define-constant err-invalid-port (err u203))
(define-constant err-message-too-long (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-already-resolved (err u206))

;; Rage level thresholds
(define-constant rage-calm u20)
(define-constant rage-annoyed u40)
(define-constant rage-frustrated u60)
(define-constant rage-angry u80)
(define-constant rage-furious u100)

;; Validation constants
(define-constant max-port-number u65535)
(define-constant max-message-length u256)
(define-constant max-rage-level u100)

;; Data Variables
(define-data-var event-counter uint u0)
(define-data-var total-rage-accumulated uint u0)
(define-data-var total-conflicts uint u0)
(define-data-var highest-rage-recorded uint u0)

;; Data Maps

;; Main conflict event registry
(define-map rage-events
  uint  ;; event-id
  {
    port: uint,
    rage-level: uint,
    message: (string-ascii 256),
    timestamp: uint,
    developer: principal,
    is-resolved: bool,
    resolution-time: (optional uint),
    attempted-solutions: uint,
    time-wasted: uint  ;; in minutes
  }
)

;; Developer rage history
(define-map developer-history
  principal
  (list 50 uint)  ;; list of event-ids
)

;; Port conflict statistics
(define-map port-conflicts
  uint  ;; port number
  {
    total-conflicts: uint,
    total-rage: uint,
    average-rage: uint,
    last-conflict: uint,
    most-common-message: (string-ascii 256)
  }
)

;; Developer statistics
(define-map developer-stats
  principal
  {
    total-conflicts: uint,
    total-rage: uint,
    average-rage: uint,
    highest-rage: uint,
    conflicts-resolved: uint,
    total-time-wasted: uint
  }
)

;; Daily rage tracking
(define-map daily-rage
  uint  ;; block height (day)
  {
    total-events: uint,
    total-rage: uint,
    unique-developers: uint,
    peak-rage-event: uint
  }
)

;; Public Functions

;; Record a new port conflict and rage event
(define-public (record-conflict (port uint) (rage-level uint) (message (string-ascii 256)) (time-wasted uint))
  (let
    (
      (new-id (+ (var-get event-counter) u1))
      (current-block stacks-block-height)
      (dev-history (default-to (list) (map-get? developer-history tx-sender)))
      (dev-stats (default-to 
        {total-conflicts: u0, total-rage: u0, average-rage: u0, highest-rage: u0, conflicts-resolved: u0, total-time-wasted: u0}
        (map-get? developer-stats tx-sender)))
      (port-stats (default-to
        {total-conflicts: u0, total-rage: u0, average-rage: u0, last-conflict: u0, most-common-message: ""}
        (map-get? port-conflicts port)))
    )
    ;; Validate inputs
    (asserts! (> port u0) err-invalid-port)
    (asserts! (<= port max-port-number) err-invalid-port)
    (asserts! (<= rage-level max-rage-level) err-invalid-rage-level)
    
    ;; Create rage event
    (map-set rage-events new-id
      {
        port: port,
        rage-level: rage-level,
        message: message,
        timestamp: current-block,
        developer: tx-sender,
        is-resolved: false,
        resolution-time: none,
        attempted-solutions: u0,
        time-wasted: time-wasted
      }
    )
    
    ;; Update developer history
    (map-set developer-history tx-sender (unwrap-panic (as-max-len? (append dev-history new-id) u50)))
    
    ;; Update developer statistics
    (let
      (
        (new-total-conflicts (+ (get total-conflicts dev-stats) u1))
        (new-total-rage (+ (get total-rage dev-stats) rage-level))
        (new-total-time (+ (get total-time-wasted dev-stats) time-wasted))
      )
      (map-set developer-stats tx-sender
        {
          total-conflicts: new-total-conflicts,
          total-rage: new-total-rage,
          average-rage: (/ new-total-rage new-total-conflicts),
          highest-rage: (if (> rage-level (get highest-rage dev-stats)) rage-level (get highest-rage dev-stats)),
          conflicts-resolved: (get conflicts-resolved dev-stats),
          total-time-wasted: new-total-time
        }
      )
    )
    
    ;; Update port conflict statistics
    (let
      (
        (new-port-conflicts (+ (get total-conflicts port-stats) u1))
        (new-port-rage (+ (get total-rage port-stats) rage-level))
      )
      (map-set port-conflicts port
        {
          total-conflicts: new-port-conflicts,
          total-rage: new-port-rage,
          average-rage: (/ new-port-rage new-port-conflicts),
          last-conflict: current-block,
          most-common-message: message
        }
      )
    )
    
    ;; Update global statistics
    (var-set event-counter new-id)
    (var-set total-conflicts (+ (var-get total-conflicts) u1))
    (var-set total-rage-accumulated (+ (var-get total-rage-accumulated) rage-level))
    
    ;; Update highest rage if necessary
    (if (> rage-level (var-get highest-rage-recorded))
      (var-set highest-rage-recorded rage-level)
      true
    )
    
    ;; Update daily rage tracking
    (update-daily-rage current-block new-id rage-level)
    
    (ok new-id)
  )
)

;; Resolve a conflict
(define-public (resolve-conflict (event-id uint) (solutions-tried uint))
  (let
    (
      (event (unwrap! (map-get? rage-events event-id) err-not-found))
      (current-block stacks-block-height)
      (dev-stats (unwrap! (map-get? developer-stats tx-sender) err-not-found))
    )
    ;; Check authorization
    (asserts! (is-eq (get developer event) tx-sender) err-unauthorized)
    (asserts! (not (get is-resolved event)) err-already-resolved)
    
    ;; Update event
    (map-set rage-events event-id
      (merge event {
        is-resolved: true,
        resolution-time: (some current-block),
        attempted-solutions: solutions-tried
      })
    )
    
    ;; Update developer statistics
    (map-set developer-stats tx-sender
      (merge dev-stats {
        conflicts-resolved: (+ (get conflicts-resolved dev-stats) u1)
      })
    )
    
    (ok true)
  )
)

;; Add attempted solution count
(define-public (increment-solution-attempts (event-id uint))
  (let
    (
      (event (unwrap! (map-get? rage-events event-id) err-not-found))
    )
    ;; Check authorization
    (asserts! (is-eq (get developer event) tx-sender) err-unauthorized)
    (asserts! (not (get is-resolved event)) err-already-resolved)
    
    ;; Update attempted solutions
    (map-set rage-events event-id
      (merge event {
        attempted-solutions: (+ (get attempted-solutions event) u1)
      })
    )
    
    (ok true)
  )
)

;; Update time wasted on a conflict
(define-public (update-time-wasted (event-id uint) (additional-minutes uint))
  (let
    (
      (event (unwrap! (map-get? rage-events event-id) err-not-found))
      (dev-stats (unwrap! (map-get? developer-stats tx-sender) err-not-found))
    )
    ;; Check authorization
    (asserts! (is-eq (get developer event) tx-sender) err-unauthorized)
    
    ;; Update event
    (map-set rage-events event-id
      (merge event {
        time-wasted: (+ (get time-wasted event) additional-minutes)
      })
    )
    
    ;; Update developer stats
    (map-set developer-stats tx-sender
      (merge dev-stats {
        total-time-wasted: (+ (get total-time-wasted dev-stats) additional-minutes)
      })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get rage event details
(define-read-only (get-rage-event (event-id uint))
  (ok (map-get? rage-events event-id))
)

;; Get developer history
(define-read-only (get-developer-history (developer principal))
  (ok (map-get? developer-history developer))
)

;; Get developer statistics
(define-read-only (get-developer-stats (developer principal))
  (ok (map-get? developer-stats developer))
)

;; Get port conflict statistics
(define-read-only (get-port-stats (port uint))
  (ok (map-get? port-conflicts port))
)

;; Get daily rage statistics
(define-read-only (get-daily-rage (day uint))
  (ok (map-get? daily-rage day))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-events: (var-get event-counter),
    total-conflicts: (var-get total-conflicts),
    total-rage: (var-get total-rage-accumulated),
    highest-rage: (var-get highest-rage-recorded),
    average-rage: (if (> (var-get total-conflicts) u0)
                    (/ (var-get total-rage-accumulated) (var-get total-conflicts))
                    u0)
  })
)

;; Calculate rage category
(define-read-only (get-rage-category (rage-level uint))
  (ok
    (if (<= rage-level rage-calm)
      "calm"
      (if (<= rage-level rage-annoyed)
        "annoyed"
        (if (<= rage-level rage-frustrated)
          "frustrated"
          (if (<= rage-level rage-angry)
            "angry"
            "furious"
          )
        )
      )
    )
  )
)

;; Get resolution time for an event
(define-read-only (get-resolution-time (event-id uint))
  (match (map-get? rage-events event-id)
    event
      (if (get is-resolved event)
        (match (get resolution-time event)
          res-time (ok (some (- res-time (get timestamp event))))
          (ok none)
        )
        (ok none)
      )
    err-not-found
  )
)

;; Check if event is resolved
(define-read-only (is-conflict-resolved (event-id uint))
  (match (map-get? rage-events event-id)
    event (ok (get is-resolved event))
    err-not-found
  )
)

;; Get total events count
(define-read-only (get-total-events)
  (ok (var-get event-counter))
)

;; Private Functions

;; Update daily rage tracking
(define-private (update-daily-rage (current-block uint) (event-id uint) (rage-level uint))
  (let
    (
      (day-key (/ current-block u144))  ;; Approximate blocks per day
      (daily-stats (default-to
        {total-events: u0, total-rage: u0, unique-developers: u0, peak-rage-event: u0}
        (map-get? daily-rage day-key)))
    )
    (map-set daily-rage day-key
      {
        total-events: (+ (get total-events daily-stats) u1),
        total-rage: (+ (get total-rage daily-stats) rage-level),
        unique-developers: (get unique-developers daily-stats),  ;; Simplified, not tracking uniqueness
        peak-rage-event: (if (> rage-level (get total-rage daily-stats)) event-id (get peak-rage-event daily-stats))
      }
    )
    true
  )
)


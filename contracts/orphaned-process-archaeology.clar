;; title: orphaned-process-archaeology
;; version: 1.0.0
;; summary: Discovers webpack servers from projects you abandoned 8 months ago still running
;; description: A smart contract system to track, catalog, and manage orphaned development
;; processes that consume system resources. Provides historical tracking, duration analysis,
;; and lifecycle management for forgotten dev servers.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-already-terminated (err u105))
(define-constant err-invalid-port (err u106))
(define-constant err-process-limit-reached (err u107))

;; Maximum values for validation
(define-constant max-port-number u65535)
(define-constant max-string-length u256)
(define-constant max-processes-per-user u100)

;; Data Variables
(define-data-var process-counter uint u0)
(define-data-var total-active-processes uint u0)
(define-data-var total-terminated-processes uint u0)

;; Data Maps

;; Main process registry - stores all process information
(define-map processes
  uint  ;; process-id
  {
    process-name: (string-ascii 128),
    port: uint,
    project-name: (string-ascii 128),
    start-block: uint,
    end-block: (optional uint),
    owner: principal,
    is-active: bool,
    memory-usage: uint,  ;; in MB
    cpu-usage: uint,     ;; percentage (0-100)
    last-checked: uint   ;; block height
  }
)

;; Track processes by owner
(define-map user-processes
  principal  ;; owner
  (list 100 uint)  ;; list of process-ids
)

;; Track processes by port number
(define-map port-registry
  uint  ;; port number
  (list 10 uint)  ;; list of process-ids using this port
)

;; Track process statistics
(define-map process-stats
  uint  ;; process-id
  {
    total-runtime: uint,  ;; in blocks
    times-checked: uint,
    highest-memory: uint,
    highest-cpu: uint,
    warnings-issued: uint
  }
)

;; User statistics
(define-map user-stats
  principal
  {
    total-processes: uint,
    active-processes: uint,
    terminated-processes: uint,
    total-ports-used: uint
  }
)

;; Public Functions

;; Register a new orphaned process
(define-public (register-process (process-name (string-ascii 128)) 
                                 (port uint) 
                                 (project-name (string-ascii 128))
                                 (memory-usage uint)
                                 (cpu-usage uint))
  (let
    (
      (new-id (+ (var-get process-counter) u1))
      (current-block stacks-block-height)
      (user-process-list (default-to (list) (map-get? user-processes tx-sender)))
      (user-stats-data (default-to 
        {total-processes: u0, active-processes: u0, terminated-processes: u0, total-ports-used: u0}
        (map-get? user-stats tx-sender)))
    )
    ;; Validate inputs
    (asserts! (> port u0) err-invalid-input)
    (asserts! (<= port max-port-number) err-invalid-port)
    (asserts! (<= cpu-usage u100) err-invalid-input)
    (asserts! (< (len user-process-list) max-processes-per-user) err-process-limit-reached)
    
    ;; Create process record
    (map-set processes new-id
      {
        process-name: process-name,
        port: port,
        project-name: project-name,
        start-block: current-block,
        end-block: none,
        owner: tx-sender,
        is-active: true,
        memory-usage: memory-usage,
        cpu-usage: cpu-usage,
        last-checked: current-block
      }
    )
    
    ;; Initialize process statistics
    (map-set process-stats new-id
      {
        total-runtime: u0,
        times-checked: u1,
        highest-memory: memory-usage,
        highest-cpu: cpu-usage,
        warnings-issued: u0
      }
    )
    
    ;; Update user processes list
    (map-set user-processes tx-sender (unwrap-panic (as-max-len? (append user-process-list new-id) u100)))
    
    ;; Update user statistics
    (map-set user-stats tx-sender
      (merge user-stats-data {
        total-processes: (+ (get total-processes user-stats-data) u1),
        active-processes: (+ (get active-processes user-stats-data) u1),
        total-ports-used: (+ (get total-ports-used user-stats-data) u1)
      })
    )
    
    ;; Update port registry
    (update-port-registry port new-id)
    
    ;; Update counters
    (var-set process-counter new-id)
    (var-set total-active-processes (+ (var-get total-active-processes) u1))
    
    (ok new-id)
  )
)

;; Terminate a process
(define-public (terminate-process (process-id uint))
  (let
    (
      (process (unwrap! (map-get? processes process-id) err-not-found))
      (current-block stacks-block-height)
      (user-stats-data (unwrap! (map-get? user-stats tx-sender) err-not-found))
    )
    ;; Check authorization
    (asserts! (is-eq (get owner process) tx-sender) err-unauthorized)
    (asserts! (get is-active process) err-already-terminated)
    
    ;; Update process record
    (map-set processes process-id
      (merge process {
        is-active: false,
        end-block: (some current-block)
      })
    )
    
    ;; Update process statistics
    (let
      (
        (stats (unwrap! (map-get? process-stats process-id) err-not-found))
        (runtime (- current-block (get start-block process)))
      )
      (map-set process-stats process-id
        (merge stats {total-runtime: runtime})
      )
    )
    
    ;; Update user statistics
    (map-set user-stats tx-sender
      (merge user-stats-data {
        active-processes: (- (get active-processes user-stats-data) u1),
        terminated-processes: (+ (get terminated-processes user-stats-data) u1)
      })
    )
    
    ;; Update global counters
    (var-set total-active-processes (- (var-get total-active-processes) u1))
    (var-set total-terminated-processes (+ (var-get total-terminated-processes) u1))
    
    (ok true)
  )
)

;; Update process resource usage
(define-public (update-process-stats (process-id uint) (memory-usage uint) (cpu-usage uint))
  (let
    (
      (process (unwrap! (map-get? processes process-id) err-not-found))
      (stats (unwrap! (map-get? process-stats process-id) err-not-found))
    )
    ;; Check authorization
    (asserts! (is-eq (get owner process) tx-sender) err-unauthorized)
    (asserts! (get is-active process) err-already-terminated)
    (asserts! (<= cpu-usage u100) err-invalid-input)
    
    ;; Update process
    (map-set processes process-id
      (merge process {
        memory-usage: memory-usage,
        cpu-usage: cpu-usage,
        last-checked: stacks-block-height
      })
    )
    
    ;; Update statistics
    (map-set process-stats process-id
      (merge stats {
        times-checked: (+ (get times-checked stats) u1),
        highest-memory: (if (> memory-usage (get highest-memory stats)) memory-usage (get highest-memory stats)),
        highest-cpu: (if (> cpu-usage (get highest-cpu stats)) cpu-usage (get highest-cpu stats))
      })
    )
    
    (ok true)
  )
)

;; Issue warning for a process
(define-public (issue-warning (process-id uint))
  (let
    (
      (process (unwrap! (map-get? processes process-id) err-not-found))
      (stats (unwrap! (map-get? process-stats process-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get is-active process) err-already-terminated)
    
    ;; Update warning count
    (map-set process-stats process-id
      (merge stats {
        warnings-issued: (+ (get warnings-issued stats) u1)
      })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get process information
(define-read-only (get-process-info (process-id uint))
  (ok (map-get? processes process-id))
)

;; Get process statistics
(define-read-only (get-process-statistics (process-id uint))
  (ok (map-get? process-stats process-id))
)

;; Get user processes
(define-read-only (get-user-processes (user principal))
  (ok (map-get? user-processes user))
)

;; Get user statistics
(define-read-only (get-user-statistics (user principal))
  (ok (map-get? user-stats user))
)

;; Get processes on a specific port
(define-read-only (get-processes-by-port (port uint))
  (ok (map-get? port-registry port))
)

;; Get total active processes
(define-read-only (get-total-active-processes)
  (ok (var-get total-active-processes))
)

;; Get total terminated processes
(define-read-only (get-total-terminated-processes)
  (ok (var-get total-terminated-processes))
)

;; Get total processes count
(define-read-only (get-total-processes)
  (ok (var-get process-counter))
)

;; Check if process is active
(define-read-only (is-process-active (process-id uint))
  (match (map-get? processes process-id)
    process (ok (get is-active process))
    err-not-found
  )
)

;; Calculate process runtime
(define-read-only (get-process-runtime (process-id uint))
  (match (map-get? processes process-id)
    process 
      (if (get is-active process)
        (ok (- stacks-block-height (get start-block process)))
        (match (get end-block process)
          end-blk (ok (- end-blk (get start-block process)))
          (ok u0)
        )
      )
    err-not-found
  )
)

;; Private Functions

;; Update port registry with new process
(define-private (update-port-registry (port uint) (process-id uint))
  (let
    (
      (existing-list (default-to (list) (map-get? port-registry port)))
    )
    (map-set port-registry port (unwrap-panic (as-max-len? (append existing-list process-id) u10)))
    true
  )
)


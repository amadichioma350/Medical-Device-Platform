;; Medical Device Compliance Tracker Smart Contract
;; A blockchain-based system for managing medical device registration, lifecycle tracking,
;; regulatory compliance certification, and audit trails throughout the entire device lifecycle
;; from manufacturing to decommissioning

;; Interface definition for medical device regulatory management operations
(define-trait medical-device-management-trait
  (
    (register-new-device (uint uint) (response bool uint))
    (transition-lifecycle-stage (uint uint) (response bool uint))
    (retrieve-device-history (uint) (response (list 10 {stage: uint, timestamp: uint}) uint))
    (grant-certification (uint uint principal) (response bool uint))
    (check-certification-validity (uint uint) (response bool uint))
  )
)

;; Lifecycle stage identifiers for medical devices
(define-constant stage-manufacturing u1)
(define-constant stage-testing u2)
(define-constant stage-active-use u3)
(define-constant stage-maintenance u4)
(define-constant stage-retired u5)

;; Certification authority type identifiers
(define-constant cert-fda u1)
(define-constant cert-ce-mark u2)
(define-constant cert-iso-standard u3)
(define-constant cert-safety u4)
(define-constant cert-quality u5)

;; Error code definitions for access control and validation
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-DEVICE-NOT-FOUND (err u101))
(define-constant ERR-INVALID-TRANSITION (err u102))
(define-constant ERR-INVALID-STAGE (err u103))
(define-constant ERR-INVALID-CERT-TYPE (err u104))
(define-constant ERR-CERT-EXISTS (err u105))
(define-constant ERR-CERT-NOT-FOUND (err u106))
(define-constant ERR-INVALID-PRINCIPAL (err u107))
(define-constant ERR-DUPLICATE-DEVICE (err u108))

;; System state management variables
(define-data-var admin-address principal tx-sender)
(define-data-var timestamp-sequence uint u0)
(define-data-var total-devices uint u0)

;; Core storage for medical device records and metadata
(define-map device-registry 
  {device-id: uint} 
  {
    owner: principal,
    current-stage: uint,
    history: (list 10 {stage: uint, timestamp: uint}),
    created-at: uint,
    updated-at: uint
  }
)

;; Storage for regulatory compliance certifications
(define-map certification-records
  {device-id: uint, cert-type: uint}
  {
    issued-by: principal,
    issued-at: uint,
    is-valid: bool,
    expires-at: (optional uint)
  }
)

;; Registry of approved certification authorities
(define-map authorized-certifiers
  {certifier: principal, cert-scope: uint}
  {
    is-active: bool,
    authorized-at: uint,
    authorized-by: principal
  }
)

;; Historical record of device ownership transfers
(define-map transfer-log
  {device-id: uint, transfer-number: uint}
  {
    previous-owner: principal,
    new-owner: principal,
    transferred-at: uint
  }
)

;; Generates sequential timestamps for audit trail consistency
(define-private (get-next-timestamp)
  (begin
    (var-set timestamp-sequence 
      (+ (var-get timestamp-sequence) u1))
    (var-get timestamp-sequence)
  )
)

;; Verifies if the caller has administrative privileges
(define-read-only (is-admin (caller principal))
  (is-eq caller (var-get admin-address))
)

;; Validates that the lifecycle stage is within acceptable range
(define-private (is-valid-stage (stage uint))
  (or 
    (is-eq stage stage-manufacturing)
    (is-eq stage stage-testing)
    (is-eq stage stage-active-use)
    (is-eq stage stage-maintenance)
    (is-eq stage stage-retired)
  )
)

;; Validates that the certification type is recognized
(define-private (is-valid-cert-type (cert-type uint))
  (or
    (is-eq cert-type cert-fda)
    (is-eq cert-type cert-ce-mark)
    (is-eq cert-type cert-iso-standard)
    (is-eq cert-type cert-safety)
    (is-eq cert-type cert-quality)
  )
)

;; Ensures device ID is within acceptable bounds
(define-private (is-valid-device-id (device-id uint))
  (and 
    (> device-id u0) 
    (<= device-id u999999999)
  )
)

;; Checks if a principal is authorized to issue a specific certification type
(define-private (can-certify 
    (certifier principal) 
    (cert-scope uint))
  (default-to 
    false
    (get is-active 
      (map-get? authorized-certifiers 
        {
          certifier: certifier, 
          cert-scope: cert-scope
        }
      )
    )
  )
)

;; Validates that a principal is eligible to be a certifying authority
(define-private (is-valid-certifier (candidate principal))
  (and 
    (not (is-eq candidate (var-get admin-address)))
    (not (is-eq candidate tx-sender))
    (not (is-eq candidate 'SP000000000000000000002Q6VF78))
  )
)

;; Determines if the caller has permission to modify a device record
(define-private (has-device-access (device-id uint) (caller principal))
  (let 
    (
      (device-data (map-get? device-registry 
        {device-id: device-id}))
    )
    (match device-data
      record (or 
        (is-admin caller)
        (is-eq (get owner record) caller)
      )
      false
    )
  )
)

;; Registers a new medical device in the system with initial lifecycle stage
(define-public (register-new-device 
    (device-id uint) 
    (initial-stage uint))
  (let
    (
      (now (get-next-timestamp))
      (first-entry {stage: initial-stage, timestamp: now})
    )
    (asserts! (is-valid-device-id device-id) ERR-DEVICE-NOT-FOUND)
    (asserts! (is-valid-stage initial-stage) ERR-INVALID-STAGE)
    (asserts! 
      (is-none (map-get? device-registry {device-id: device-id}))
      ERR-DUPLICATE-DEVICE
    )
    (asserts! 
      (or 
        (is-admin tx-sender) 
        (is-eq initial-stage stage-manufacturing)
      ) 
      ERR-UNAUTHORIZED
    )
    
    (map-set device-registry 
      {device-id: device-id}
      {
        owner: tx-sender,
        current-stage: initial-stage,
        history: (list first-entry),
        created-at: now,
        updated-at: now
      }
    )
    
    (var-set total-devices (+ (var-get total-devices) u1))
    (ok true)
  )
)

;; Updates the lifecycle stage of a device with full audit trail
(define-public (transition-lifecycle-stage 
    (device-id uint) 
    (new-stage uint))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: device-id}) 
        ERR-DEVICE-NOT-FOUND))
      (now (get-next-timestamp))
      (history-entry {stage: new-stage, timestamp: now})
    )
    (asserts! (is-valid-device-id device-id) ERR-DEVICE-NOT-FOUND)
    (asserts! (is-valid-stage new-stage) ERR-INVALID-STAGE)
    (asserts! 
      (has-device-access device-id tx-sender)
      ERR-UNAUTHORIZED
    )
    
    (map-set device-registry 
      {device-id: device-id}
      (merge device-data 
        {
          current-stage: new-stage,
          history: (unwrap-panic 
            (as-max-len? 
              (append 
                (get history device-data) 
                history-entry
              ) 
              u10
            )
          ),
          updated-at: now
        }
      )
    )
    (ok true)
  )
)

;; Transfers ownership of a device to a new principal
(define-public (transfer-device-ownership 
    (device-id uint) 
    (new-owner principal))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: device-id}) 
        ERR-DEVICE-NOT-FOUND))
      (now (get-next-timestamp))
    )
    (asserts! (is-valid-device-id device-id) ERR-DEVICE-NOT-FOUND)
    (asserts! 
      (has-device-access device-id tx-sender)
      ERR-UNAUTHORIZED
    )
    (asserts! 
      (not (is-eq (get owner device-data) new-owner))
      ERR-DUPLICATE-DEVICE
    )
    
    (map-set device-registry 
      {device-id: device-id}
      (merge device-data 
        {
          owner: new-owner,
          updated-at: now
        }
      )
    )
    (ok true)
  )
)

;; Authorizes a principal to issue certifications of a specific type
(define-public (approve-certifier 
    (certifier principal) 
    (cert-scope uint))
  (let
    (
      (now (get-next-timestamp))
    )
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-valid-cert-type cert-scope) ERR-INVALID-CERT-TYPE)
    (asserts! (is-valid-certifier certifier) ERR-INVALID-PRINCIPAL)
    
    (asserts! (is-some (some certifier)) ERR-INVALID-PRINCIPAL)
    (asserts! (> cert-scope u0) ERR-INVALID-CERT-TYPE)
    
    (map-set authorized-certifiers
      {certifier: certifier, cert-scope: cert-scope}
      {
        is-active: true,
        authorized-at: now,
        authorized-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Revokes certification authority from a principal
(define-public (revoke-certifier 
    (certifier principal) 
    (cert-scope uint))
  (let
    (
      (auth-record (unwrap!
        (map-get? authorized-certifiers
          {certifier: certifier, cert-scope: cert-scope})
        ERR-INVALID-PRINCIPAL
      ))
    )
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    
    (asserts! (is-some (some certifier)) ERR-INVALID-PRINCIPAL)
    (asserts! (> cert-scope u0) ERR-INVALID-CERT-TYPE)
    
    (map-set authorized-certifiers
      {certifier: certifier, cert-scope: cert-scope}
      (merge auth-record {is-active: false})
    )
    (ok true)
  )
)

;; Issues a compliance certification for a medical device
(define-public (grant-certification 
    (device-id uint) 
    (cert-type uint))
  (let
    (
      (now (get-next-timestamp))
    )
    (asserts! (is-valid-device-id device-id) ERR-DEVICE-NOT-FOUND)
    (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERT-TYPE)
    (asserts! 
      (can-certify tx-sender cert-type) 
      ERR-UNAUTHORIZED
    )
    
    (asserts! 
      (is-none 
        (map-get? certification-records 
          {device-id: device-id, cert-type: cert-type})
      )
      ERR-CERT-EXISTS
    )
    
    (map-set certification-records
      {device-id: device-id, cert-type: cert-type}
      {
        issued-by: tx-sender,
        issued-at: now,
        is-valid: true,
        expires-at: none
      }
    )
    (ok true)
  )
)

;; Revokes an existing compliance certification
(define-public (revoke-certification 
    (device-id uint) 
    (cert-type uint))
  (let
    (
      (cert-data (unwrap! 
        (map-get? certification-records 
          {device-id: device-id, cert-type: cert-type})
        ERR-CERT-NOT-FOUND
      ))
    )
    (asserts! (is-valid-device-id device-id) ERR-DEVICE-NOT-FOUND)
    (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERT-TYPE)
    (asserts! 
      (or
        (is-admin tx-sender)
        (is-eq (get issued-by cert-data) tx-sender)
      )
      ERR-UNAUTHORIZED
    )
    
    (map-set certification-records
      {device-id: device-id, cert-type: cert-type}
      (merge cert-data {is-valid: false})
    )
    (ok true)
  )
)

;; Checks if a device has a valid certification of the specified type
(define-read-only (check-certification-validity 
    (device-id uint) 
    (cert-type uint))
  (let
    (
      (cert-data (unwrap! 
        (map-get? certification-records 
          {device-id: device-id, cert-type: cert-type})
        ERR-CERT-NOT-FOUND
      ))
    )
    (ok (get is-valid cert-data))
  )
)

;; Retrieves the complete lifecycle history for a device
(define-read-only (retrieve-device-history (device-id uint))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: device-id}) 
        ERR-DEVICE-NOT-FOUND))
    )
    (ok (get history device-data))
  )
)

;; Returns the current lifecycle stage of a device
(define-read-only (get-device-stage (device-id uint))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: device-id}) 
        ERR-DEVICE-NOT-FOUND))
    )
    (ok (get current-stage device-data))
  )
)

;; Retrieves detailed information about a specific certification
(define-read-only (get-certification-info 
    (device-id uint) 
    (cert-type uint))
  (ok (map-get? certification-records 
    {device-id: device-id, cert-type: cert-type}))
)

;; Returns ownership and timing information for a device
(define-read-only (get-device-info (device-id uint))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: device-id}) 
        ERR-DEVICE-NOT-FOUND))
    )
    (ok {
      owner: (get owner device-data),
      registered-at: (get created-at device-data),
      updated-at: (get updated-at device-data)
    })
  )
)

;; Provides system-wide statistics and metadata
(define-read-only (get-system-info)
  (ok {
    total-registered-devices: (var-get total-devices),
    current-timestamp: (var-get timestamp-sequence),
    system-admin: (var-get admin-address)
  })
)

;; Checks the authorization status of a certifying authority
(define-read-only (get-certifier-status 
    (certifier principal) 
    (cert-scope uint))
  (ok (map-get? authorized-certifiers 
    {certifier: certifier, cert-scope: cert-scope}))
)
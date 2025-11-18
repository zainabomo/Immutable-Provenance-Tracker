;; Access Control Contract
;; Manages role-based access control and permission delegation
;; Supports multiple roles, permission management, and audit logging

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u4001))
(define-constant ERR-ROLE-NOT-FOUND (err u4002))
(define-constant ERR-ROLE-ALREADY-EXISTS (err u4003))
(define-constant ERR-INVALID-ROLE (err u4004))
(define-constant ERR-PERMISSION-NOT-FOUND (err u4005))
(define-constant ERR-INVALID-INPUT (err u4006))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u4007))

;; Role constants
(define-constant ROLE-ADMIN "admin")
(define-constant ROLE-VERIFIER "verifier")
(define-constant ROLE-JOURNALIST "journalist")
(define-constant ROLE-PUBLIC "public")

;; Permission constants
(define-constant PERMISSION-READ "read")
(define-constant PERMISSION-WRITE "write")
(define-constant PERMISSION-VERIFY "verify")
(define-constant PERMISSION-ADMIN "admin")

;; Data structures
(define-map user-roles
  { user: principal }
  {
    role: (string-ascii 32),
    assigned-at: uint,
    assigned-by: principal,
    active: bool
  }
)

;; Track permissions for each role
(define-map role-permissions
  { role: (string-ascii 32), permission: (string-ascii 32) }
  { granted: bool }
)

;; Track delegated permissions
(define-map delegated-permissions
  { delegator: principal, delegatee: principal, resource-id: (string-ascii 256) }
  {
    permission: (string-ascii 32),
    delegated-at: uint,
    expiry: (optional uint)
  }
)

;; Audit log for access events
(define-map audit-log
  { log-id: uint }
  {
    user: principal,
    action: (string-ascii 256),
    resource-id: (string-ascii 256),
    timestamp: uint,
    success: bool
  }
)

(define-data-var audit-log-count uint u0)
(define-data-var admin-count uint u0)

;; public functions

;; Initialize access control with admin
;; @param admin: Initial admin principal
;; @returns: ok/error result
(define-public (initialize-admin
  (admin principal)
)
  (begin
    ;; Can only be called once (when admin-count is 0)
    (asserts! (is-eq (var-get admin-count) u0) ERR-UNAUTHORIZED)
    
    ;; Assign admin role
    (map-set user-roles
      { user: admin }
      {
        role: ROLE-ADMIN,
        assigned-at: burn-block-height,
        assigned-by: tx-sender,
        active: true
      }
    )
    
    ;; Grant all permissions to admin role
    (map-set role-permissions { role: ROLE-ADMIN, permission: PERMISSION-READ } { granted: true })
    (map-set role-permissions { role: ROLE-ADMIN, permission: PERMISSION-WRITE } { granted: true })
    (map-set role-permissions { role: ROLE-ADMIN, permission: PERMISSION-VERIFY } { granted: true })
    (map-set role-permissions { role: ROLE-ADMIN, permission: PERMISSION-ADMIN } { granted: true })
    
    ;; Initialize default permissions for other roles
    (map-set role-permissions { role: ROLE-JOURNALIST, permission: PERMISSION-READ } { granted: true })
    (map-set role-permissions { role: ROLE-JOURNALIST, permission: PERMISSION-WRITE } { granted: true })
    (map-set role-permissions { role: ROLE-VERIFIER, permission: PERMISSION-READ } { granted: true })
    (map-set role-permissions { role: ROLE-VERIFIER, permission: PERMISSION-VERIFY } { granted: true })
    (map-set role-permissions { role: ROLE-PUBLIC, permission: PERMISSION-READ } { granted: true })
    
    ;; Increment admin count
    (var-set admin-count (+ (var-get admin-count) u1))
    
    (ok true)
  )
)

;; Assign a role to a user
;; @param user: User to assign role to
;; @param role: Role to assign
;; @returns: ok/error result
(define-public (assign-role
  (user principal)
  (role (string-ascii 32))
)
  (begin
    ;; Only admins can assign roles
    (asserts! (can-perform tx-sender PERMISSION-ADMIN) ERR-UNAUTHORIZED)
    
    ;; Validate role
    (asserts! (is-valid-role role) ERR-INVALID-ROLE)
    
    ;; Assign role
    (map-set user-roles
      { user: user }
      {
        role: role,
        assigned-at: burn-block-height,
        assigned-by: tx-sender,
        active: true
      }
    )
    
    ;; Log audit event
    (log-audit-event user (concat "assign-role-" role) "" true)
    
    (ok true)
  )
)

;; Revoke a user's role
;; @param user: User to revoke role from
;; @returns: ok/error result
(define-public (revoke-role
  (user principal)
)
  (let (
    (user-record (unwrap! (map-get? user-roles { user: user }) ERR-ROLE-NOT-FOUND))
  )
    ;; Only admins can revoke roles
    (asserts! (can-perform tx-sender PERMISSION-ADMIN) ERR-UNAUTHORIZED)
    
    ;; Deactivate role
    (map-set user-roles
      { user: user }
      (merge user-record { active: false })
    )
    
    ;; Log audit event
    (log-audit-event user "revoke-role" "" true)
    
    (ok true)
  )
)

;; Delegate a permission to another user for a specific resource
;; @param delegatee: User to delegate permission to
;; @param resource-id: Resource the permission applies to
;; @param permission: Permission to delegate
;; @param expiry-blocks: Optional blocks until delegation expires
;; @returns: ok/error result
(define-public (delegate-permission
  (delegatee principal)
  (resource-id (string-ascii 256))
  (permission (string-ascii 32))
  (expiry-blocks (optional uint))
)
  (begin
    ;; User must have the permission they want to delegate
    (asserts! (can-perform tx-sender permission) ERR-INSUFFICIENT-PERMISSIONS)
    
    ;; Validate inputs
    (asserts! (> (len resource-id) u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-permission permission) ERR-INVALID-INPUT)
    
    ;; Delegate permission
    (map-set delegated-permissions
      { delegator: tx-sender, delegatee: delegatee, resource-id: resource-id }
      {
        permission: permission,
        delegated-at: burn-block-height,
        expiry: (match expiry-blocks
          blocks (some (+ burn-block-height blocks))
          none
        )
      }
    )
    
    ;; Log audit event
    (log-audit-event delegatee (concat "delegate-permission-" permission) resource-id true)
    
    (ok true)
  )
)

;; Revoke a delegated permission
;; @param delegatee: User whose delegated permission to revoke
;; @param resource-id: Resource ID
;; @returns: ok/error result
(define-public (revoke-delegation
  (delegatee principal)
  (resource-id (string-ascii 256))
)
  (begin
    ;; Only the delegator or admins can revoke
    (asserts! (or
      (is-eq tx-sender delegatee)
      (can-perform tx-sender PERMISSION-ADMIN)
    ) ERR-UNAUTHORIZED)
    
    ;; Remove delegation
    (map-delete delegated-permissions
      { delegator: tx-sender, delegatee: delegatee, resource-id: resource-id }
    )
    
    ;; Log audit event
    (log-audit-event delegatee "revoke-delegation" resource-id true)
    
    (ok true)
  )
)

;; read only functions

;; Get user role
;; @param user: User to check
;; @returns: option of role or none
(define-read-only (get-user-role
  (user principal)
)
  (match (map-get? user-roles { user: user })
    user-record (if (get active user-record)
      (some (get role user-record))
      none
    )
    none
  )
)

;; Check if user has a specific permission
;; @param user: User to check
;; @param permission: Permission to verify
;; @returns: boolean indicating if user has permission
(define-read-only (has-permission
  (user principal)
  (permission (string-ascii 32))
)
  (can-perform user permission)
)

;; Check if permission exists for a role
;; @param role: Role to check
;; @param permission: Permission to verify
;; @returns: boolean indicating if role has permission
(define-read-only (role-has-permission
  (role (string-ascii 32))
  (permission (string-ascii 32))
)
  (match (map-get? role-permissions { role: role, permission: permission })
    perm (get granted perm)
    false
  )
)

;; Check if a delegation exists
;; @param delegator: Delegating user
;; @param delegatee: Delegated user
;; @param resource-id: Resource ID
;; @returns: option of delegated permission or none
(define-read-only (get-delegation
  (delegator principal)
  (delegatee principal)
  (resource-id (string-ascii 256))
)
  (map-get? delegated-permissions { delegator: delegator, delegatee: delegatee, resource-id: resource-id })
)

;; Get audit log entry
;; @param log-id: ID of log entry
;; @returns: option of audit log entry or none
(define-read-only (get-audit-log-entry
  (log-id uint)
)
  (map-get? audit-log { log-id: log-id })
)

;; Get total audit log count
;; @returns: uint count of audit log entries
(define-read-only (get-audit-log-count)
  (var-get audit-log-count)
)

;; private functions

;; Helper to check if user can perform an action
(define-private (can-perform
  (user principal)
  (permission (string-ascii 32))
)
  (match (map-get? user-roles { user: user })
    user-record
      (if (get active user-record)
        (role-has-permission (get role user-record) permission)
        false
      )
    false
  )
)

;; Helper to validate role
(define-private (is-valid-role
  (role (string-ascii 32))
)
  (or
    (is-eq role ROLE-ADMIN)
    (or
      (is-eq role ROLE-VERIFIER)
      (or
        (is-eq role ROLE-JOURNALIST)
        (is-eq role ROLE-PUBLIC)
      )
    )
  )
)

;; Helper to validate permission
(define-private (is-valid-permission
  (permission (string-ascii 32))
)
  (or
    (is-eq permission PERMISSION-READ)
    (or
      (is-eq permission PERMISSION-WRITE)
      (or
        (is-eq permission PERMISSION-VERIFY)
        (is-eq permission PERMISSION-ADMIN)
      )
    )
  )
)

;; Helper to log audit event
(define-private (log-audit-event
  (user principal)
  (action (string-ascii 256))
  (resource-id (string-ascii 256))
  (success bool)
)
  (let ((current-count (var-get audit-log-count)))
    (map-set audit-log
      { log-id: current-count }
      {
        user: user,
        action: action,
        resource-id: resource-id,
        timestamp: burn-block-height,
        success: success
      }
    )
    (var-set audit-log-count (+ current-count u1))
  )
)


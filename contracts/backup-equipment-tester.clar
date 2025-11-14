;; Clinical Laboratory Critical Equipment Backup Testing System
;; Manages backup analyzer testing, emergency procedures, and personnel training

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-equipment (err u105))
(define-constant err-expired-certification (err u106))
(define-constant err-test-failed (err u107))

;; Data Variables
(define-data-var equipment-count uint u0)
(define-data-var test-count uint u0)
(define-data-var training-count uint u0)
(define-data-var procedure-count uint u0)
(define-data-var certification-count uint u0)

;; Equipment Types
(define-constant equipment-type-primary "primary")
(define-constant equipment-type-backup "backup")

;; Equipment Status
(define-constant status-operational "operational")
(define-constant status-maintenance "maintenance")
(define-constant status-calibration "calibration")
(define-constant status-offline "offline")
(define-constant status-ready "ready")

;; Data Maps

;; Equipment Registry
(define-map equipment
  { equipment-id: (string-ascii 50) }
  {
    equipment-type: (string-ascii 20),
    classification: (string-ascii 20),
    manufacturer: (string-ascii 100),
    model: (string-ascii 100),
    serial-number: (string-ascii 100),
    installation-date: uint,
    last-calibration: uint,
    status: (string-ascii 20),
    readiness-level: uint,
    linked-backup: (optional (string-ascii 50)),
    registered-by: principal,
    registered-at: uint
  }
)

;; Test Records
(define-map tests
  { test-id: uint }
  {
    equipment-id: (string-ascii 50),
    test-type: (string-ascii 50),
    test-date: uint,
    performed-by: principal,
    test-passed: bool,
    test-results: (string-ascii 500),
    qc-data: (string-ascii 200),
    follow-up-required: bool,
    follow-up-notes: (string-ascii 300),
    approved-by: (optional principal),
    approval-date: (optional uint)
  }
)

;; Personnel Registry
(define-map personnel
  { staff-id: principal }
  {
    full-name: (string-ascii 100),
    position: (string-ascii 100),
    department: (string-ascii 100),
    hire-date: uint,
    emergency-role: (string-ascii 100),
    is-active: bool,
    last-training: uint,
    registered-by: principal
  }
)

;; Training Sessions
(define-map training-sessions
  { training-id: uint }
  {
    course-name: (string-ascii 200),
    training-date: uint,
    instructor: principal,
    participant: principal,
    duration-hours: uint,
    completed: bool,
    score: uint,
    competency-achieved: bool,
    notes: (string-ascii 300)
  }
)

;; Certifications
(define-map certifications
  { cert-id: uint }
  {
    staff-id: principal,
    certification-name: (string-ascii 200),
    issue-date: uint,
    expiration-date: uint,
    issuing-authority: principal,
    is-valid: bool,
    renewal-required: bool
  }
)

;; Emergency Procedures
(define-map procedures
  { procedure-id: uint }
  {
    procedure-name: (string-ascii 200),
    version: (string-ascii 20),
    description: (string-ascii 500),
    last-review-date: uint,
    next-review-date: uint,
    approval-authority: principal,
    validation-status: (string-ascii 20),
    equipment-required: (string-ascii 200),
    personnel-required: uint
  }
)

;; Equipment Test Schedule
(define-map test-schedules
  { equipment-id: (string-ascii 50), schedule-id: uint }
  {
    test-frequency-days: uint,
    last-test-date: uint,
    next-test-date: uint,
    test-type: (string-ascii 50),
    responsible-party: principal,
    is-overdue: bool
  }
)

;; Public Functions

;; Equipment Management
(define-public (register-equipment
  (equipment-id (string-ascii 50))
  (equipment-type (string-ascii 20))
  (classification (string-ascii 20))
  (manufacturer (string-ascii 100))
  (model (string-ascii 100))
  (serial-number (string-ascii 100)))
  (let
    (
      (new-equipment-count (+ (var-get equipment-count) u1))
    )
    (asserts! (is-none (map-get? equipment { equipment-id: equipment-id })) err-already-exists)
    (map-set equipment
      { equipment-id: equipment-id }
      {
        equipment-type: equipment-type,
        classification: classification,
        manufacturer: manufacturer,
        model: model,
        serial-number: serial-number,
        installation-date: block-height,
        last-calibration: block-height,
        status: status-operational,
        readiness-level: u100,
        linked-backup: none,
        registered-by: tx-sender,
        registered-at: block-height
      }
    )
    (var-set equipment-count new-equipment-count)
    (ok new-equipment-count)
  )
)

(define-public (update-equipment-status
  (equipment-id (string-ascii 50))
  (new-status (string-ascii 20))
  (readiness-level uint))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) err-not-found))
    )
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equipment-data { status: new-status, readiness-level: readiness-level })
    )
    (ok true)
  )
)

(define-public (link-backup-equipment
  (primary-id (string-ascii 50))
  (backup-id (string-ascii 50)))
  (let
    (
      (primary-equipment (unwrap! (map-get? equipment { equipment-id: primary-id }) err-not-found))
      (backup-equipment (unwrap! (map-get? equipment { equipment-id: backup-id }) err-not-found))
    )
    (asserts! (is-eq (get classification backup-equipment) equipment-type-backup) err-invalid-equipment)
    (map-set equipment
      { equipment-id: primary-id }
      (merge primary-equipment { linked-backup: (some backup-id) })
    )
    (ok true)
  )
)

;; Testing Functions
(define-public (schedule-backup-test
  (equipment-id (string-ascii 50))
  (test-date uint)
  (test-type (string-ascii 50))
  (responsible-party principal))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) err-not-found))
      (schedule-id (var-get test-count))
    )
    (map-set test-schedules
      { equipment-id: equipment-id, schedule-id: schedule-id }
      {
        test-frequency-days: u90,
        last-test-date: block-height,
        next-test-date: test-date,
        test-type: test-type,
        responsible-party: responsible-party,
        is-overdue: false
      }
    )
    (ok schedule-id)
  )
)

(define-public (record-test-results
  (equipment-id (string-ascii 50))
  (test-type (string-ascii 50))
  (test-passed bool)
  (test-results (string-ascii 500))
  (qc-data (string-ascii 200))
  (follow-up-required bool)
  (follow-up-notes (string-ascii 300)))
  (let
    (
      (test-id (+ (var-get test-count) u1))
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) err-not-found))
    )
    (map-set tests
      { test-id: test-id }
      {
        equipment-id: equipment-id,
        test-type: test-type,
        test-date: block-height,
        performed-by: tx-sender,
        test-passed: test-passed,
        test-results: test-results,
        qc-data: qc-data,
        follow-up-required: follow-up-required,
        follow-up-notes: follow-up-notes,
        approved-by: none,
        approval-date: none
      }
    )
    (var-set test-count test-id)
    (if test-passed
      (map-set equipment
        { equipment-id: equipment-id }
        (merge equipment-data { status: status-ready, readiness-level: u100 })
      )
      (map-set equipment
        { equipment-id: equipment-id }
        (merge equipment-data { status: status-maintenance, readiness-level: u0 })
      )
    )
    (ok test-id)
  )
)

(define-public (approve-test-results
  (test-id uint))
  (let
    (
      (test-data (unwrap! (map-get? tests { test-id: test-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set tests
      { test-id: test-id }
      (merge test-data { approved-by: (some tx-sender), approval-date: (some block-height) })
    )
    (ok true)
  )
)

;; Personnel Management
(define-public (register-personnel
  (staff-id principal)
  (full-name (string-ascii 100))
  (position (string-ascii 100))
  (department (string-ascii 100))
  (emergency-role (string-ascii 100)))
  (begin
    (asserts! (is-none (map-get? personnel { staff-id: staff-id })) err-already-exists)
    (map-set personnel
      { staff-id: staff-id }
      {
        full-name: full-name,
        position: position,
        department: department,
        hire-date: block-height,
        emergency-role: emergency-role,
        is-active: true,
        last-training: u0,
        registered-by: tx-sender
      }
    )
    (ok true)
  )
)

(define-public (update-personnel-status
  (staff-id principal)
  (is-active bool))
  (let
    (
      (personnel-data (unwrap! (map-get? personnel { staff-id: staff-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set personnel
      { staff-id: staff-id }
      (merge personnel-data { is-active: is-active })
    )
    (ok true)
  )
)

;; Training Management
(define-public (schedule-training
  (course-name (string-ascii 200))
  (training-date uint)
  (participant principal)
  (duration-hours uint))
  (let
    (
      (training-id (+ (var-get training-count) u1))
      (personnel-data (unwrap! (map-get? personnel { staff-id: participant }) err-not-found))
    )
    (map-set training-sessions
      { training-id: training-id }
      {
        course-name: course-name,
        training-date: training-date,
        instructor: tx-sender,
        participant: participant,
        duration-hours: duration-hours,
        completed: false,
        score: u0,
        competency-achieved: false,
        notes: ""
      }
    )
    (var-set training-count training-id)
    (ok training-id)
  )
)

(define-public (record-training-completion
  (training-id uint)
  (score uint)
  (competency-achieved bool)
  (notes (string-ascii 300)))
  (let
    (
      (training-data (unwrap! (map-get? training-sessions { training-id: training-id }) err-not-found))
      (participant (get participant training-data))
      (personnel-data (unwrap! (map-get? personnel { staff-id: participant }) err-not-found))
    )
    (map-set training-sessions
      { training-id: training-id }
      (merge training-data {
        completed: true,
        score: score,
        competency-achieved: competency-achieved,
        notes: notes
      })
    )
    (map-set personnel
      { staff-id: participant }
      (merge personnel-data { last-training: block-height })
    )
    (ok true)
  )
)

;; Certification Management
(define-public (issue-certification
  (staff-id principal)
  (certification-name (string-ascii 200))
  (expiration-date uint))
  (let
    (
      (cert-id (+ (var-get certification-count) u1))
      (personnel-data (unwrap! (map-get? personnel { staff-id: staff-id }) err-not-found))
    )
    (asserts! (get is-active personnel-data) err-unauthorized)
    (map-set certifications
      { cert-id: cert-id }
      {
        staff-id: staff-id,
        certification-name: certification-name,
        issue-date: block-height,
        expiration-date: expiration-date,
        issuing-authority: tx-sender,
        is-valid: true,
        renewal-required: false
      }
    )
    (var-set certification-count cert-id)
    (ok cert-id)
  )
)

(define-public (revoke-certification
  (cert-id uint))
  (let
    (
      (cert-data (unwrap! (map-get? certifications { cert-id: cert-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set certifications
      { cert-id: cert-id }
      (merge cert-data { is-valid: false })
    )
    (ok true)
  )
)

;; Procedure Management
(define-public (create-emergency-procedure
  (procedure-name (string-ascii 200))
  (version (string-ascii 20))
  (description (string-ascii 500))
  (next-review-date uint)
  (equipment-required (string-ascii 200))
  (personnel-required uint))
  (let
    (
      (procedure-id (+ (var-get procedure-count) u1))
    )
    (map-set procedures
      { procedure-id: procedure-id }
      {
        procedure-name: procedure-name,
        version: version,
        description: description,
        last-review-date: block-height,
        next-review-date: next-review-date,
        approval-authority: tx-sender,
        validation-status: "pending",
        equipment-required: equipment-required,
        personnel-required: personnel-required
      }
    )
    (var-set procedure-count procedure-id)
    (ok procedure-id)
  )
)

(define-public (validate-emergency-procedure
  (procedure-id uint)
  (validation-status (string-ascii 20)))
  (let
    (
      (procedure-data (unwrap! (map-get? procedures { procedure-id: procedure-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set procedures
      { procedure-id: procedure-id }
      (merge procedure-data { validation-status: validation-status })
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-equipment-details (equipment-id (string-ascii 50)))
  (ok (map-get? equipment { equipment-id: equipment-id }))
)

(define-read-only (get-test-details (test-id uint))
  (ok (map-get? tests { test-id: test-id }))
)

(define-read-only (get-personnel-info (staff-id principal))
  (ok (map-get? personnel { staff-id: staff-id }))
)

(define-read-only (get-training-session (training-id uint))
  (ok (map-get? training-sessions { training-id: training-id }))
)

(define-read-only (get-certification (cert-id uint))
  (ok (map-get? certifications { cert-id: cert-id }))
)

(define-read-only (get-procedure (procedure-id uint))
  (ok (map-get? procedures { procedure-id: procedure-id }))
)

(define-read-only (get-test-schedule (equipment-id (string-ascii 50)) (schedule-id uint))
  (ok (map-get? test-schedules { equipment-id: equipment-id, schedule-id: schedule-id }))
)

(define-read-only (get-equipment-count)
  (ok (var-get equipment-count))
)

(define-read-only (get-test-count)
  (ok (var-get test-count))
)

(define-read-only (get-training-count)
  (ok (var-get training-count))
)

(define-read-only (get-certification-count)
  (ok (var-get certification-count))
)

(define-read-only (get-procedure-count)
  (ok (var-get procedure-count))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)


;; title: backup-equipment-tester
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


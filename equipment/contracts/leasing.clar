;; Industrial Equipment Leasing Smart Contract
;; Manages equipment leasing, payments, deposits, and maintenance tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-params (err u104))
(define-constant err-lease-active (err u105))
(define-constant err-lease-inactive (err u106))
(define-constant err-payment-failed (err u107))
(define-constant err-overdue (err u108))
(define-constant err-insufficient-deposit (err u109))

;; Data Variables
(define-data-var equipment-nonce uint u0)
(define-data-var lease-nonce uint u0)

;; Equipment Data Map
(define-map equipment
  { equipment-id: uint }
  {
    owner: principal,
    name: (string-ascii 50),
    category: (string-ascii 30),
    daily-rate: uint,
    deposit-amount: uint,
    is-available: bool,
    condition: (string-ascii 20),
    last-maintenance: uint
  }
)

;; Lease Agreement Map
(define-map leases
  { lease-id: uint }
  {
    equipment-id: uint,
    lessor: principal,
    lessee: principal,
    start-block: uint,
    end-block: uint,
    daily-rate: uint,
    deposit-paid: uint,
    total-paid: uint,
    is-active: bool,
    last-payment-block: uint
  }
)

;; Payment History Map
(define-map payments
  { lease-id: uint, payment-id: uint }
  {
    amount: uint,
    block-height: uint,
    payment-type: (string-ascii 20)
  }
)

(define-map payment-count { lease-id: uint } { count: uint })

;; Maintenance Records
(define-map maintenance-records
  { equipment-id: uint, record-id: uint }
  {
    performed-by: principal,
    description: (string-ascii 100),
    cost: uint,
    block-height: uint
  }
)

(define-map maintenance-count { equipment-id: uint } { count: uint })

;; Read-only functions
(define-read-only (get-equipment (equipment-id uint))
  (map-get? equipment { equipment-id: equipment-id })
)

(define-read-only (get-lease (lease-id uint))
  (map-get? leases { lease-id: lease-id })
)

(define-read-only (get-payment (lease-id uint) (payment-id uint))
  (map-get? payments { lease-id: lease-id, payment-id: payment-id })
)

(define-read-only (get-maintenance (equipment-id uint) (record-id uint))
  (map-get? maintenance-records { equipment-id: equipment-id, record-id: record-id })
)

(define-read-only (calculate-lease-cost (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease-data
      (let
        (
          (blocks-elapsed (- block-height (get last-payment-block lease-data)))
          (daily-blocks u144)
          (days-elapsed (/ blocks-elapsed daily-blocks))
          (amount-due (* days-elapsed (get daily-rate lease-data)))
        )
        (ok amount-due)
      )
    err-not-found
  )
)

(define-read-only (is-lease-overdue (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease-data
      (let
        (
          (blocks-since-payment (- block-height (get last-payment-block lease-data)))
          (grace-period u288)
        )
        (ok (> blocks-since-payment grace-period))
      )
    err-not-found
  )
)

;; Public functions

;; Register new equipment
(define-public (register-equipment 
  (name (string-ascii 50))
  (category (string-ascii 30))
  (daily-rate uint)
  (deposit-amount uint)
  (condition (string-ascii 20)))
  (let
    (
      (equipment-id (+ (var-get equipment-nonce) u1))
    )
    (asserts! (> daily-rate u0) err-invalid-params)
    (asserts! (> deposit-amount u0) err-invalid-params)
    (map-set equipment
      { equipment-id: equipment-id }
      {
        owner: tx-sender,
        name: name,
        category: category,
        daily-rate: daily-rate,
        deposit-amount: deposit-amount,
        is-available: true,
        condition: condition,
        last-maintenance: block-height
      }
    )
    (var-set equipment-nonce equipment-id)
    (ok equipment-id)
  )
)

;; Create lease agreement
(define-public (create-lease (equipment-id uint) (duration-blocks uint))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) err-not-found))
      (lease-id (+ (var-get lease-nonce) u1))
      (deposit (get deposit-amount equipment-data))
    )
    (asserts! (get is-available equipment-data) err-lease-active)
    (asserts! (> duration-blocks u0) err-invalid-params)
    (try! (stx-transfer? deposit tx-sender (get owner equipment-data)))
    (map-set leases
      { lease-id: lease-id }
      {
        equipment-id: equipment-id,
        lessor: (get owner equipment-data),
        lessee: tx-sender,
        start-block: block-height,
        end-block: (+ block-height duration-blocks),
        daily-rate: (get daily-rate equipment-data),
        deposit-paid: deposit,
        total-paid: u0,
        is-active: true,
        last-payment-block: block-height
      }
    )
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equipment-data { is-available: false })
    )
    (var-set lease-nonce lease-id)
    (ok lease-id)
  )
)

;; Make lease payment
(define-public (make-payment (lease-id uint) (amount uint))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (payment-id (default-to u0 (get count (map-get? payment-count { lease-id: lease-id }))))
      (new-payment-id (+ payment-id u1))
    )
    (asserts! (get is-active lease-data) err-lease-inactive)
    (asserts! (is-eq tx-sender (get lessee lease-data)) err-unauthorized)
    (asserts! (> amount u0) err-invalid-params)
    (try! (stx-transfer? amount tx-sender (get lessor lease-data)))
    (map-set payments
      { lease-id: lease-id, payment-id: new-payment-id }
      {
        amount: amount,
        block-height: block-height,
        payment-type: "rental"
      }
    )
    (map-set payment-count { lease-id: lease-id } { count: new-payment-id })
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data {
        total-paid: (+ (get total-paid lease-data) amount),
        last-payment-block: block-height
      })
    )
    (ok true)
  )
)

;; End lease and return deposit
(define-public (end-lease (lease-id uint))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (equipment-data (unwrap! (map-get? equipment { equipment-id: (get equipment-id lease-data) }) err-not-found))
      (is-overdue (unwrap! (is-lease-overdue lease-id) err-not-found))
    )
    (asserts! (get is-active lease-data) err-lease-inactive)
    (asserts! (or (is-eq tx-sender (get lessee lease-data)) (is-eq tx-sender (get lessor lease-data))) err-unauthorized)
    (asserts! (not is-overdue) err-overdue)
    (try! (as-contract (stx-transfer? (get deposit-paid lease-data) (get lessor lease-data) (get lessee lease-data))))
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data { is-active: false })
    )
    (map-set equipment
      { equipment-id: (get equipment-id lease-data) }
      (merge equipment-data { is-available: true })
    )
    (ok true)
  )
)

;; Record maintenance
(define-public (record-maintenance 
  (equipment-id uint)
  (description (string-ascii 100))
  (cost uint))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) err-not-found))
      (record-id (default-to u0 (get count (map-get? maintenance-count { equipment-id: equipment-id }))))
      (new-record-id (+ record-id u1))
    )
    (asserts! (is-eq tx-sender (get owner equipment-data)) err-unauthorized)
    (map-set maintenance-records
      { equipment-id: equipment-id, record-id: new-record-id }
      {
        performed-by: tx-sender,
        description: description,
        cost: cost,
        block-height: block-height
      }
    )
    (map-set maintenance-count { equipment-id: equipment-id } { count: new-record-id })
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equipment-data { last-maintenance: block-height })
    )
    (ok new-record-id)
  )
)

;; Update equipment availability
(define-public (update-availability (equipment-id uint) (available bool))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner equipment-data)) err-unauthorized)
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equipment-data { is-available: available })
    )
    (ok true)
  )
)

;; Update daily rate
(define-public (update-daily-rate (equipment-id uint) (new-rate uint))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner equipment-data)) err-unauthorized)
    (asserts! (> new-rate u0) err-invalid-params)
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equipment-data { daily-rate: new-rate })
    )
    (ok true)
  )
)
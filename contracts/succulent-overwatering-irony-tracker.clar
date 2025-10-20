;; title: succulent-overwatering-irony-tracker
;; version: 1.0.0
;; summary: Documents the death of 'easy care' plants through excessive attention and care apps
;; description: Tracks the ironic demise of supposedly drought-resistant succulents due to overzealous watering

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PLANT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PLANT-TYPE (err u102))
(define-constant ERR-PLANT-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-CARE-APP (err u104))
(define-constant ERR-NEGATIVE-VALUE (err u105))
(define-constant ERR-PLANT-STILL-ALIVE (err u106))
(define-constant ERR-EXCESSIVE-GUILT (err u107))

(define-constant MAX-PLANT-NAME-LENGTH u50)
(define-constant MAX-CARE-APPS u10)
(define-constant IRONY-MULTIPLIER u3)
(define-constant GUILT-THRESHOLD u100)

;; data vars
(define-data-var next-plant-id uint u1)
(define-data-var total-casualties uint u0)
(define-data-var global-irony-score uint u0)
(define-data-var contract-active bool true)

;; data maps
(define-map plant-registry
    {plant-id: uint}
    {
        owner: principal,
        plant-name: (string-ascii 50),
        plant-type: (string-ascii 30),
        purchase-date: uint,
        death-date: (optional uint),
        watering-frequency: uint,
        care-apps-count: uint,
        is-succulent: bool,
        irony-score: uint,
        guilt-level: uint
    }
)

(define-map user-statistics
    {user: principal}
    {
        total-plants: uint,
        total-casualties: uint,
        succulent-casualties: uint,
        total-irony-score: uint,
        guilt-accumulation: uint,
        research-credits: uint,
        prevention-warnings: uint
    }
)

(define-map care-app-usage
    {plant-id: uint, app-name: (string-ascii 30)}
    {
        usage-frequency: uint,
        notifications-per-day: uint,
        contributed-to-death: bool
    }
)

(define-map irony-incidents
    {incident-id: uint}
    {
        plant-id: uint,
        incident-type: (string-ascii 50),
        irony-description: (string-ascii 100),
        severity: uint,
        timestamp: uint
    }
)

;; public functions

;; Register a new plant with care tracking
(define-public (register-plant 
    (plant-name (string-ascii 50)) 
    (plant-type (string-ascii 30)) 
    (is-succulent bool)
    (care-apps-count uint))
    (let 
        (
            (plant-id (var-get next-plant-id))
            (current-block stacks-block-height)
        )
        (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
        (asserts! (<= (len plant-name) MAX-PLANT-NAME-LENGTH) ERR-INVALID-PLANT-TYPE)
        (asserts! (<= care-apps-count MAX-CARE-APPS) ERR-INVALID-CARE-APP)
        
        ;; Create plant registry entry
        (map-set plant-registry
            {plant-id: plant-id}
            {
                owner: tx-sender,
                plant-name: plant-name,
                plant-type: plant-type,
                purchase-date: current-block,
                death-date: none,
                watering-frequency: u0,
                care-apps-count: care-apps-count,
                is-succulent: is-succulent,
                irony-score: u0,
                guilt-level: u0
            }
        )
        
        ;; Update user statistics
        (try! (update-user-stats tx-sender plant-id false))
        
        ;; Increment plant ID counter
        (var-set next-plant-id (+ plant-id u1))
        
        (ok plant-id)
    )
)

;; Record plant death with irony tracking
(define-public (record-plant-death
    (plant-id uint)
    (watering-frequency uint)
    (cause-of-death (string-ascii 50)))
    (let
        (
            (plant-data (unwrap! (map-get? plant-registry {plant-id: plant-id}) ERR-PLANT-NOT-FOUND))
            (current-block stacks-block-height)
        )
        (asserts! (is-eq (get owner plant-data) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (get death-date plant-data)) ERR-PLANT-STILL-ALIVE)
        
        (let
            (
                (is-succulent (get is-succulent plant-data))
                (care-apps (get care-apps-count plant-data))
                (irony-calculation (calculate-irony-score is-succulent watering-frequency care-apps))
                (guilt-calculation (calculate-guilt-level watering-frequency care-apps))
            )
            
            ;; Update plant registry with death information
            (map-set plant-registry
                {plant-id: plant-id}
                (merge plant-data {
                    death-date: (some current-block),
                    watering-frequency: watering-frequency,
                    irony-score: irony-calculation,
                    guilt-level: guilt-calculation
                })
            )
            
            ;; Record irony incident if applicable
            (if (and is-succulent (> watering-frequency u7))
                (record-irony-incident plant-id "excessive-succulent-watering" watering-frequency)
                true
            )
            
            ;; Update global statistics
            (var-set total-casualties (+ (var-get total-casualties) u1))
            (var-set global-irony-score (+ (var-get global-irony-score) irony-calculation))
            
            ;; Update user statistics
            (try! (update-user-stats tx-sender plant-id true))
            
            (ok {irony-score: irony-calculation, guilt-level: guilt-calculation})
        )
    )
)

;; Add care app usage tracking
(define-public (track-care-app-usage
    (plant-id uint)
    (app-name (string-ascii 30))
    (usage-frequency uint)
    (notifications-per-day uint))
    (let
        (
            (plant-data (unwrap! (map-get? plant-registry {plant-id: plant-id}) ERR-PLANT-NOT-FOUND))
        )
        (asserts! (is-eq (get owner plant-data) tx-sender) ERR-NOT-AUTHORIZED)
        
        (map-set care-app-usage
            {plant-id: plant-id, app-name: app-name}
            {
                usage-frequency: usage-frequency,
                notifications-per-day: notifications-per-day,
                contributed-to-death: (and (> notifications-per-day u5) (is-some (get death-date plant-data)))
            }
        )
        
        (ok true)
    )
)

;; Convert guilt into research credits
(define-public (convert-guilt-to-research (plant-id uint))
    (let
        (
            (plant-data (unwrap! (map-get? plant-registry {plant-id: plant-id}) ERR-PLANT-NOT-FOUND))
            (user-stats (default-to 
                {total-plants: u0, total-casualties: u0, succulent-casualties: u0, 
                 total-irony-score: u0, guilt-accumulation: u0, research-credits: u0, prevention-warnings: u0}
                (map-get? user-statistics {user: tx-sender})))
        )
        (asserts! (is-eq (get owner plant-data) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-some (get death-date plant-data)) ERR-PLANT-STILL-ALIVE)
        (asserts! (> (get guilt-level plant-data) u0) ERR-EXCESSIVE-GUILT)
        
        (let
            (
                (guilt-amount (get guilt-level plant-data))
                (research-conversion (/ (* guilt-amount IRONY-MULTIPLIER) u2))
                (updated-stats (merge user-stats {
                    research-credits: (+ (get research-credits user-stats) research-conversion)
                }))
            )
            
            (map-set user-statistics {user: tx-sender} updated-stats)
            
            ;; Reset guilt level for this plant
            (map-set plant-registry
                {plant-id: plant-id}
                (merge plant-data {guilt-level: u0})
            )
            
            (ok research-conversion)
        )
    )
)

;; read only functions

;; Get plant information
(define-read-only (get-plant-info (plant-id uint))
    (map-get? plant-registry {plant-id: plant-id})
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
    (map-get? user-statistics {user: user})
)

;; Get global statistics
(define-read-only (get-global-stats)
    {
        total-casualties: (var-get total-casualties),
        global-irony-score: (var-get global-irony-score),
        next-plant-id: (var-get next-plant-id),
        contract-active: (var-get contract-active)
    }
)

;; Calculate prevention warning score
(define-read-only (calculate-prevention-warning (user principal))
    (let
        (
            (stats (default-to 
                {total-plants: u0, total-casualties: u0, succulent-casualties: u0, 
                 total-irony-score: u0, guilt-accumulation: u0, research-credits: u0, prevention-warnings: u0}
                (map-get? user-statistics {user: user})))
        )
        (if (> (get total-plants stats) u0)
            (let
                (
                    (casualty-rate (/ (* (get total-casualties stats) u100) (get total-plants stats)))
                    (irony-per-plant (if (> (get total-casualties stats) u0)
                                     (/ (get total-irony-score stats) (get total-casualties stats))
                                     u0))
                )
                {
                    casualty-percentage: casualty-rate,
                    average-irony-score: irony-per-plant,
                    should-prevent-purchase: (> casualty-rate u75),
                    research-credits-available: (get research-credits stats)
                }
            )
            {casualty-percentage: u0, average-irony-score: u0, should-prevent-purchase: false, research-credits-available: u0}
        )
    )
)

;; Get care app impact analysis
(define-read-only (get-care-app-impact (plant-id uint) (app-name (string-ascii 30)))
    (map-get? care-app-usage {plant-id: plant-id, app-name: app-name})
)

;; private functions

;; Calculate irony score based on plant type and care level
(define-private (calculate-irony-score (is-succulent bool) (watering-frequency uint) (care-apps uint))
    (let
        (
            (base-irony (if is-succulent
                        (* watering-frequency IRONY-MULTIPLIER)
                        watering-frequency))
            (app-multiplier (+ u1 (/ care-apps u2)))
        )
        (* base-irony app-multiplier)
    )
)

;; Calculate guilt level
(define-private (calculate-guilt-level (watering-frequency uint) (care-apps uint))
    (let
        (
            (care-effort (* watering-frequency care-apps))
            (guilt-factor (if (> care-effort u20) u3 u1))
        )
        (* care-effort guilt-factor)
    )
)

;; Update user statistics
(define-private (update-user-stats (user principal) (plant-id uint) (is-death bool))
    (let
        (
            (current-stats (default-to 
                {total-plants: u0, total-casualties: u0, succulent-casualties: u0, 
                 total-irony-score: u0, guilt-accumulation: u0, research-credits: u0, prevention-warnings: u0}
                (map-get? user-statistics {user: user})))
            (plant-data (unwrap! (map-get? plant-registry {plant-id: plant-id}) ERR-PLANT-NOT-FOUND))
        )
        (if is-death
            (let
                (
                    (updated-stats (merge current-stats {
                        total-casualties: (+ (get total-casualties current-stats) u1),
                        succulent-casualties: (+ (get succulent-casualties current-stats) 
                                               (if (get is-succulent plant-data) u1 u0)),
                        total-irony-score: (+ (get total-irony-score current-stats) (get irony-score plant-data)),
                        guilt-accumulation: (+ (get guilt-accumulation current-stats) (get guilt-level plant-data))
                    }))
                )
                (map-set user-statistics {user: user} updated-stats)
            )
            (let
                (
                    (updated-stats (merge current-stats {
                        total-plants: (+ (get total-plants current-stats) u1)
                    }))
                )
                (map-set user-statistics {user: user} updated-stats)
            )
        )
        (ok true)
    )
)

;; Record irony incident
(define-private (record-irony-incident (plant-id uint) (incident-type (string-ascii 50)) (severity uint))
    (let
        (
            (incident-id (var-get next-plant-id)) ;; Reuse counter for simplicity
            (current-block stacks-block-height)
            (description (if (is-eq incident-type "excessive-succulent-watering")
                         "Succulent drowned by loving care"
                         "Unknown ironic plant death"))
        )
        (map-set irony-incidents
            {incident-id: incident-id}
            {
                plant-id: plant-id,
                incident-type: incident-type,
                irony-description: description,
                severity: severity,
                timestamp: current-block
            }
        )
        true
    )
)

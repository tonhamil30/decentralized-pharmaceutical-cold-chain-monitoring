;; Temperature Monitoring System Smart Contract
;; Monitors pharmaceutical cold chain temperature and environmental conditions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-input (err u102))
(define-constant err-temperature-breach (err u103))
(define-constant err-sensor-inactive (err u104))

;; Data Variables
(define-data-var shipment-id-nonce uint u0)
(define-data-var sensor-id-nonce uint u0)
(define-data-var reading-id-nonce uint u0)
(define-data-var total-breaches uint u0)

;; Data Maps

;; Pharmaceutical Shipments
(define-map pharmaceutical-shipments
  { shipment-id: uint }
  {
    drug-name: (string-ascii 64),
    batch-number: (string-ascii 32),
    manufacturer: (string-ascii 64),
    quantity: uint,
    unit-type: (string-ascii 16),
    target-temp-min: int,
    target-temp-max: int,
    target-humidity-min: uint,
    target-humidity-max: uint,
    shipment-start: uint,
    estimated-arrival: uint,
    actual-arrival: uint,
    origin-location: (string-ascii 64),
    destination-location: (string-ascii 64),
    current-status: (string-ascii 32),
    quality-status: (string-ascii 32),
    created-at: uint
  }
)

;; IoT Sensors
(define-map iot-sensors
  { sensor-id: uint }
  {
    sensor-type: (string-ascii 32),
    shipment-id: uint,
    location: (string-ascii 64),
    calibration-date: uint,
    battery-level: uint,
    status: (string-ascii 16),
    last-reading: uint,
    readings-count: uint,
    accuracy-rating: uint
  }
)

;; Temperature and Environmental Readings
(define-map environmental-readings
  { reading-id: uint }
  {
    sensor-id: uint,
    shipment-id: uint,
    timestamp: uint,
    temperature: int,
    humidity: uint,
    light-exposure: uint,
    vibration-level: uint,
    gps-latitude: (string-ascii 16),
    gps-longitude: (string-ascii 16),
    breach-detected: bool,
    quality-impact: uint
  }
)

;; Temperature Breach Events
(define-map temperature-breaches
  { breach-id: uint }
  {
    shipment-id: uint,
    sensor-id: uint,
    breach-type: (string-ascii 32),
    severity: uint,
    start-time: uint,
    end-time: uint,
    duration-minutes: uint,
    temperature-deviation: int,
    quality-impact-score: uint,
    corrective-action: (string-ascii 128),
    resolved: bool
  }
)

;; Quality Assessment
(define-map quality-assessments
  { shipment-id: uint }
  {
    total-breaches: uint,
    total-breach-duration: uint,
    max-temperature-deviation: int,
    min-temperature-deviation: int,
    overall-quality-score: uint,
    efficacy-impact: uint,
    regulatory-compliance: bool,
    recommendation: (string-ascii 64),
    assessment-date: uint
  }
)

;; Sensor Calibration Records
(define-map sensor-calibrations
  { sensor-id: uint, calibration-id: uint }
  {
    calibrated-by: principal,
    calibration-date: uint,
    reference-temperature: int,
    sensor-reading: int,
    deviation: int,
    accuracy-score: uint,
    passed: bool,
    next-calibration-due: uint
  }
)

;; Helper Functions

;; Generate next shipment ID
(define-private (get-next-shipment-id)
  (let ((current-id (var-get shipment-id-nonce)))
    (var-set shipment-id-nonce (+ current-id u1))
    current-id
  )
)

;; Generate next sensor ID
(define-private (get-next-sensor-id)
  (let ((current-id (var-get sensor-id-nonce)))
    (var-set sensor-id-nonce (+ current-id u1))
    current-id
  )
)

;; Generate next reading ID
(define-private (get-next-reading-id)
  (let ((current-id (var-get reading-id-nonce)))
    (var-set reading-id-nonce (+ current-id u1))
    current-id
  )
)

;; Check if temperature is within acceptable range
(define-private (is-temperature-breach (temperature int) (min-temp int) (max-temp int))
  (or (< temperature min-temp) (> temperature max-temp))
)

;; Calculate temperature deviation
(define-private (calculate-deviation (temperature int) (min-temp int) (max-temp int))
  (if (< temperature min-temp)
    (- min-temp temperature)
    (if (> temperature max-temp)
      (- temperature max-temp)
      0
    )
  )
)

;; Calculate quality impact based on breach severity and duration
(define-private (calculate-quality-impact (deviation int) (duration uint))
  (let (
    (abs-deviation (if (< deviation 0) (- 0 deviation) deviation))
    (deviation-factor (* (to-uint abs-deviation) u10))
    (duration-factor (/ duration u60))  ;; convert minutes to hours
    (impact-score (+ deviation-factor duration-factor))
  )
    (if (> impact-score u100) u100 impact-score)
  )
)

;; Update shipment status based on readings
(define-private (update-shipment-status (shipment-id uint) (breach-detected bool))
  (match (map-get? pharmaceutical-shipments { shipment-id: shipment-id })
    shipment
    (let (
      (current-status (get current-status shipment))
      (new-status (if breach-detected "temperature-breach" 
                    (if (is-eq current-status "temperature-breach") "monitoring" current-status)))
    )
      (map-set pharmaceutical-shipments
        { shipment-id: shipment-id }
        (merge shipment { current-status: new-status })
      )
      true
    )
    false
  )
)

;; Public Functions

;; Register a new pharmaceutical shipment
(define-public (register-shipment
  (drug-name (string-ascii 64))
  (batch-number (string-ascii 32))
  (manufacturer (string-ascii 64))
  (quantity uint)
  (unit-type (string-ascii 16))
  (target-temp-min int)
  (target-temp-max int)
  (target-humidity-min uint)
  (target-humidity-max uint)
  (estimated-arrival uint)
  (origin-location (string-ascii 64))
  (destination-location (string-ascii 64))
)
  (let ((shipment-id (get-next-shipment-id)))
    (map-set pharmaceutical-shipments
      { shipment-id: shipment-id }
      {
        drug-name: drug-name,
        batch-number: batch-number,
        manufacturer: manufacturer,
        quantity: quantity,
        unit-type: unit-type,
        target-temp-min: target-temp-min,
        target-temp-max: target-temp-max,
        target-humidity-min: target-humidity-min,
        target-humidity-max: target-humidity-max,
        shipment-start: block-height,
        estimated-arrival: estimated-arrival,
        actual-arrival: u0,
        origin-location: origin-location,
        destination-location: destination-location,
        current-status: "in-transit",
        quality-status: "acceptable",
        created-at: block-height
      }
    )
    (ok shipment-id)
  )
)

;; Register IoT sensor for a shipment
(define-public (register-sensor
  (sensor-type (string-ascii 32))
  (shipment-id uint)
  (location (string-ascii 64))
  (accuracy-rating uint)
)
  (let ((sensor-id (get-next-sensor-id)))
    (map-set iot-sensors
      { sensor-id: sensor-id }
      {
        sensor-type: sensor-type,
        shipment-id: shipment-id,
        location: location,
        calibration-date: block-height,
        battery-level: u100,
        status: "active",
        last-reading: u0,
        readings-count: u0,
        accuracy-rating: accuracy-rating
      }
    )
    (ok sensor-id)
  )
)

;; Submit environmental reading from IoT sensor
(define-public (submit-reading
  (sensor-id uint)
  (temperature int)
  (humidity uint)
  (light-exposure uint)
  (vibration-level uint)
  (gps-latitude (string-ascii 16))
  (gps-longitude (string-ascii 16))
)
  (match (map-get? iot-sensors { sensor-id: sensor-id })
    sensor
    (let (
      (shipment-id (get shipment-id sensor))
      (reading-id (get-next-reading-id))
    )
      (match (map-get? pharmaceutical-shipments { shipment-id: shipment-id })
        shipment
        (let (
          (breach-detected (is-temperature-breach temperature 
                                                 (get target-temp-min shipment) 
                                                 (get target-temp-max shipment)))
          (deviation (calculate-deviation temperature 
                                        (get target-temp-min shipment) 
                                        (get target-temp-max shipment)))
          (quality-impact (if breach-detected 
                            (calculate-quality-impact deviation u60) 
                            u0))
        )
          ;; Record environmental reading
          (map-set environmental-readings
            { reading-id: reading-id }
            {
              sensor-id: sensor-id,
              shipment-id: shipment-id,
              timestamp: block-height,
              temperature: temperature,
              humidity: humidity,
              light-exposure: light-exposure,
              vibration-level: vibration-level,
              gps-latitude: gps-latitude,
              gps-longitude: gps-longitude,
              breach-detected: breach-detected,
              quality-impact: quality-impact
            }
          )
          ;; Update sensor last reading
          (map-set iot-sensors
            { sensor-id: sensor-id }
            (merge sensor {
              last-reading: block-height,
              readings-count: (+ (get readings-count sensor) u1)
            })
          )
          ;; Handle breach if detected
          (if breach-detected
            (begin
              (register-temperature-breach shipment-id sensor-id temperature deviation)
              (update-shipment-status shipment-id true)
              (var-set total-breaches (+ (var-get total-breaches) u1))
            )
            (update-shipment-status shipment-id false)
          )
          (ok reading-id)
        )
        err-not-found
      )
    )
    err-not-found
  )
)

;; Register temperature breach event
(define-private (register-temperature-breach (shipment-id uint) (sensor-id uint) (temperature int) (deviation int))
  (let ((breach-id (var-get total-breaches)))
    (map-set temperature-breaches
      { breach-id: breach-id }
      {
        shipment-id: shipment-id,
        sensor-id: sensor-id,
        breach-type: (if (> temperature 0) "high-temperature" "low-temperature"),
        severity: (if (> (if (< deviation 0) (- 0 deviation) deviation) 5) u3 u1),
        start-time: block-height,
        end-time: u0,
        duration-minutes: u0,
        temperature-deviation: deviation,
        quality-impact-score: (calculate-quality-impact deviation u60),
        corrective-action: "",
        resolved: false
      }
    )
    true
  )
)

;; Update shipment arrival
(define-public (update-shipment-arrival (shipment-id uint) (actual-arrival uint))
  (match (map-get? pharmaceutical-shipments { shipment-id: shipment-id })
    shipment
    (begin
      (map-set pharmaceutical-shipments
        { shipment-id: shipment-id }
        (merge shipment {
          actual-arrival: actual-arrival,
          current-status: "delivered"
        })
      )
      ;; Generate quality assessment
      (generate-quality-assessment shipment-id)
      (ok true)
    )
    err-not-found
  )
)

;; Generate quality assessment for completed shipment
(define-private (generate-quality-assessment (shipment-id uint))
  (let (
    ;; Simplified assessment - would aggregate actual breach data in production
    (breach-count u0)
    (total-duration u0)
    (max-deviation 0)
    (min-deviation 0)
    (quality-score u95) ;; Placeholder
  )
    (map-set quality-assessments
      { shipment-id: shipment-id }
      {
        total-breaches: breach-count,
        total-breach-duration: total-duration,
        max-temperature-deviation: max-deviation,
        min-temperature-deviation: min-deviation,
        overall-quality-score: quality-score,
        efficacy-impact: (if (> quality-score u90) u0 u20),
        regulatory-compliance: (> quality-score u85),
        recommendation: (if (> quality-score u90) "approve" "investigate"),
        assessment-date: block-height
      }
    )
    true
  )
)

;; Calibrate sensor
(define-public (calibrate-sensor
  (sensor-id uint)
  (reference-temperature int)
  (sensor-reading int)
)
  (match (map-get? iot-sensors { sensor-id: sensor-id })
    sensor
    (let (
      (deviation (if (> sensor-reading reference-temperature)
                   (- sensor-reading reference-temperature)
                   (- reference-temperature sensor-reading)))
      (accuracy-score (if (< deviation 2) u95 (if (< deviation 5) u85 u70)))
      (calibration-id (get readings-count sensor))  ;; Simple ID generation
    )
      (map-set sensor-calibrations
        { sensor-id: sensor-id, calibration-id: calibration-id }
        {
          calibrated-by: tx-sender,
          calibration-date: block-height,
          reference-temperature: reference-temperature,
          sensor-reading: sensor-reading,
          deviation: deviation,
          accuracy-score: accuracy-score,
          passed: (< deviation 3),
          next-calibration-due: (+ block-height u4320) ;; ~30 days
        }
      )
      ;; Update sensor accuracy rating
      (map-set iot-sensors
        { sensor-id: sensor-id }
        (merge sensor {
          calibration-date: block-height,
          accuracy-rating: accuracy-score
        })
      )
      (ok true)
    )
    err-not-found
  )
)

;; Read-only Functions

;; Get shipment details
(define-read-only (get-shipment (shipment-id uint))
  (map-get? pharmaceutical-shipments { shipment-id: shipment-id })
)

;; Get sensor details
(define-read-only (get-sensor (sensor-id uint))
  (map-get? iot-sensors { sensor-id: sensor-id })
)

;; Get environmental reading
(define-read-only (get-reading (reading-id uint))
  (map-get? environmental-readings { reading-id: reading-id })
)

;; Get temperature breach
(define-read-only (get-breach (breach-id uint))
  (map-get? temperature-breaches { breach-id: breach-id })
)

;; Get quality assessment
(define-read-only (get-quality-assessment (shipment-id uint))
  (map-get? quality-assessments { shipment-id: shipment-id })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-shipments: (var-get shipment-id-nonce),
    total-sensors: (var-get sensor-id-nonce),
    total-readings: (var-get reading-id-nonce),
    total-breaches: (var-get total-breaches)
  }
)


;; title: temperature-monitoring-system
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


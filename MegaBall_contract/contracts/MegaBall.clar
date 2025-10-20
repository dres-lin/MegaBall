
;; title: MegaBall
;; version: 1.0.0
;; summary: A multi-ball lottery system with cascading prize tiers
;; description: MegaBall is a decentralized lottery where players select multiple numbers,
;;              and prizes are awarded based on how many numbers match the winning draw.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-lottery-not-active (err u104))
(define-constant err-lottery-ended (err u105))
(define-constant err-invalid-numbers (err u106))
(define-constant err-already-claimed (err u107))
(define-constant err-no-prize (err u108))
(define-constant err-invalid-draw (err u109))

;; Lottery configuration
(define-constant ticket-price u1000000) ;; 1 STX in microSTX
(define-constant max-number u50)
(define-constant balls-per-ticket u6)

;; data vars
(define-data-var current-lottery-id uint u0)
(define-data-var lottery-active bool false)

;; data maps
(define-map lotteries
    uint
    {
        start-block: uint,
        end-block: uint,
        total-pool: uint,
        ticket-count: uint,
        winning-numbers: (list 6 uint),
        drawn: bool
    }
)

(define-map tickets
    { lottery-id: uint, ticket-id: uint }
    {
        player: principal,
        numbers: (list 6 uint),
        claimed: bool
    }
)

(define-map user-tickets
    { lottery-id: uint, player: principal }
    { ticket-ids: (list 100 uint) }
)

(define-map prize-tiers
    uint ;; matches count (1-6)
    uint ;; percentage of pool (in basis points, 10000 = 100%)
)

;; Initialize prize tiers
;; 6 matches: 50%, 5 matches: 25%, 4 matches: 15%, 3 matches: 7%, 2 matches: 3%
(map-set prize-tiers u6 u5000)
(map-set prize-tiers u5 u2500)
(map-set prize-tiers u4 u1500)
(map-set prize-tiers u3 u700)
(map-set prize-tiers u2 u300)

;; read only functions

(define-read-only (get-current-lottery-id)
    (ok (var-get current-lottery-id))
)

(define-read-only (is-lottery-active)
    (ok (var-get lottery-active))
)

(define-read-only (get-lottery (lottery-id uint))
    (ok (map-get? lotteries lottery-id))
)

(define-read-only (get-ticket (lottery-id uint) (ticket-id uint))
    (ok (map-get? tickets { lottery-id: lottery-id, ticket-id: ticket-id }))
)

(define-read-only (get-user-tickets (lottery-id uint) (player principal))
    (ok (map-get? user-tickets { lottery-id: lottery-id, player: player }))
)

(define-read-only (get-prize-tier (matches uint))
    (ok (map-get? prize-tiers matches))
)

(define-read-only (calculate-matches (ticket-numbers (list 6 uint)) (winning-numbers (list 6 uint)))
    (ok (fold check-match ticket-numbers u0))
)

;; private functions

(define-private (check-match (number uint) (count uint))
    (if (is-some (index-of (get-winning-numbers-from-current) number))
        (+ count u1)
        count
    )
)

(define-private (get-winning-numbers-from-current)
    (get winning-numbers
        (default-to
            { start-block: u0, end-block: u0, total-pool: u0, ticket-count: u0, winning-numbers: (list), drawn: false }
            (map-get? lotteries (var-get current-lottery-id))
        )
    )
)

(define-private (is-valid-numbers (numbers (list 6 uint)))
    (and
        (is-eq (len numbers) balls-per-ticket)
        (fold check-number-validity numbers true)
    )
)

(define-private (check-number-validity (number uint) (valid bool))
    (and valid (and (>= number u1) (<= number max-number)))
)

(define-private (count-matches (ticket-numbers (list 6 uint)) (winning-numbers (list 6 uint)))
    (len (filter check-if-winning ticket-numbers))
)

(define-private (check-if-winning (number uint))
    (is-some (index-of (get-winning-numbers-from-current) number))
)

(define-private (add-ticket-to-user (lottery-id uint) (player principal) (ticket-id uint))
    (let
        (
            (existing-tickets (default-to { ticket-ids: (list) }
                (map-get? user-tickets { lottery-id: lottery-id, player: player })))
        )
        (map-set user-tickets
            { lottery-id: lottery-id, player: player }
            { ticket-ids: (unwrap-panic (as-max-len? (append (get ticket-ids existing-tickets) ticket-id) u100)) }
        )
    )
)

;; public functions

(define-public (start-lottery (duration-blocks uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (var-get lottery-active)) err-already-exists)

        (let
            (
                (new-lottery-id (+ (var-get current-lottery-id) u1))
                (start-block block-height)
                (end-block (+ block-height duration-blocks))
            )
            (map-set lotteries new-lottery-id
                {
                    start-block: start-block,
                    end-block: end-block,
                    total-pool: u0,
                    ticket-count: u0,
                    winning-numbers: (list),
                    drawn: false
                }
            )
            (var-set current-lottery-id new-lottery-id)
            (var-set lottery-active true)
            (ok new-lottery-id)
        )
    )
)

(define-public (buy-ticket (numbers (list 6 uint)))
    (let
        (
            (lottery-id (var-get current-lottery-id))
            (lottery (unwrap! (map-get? lotteries lottery-id) err-not-found))
        )
        (asserts! (var-get lottery-active) err-lottery-not-active)
        (asserts! (< block-height (get end-block lottery)) err-lottery-ended)
        (asserts! (is-valid-numbers numbers) err-invalid-numbers)

        ;; Transfer ticket price to contract
        (try! (stx-transfer? ticket-price tx-sender (as-contract tx-sender)))

        (let
            (
                (new-ticket-id (+ (get ticket-count lottery) u1))
            )
            ;; Create ticket
            (map-set tickets
                { lottery-id: lottery-id, ticket-id: new-ticket-id }
                {
                    player: tx-sender,
                    numbers: numbers,
                    claimed: false
                }
            )

            ;; Update lottery pool and ticket count
            (map-set lotteries lottery-id
                (merge lottery {
                    total-pool: (+ (get total-pool lottery) ticket-price),
                    ticket-count: new-ticket-id
                })
            )

            ;; Add ticket to user's tickets
            (add-ticket-to-user lottery-id tx-sender new-ticket-id)

            (ok new-ticket-id)
        )
    )
)

(define-public (draw-winning-numbers (lottery-id uint) (winning-numbers (list 6 uint)))
    (let
        (
            (lottery (unwrap! (map-get? lotteries lottery-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (>= block-height (get end-block lottery)) err-lottery-not-active)
        (asserts! (not (get drawn lottery)) err-already-exists)
        (asserts! (is-valid-numbers winning-numbers) err-invalid-draw)

        ;; Set winning numbers
        (map-set lotteries lottery-id
            (merge lottery {
                winning-numbers: winning-numbers,
                drawn: true
            })
        )

        ;; End current lottery if it's the active one
        (if (is-eq lottery-id (var-get current-lottery-id))
            (var-set lottery-active false)
            true
        )

        (ok true)
    )
)

(define-public (claim-prize (lottery-id uint) (ticket-id uint))
    (let
        (
            (lottery (unwrap! (map-get? lotteries lottery-id) err-not-found))
            (ticket (unwrap! (map-get? tickets { lottery-id: lottery-id, ticket-id: ticket-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get player ticket)) err-owner-only)
        (asserts! (get drawn lottery) err-lottery-not-active)
        (asserts! (not (get claimed ticket)) err-already-claimed)

        (let
            (
                (ticket-numbers (get numbers ticket))
                (winning-numbers (get winning-numbers lottery))
                (matches (len (filter check-if-winning ticket-numbers)))
                (prize-percentage (default-to u0 (map-get? prize-tiers matches)))
            )
            (asserts! (> matches u1) err-no-prize) ;; Must match at least 2 numbers

            (let
                (
                    (prize-amount (/ (* (get total-pool lottery) prize-percentage) u10000))
                )
                ;; Mark ticket as claimed
                (map-set tickets
                    { lottery-id: lottery-id, ticket-id: ticket-id }
                    (merge ticket { claimed: true })
                )

                ;; Transfer prize to winner
                (try! (as-contract (stx-transfer? prize-amount tx-sender (get player ticket))))

                (ok prize-amount)
            )
        )
    )
)

(define-public (end-lottery)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set lottery-active false)
        (ok true)
    )
)

#lang racket

;;;; Bell states and quantum teleportation, using math/matrix
;;;; instead of scmutils tensors. Runs on its own: racket bell.rkt
;;;;
;;;; Conventions
;;;; - Kets are column matrices, bras are row matrices, gates are matrices.
;;;; - Qubit order is big-endian: |k,l> is at index 2k+l, |j,k,l> at 4j+2k+l.
;;;; - H is left unnormalized (no 1/sqrt 2), exactly as in the original.
;;;; - The original uses the symbols alpha and beta. Racket has no built-in
;;;;   symbolic algebra, so Psi? is stored as a 2x2 matrix of COEFFICIENTS:
;;;;       Psi? = alpha*E0 + beta*E1   <=>   [E0 E1] * (alpha, beta)^T
;;;;   Row = basis component, column 0 = coefficient of alpha, column 1 =
;;;;   coefficient of beta. Every gate acts on the left, so plain matrix*
;;;;   works unchanged, and `show` turns the result back into alpha/beta form.
;;;;
;;;; Original scmutils code by Gerald Jay Sussman <gjs@mit.edu>.
(require math/matrix)

;;;; Helpers
;; Kronecker product (replaces tensor-outer-product)
(define (kron A B)
  (define-values (ra ca) (matrix-shape A))
  (define-values (rb cb) (matrix-shape B))
  (build-matrix (* ra rb) (* ca cb)
    (λ (i j)
      (* (matrix-ref A (quotient i rb) (quotient j cb))
         (matrix-ref B (remainder i rb) (remainder j cb))))))

;; Kronecker product of several matrices
(define (kron* . Ms) (foldl (λ (M acc) (kron acc M)) (car Ms) (cdr Ms)))

;; Matrix as a list of row lists (for printing)
(define (rows M)
  (define-values (r c) (matrix-shape M))
  (for/list ([i r]) (for/list ([j c]) (matrix-ref M i j))))

;;;; Setup
;;; Basis kets for one qubit: |0>, |1>
(define E0 (col-matrix [1 0]))
(define E1 (col-matrix [0 1]))
;;; Basis kets for two qubits
(define E00 (kron E0 E0))
(define E01 (kron E0 E1))
(define E10 (kron E1 E0))
(define E11 (kron E1 E1))
;;; Basis bras for one qubit: <0|, <1|
(define E*0 (row-matrix [1 0]))
(define E*1 (row-matrix [0 1]))
;;; Basis bras for two qubits
(define E*00 (kron E*0 E*0))
(define E*01 (kron E*0 E*1))
(define E*10 (kron E*1 E*0))
(define E*11 (kron E*1 E*1))

;;; Some useful 1-qubit gates in this basis
(define I2 (matrix [[1 0] [0 1]]))
(define X  (matrix [[0 1] [1 0]]))
(define Z  (matrix [[1 0] [0 -1]]))
(define H  (matrix [[1 1] [1 -1]]))

;;;; We need a CNOT 2-input gate.
;;; U[(i,j),(k,l)] = delta(i,k) * delta(j, l xor f(k)), index (a,b) -> 2a+b
(define (u_f f)
  (build-matrix 4 4
    (λ (row col)
      (define-values (i j) (quotient/remainder row 2))
      (define-values (k l) (quotient/remainder col 2))
      (if (and (= i k) (= j (bitwise-xor l (f k)))) 1 0))))
(define CNOT (u_f (λ (x) x)))

;;;; Making sure this CNOT is correct.
;;; Entry (bra, ket) = <bra| op |ket>
(define (matrix-2qubit-op op)
  (build-matrix 4 4
    (λ (r c)
      (matrix-ref (matrix* (list-ref (list E*00 E*01 E*10 E*11) r)
                           op
                           (list-ref (list E00 E01 E10 E11) c))
                  0 0))))
(displayln "CNOT:")
(for-each displayln (rows (matrix-2qubit-op CNOT)))
;; expected: (1 0 0 0) (0 1 0 0) (0 0 0 1) (0 0 1 0)

;;;; A simple circuit: Bell-op = CNOT after (H on the top qubit)
(define Bell-op (matrix* CNOT (kron H I2)))
(displayln "Bell-op:")
(for-each displayln (rows (matrix-2qubit-op Bell-op)))
;; expected: (1 0 1 0) (0 1 0 1) (0 1 0 -1) (1 0 -1 0)

;;;; Making EPR pairs.
(define B00 (matrix* Bell-op E00))
(define B01 (matrix* Bell-op E01))
(define B10 (matrix* Bell-op E10))
(define B11 (matrix* Bell-op E11))
(printf "B00 = E00+E11? ~a\n" (matrix= B00 (matrix+ E00 E11)))  ; #t
(printf "B01 = E01+E10? ~a\n" (matrix= B01 (matrix+ E01 E10)))  ; #t
(printf "B10 = E00-E11? ~a\n" (matrix= B10 (matrix- E00 E11)))  ; #t
(printf "B11 = E01-E10? ~a\n" (matrix= B11 (matrix- E01 E10)))  ; #t
;;; So Bell-op produces Bell states (EPR pairs).

;;;; Teleportation: a 3-qubit system.
#|
Alice and Bob share the EPR pair B00. Alice holds an unknown qubit Psi?
that she wants Bob to have. She can only send two classical bits by radio.
|#

;;; Unknown qubit Psi? = alpha*E0 + beta*E1, stored as coefficients.
;;; Row i, column 0 = coeff of alpha in component i; column 1 = coeff of beta.
(define Psi? (matrix [[1 0]    ; component E0:  1*alpha + 0*beta
                      [0 1]])) ; component E1:  0*alpha + 1*beta

;;; Turn a list of coefficient pairs into alpha/beta expressions
(define (term c name)
  (cond [(= c 0) #f]
        [(= c 1) name]
        [else (list '* c name)]))
(define (amp ca cb)
  (define ts (filter values (list (term ca 'alpha) (term cb 'beta))))
  (cond [(null? ts) 0]
        [(null? (cdr ts)) (car ts)]
        [else (cons '+ ts)]))
;;; Print a coefficient matrix as nested (up ...) like scmutils
(define (nested comps)
  (if (= (length comps) 2)
      (cons 'up comps)
      (let-values ([(a b) (split-at comps (quotient (length comps) 2))])
        (list 'up (nested a) (nested b)))))
(define (show M)
  (nested (for/list ([r (rows M)]) (amp (first r) (second r)))))

;;; Psi-2 combines Psi? and B00 for Alice's work.
(define Psi-2 (kron Psi? B00))
;;; Psi-3: CNOT on the top two qubits
(define op-2-3 (kron CNOT I2))
(define Psi-3 (matrix* op-2-3 Psi-2))
;;; Psi-4: after Alice's Hadamard, before the measurements
(define op-3-4 (kron* H I2 I2))
(define Psi-4 (matrix* op-3-4 Psi-3))

;;;; Alice's state and Bob's qubit: Psi-4.
(displayln "Psi-4:")
(pretty-print (show Psi-4))
;; expected: (up (up (up alpha beta) (up beta alpha))
;;               (up (up alpha (* -1 beta)) (up (* -1 beta) alpha)))

;;;; Four cases (as coefficient matrices)
(define P00 Psi?)                       ;  alpha E0 + beta E1
(define P01 (matrix [[0 1] [1 0]]))     ;  alpha E1 + beta E0
(define P10 (matrix [[1 0] [0 -1]]))    ;  alpha E0 - beta E1
(define P11 (matrix [[0 -1] [1 0]]))    ;  alpha E1 - beta E0
(define P4 (matrix+ (kron E00 P00) (kron E01 P01)
                    (kron E10 P10) (kron E11 P11)))
(printf "P4 = Psi-4? ~a\n" (matrix= P4 Psi-4))  ; #t

;;;; Possible states of Bob's bit: project Alice's two qubits onto <ij|
(define (project bra2) (matrix* (kron bra2 I2) Psi-4))
(define M00 (project E*00))
(define M01 (project E*01))
(define M10 (project E*10))
(define M11 (project E*11))
(printf "M00 = ~a\n" (show M00))  ; (up alpha beta)
(printf "M01 = ~a\n" (show M01))  ; (up beta alpha)
(printf "M10 = ~a\n" (show M10))  ; (up alpha (* -1 beta))
(printf "M11 = ~a\n" (show M11))  ; (up (* -1 beta) alpha)

;;;; Bob's decoder
;;; The original looked up the symbol with eval; here we use a hash table.
(define messages (hash 'M00 M00 'M01 M01 'M10 M10 'M11 M11))
(define (Bob from-Alice)
  (define MyQubit (hash-ref messages from-Alice))
  (define m (symbol->string from-Alice))
  (define m1 (char=? (string-ref m 1) #\1))   ; first classical bit
  (define m2 (char=? (string-ref m 2) #\1))   ; second classical bit
  (define after-X (if m2 (matrix* X MyQubit) MyQubit))
  (if m1 (matrix* Z after-X) after-X))

;;;; Insight!
(for ([msg '(M00 M01 M10 M11)])
  (printf "Bob ~a = ~a\n" msg (show (Bob msg))))   ; always (up alpha beta)
(printf "Bob always recovers Psi?: ~a\n"
        (for/and ([msg '(M00 M01 M10 M11)]) (matrix= (Bob msg) Psi?)))  ; #t

;;;;;;;;;;;;;;;;;;;;;;;;;;; GJS code for 6.S952 ;;;;;;;;;;;;;;;;;;;;;;;;;;;;

#|
;;;; Setup
;;; Basis kets for one qubit: |0>, |1>
(define E0 (structure->tensor ’(2) ’() (up 1 0)))
(define E1 (structure->tensor ’(2) ’() (up 0 1)))
;;; Basis kets for two qubits: |0>|0>, |0>|1>, |1>|0>, |1>|1>
(define E00 (tensor-outer-product E0 E0)) ; |0>|0> = |00>
(define E01 (tensor-outer-product E0 E1)) ; |0>|1> = |01>
(define E10 (tensor-outer-product E1 E0)) ; |1>|0> = |10>
(define E11 (tensor-outer-product E1 E1)) ; |1>|1> = |11>
;;; Basis bras for one qubit: <0|, <1|
(define E*0 (structure->tensor ’() ’(2) (down 1 0)))
(define E*1 (structure->tensor ’() ’(2) (down 0 1)))
;;; Basis bras for two qubits: <00|, <01|, <10|, <11|
(define E*00 (tensor-outer-product E*0 E*0))
(define E*01 (tensor-outer-product E*0 E*1))
(define E*10 (tensor-outer-product E*1 E*0))
(define E*11 (tensor-outer-product E*1 E*1))

;;; Some useful 1-qubit gates in this basis.
(define I2
  (matrix->11tensor
   (matrix-by-rows (list 1 0)
                   (list 0 1))))
(define X
  (matrix->11tensor
   (matrix-by-rows (list 0 1)
                   (list 1 0))))
(define Z
  (matrix->11tensor
   (matrix-by-rows (list 1 0)
                   (list 0 -1))))
(define H
  (matrix->11tensor
   (matrix-by-rows (list 1 1)
                   (list 1 -1))))

;;;; We need a CNOT 2-input gate.
;;; This Uf is the operator constructor we introduced last time.
;;; (It had a bug last time, but I corrected it).
;;; We just need it to make a CNOT gate from the identity function.
(define (u_f f)
  (let ((T (tensor-outer-product I2 I2)))
    (make-explicit-tensor ’(2 2) ’(2 2)
                          (lambda (sups subs) ;^i^j_k_l
                            (tensor-ref T
                                        sups
                                        (list (car subs)
                                              (XOR (cadr subs)
                                                   (f (car subs)))))))))
(define CNOT (u_f (lambda (x) x)))

;;;; Making sure this CNOT is correct.
(define (matrix-2qubit-op op)
  (apply matrix-by-rows
         (map (lambda (bra)
                (map (lambda (ket)
                       (tensor->structure
                        (mul-tensors ‘(,bra () (i j))
                                     ‘(,op (i j) (k l))
                                     ‘(,ket (k l) ()))))
                     ‘(,E00 ,E01 ,E10, E11)))
              ‘(,E*00 ,E*01 ,E*10, E*11))))
(matrix-2qubit-op CNOT)
#|
(matrix-by-rows (list 1 0 0 0)
(list 0 1 0 0)
(list 0 0 0 1)
(list 0 0 1 0))
|#
;;; OK!

;;;; A simple circuit: Bell-op
(define Bell-op
  (mul-tensors ‘(,CNOT (i j) (k l))
               ‘(,(tensor-outer-product H I2)
                 (k l) (m n))))
(matrix-2qubit-op Bell-op)
#|
(matrix-by-rows (list 1 0 1 0)
(list 0 1 0 1)
(list 0 1 0 -1)
(list 1 0 -1 0))
|#

;;;; Making EPR pairs.
(define B00
  (mul-tensors ‘(,Bell-op (i j) (k l)) ‘(,E00 (k l) ())))
(=-tensors B00 (+ E00 E11))
#| #t |# ; Good
(define B01
  (mul-tensors ‘(,Bell-op (i j) (k l)) ‘(,E01 (k l) ())))
(=-tensors B01 (+ E01 E10))
#| #t |# ; Good
(define B10
  (mul-tensors ‘(,Bell-op (i j) (k l)) ‘(,E10 (k l) ())))
(=-tensors B10 (- E00 E11))
#| #t |# ; Good
(define B11
  (mul-tensors ‘(,Bell-op (i j) (k l)) ‘(,E11 (k l) ())))
(=-tensors B11 (- E01 E10))
#| #t |# ; Good
;;; So Bell-op produces Bell states (EPR pairs).

;;;; Now: Teleportation!
#|
At some time in the past Alice and Bob were together.

When they separated they obtained a pair of qubits in the EPR
state B00. Each of them took one of the qubits of the pair and
kept it carefully.

Now Alice and Bob are at great distance from one another. They
can communicate only by conventional radio.

Alice has acquired another qubit, in a quantum state Pis? unknown
to her. For some reason it is important for her to deliver that qubit
to Bob. But there is no means of transportation for carrying that
qubit to him.

The key is in the EPR pair that they share and the radio channel
that they can use to send classical information.
Here is the trick!
|#

;;;; Teleportation: a 3-qubit system.
;;; We have an unknown qubit Psi?
(define Psi? (+ (* ’alpha E0) (* ’beta E1)))
;;; with constraint: |alpha|^2 + |beta|^2 = 1
;;; The initial state is
(define Psi-0 (tensor-outer-product Psi? E00))
;;; Psi-2 combines Psi? and B00 for Alice’s work.
(define Psi-2 (tensor-outer-product Psi? B00))
;;; Psi-3 is developed by the CNOT on the top two qubits:
(define op-2-3 (tensor-outer-product CNOT I2))
(define Psi-3
  (mul-tensors ‘(,op-2-3 (i j k) (l m n)) ‘(,Psi-2 (l m n) ())))
;;; Psi-4 is after Alice’s Hadamard but before the measurements.
(define op-3-4
  (tensor-outer-product H (tensor-outer-product I2 I2)))
(define Psi-4
  (mul-tensors ‘(,op-3-4 (i j k) (l m n)) ‘(,Psi-3 (l m n) ())))

;;;; Alice’s state and Bob’s qubit: Psi-4.
;;; In Psi-4 we see that the Psi? is mixed up
;;; with the other two qubits!
(tensor->structure Psi-4)
#|
(up (up (up alpha beta)
(up beta alpha))
(up (up alpha (* -1 beta))
(up (* -1 beta) alpha)))
|#
;;; This is an interesting mess, but it will be easy to decode.

;;;; Four cases
(define P00 ; Note: P00=Psi?
  (+ (* ’alpha E0) (* ’beta E1)))
(define P01
  (+ (* ’alpha E1) (* ’beta E0)))
(define P10
  (- (* ’alpha E0) (* ’beta E1)))
(define P11
  (- (* ’alpha E1) (* ’beta E0)))
(define P4
  (+ (tensor-outer-product E00 P00)
     (tensor-outer-product E01 P01)
     (tensor-outer-product E10 P10)
     (tensor-outer-product E11 P11)))
(=-tensors P4 Psi-4)
#| #t |#
;;; So Psi4 is the sum of these four terms.

;;;; Possible states of Bob’s bit
(define M00 (mul-tensors ‘(,E*00 () (i j)) ‘(,Psi-4 (i j k) ())))
(tensor->structure M00)
#| (up alpha beta) |#
(define M01 (mul-tensors ‘(,E*01 () (i j)) ‘(,Psi-4 (i j k) ())))
(tensor->structure M01)
#| (up beta alpha) |#
(define M10 (mul-tensors ‘(,E*10 () (i j)) ‘(,Psi-4 (i j k) ())))
(tensor->structure M10)
#| (up alpha (* -1 beta)) |#
(define M11 (mul-tensors ‘(,E*11 () (i j)) ‘(,Psi-4 (i j k) ())))
(tensor->structure M11)
#| (up (* -1 beta) alpha) |#
;;; These are all various rotations of the unknown Psi? qubit.
;;; But Bob knows which rotation he has by the classical bits he
;;; received from Alice.

;;;; Bob’s decoder
;;; Bob uses the Mij symbol he gets from Alice to conditionally
;;; apply operators to obtain the state Psi-5.
(define (Bob from-Alice)
  ;; Get my qubit
  (define MyQubit (eval from-Alice user-generic-environment))
  ;; Decode my message
  (let ((m (symbol->string from-Alice)))
    (let ((m1 (char=? (string-ref m 1) #\1))
          (m2 (char=? (string-ref m 2) #\1)))
      (let ((first
             (if m2
                 (mul-tensors ‘(,X (i)(j)) ‘(,MyQubit (j) ()))
                 MyQubit)))
        (if m1
            (mul-tensors ‘(,Z (i)(j)) ‘(,first (j) ()))
            first)))))
;;; Please ignore the details. Based on the bits Bob applies
;;; appropriate (unitary) rotations to get his result.

;;;; Insight!
;;; For each of the possible two bit messages
(tensor->structure (Bob ’M00))
#| (up alpha beta) |#
(tensor->structure (Bob ’M01))
#| (up alpha beta) |#
(tensor->structure (Bob ’M10))
#| (up alpha beta) |#
(tensor->structure (Bob ’M11))
#| (up alpha beta) |#
;;; Bob has the required state!
;;; Note: Alice does not have it anymore.

|#

#lang racket
;;;; Deutsch-Jozsa circuit analysis

;;; Uses math/matrix instead of scmutils tensors. Run: racket dj2.rkt
;;;
;;; Conventions:
;;; - Kets are column matrices, bras are row matrices, gates are matrices.
;;; - Qubit order is big-endian: |k,l> is at index 2k+l.
;;; - H is left unnormalized (no 1/sqrt 2), exactly as in the original, so
;;;   the final amplitudes are scaled by 2^n.
;;;
;;; Original scmutils code by Gerald Jay Sussman <gjs@mit.edu>.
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

;; Matrix as a list of row lists (for printing)
(define (rows M)
  (define-values (r c) (matrix-shape M))
  (for/list ([i r]) (for/list ([j c]) (matrix-ref M i j))))

;;;; Basis states and gates

;;; Basis kets for one qubit
(define E0 (col-matrix [1 0]))
(define E1 (col-matrix [0 1]))

;;; Basis kets for two qubits
(define E00 (kron E0 E0))
(define E01 (kron E0 E1))
(define E10 (kron E1 E0))
(define E11 (kron E1 E1))

;;; Basis bras for one qubit
(define E*0 (row-matrix [1 0]))
(define E*1 (row-matrix [0 1]))

;;; Basis bras for two qubits
(define E*00 (kron E*0 E*0))
(define E*01 (kron E*0 E*1))
(define E*10 (kron E*1 E*0))
(define E*11 (kron E*1 E*1))

;;; Some 1-qubit gates (only I2 and H are needed here)
(define I2 (matrix [[1 0] [0 1]]))
(define X  (matrix [[0 1] [1 0]]))
(define Z  (matrix [[1 0] [0 -1]]))
(define H  (matrix [[1 1] [1 -1]]))

;;;; The circuit up to the oracle

;; The DJ circuit needs two qubits that start out as |0> and |1>.
(define Psi-0 E01)

;; A two-qubit Hadamard gives the next state.
(define HH (kron H H))

;; After the two Hadamards the state is:
(define Psi-1 (matrix* HH Psi-0))

;; We know that Psi-1 = A (x) B, where:
(define A (matrix+ E0 E1))
(define B (matrix- E0 E1))
(define AB (kron A B))
(printf "Psi-1 = A(x)B? ~a\n" (matrix= AB Psi-1))   ; #t

;;;; The oracle U_f

;; There is one U_f two-qubit operator for each of the four classical
;; boolean functions of one argument. U_f |k,l> = |k, l xor f(k)>.
;;   f = identity: U_f = [(1 0 0 0) (0 1 0 0) (0 0 0 1) (0 0 1 0)]  (a CNOT)
;;   f = negation: U_f = [(0 1 0 0) (1 0 0 0) (0 0 1 0) (0 0 0 1)]
;;   f = const 0:  U_f = the identity matrix
;;   f = const 1:  U_f = [(0 1 0 0) (1 0 0 0) (0 0 0 1) (0 0 1 0)]
;;
;; Compile f -> U_f with U^{ij}_{kl} = delta(i,k) * delta(j, l xor f(k)),
;; where the index pair (a,b) is flattened to 2a+b.
(define (u_f f)
  (build-matrix 4 4
    (λ (row col)
      (define-values (i j) (quotient/remainder row 2))
      (define-values (k l) (quotient/remainder col 2))
      (if (and (= i k) (= j (bitwise-xor l (f k)))) 1 0))))

;;; The four functions compiled into U_f
(define U_id  (u_f (λ (x) x)))
(define U_neg (u_f (λ (x) (- 1 x))))
(define U_0   (u_f (λ (x) 0)))
(define U_1   (u_f (λ (x) 1)))

;; Check that the matrices are correct: entry (bra, ket) = <bra|op|ket>
(define (matrix-2qubit-op op)
  (build-matrix 4 4
    (λ (r c)
      (matrix-ref (matrix* (list-ref (list E*00 E*01 E*10 E*11) r)
                           op
                           (list-ref (list E00 E01 E10 E11) c))
                  0 0))))
(for ([name '(U_id U_neg U_0 U_1)]
      [U (list U_id U_neg U_0 U_1)])
  (printf "~a:\n" name)
  (for-each displayln (rows (matrix-2qubit-op U))))
;; Expected output:
;;   U_id : (1 0 0 0) (0 1 0 0) (0 0 0 1) (0 0 1 0)
;;   U_neg: (0 1 0 0) (1 0 0 0) (0 0 1 0) (0 0 0 1)
;;   U_0  : (1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 1)
;;   U_1  : (0 1 0 0) (1 0 0 0) (0 0 0 1) (0 0 1 0)

;;;; After the oracle

;;; State after U_f is applied
(define Psi-2-id  (matrix* U_id  Psi-1))
(define Psi-2-neg (matrix* U_neg Psi-1))
(define Psi-2-0   (matrix* U_0   Psi-1))
(define Psi-2-1   (matrix* U_1   Psi-1))

;; The final state Psi-3: Hadamard on the top qubit, identity on the bottom.
(define HI (kron H I2))
(define Psi-3-id  (matrix* HI Psi-2-id))
(define Psi-3-neg (matrix* HI Psi-2-neg))
(define Psi-3-0   (matrix* HI Psi-2-0))
(define Psi-3-1   (matrix* HI Psi-2-1))

;;;; Reading out the result

;; Each final state has |B> in the second qubit. Remove it with a <B|.
(define B* (matrix- E*0 E*1))

;; Amplitude of <port| (x) <B| applied to psi (a 1x1 matrix -> a number)
(define (amp port psi)
  (matrix-ref (matrix* (kron port B*) psi) 0 0))

(define fnames '(id neg 0 1))
(define Psi-3s (list Psi-3-id Psi-3-neg Psi-3-0 Psi-3-1))

;; What comes out of the E0 port of the interferometer?
(for ([n fnames] [p Psi-3s])
  (printf "E0 port, f=~a: ~a\n" n (amp E*0 p)))   ; 0 0 4 -4
;; This certainly separates the two classes of functions.

;; Of course, we could look at the E1 port:
(for ([n fnames] [p Psi-3s])
  (printf "E1 port, f=~a: ~a\n" n (amp E*1 p)))   ; 4 -4 0 0

;;;; Product states and entanglement (two qubits)

;; A two-qubit pure state with amplitudes (c00 c01 c10 c11) is a product
;; |a>(x)|b> exactly when the 2x2 grid [[c00 c01] [c10 c11]] has
;; determinant 0, i.e. c00*c11 - c01*c10 = 0. Otherwise it is entangled.
(define (product-state? psi)
  (define-values (r c) (matrix-shape psi))
  (unless (and (= r 4) (= c 1))
    (error 'product-state? "expected a 4x1 two-qubit ket, got ~ax~a" r c))
  (define (ref i) (matrix-ref psi i 0))
  (zero? (- (* (ref 0) (ref 3)) (* (ref 1) (ref 2)))))

;; Every stage of the DJ circuit is a product state (no entanglement),
;; even though U_id is a CNOT: the target is |0>-|1>, so the oracle only
;; flips the sign of the top qubit's term (phase kickback).
(printf "\nProduct-state check for the DJ stages:\n")
(printf "Psi-0: ~a\n" (product-state? Psi-0))
(printf "Psi-1: ~a\n" (product-state? Psi-1))
(for ([n fnames] [p (list Psi-2-id Psi-2-neg Psi-2-0 Psi-2-1)])
  (printf "Psi-2 (f=~a): ~a\n" n (product-state? p)))
(for ([n fnames] [p Psi-3s])
  (printf "Psi-3 (f=~a): ~a\n" n (product-state? p)))

;; For contrast, the Bell (EPR) states from bell.rkt are entangled.
(printf "\nFor contrast (Bell states are entangled, basis states are not):\n")
(printf "E00+E11 (Bell B00): ~a\n" (product-state? (matrix+ E00 E11)))
(printf "E01+E10 (Bell B01): ~a\n" (product-state? (matrix+ E01 E10)))
(printf "E00 (a basis state): ~a\n" (product-state? E00))

;;;;;;;;;;;;;;;;;;;;;;;;;;; GJS code for 6.S952 ;;;;;;;;;;;;;;;;;;;;;;;;;;;;

#| 

;; This is the MIT Scheme version of quantum computation code from 6.S952.
It uses the nomenclature of:
;; https://groups.csail.mit.edu/mac/users/gjs/6946/sicm-html/book.html.

;;;; Deutsch-Jozsa Circuit Analysis
;;; Basis kets for one qubit
(define E0 (structure->tensor ’(2) ’() (up 1 0)))
#| E0 |#
(define E1 (structure->tensor ’(2) ’() (up 0 1)))
#| E1 |#
;;; Basis kets for two qubits
(define E00 (tensor-outer-product E0 E0))
(define E01 (tensor-outer-product E0 E1))
(define E10 (tensor-outer-product E1 E0))
(define E11 (tensor-outer-product E1 E1))

;;; Basis bras for one qubit
(define E*0 (structure->tensor ’() ’(2) (down 1 0)))
#| E*0 |#
(define E*1 (structure->tensor ’() ’(2) (down 0 1)))
#| E*1 |#
;;; Basis bras for two qubits
(define E*00 (tensor-outer-product E*0 E*0))
(define E*01 (tensor-outer-product E*0 E*1))
(define E*10 (tensor-outer-product E*1 E*0))
(define E*11 (tensor-outer-product E*1 E*1))

;;; Some 1-qubit gates. We only need I2 an H here.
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

;;; DJ circuit needs two qubits that start out
;;; as |0> and |1>.
(define Psi-0 E01)
;;; So we need a two-qubit Hadamard
;;; to get the nezt state.
(define HH (tensor-outer-product H H))
;;; After the two Hadamards the state is:
(define Psi-1
  (mul-tensors (list HH ’(i k) ’(j l))
               (list Psi-0 ’(j l) ’())))
;;; BTW: We know that Psi-1=AB below:
(define A (+ E0 E1))
(define B (- E0 E1))
(define AB (tensor-outer-product A B))
(=-tensors AB Psi-1)
#| #t |# ;Good!
;;; Now we need the U_f two-qubit operators,
;;; one for each of the four classical boolean
;;; functions of one argument.

;;;; To understand U_f more clearly
;;; For f=identity function
;;; U_f |00> = |0, 0$0> = |00>
;;; U_f |01> = |0, 1$0> = |01>
;;; U_f |10> = |1, 0$1> = |11>
;;; U_f |11> = |1, 1$1> = |10>
;;; The matrix version of U_f is
;;; U_f = [(1 0 0 0) (0 1 0 0) (0 0 0 1) (0 0 1 0)]
;;; This is a C-NOT gate.
;;; For f=negation function
;;; U_f |00> = |0, 0$1> = |01>
;;; U_f |01> = |0, 1$1> = |00>
;;; U_f |10> = |1, 0$0> = |10>
;;; U_f |11> = |1, 1$0> = |11>
;;; For the negation function the matrix is:
;;; U_f = [(0 1 0 0) (1 0 0 0) (0 0 1 0) (0 0 0 1)]

;;; For the constant function zero
;;; U_f |00> = |0, 0$0> = |00>
;;; U_f |01> = |0, 1$0> = |01>
;;; U_f |10> = |1, 0$0> = |10>
;;; U_f |11> = |1, 1$0> = |11>
;;; The matrix version of U_f is
;;; U_f = [(1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 1)]
;;; This is an identity gate.
;;; For the constant function one
;;; U_f |00> = |0, 0$1> = |01>
;;; U_f |01> = |0, 1$1> = |00>
;;; U_f |10> = |1, 0$1> = |11>
;;; U_f |11> = |1, 1$1> = |10>
;;; The matrix version of U_f is
;;; U_f = [(0 1 0 0) (1 0 0 0) (0 0 0 1) (0 0 1 0)]
;;; This is another gate.
;;; So this works, but the matrix must be constructed
;;; for each f.

;;; Compilation of f->U_f: U^{ij}_{kl} = <i,j|k,l$f(k)>
;;; But because the basis is orthonormal we can write
;;; U^{ij}_{kl} = delta^i_k delta^j_{l$f(k)} where
;;; delta is the Kronecker symbol.
(define (XOR u v)
  (cond ((and (= u 0) (= v 0)) 0)
        ((and (= u 1) (= v 1)) 0)
        ((and (= u 0) (= v 1)) 1)
        ((and (= u 1) (= v 0)) 1)
        (else
         (error "XOR wants elements of {0, 1}" u v))))
(define (u_f f)
  (let ((T (tensor-outer-product I2 I2)))
    (make-explicit-tensor ’(2 2) ’(2 2)
                          (lambda (sups subs) ;^i^j_k_l
                            (tensor-ref T
                                        sups
                                        (list (car subs)
                                              (XOR (cadr subs)
                                                   (f (car subs)))))))))

;;; The four functions compiled into U_f
(define U_id (u_f (lambda (x) x)))
(define U_neg (u_f (lambda (x) (- 1 x))))
(define U_0 (u_f (lambda (x) 0)))
(define U_1 (u_f (lambda (x) 1)))
;;; For checking that the matrices are correct.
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

(matrix-2qubit-op U_id)
#| (matrix-by-rows (list 1 0 0 0)
(list 0 1 0 0)
(list 0 0 0 1)
(list 0 0 1 0)) |#
(matrix-2qubit-op U_neg)
#| (matrix-by-rows (list 0 1 0 0)
(list 1 0 0 0)
(list 0 0 1 0)
(list 0 0 0 1)) |#
(matrix-2qubit-op U_0)
#| (matrix-by-rows (list 1 0 0 0)
(list 0 1 0 0)
(list 0 0 1 0)
(list 0 0 0 1)) |#
(matrix-2qubit-op U_1)
#| (matrix-by-rows (list 0 1 0 0)
(list 1 0 0 0)
(list 0 0 0 1)
(list 0 0 1 0)) |#
;;; All correct!

;;; After being processed by the U_f we get Psi-2.
(define Psi-2-id
  (mul-tensors ‘(,U_id (i j) (k l))
               ‘(,Psi-1 (k l) ())))
(define Psi-2-neg
  (mul-tensors ‘(,U_neg (i j) (k l))
               ‘(,Psi-1 (k l) ())))
(define Psi-2-0
  (mul-tensors ‘(,U_0 (i j) (k l))
               ‘(,Psi-1 (k l) ())))
(define Psi-2-1
  (mul-tensors ‘(,U_1 (i j) (k l))
               ‘(,Psi-1 (k l) ())))

;;; The final Psi-3 state is obtained by a Hadamard on
;;; the top qubit, with identity on the bottom qubit:
(define HI (tensor-outer-product H I2))
(define Psi-3-id
  (mul-tensors ‘(,HI (i k) (j l)) ‘(,Psi-2-id (j l) ())))
(define Psi-3-neg
  (mul-tensors ‘(,HI (i k) (j l)) ‘(,Psi-2-neg (j l) ())))
(define Psi-3-0
  (mul-tensors ‘(,HI (i k) (j l)) ‘(,Psi-2-0 (j l) ())))
(define Psi-3-1
  (mul-tensors ‘(,HI (i k) (j l)) ‘(,Psi-2-1 (j l) ())))

;;; Now, to look at these final states. We see in the
;;; math that each has |B> in the second qubit. we can
;;; get rid of that with a <B|.
(define B* (- E*0 E*1))
;;; So what comes out of the E0 port of the interferometer?
(tensor->structure
 (mul-tensors ‘(,E*0 () (i)) ‘(,B* () (j)) ‘(,Psi-3-id (i j) ())))
#| 0 |#
(tensor->structure
 (mul-tensors ‘(,E*0 () (i)) ‘(,B* () (j)) ‘(,Psi-3-neg (i j) ())))
#| 0 |#
(tensor->structure
 (mul-tensors ‘(,E*0 () (i)) ‘(,B* () (j)) ‘(,Psi-3-0(i j) ())))
#| 4 |#
(tensor->structure
 (mul-tensors ‘(,E*0 () (i)) ‘(,B* () (j)) ‘(,Psi-3-1 (i j) ())))
#| -4 |#
;;; This certainly separates the two classes of functions.

;;; Of course, we could look at the E1 port:
(tensor->structure
 (mul-tensors ‘(,E*1 () (i)) ‘(,B* () (j)) ‘(,Psi-3-id (i j) ())))
#| 4 |#
(tensor->structure
 (mul-tensors ‘(,E*1 () (i)) ‘(,B* () (j)) ‘(,Psi-3-neg (i j) ())))
#| -4 |#
(tensor->structure
 (mul-tensors ‘(,E*1 () (i)) ‘(,B* () (j)) ‘(,Psi-3-0(i j) ())))
#| 0 |#
(tensor->structure
 (mul-tensors ‘(,E*1 () (i)) ‘(,B* () (j)) ‘(,Psi-3-1 (i j) ())))
#| 0 |#
|#
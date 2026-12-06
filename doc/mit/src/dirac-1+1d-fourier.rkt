#lang racket
;;;; 1+1 D Dirac equation, exact Fourier-space time stepping, animated.

;;; Uses Racket's own complex numbers and a small radix-2 FFT, plus a
;;; racket/gui canvas for the "window". To start it:
;;;   in DrRacket:  press Run (this only loads the definitions), then type
;;;                 (run! 1) in the REPL; the argument is the mass M
;;;   from a shell: racket dirac-1+1d-fourier.rkt 1
;;; Both do exactly the same thing. Stop it by closing the window.
;;;
;;; The state is a two-component field (phi0, phi1) on a periodic grid.
;;; Each Fourier mode evolves by the exact unitary step
;;;   U = cos(c q dt) I - i (sin(c q dt)/q) (k sigma_z - M sigma_y),
;;;   q = sqrt(k^2 + M^2),
;;; i.e. U = exp(-i H dt) with H = c (k sigma_z - M sigma_y). This is a
;;; 1+1 D Dirac equation. Since H^2 = c^2 q^2, each component also obeys the
;;; Klein-Gordon equation  d^2 phi/dt^2 = c^2 (d^2 phi/dx^2 - M^2 phi).
;;; The step is unitary, so the printed norm should stay constant.
;;;
;;; Display: green = Re(phi0), red = Re(phi1).
;;;
;;; Original scmutils code by Gerald Jay Sussman <gjs@mit.edu>.
(require racket/gui)
(provide run!)

;;;; States

;; A state in x space and in Fourier space: two vectors of complex numbers.
(struct x-state (phi0 phi1) #:constructor-name make-x-state)
(struct f-state (Phi0 Phi1) #:constructor-name make-f-state)

;;;; FFT

;;; The FFT itself

;; Same conventions as the scmutils (CPH) fft:
;;   fft:  F(k) = sum_j f(j) exp(-2 pi i j k / N)         (no scaling)
;;   ifft: f(j) = (1/N) sum_k F(k) exp(+2 pi i j k / N)
;; The length must be a power of two.
(define twiddle-cache (make-hash))
(define (twiddles n sign)
  (hash-ref! twiddle-cache (cons n sign)
             (λ () (build-vector (quotient n 2)
                                 (λ (k) (make-polar 1.0 (* sign 2.0 pi (/ k n))))))))

(define bitrev-cache (make-hash))
(define (bit-reversal n)
  (hash-ref! bitrev-cache n
             (λ ()
               (define bits (integer-length (- n 1)))
               (build-vector n
                 (λ (i)
                   (for/fold ([r 0]) ([b (in-range bits)])
                     (bitwise-ior (arithmetic-shift r 1)
                                  (bitwise-and (arithmetic-shift i (- b)) 1))))))))

(define (fft-core v sign)
  (define n (vector-length v))
  (unless (and (> n 0) (= (bitwise-and n (- n 1)) 0))
    (error 'fft "length must be a power of two, got ~a" n))
  (define rev (bit-reversal n))
  (define w (twiddles n sign))
  (define a (make-vector n 0.0))
  (for ([i (in-range n)])
    (vector-set! a (vector-ref rev i) (vector-ref v i)))
  (let stage ([len 2])
    (when (<= len n)
      (define half (quotient len 2))
      (define stride (quotient n len))
      (for ([i (in-range 0 n len)])
        (for ([k (in-range half)])
          (define u (vector-ref a (+ i k)))
          (define t (* (vector-ref a (+ i k half)) (vector-ref w (* k stride))))
          (vector-set! a (+ i k) (+ u t))
          (vector-set! a (+ i k half) (- u t))))
      (stage (* len 2))))
  a)

;;; scmutils-style interface

(define (fft v) (fft-core v -1))
(define (ifft v)
  (define n (vector-length v))
  (vector-map (λ (z) (/ z n)) (fft-core v +1)))

;;;; Transforms between x space and Fourier space

;; The scmutils fft has the opposite sign convention to the one used in the
;; derivation of the program, so the two directions are reversed here.
(define (x->f phi)
  (make-f-state (ifft (x-state-phi0 phi))
                (ifft (x-state-phi1 phi))))
(define (f->x Phi)
  (make-x-state (fft (f-state-Phi0 Phi))
                (fft (f-state-Phi1 Phi))))

;;;; Time stepping

;; The advance is an exact Fourier-space time step.
(define (make-stepper c M dt wave-numbers)
  (define (evolve)
    (compose f->x evolve-each-mode x->f))
  (define (evolve-each-mode Phi)
    (map-modes mode-step Phi))
  (define (map-modes operator Phi)
    (let ((modes
           (vector-map
            (λ (k Phi0 Phi1)
              ((operator k)
               (make-f-state Phi0 Phi1)))
            wave-numbers
            (f-state-Phi0 Phi)
            (f-state-Phi1 Phi))))
      (make-f-state (vector-map f-state-Phi0 modes)
                    (vector-map f-state-Phi1 modes))))
  ;; The evolution of a Fourier mode is a linear transformation.
  (define (mode-step k)
    (let* ((q (sqrt (+ (* k k) (* M M))))
           (theta (* c q dt))
           (C (cos theta))
           (S (if (= q 0)
                  (* c dt)
                  (/ (sin theta) q))))
      (λ (Psi)
        (let ((Phi0 (f-state-Phi0 Psi))
              (Phi1 (f-state-Phi1 Psi)))
          (make-f-state
           (+ (* (- C (* +i k S)) Phi0)
              (* M S Phi1))
           (- (* (+ C (* +i k S)) Phi1)
              (* M S Phi0)))))))
  (evolve))

;;;; Grid and initial state

;;; The grid

;; The ordering agrees with the FFT ordering:
;; 0, 1, 2, ..., N/2-1, -N/2, ..., -1
(define (make-wave-numbers length n)
  (let ((scale (/ (* 2.0 pi) length)))
    (build-vector n
                  (λ (j)
                    (let ((integer-k
                           (if (<= j (quotient (- n 1) 2))
                               j
                               (- j n))))
                      (* scale integer-k))))))

(define (make-grid length n)
  (let ((dx (/ length n)))
    (build-vector n
                  (λ (j)
                    (- (* j dx) (/ length 2.0))))))

;;; The initial state

(define (sinc x)
  (if (= x 0)
      1.0
      (/ (sin (* pi x)) (* pi x))))

;; A nice initial state: sinc in both components.
(define (initial-state-sinc xs)
  (let ((phi0 (vector-map sinc xs))
        (phi1 (vector-map sinc xs)))
    (make-x-state phi0 phi1)))

;;;; Diagnostics

;; |z|^2, also works when z is real.
(define (abs2 z)
  (+ (sqr (real-part z))
     (sqr (imag-part z))))

;; Integral [ |phi0|^2 + |phi1|^2 ] dx.
;; It should be conserved, up to floating-point roundoff.
(define (state-norm state dx)
  (let* ((phi0 (x-state-phi0 state))
         (phi1 (x-state-phi1 state))
         (n (vector-length phi0)))
    (* dx
       (let loop ((j 0) (total 0.0))
         (if (= j n)
             total
             (loop (+ j 1)
                   (+ total
                      (abs2 (vector-ref phi0 j))
                      (abs2 (vector-ref phi1 j)))))))))

;;;; Drawing

;;; Drawing a frame

;; Plot Re(phi0) in green and Re(phi1) in red against x, on a dc of any size.
;; The x range is [-len/2, len/2] and the y range is [-1, +1].
(define (draw-snapshot dc xs state len)
  (define-values (w h) (send dc get-size))
  (define (px x) (* w (/ (+ x (/ len 2.0)) len)))
  (define (py y) (* h (/ (- 1.0 y) 2.0)))
  (define (plot-component values color)
    (send dc set-pen color 2 'solid)
    (for ([x (in-vector xs)] [p (in-vector values)])
      (send dc draw-point (px x) (py (real-part p)))))
  (send dc set-pen "gray" 1 'solid)
  (send dc draw-line 0 (py 0.0) w (py 0.0))
  (plot-component (x-state-phi0 state) "green")
  (plot-component (x-state-phi1 state) "red")
  'done)

;;; Painting the canvas

;; The most recent frame to show: (list xs state time norm len), or #f.
(define *snapshot* #f)

;; Clear the dc, draw the snapshot, and label it with time and norm.
(define (paint-snapshot dc snap)
  (send dc set-background "white")
  (send dc clear)
  (when snap
    (match-define (list xs state time norm len) snap)
    (draw-snapshot dc xs state len)
    (send dc set-text-foreground "black")
    (send dc draw-text
          (format "t = ~a   norm = ~a"
                  (real->decimal-string time 2)
                  (real->decimal-string norm 6))
          10 10)))

;;;; The window

;; The window is reused between runs, as in the original.
(define *window* #f)   ; (cons frame canvas), or #f
(define *timer* #f)    ; the timer driving the time stepping, or #f

(define (make-window w h)
  (define f (new frame%
                 [label "1+1 D Dirac / Klein-Gordon"]
                 [width w]
                 [height h]))
  (define cv (new canvas%
                  [parent f]
                  [paint-callback (λ (cv dc) (paint-snapshot dc *snapshot*))]))
  (send f show #t)
  (cons f cv))

;;;; Running it

;; Milliseconds of idle time left to the GUI after every displayed frame.
;; If frames still don't appear until the end of a run on your machine, try
;; raising this (for example to 200).
(define frame-delay-ms 30)

;; Start the simulation and return at once. The optional argument is the
;; mass M. Calling run! again restarts it.
;;
;; The stepping is driven by a one-shot timer on the GUI's own thread. Each
;; tick shows one frame (repainting immediately), advances show-every steps,
;; and re-arms the timer frame-delay-ms later. The gap is deliberate: without
;; it the next tick is already due when this one finishes, and on some systems
;; repaint events then never get a turn until the run is over, so the window
;; stays blank until the last frame.
(define (run! [m 1.0])
  (define c 1.0)
  (define len 100.0)
  (define n 2048)
  (define dt 0.02)
  (define final-time 50.0)
  (define show-every 100)
  (define steps (exact-round (/ final-time dt)))
  (define dx (/ len n))
  (define xs (make-grid len n))
  (define ks (make-wave-numbers len n))
  (define advance (make-stepper c m dt ks))
  (define initial (initial-state-sinc xs))
  (unless *window* (set! *window* (make-window 1000 1000)))
  (send (car *window*) show #t)
  (when *timer* (send *timer* stop))
  (define step 0)
  (define state initial)
  ;; One frame: show the current state, then advance up to show-every steps.
  ;; Returns #t if there is more to do.
  (define (frame!)
    (define time (* step dt))
    (define norm (state-norm state dx))
    (set! *snapshot* (list xs state time norm len))
    (send (cdr *window*) refresh-now)
    (send (cdr *window*) flush)
    (printf "~a ~a\n" time norm)
    (cond [(>= step steps) #f]
          [else
           (define k (min show-every (- steps step)))
           (for ([i (in-range k)]) (set! state (advance state)))
           (set! step (+ step k))
           #t]))
  (define timer
    (new timer%
         [notify-callback
          (λ ()
            (when (and (send (car *window*) is-shown?)
                       (frame!))
              (send timer start frame-delay-ms #t)))]))
  (set! *timer* timer)
  (send timer start 1 #t)
  'started)

;; From a shell: racket dirac-1+1d-fourier.rkt 1     (the same as (run! 1))
;; With no argument it only prints a hint, so that DrRacket's Run button just
;; loads the definitions and you start things yourself with (run! 1).
(module+ main
  (define args (current-command-line-arguments))
  (cond
    [(= (vector-length args) 0)
     (displayln "Type (run! 1) to start (the argument is the mass M).")
     (displayln "From a shell: racket dirac-1+1d-fourier.rkt 1")]
    [else
     (define n (string->number (vector-ref args 0)))
     (unless (and n (real? n))
       (error 'dirac "the mass must be a real number, got ~a" (vector-ref args 0)))
     (run! (exact->inexact n))
     (yield 'wait)]))

;;;;;;;;;;;;;;;;;;;;;;;;;;; GJS code for 6.S952 ;;;;;;;;;;;;;;;;;;;;;;;;;;;;

#|
;;; The scmutils (CPH) fft
;;; F(k) = int f(x)exp(-ikx)dx and f(x) = int F(k) exp(+ikx)dk
;;; has the opposite sign convention used in the derivation
;;; of the program, so I reversed them here.
(define (x->f phi)
  (make-f-state (ifft (x-state-phi0 phi))
                (ifft (x-state-phi1 phi))))
(define (f->x Phi)
  (make-x-state (fft (f-state-Phi0 Phi))
                (fft (f-state-Phi1 Phi))))
;;; The advance is an exact Fourier-space time step:
(define (make-stepper c M dt wave-numbers)
  (define (evolve)
    (compose f->x evolve-each-mode x->f))
  (define (evolve-each-mode Phi)
    (map-modes mode-step Phi))
  (define (map-modes operator Phi)
    (let ((modes
           (vector-map
            (lambda (k Phi0 Phi1)
              ((operator k)
               (make-f-state Phi0 Phi1)))
            wave-numbers
            (f-state-Phi0 Phi)
            (f-state-Phi1 Phi))))
      (make-f-state (vector-map f-state-Phi0 modes)
                    (vector-map f-state-Phi1 modes))))
  ;; Continued on next slide
  ;; The evolution of a Fourier mode is a linear
  ;; transformation:
  (define (mode-step k)
    (let* ((q (sqrt (+ (* k k) (* M M))))
           (theta (* c q dt))
           (C (cos theta))
           (S (if (= q 0)
                  (* c dt)
                  (/ (sin theta) q))))
      (lambda (Psi)
        (let ((Phi0 (f-state-Phi0 Psi))
              (Phi1 (f-state-Phi1 Psi)))
          (make-f-state
           (+ (* (- C (* +i k S)) Phi0)
              (* M S Phi1))
           (- (* (+ C (* +i k S)) Phi1)
              (* M S Phi0)))))))
  (evolve))
(define (make-wave-numbers length n)
  ;; The ordering agrees with the FFT ordering:
  ;; 0, 1, 2, ..., N/2-1, -N/2, ..., -1
  (let ((scale (/ (* 2.0 pi) length)))
    (make-initialized-vector n
                             (lambda (j)
                               (let ((integer-k
                                      (if (<= j (quotient (- n 1) 2))
                                          j
                                          (- j n))))
                                 (* scale integer-k))))))
(define (make-grid length n)
  (let ((dx (/ length n)))
    (make-initialized-vector n
                             (lambda (j)
                               (- (* j dx) (/ length 2.0))))))
;;; A nice initial state: sinc in both components.
(define (initial-state-sinc xs)
  (let ((phi0
         (vector-map sinc xs))
        (phi1
         (vector-map sinc xs)))
    (make-x-state phi0 phi1)))
(define (sinc x)
  (if (= x 0)
      1.0
      (/ (sin (* :pi x)) (* :pi x))))
(define (state-norm state dx)
  ;; Integral [ |phi0|^2 + |phi1|^2 ] dx.
  ;; It should be conserved, up to floating-point roundoff.
  (let* ((phi0 (x-state-phi0 state))
         (phi1 (x-state-phi1 state))
         (n (vector-length phi0)))
    (* dx
       (let loop ((j 0) (total 0.0))
         (if (= j n)
             total
             (loop (+ j 1)
                   (+ total
                      (abs2 (vector-ref phi0 j))
                      (abs2 (vector-ref phi1 j)))))))))
(define (abs2 z)
  ;; |z|^2, also works when z is real.
  (+ (square (real-part z))
     (square (imag-part z))))
(define (draw-snapshot window xs state)
  (let ((phi0 (x-state-phi0 state))
        (phi1 (x-state-phi1 state)))
    (let loop ((j 0))
      (if (= j (vector-length xs))
          ’done
          (let ((x (vector-ref xs j))
                (p0 (vector-ref phi0 j))
                (p1 (vector-ref phi1 j)))
            (let ((rho (+ (abs2 p0) (abs2 p1))))
              (graphics-operation window
                                  ’set-foreground-color "green")
              (plot-point window x (real-part p0))
              (graphics-operation window
                                  ’set-foreground-color "red")
              (plot-point window x (real-part p1))
              (loop (+ j 1))))))))
(define *window* #f)
(define (run! #!optional m)
  (let* ((c 1.0)
         (m (if (default-object? m) 1.0 m))
         (len 100.0)
         (n 2048)
         (dt 0.02)
         (final-time 50.0)
         (show-every 100)
         (steps (inexact->exact
                 (round (/ final-time dt))))
         (dx (/ len n))
         (xs (make-grid len n))
         (ks (make-wave-numbers len n))
         (advance (make-stepper c m dt ks))
         (initial (initial-state-sinc xs))
         (window
          (if (not *window*)
              (frame (- (/ len 2)) (/ len 2) -1 +1 1000 1000)
              *window*)))
    (let loop ((step 0) (state initial))
      (if (= (modulo step show-every) 0)
          (let ((time (* step dt)))
            (graphics-clear window)
            (draw-snapshot window xs state)
            (display time)
            (display " ")
            (display (state-norm state dx))
            (newline))
          #f)
      (if (= step steps)
          (begin (set! *window* window)
                 ’done)
          (loop (+ step 1)
                (advance state))))))
|#

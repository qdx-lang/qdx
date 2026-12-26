(import (chezscheme))

(define (shuffled n seed)
  (let ([v (list->vector (iota n))])
    (let loop ([i (fx- n 1)] [seed seed])
      (when (fx>= i 1)
        (let* ([seed (fxlogand (fx+ (fx* seed 1103515245) 12345) #x7FFFFFFF)]
               [j (fxmodulo (fxsrl seed 8) (fx+ i 1))] [held (vector-ref v i)])
          (vector-set! v i (vector-ref v j)) (vector-set! v j held)
          (loop (fx- i 1) seed))))
    v))

(define (named v) (vector-map (lambda (x) (format "name_~a_of@compiler/check" (* x 7919))) v))

(define (build make keys)
  (let ([m (make)] [n (vector-length keys)])
    (do ([i 0 (fx+ i 1)]) ((fx= i n) m) (hashtable-set! m (vector-ref keys i) i))))

(define (look m keys)
  (let ([n (vector-length keys)])
    (let loop ([i 0] [s 0]) (if (fx= i n) s (loop (fx+ i 1) (fx+ s (hashtable-ref m (vector-ref keys i) 1)))))))

(define (once op make m keys asked absent r)
  (cond
    [(string=? op "none") (fxlogand r 1)]
    [(string=? op "build") (fx+ r (fx- (hashtable-size (build make keys)) (vector-length keys)))]
    [(string=? op "find") (fx+ r (look m asked))]
    [(string=? op "miss") (fx+ r (look m absent))]
    [(string=? op "walk")
     (let* ([v (hashtable-values m)] [n (vector-length v)])
       (let loop ([i 0] [s r]) (if (fx= i n) s (loop (fx+ i 1) (fx+ s (vector-ref v i))))))]
    [(string=? op "build and remove")
     (let ([t (build make keys)]) (vector-for-each (lambda (k) (hashtable-delete! t k)) asked) (fx+ r (hashtable-size t)))]
    [(string=? op "change a copy")
     (let ([t (hashtable-copy m #t)])
       (hashtable-set! t (vector-ref asked (fxmodulo r (vector-length asked))) r)
       (fx+ r (fx- (hashtable-size t) (vector-length keys))))]
    [else (error 'main "unknown" op)]))

(define (run op k make keys asked absent)
  (let ([m (build make keys)])
    (let loop ([r 0] [s 0]) (if (fx= r k) s (loop (fx+ r 1) (fx+ s (once op make m keys asked absent r)))))))

(let* ([args (cdr (command-line))] [op (list-ref args 2)] [n (string->number (list-ref args 3))] [k (string->number (list-ref args 4))]
       [keys (shuffled n 42)] [asked (shuffled n 7)] [absent (vector-map (lambda (i) (+ i n)) asked)])
  (display (if (string=? (list-ref args 1) "text")
               (run op k (lambda () (make-hashtable string-hash string=?)) (named keys) (named asked) (named absent))
               (run op k make-eqv-hashtable keys asked absent)))
  (newline))

;; A benign text plugin: uppercase one ASCII code point.
(module
  (func (export "process") (param $c i32) (result i32)
    (if (result i32)
      (i32.and
        (i32.ge_s (local.get $c) (i32.const 97))
        (i32.le_s (local.get $c) (i32.const 122)))
      (then (i32.sub (local.get $c) (i32.const 32)))
      (else (local.get $c)))))

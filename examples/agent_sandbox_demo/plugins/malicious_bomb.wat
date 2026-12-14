;; An unbounded loop: without a fuel budget it runs forever.
(module
  (func (export "run") (result i32)
    (loop $spin
      (br $spin))
    (i32.const 0)))

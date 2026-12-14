;; A settlement plugin whose zero-divisor case produces NaN.
(module
  (func (export "settle") (param $x i32) (result i32)
    (i32.reinterpret_f32
      (f32.div
        (f32.convert_i32_s (local.get $x))
        (f32.const 0)))))

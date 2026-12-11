(module
  (type $s (struct (field i32)))
  (type $a (array (mut i32)))
  (global $g (ref null $a) (array.new_fixed $a 2 (i32.const 1) (i32.const 2)))
  (global $h (ref null $s) (struct.new $s (i32.const 7)))
  (table 2 (ref null $a))
  (elem (table 0) (offset (i32.const 0)) (ref null $a) (item (array.new_fixed $a 1 (i32.const 3))) (item (ref.null $a)))
  (func (export "_start")
    global.get $g
    drop
    global.get $h
    drop
    i32.const 1
    i32.const 2
    array.new_fixed $a 2
    drop
  )
)

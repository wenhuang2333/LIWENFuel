| module | in(B) | out(B) | instrument(ms) | verify(ms) | bound(ms) |
| --- | --- | --- | --- | --- | --- |
| coverage_control | 259 | 775 | 4.00 | 3.34 | 2.59 |
| coverage_memory | 260 | 562 | 3.94 | 3.29 | 2.44 |
| coverage_numeric | 1197 | 1491 | 3.80 | 3.36 | 2.49 |
| coverage_reference | 128 | 456 | 3.44 | 3.07 | 2.27 |
| coverage_table | 148 | 444 | 3.65 | 3.09 | 2.30 |
| global_counter | 68 | 356 | 3.42 | 3.22 | 2.26 |
| memory_hello | 60 | 351 | 3.32 | 3.08 | 2.30 |
| simple_add | 56 | 347 | 3.35 | 3.13 | 2.23 |
| validate_smith_alpha | 154 | 428 | 3.23 | 3.03 | 2.23 |
| validate_smith_bravo | 169 | 447 | 3.05 | 2.88 | 2.56 |
| validate_smith_charlie | 283 | 605 | 3.65 | 3.35 | 2.58 |
| validate_smith_delta | 323 | 603 | 3.32 | 3.35 | 2.37 |
| validate_smith_echo | 166 | 449 | 3.53 | 3.48 | 2.64 |
| validate_smith_foxtrot | 463 | 743 | 3.22 | 3.27 | 2.16 |
| validate_smith_golf | 516 | 796 | 3.27 | 2.95 | 2.12 |
| validate_smith_hotel | 649 | 933 | 3.08 | 2.95 | 2.52 |
| validate_smith_india | 685 | 965 | 3.25 | 3.00 | 2.13 |
| validate_smith_juliet | 903 | 1186 | 3.11 | 2.92 | 2.13 |
| validate_smith_kilo | 571 | 854 | 3.13 | 2.85 | 2.14 |
| validate_smith_lima | 1158 | 1441 | 3.12 | 2.99 | 2.22 |
| add42 | 80 | 365 | 3.23 | 3.21 | 2.57 |
| fib | 141 | 494 | 3.27 | 2.93 | 2.21 |
| fib_slow | 125 | 461 | 3.14 | 2.95 | 2.17 |
| import_side_effect | 86 | 377 | 3.24 | 3.00 | 2.18 |
| print42 | 7192 | 13276 | 14.70 | 4.80 | 2.64 |
| print_str | 1693 | 3564 | 6.40 | 3.64 | 2.35 |

Summary: 26 modules; median instrument 3.30 ms, verify 3.09 ms, bound 2.28 ms

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.4 ms
  metered:  18.3 ms
  ratio:    2.87x
```

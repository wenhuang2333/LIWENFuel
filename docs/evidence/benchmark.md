| module | in(B) | out(B) | instrument(ms) | verify(ms) | bound(ms) |
| --- | --- | --- | --- | --- | --- |
| coverage_control | 259 | 775 | 3.49 | 2.81 | 2.02 |
| coverage_memory | 260 | 562 | 3.32 | 2.86 | 2.03 |
| coverage_numeric | 1197 | 1491 | 3.18 | 2.90 | 2.01 |
| coverage_reference | 128 | 456 | 3.00 | 2.77 | 2.06 |
| coverage_table | 148 | 444 | 3.18 | 2.78 | 1.96 |
| global_counter | 68 | 356 | 2.93 | 2.76 | 2.07 |
| memory_hello | 60 | 351 | 2.99 | 2.68 | 1.96 |
| simple_add | 56 | 347 | 2.95 | 2.77 | 1.97 |
| validate_smith_alpha | 154 | 428 | 2.97 | 2.86 | 2.19 |
| validate_smith_bravo | 169 | 447 | 2.83 | 2.97 | 1.94 |
| validate_smith_charlie | 283 | 605 | 3.07 | 2.89 | 2.03 |
| validate_smith_delta | 323 | 603 | 2.98 | 2.76 | 1.83 |
| validate_smith_echo | 166 | 449 | 2.89 | 2.71 | 1.88 |
| validate_smith_foxtrot | 463 | 743 | 3.04 | 2.75 | 1.95 |
| validate_smith_golf | 516 | 796 | 2.96 | 2.79 | 1.86 |
| validate_smith_hotel | 649 | 933 | 3.02 | 2.67 | 1.87 |
| validate_smith_india | 685 | 965 | 2.97 | 2.68 | 1.89 |
| validate_smith_juliet | 903 | 1186 | 2.89 | 2.70 | 1.98 |
| validate_smith_kilo | 571 | 854 | 2.86 | 2.70 | 1.94 |
| validate_smith_lima | 1158 | 1441 | 3.07 | 2.72 | 1.90 |
| add42 | 80 | 365 | 3.01 | 2.85 | 1.99 |
| fib | 141 | 494 | 2.95 | 2.82 | 1.93 |
| fib_slow | 125 | 461 | 3.08 | 2.74 | 2.12 |
| import_side_effect | 86 | 377 | 2.91 | 2.78 | 1.96 |
| print42 | 7192 | 13276 | 14.14 | 4.73 | 2.50 |
| print_str | 1693 | 3564 | 6.19 | 3.47 | 2.30 |

Summary: 26 modules; median instrument 3.00 ms, verify 2.78 ms, bound 1.97 ms

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  16.1 ms
  ratio:    2.57x
```

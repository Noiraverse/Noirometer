# Where it stopped, and what comes next

Version 0.0.15. The window uses Noice 0.1.0, which has no SDL and only opens windows on Windows for now.

## The terminal version against btop

A first comparison on Linux, in a cloud machine with 4 cores and about 90 processes. Both refresh once a second in a terminal of 160 x 50 and sort by memory. btop 1.4.8 was built from its source. The first picture is the middle of 5 starts, until a certain program stands in the list. Processor use comes from one run of 8 seconds, and the memory (Pss) from the end of it.

| | First picture | Memory | Processor, of one core |
|---|---|---|---|
| btop, 500 more programs | 26.3 ms | 4.8 MB | 0.63% |
| Noirometer 0.0.15, 500 more programs | 10.0 ms | 0.6 MB | 0.48% |

Without the 500, version 0.0.13 opened in 5.9 ms against 12.7 ms. btop shows more, such as temperatures and disks. With 2,000 more programs it hasn't been compared yet.

## Next

1. Terminal: compare again on Linux, with several runs and with 2,000 more programs.
2. Terminal: try it on Windows, and compare it there with btop4win.
3. Window: measure opening, memory and processor use again with Noice 0.1.0. The numbers in [goals.md](goals.md) are from the old Noice.
4. Window: icons of the programs.
5. Window: measure `--measure` on Windows again. Asking for the network and the graphics card took about 2.7 ms a second in 0.0.11. Since 0.0.13 that only happens every fifth second while the charts are closed.
6. The race on Windows. It ran for 3 minutes and broke off, so there are no numbers that count. btop4win needs another way to start there, because `conhost.exe` crashed on a preview build of Windows 11 when the script started it.
7. Startup programs, processes as a tree, priority, services.

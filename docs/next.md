# Where it stopped, and what comes next

Version 0.1.1 is the first beta. Since then, startup programs can be switched on and off. GitHub builds it and installs it on three kinds of Windows. "Run workflow" on the page of the [CI workflow](https://github.com/Noiraverse/TaskRadar/actions/workflows/ci.yml) publishes the version in `version.txt`, with the text of that version in `release/notes`. The window uses Noice 0.1.0, which has no SDL and only opens windows on Windows for now.

## The terminal version against btop

A first comparison on Linux, in a cloud machine with 4 cores and about 90 processes. Both refresh once a second in a terminal of 160 x 50 and sort by memory. btop 1.4.8 was built from its source. The first picture is the middle of 5 starts, until a certain program stands in the list. Processor use comes from one run of 8 seconds, and the memory (Pss) from the end of it.

| | First picture | Memory | Processor, of one core |
|---|---|---|---|
| btop, 500 more programs | 26.3 ms | 4.8 MB | 0.63% |
| Task Radar 0.0.15, 500 more programs | 10.0 ms | 0.6 MB | 0.48% |

Without the 500, version 0.0.13 opened in 5.9 ms against 12.7 ms. btop shows more, such as temperatures and disks. With 2,000 more programs it hasn't been compared yet.

## Next

1. Terminal: compare again on Linux, with several runs and with 2,000 more programs.
2. Terminal: try it in Windows Terminal. It has only run in the classic console so far.
3. The full race on Windows, on an open screen and with the Task Manager of Windows. [goals.md](goals.md) has what was measured on a hidden desktop.
4. Startup programs: list Store apps and scheduled tasks too, and switch those for everyone, which needs an administrator.
5. A signature, so that Windows warns people less. SignPath signs open-source projects for free, but only after a first release.
6. Say when there is a new version.
7. Processes as a tree, priority, services.

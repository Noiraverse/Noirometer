# Goals

These are the numbers Task Radar should reach on an ordinary Windows PC with about 300 processes.

| What | Goal | Measured |
|---|---|---|
| From the start to a full list | under 200 ms | Not measured. The window is there after 41 ms (version 0.0.15, middle of 8 starts) |
| Its own memory, private working set | under 20 MB | 10 to 15 MB, depending on the size of the window (version 0.0.15) |
| Its own processor use, window open, one refresh a second | under 0.5% of one core | 0.42% (version 0.0.15, middle of 5 runs of 30 seconds with `--measure`) |
| Files to download | under 6 MB together | 2.5 MB, one file (version 0.0.14) |

The PC had Windows 11, an AMD Ryzen 7 5700X3D and about 225 processes. The window was on a hidden desktop during the measuring, so these numbers can change when it is really shown.

About 40% of the processor use is Windows putting the list together, which every task manager that asks for it has to pay. Asking for the cores, the network and the graphics card takes about 27%, and drawing and waiting about 20%.

On Linux, in a small cloud machine with about 90 processes, version 0.0.4 uses 15 MB (Pss) and 0.4% of one core. That was one run of 10 seconds on a virtual screen.

## Other task managers

The script in [race/](../race) ran with `-Locked`, on the same PC and a hidden desktop. It can't see there when a list is readable, so this says when the window opens. A full race on an open screen, with the Task Manager of Windows, is still missing.

| | Window opens | Private memory | Processor, of one core | Memory with 500 more programs | Processor with 500 more |
|---|---|---|---|---|---|
| Task Radar 0.0.15 | 41 ms | 14.6 MB | 0.39% | 15.7 MB | 0.43% |
| Task Radar 0.0.15 in the terminal | 49 ms | 5.3 MB | 0.52% | 6.3 MB | 0.59% |
| btop4win | 48 ms | 11.9 MB | 2.70% | 13.3 MB | 3.81% |
| System Informer | 203 ms | 47.2 MB | 0.96% | 127.2 MB | 1.55% |

These are middle values of 8 starts, and of 2 runs for memory and processor. With 500 more programs there was only one run. The two in the terminal include Windows' console, whose window opens before the list is in it. System Informer shows much more about each program. WinRust's Task Manager didn't start on this Windows (error 0xC0000139), so it's missing. The icons came after this version. They added about 1.3 MB.

| Project | What it does well | Where Task Radar can win |
|---|---|---|
| [System Informer](https://github.com/winsiderss/systeminformer) | Shows nearly everything about a process: handles, modules, threads, memory | Much less to learn. It won't match that depth |
| [btop4win](https://github.com/aristocratos/btop4win) | A whole PC on one screen in the terminal | A normal window, for people who don't use a terminal |
| [WinRust](https://github.com/HuhDept/WinRust) | A small Task Manager in Rust, as part of a Windows shell | It works by itself and leaves the rest of Windows alone. Speed and memory have to be measured |
| [NeoHtop](https://github.com/Abdenasser/neohtop) | Looks good, search with several words, runs on three systems | It draws its window with web technology (Tauri and Svelte), so memory is the thing to compare |
| [TaskExplorer](https://github.com/DavidXanatos/TaskExplorer) | Sockets, handles, and views that update live | A much smaller download and no driver |

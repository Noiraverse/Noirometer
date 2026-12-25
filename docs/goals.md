# Goals

These are the numbers Noirometer should reach on an ordinary Windows PC with about 300 processes.

| What | Goal | Version 0.0.4 |
|---|---|---|
| From the start to a full list | under 200 ms | Not measured. The window is there after 110 to 144 ms (5 starts) |
| Its own memory, private working set | under 20 MB | 17.4 MB |
| Its own processor use, window open, one refresh a second | under 0.5% of one core | 0.62% (one run of 25 seconds) |
| Files to download | under 6 MB together | 2.2 MB, and SDL3 comes on top |

The PC had Windows 11, 20 cores and 313 processes. Its screen was locked during the measuring, so these numbers can change when the window is really shown. They are a first look, not a comparison with anything.

On Linux, in a small cloud machine with about 90 processes, the same version uses 15 MB (Pss) and 0.4% of one core. That was one run of 10 seconds on a virtual screen.

## Other task managers

We haven't raced any of them yet. The script in [race/](../race) will do that for the first three and for the one Windows has.

| Project | What it does well | Where Noirometer can win |
|---|---|---|
| [System Informer](https://github.com/winsiderss/systeminformer) | Shows nearly everything about a process: handles, modules, threads, memory | Much less to learn. It won't match that depth |
| [btop4win](https://github.com/aristocratos/btop4win) | A whole PC on one screen in the terminal | A normal window, for people who don't use a terminal |
| [WinRust](https://github.com/HuhDept/WinRust) | A small Task Manager in Rust, as part of a Windows shell | It works by itself and leaves the rest of Windows alone. Speed and memory have to be measured |
| [NeoHtop](https://github.com/Abdenasser/neohtop) | Looks good, search with several words, runs on three systems | It draws its window with web technology (Tauri and Svelte), so memory is the thing to compare |
| [TaskExplorer](https://github.com/DavidXanatos/TaskExplorer) | Sockets, handles, and views that update live | A much smaller download and no driver |

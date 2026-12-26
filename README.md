<p align="center"><img src="assets/logo/task_radar_logo.png" alt="The logo: a cream cat sitting inside a grey dial" width="320"></p>

# Task Radar

An open-source task manager, for Windows first, made with [Noira](https://github.com/Noiraverse/Noira) and [Noice](https://github.com/Noiraverse/Noice).

![Task Radar with a list of programs and three small charts](assets/pictures/task_radar.png)

![Charts for each core, the network and the graphics card](assets/pictures/charts.png)

Everything in these pictures is made up. `TaskRadar --demo` shows the same.

**Status:** beta. The window is for Windows 10 and 11. On Linux there is a version for the terminal, which you have to build yourself.

## Get it

[Download the newest version](https://github.com/Noiraverse/TaskRadar/releases) and open one of these two:

- `TaskRadar-Setup.exe` installs it, with an entry in the Start menu. It needs no administrator, and you can remove it under Settings > Apps.
- `TaskRadar.exe` is the same program in one file, and runs without installing.

The files aren't signed yet, so Windows will probably say "Windows protected your PC". Choose "More info" and then "Run anyway".

## What it does

- Lists the running programs with their processor use, memory, and reading and writing, once a second
- Puts the processes of one program together, or shows every process
- Shows each program's own icon
- Sorts by any column, and searches for several names or process numbers at once, such as `chat, music`
- Says where the chosen program is and how long it has been running
- With a double click, shows who started it and with which command
- With a right click, opens its folder or copies its name or path
- Keeps the order, the view and the place of the window for the next time
- Ends a program after asking. On Windows it refuses the ones that Windows can't run without
- Draws the last minute of processor, memory, and reading and writing
- Lists the programs that start with Windows, and switches yours off and on. A history keeps each change, with an Undo beside it. [More about it](#startup-programs)
- Has a page with charts for each core, the network and the graphics card

### Startup programs

![The page with startup programs: a switch for each, and below it what was changed, with Undo](assets/pictures/startup.png)

A switch does the same as the one in the Task Manager of Windows, so a program that is off here is off there too. Task Radar never deletes an entry, and switching one off doesn't end the program if it is running.

Programs marked "Everyone" start for all people who use the PC. Only an administrator may switch those, and Task Radar can't ask for one yet. Apps from the Microsoft Store and scheduled tasks aren't in the list yet either.

Microsoft doesn't document how Windows remembers which programs are off. [A test](release/startup.ps1) compares Task Radar with Windows on Windows 11 and on Windows Server 2022 and 2025. When Task Radar finds something there that it doesn't know, it changes nothing and tells you.

The history is in `%APPDATA%\Task Radar\startup history.txt`, with the last 500 changes. If you uninstall Task Radar, the history goes away and the programs stay as you switched them.

### In a terminal

There is also a small version for the terminal, with the list, sorting, search, ending a program and the charts. It works on Linux and Windows.

[docs/goals.md](docs/goals.md) has the numbers we want to reach, and the other task managers we compare with.

## Build it

You need Noira 0.3.0 or later, and Noice 0.1.0 for the window.

1. Copy Noice's `libraries` folder into this one.
2. `noira build main.na --window --out TaskRadar.exe`

That makes one file, which needs nothing beside it. From Linux, add `--for windows`.

For the installer, on Windows and with [Inno Setup 6](https://jrsoftware.org/isinfo.php):

1. `noira build main.na --window --out build/TaskRadar.exe`
2. `noira run release/label.na build/TaskRadar.exe` puts the icon and the version into it.
3. `ISCC release\task_radar.iss` makes `build\TaskRadar-Setup.exe`.

GitHub does all of this for every change, and installs the result on Windows Server 2022 and 2025 and on Windows 11 for ARM.

The terminal version doesn't need Noice: `noira build terminal.na --out taskradar-terminal`

`noira test tests.na` runs the tests. `TaskRadar --measure` works for 35 seconds, prints how much processor time the app itself needs and for what, and closes.

## What is here

| Folder or file | What is in it |
|---|---|
| `main.na` | The window |
| `programs.na` | The list: adding up, sorting out, searching |
| `windows.na`, `linux.na` | What asks the system |
| `pc.na`, `charts.na` | Each core, the network and the graphics card, and their charts |
| `terminal.na` | Task Radar in a terminal. `terminal_linux.na` and `terminal_windows.na` read its keys, and `words.na` has its texts |
| `startup.na`, `switches.na` | The programs that start with Windows, their switches and the history. `registry.na` reads and writes the registry |
| `acts.na` | Ending a program, and asking about it |
| `demo.na` | The made-up programs |
| `measure.na` | Counts the app's own processor time |
| [release/](release) | The icon, the version and the installer, and tests that install it and compare its startup switches with Windows |
| [reader/](reader) | The first test: reading the list from Windows, in Noira and in Rust |
| [race/](race) | Measures task managers side by side on Windows |
| [docs/first-numbers.md](docs/first-numbers.md) | How it's measured, and the results so far |

## The name

Task Radar keeps an eye on what your PC is busy with. Until version 0.0.22 it was called Noirometer. The logo is a placeholder for now.

## License

[Apache 2.0](LICENSE)

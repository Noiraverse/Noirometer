<p align="center"><img src="assets/logo/noirometer_logo.png" alt="Noirometer logo: a cream cat sitting inside a grey dial" width="320"></p>

# Noirometer

An open-source task manager, for Windows first, made with [Noira](https://github.com/Noiraverse/Noira) and [Noice](https://github.com/Noiraverse/Noice).

![Noirometer with a list of programs and three small charts](assets/pictures/noirometer.png)

![Charts for each core, the network and the graphics card](assets/pictures/charts.png)

Everything in these pictures is made up. `noirometer --demo` shows the same.

**Status:** early work. The app runs on Windows 11 and on Linux, and it can end a program on both. We haven't raced it against other task managers yet, and there is no download.

## What it does

- Lists the running programs with their processor use, memory, and reading and writing, once a second
- Puts the processes of one program together, or shows every process
- Sorts by any column, and searches for several names or process numbers at once, such as `chat, music`
- Says where the chosen program is and how long it has been running
- With a double click, shows who started it and with which command
- With a right click, opens its folder or copies its name or path
- Keeps the order, the view and the place of the window for the next time
- Ends a program after asking. On Windows it refuses the ones that Windows can't run without
- Draws the last minute of processor, memory, and reading and writing
- Has a page with charts for each core, the network and the graphics card. On Linux, the last one only comes with an AMD card

There is also a small version for the terminal, with the list, sorting, search, ending a program and the charts. It works on Linux and hasn't been tried on Windows yet.

[docs/goals.md](docs/goals.md) has the numbers we want to reach, and the other task managers we compare with.

## Build it

You need Noira 0.3.1, Noice 0.0.249 and SDL3.

1. Copy Noice's `libraries` folder into this one.
2. Noice 0.0.249 needs two small changes for Noira 0.3: `patch -p0 < patches/noice-0.0.249.patch`
3. `noira build main.na --window --out noirometer.exe`
4. Put `SDL3.dll` beside it. On Linux that's `libSDL3.so.0`.

The terminal version needs neither Noice nor SDL3: `noira build terminal.na --out noirometer-terminal`

`noira test tests.na` runs the tests. `noirometer --measure` works for 35 seconds, prints how much processor time the app itself needs and for what, and closes.

## What is here

| Folder or file | What is in it |
|---|---|
| `main.na` | The window |
| `programs.na` | The list: adding up, sorting out, searching |
| `windows.na`, `linux.na` | What asks the system |
| `pc.na`, `charts.na` | Each core, the network and the graphics card, and their charts |
| `terminal.na` | Noirometer in a terminal. `terminal_linux.na` and `terminal_windows.na` read its keys, and `words.na` has its texts |
| `acts.na` | Ending a program, and asking about it |
| `demo.na` | The made-up programs |
| `measure.na` | Counts the app's own processor time |
| [reader/](reader) | The first test: reading the list from Windows, in Noira and in Rust |
| [race/](race) | Measures task managers side by side on Windows |
| [docs/first-numbers.md](docs/first-numbers.md) | How it's measured, and the results so far |

## The name

"Noirometer" puts "noir" in front of "meter": it measures what your PC is busy with, as a thermometer does with the heat. The logo is a placeholder for now.

## License

[Apache 2.0](LICENSE)

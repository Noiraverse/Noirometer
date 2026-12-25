# First numbers

Measured on 25 December 2026.

## Reading the list of programs

`reader/` gets all running programs from Windows with one call to `NtQuerySystemInformation`, then works out each name, memory, processor time and load, adds up programs with the same name and sorts them. `snapshot.rs` does the same in ordinary Rust. `tuned.rs` is Rust made faster by hand, with a quicker hash and memory reserved in advance.

Microseconds for one refresh without the call to Windows, on made-up lists in the layout of Windows. Middle of 9 runs, one core, Linux in the cloud (Xeon at 2.1 GHz, a shared machine). All three gave the same results.

| Programs | Noira 0.3.1 | Rust | Rust, tuned |
|---|---|---|---|
| 100 | 17 (16 to 25) | 25 (24 to 31) | 18 (16 to 23) |
| 500 | 80 (69 to 109) | 110 (100 to 168) | 70 (66 to 85) |
| 2,000 | 316 (286 to 443) | 451 (409 to 658) | 356 (274 to 460) |

The ranges of Noira and tuned Rust overlap, so those two count as even.

| | Noira | Rust |
|---|---|---|
| Size of the reader for Windows | 136 KB | 868 KB |
| Time to build it | 0.15 s | 0.92 s |

Rust was built with `opt-level=3`, without debug symbols and with the GNU tools. With Microsoft's tools its size would be another one.

On a real PC with 280 programs (Ryzen 7 5700X3D, Windows 11 Pro 26H2), in microseconds for one refresh, middle of 500, two runs each:

| | Noira | Rust |
|---|---|---|
| The call to Windows | 1,434 and 1,442 | 1,439 and 1,439 |
| Own work | 47 and 48 | 118 and 118 |

So Windows takes most of the time, and that part is the same for every language. The tuned Rust wasn't measured there.

## btop on Linux

btop 1.3.0 in a terminal of 160 x 50, one refresh a second, on the same Linux machine in the cloud. A trial of the method: 5 openings, and one run of 12 seconds for the rest.

| Extra programs | First picture | Memory (PSS) | Processor, of one core |
|---|---|---|---|
| 0 | 12 to 21 ms | 4.7 MB | 0.2% |
| 500 | 26 to 43 ms | 4.6 MB | 0.8% |
| 2,000 | 57 to 65 ms | 5.5 MB | 2.5% |

The terminal around btop isn't in these numbers.

## What Noira lacks for this

- No function makes a text out of `bytes`. Each name goes through a list of ints first.
- `get_int64` is missing, so every large number is put together from two halves.
- Windows gives names by address. `bytes` don't tell their own, so the reader gets it from `memmove`, which gives back what it was given.

## The race on Windows

Nothing of this is measured yet. This is only the plan.

`race/race.ps1` measures Noirometer, Windows Task Manager, System Informer, WinRust's Task Manager and btop4win in turn:

- **Opening**, 8 times each after a first one that is kept apart. It takes pictures of the window all the time. The names count as readable when the picture has 40% of the detail that it has 3 seconds later, and the list as filled in at 90%, because some programs add user names and descriptions afterwards. `detail.csv` has every step, and the last picture of the first round is saved.
- **Memory** (private working set) after 20 seconds, and **processor time** over a minute, in a window of 1200 x 800. The time comes from the cycles that Windows counts for each program. Its usual times go in ticks of about 16 ms and showed 0 for Noirometer over a whole minute.
- The same with 500 and 2,000 more programs, and the reader in Noira and Rust beside it.
- **Size** on the disk.

All of them refresh once a second. That is the default of all but btop4win, which is set to it.

It needs administrator rights, because Windows Task Manager runs with them. It installs nothing, only ends programs that it started, and puts back the settings of Windows Task Manager. Nobody should use the PC meanwhile. The race takes about 17 minutes, `-Quick` is a trial of about 3, and `-Long` takes about 45. A rival that fails is left out, and the others go on.

`-Locked` is for a PC whose screen is locked, and needs no administrator rights. It leaves out Windows Task Manager and the pictures, and measures the size, the time until there is a window, the memory and the processor time. Programs may draw less behind a locked screen, so that is only a first look.

Noirometer itself goes into `rivals/noirometer`. Its terminal version goes into `rivals/noirometer-terminal`. Two rivals have to be downloaded first, from their own release pages:

- [System Informer](https://github.com/winsiderss/systeminformer/releases), the portable ZIP, into `rivals/systeminformer`
- [btop4win](https://github.com/aristocratos/btop4win/releases) into `rivals/btop4win`. Its page says that Windows 11 may wrongly take it for a virus.

WinRust's Task Manager goes into `rivals/winrust`. We built it from [its source](https://github.com/HuhDept/WinRust) at commit `add1293` with `cargo build --release -p rtaskmgr-win32`, so its installer isn't needed. Our file is 1.8 MB, and its own release may be smaller. Without the installer it only writes its settings, and the script removes those again. The first time it closes, it asks whether to stay beside the clock, and the script ends it then.

The reader and the extra programs are built in the folder `reader`:

```
noira build live.na --out ../race/live_na.exe
noira build crowd.na --out ../race/crowd.exe
rustc --edition 2024 -C opt-level=3 -C strip=symbols -o ../race/live_rs.exe live.rs
```

A run only counts when the measured window was in front at least 99% of the time. The others are thrown out and repeated up to twice, and `raw.csv` lists them too.

**Tried so far:** in Windows Sandbox, the opening, memory and processor rounds work for Windows Task Manager and System Informer. The Sandbox blocks programs without a signature, so WinRust's Task Manager, btop4win and our own programs couldn't start there. `-Quick` comes first on a real PC.

System Informer asks at its first start whether it may check files online, and takes a closed window for a yes. The script turns that off before it starts it.

## Windows Sandbox

`race/trial.wsb` starts the short trial in Windows Sandbox, where mistakes stay inside: it has no network, and everything but the results is gone when it closes. It blocks programs without a signature. Speed numbers have to come from the real PC, because the Sandbox is a virtual machine. It needs Windows Pro, Enterprise or Education, and has to be turned on in Windows first.

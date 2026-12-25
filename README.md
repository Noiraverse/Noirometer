<p align="center"><img src="assets/logo/noirometer_logo.png" alt="Noirometer logo: a cream cat sitting inside a grey dial" width="320"></p>

# Noirometer

An open-source task manager, planned for Windows first and made with [Noira](https://github.com/Noiraverse/Noira) and [Noice](https://github.com/Noiraverse/Noice).

**Status:** there is no app yet. So far there is a small program that reads the list of running programs, and a script that measures other task managers, so that we know which numbers to beat.

## What it will do

The first version will show the running programs in a list that you can sort and search, with charts for the processor and the memory. It will end a program after asking. It should open quickly and use little of your PC itself.

What you see and what asks the system will be two separate parts, so that Linux can follow later.

## What is here

| Folder | What is in it |
|---|---|
| [reader/](reader) | Reads the list of programs from Windows, in Noira and in Rust |
| [race/](race) | Measures task managers side by side on Windows |
| [docs/first-numbers.md](docs/first-numbers.md) | How it's measured, and the results so far |

## The name

"Noirometer" puts "noir" in front of "meter": it measures what your PC is busy with, as a thermometer does with the heat. The logo is a placeholder for now.

## License

[Apache 2.0](LICENSE)

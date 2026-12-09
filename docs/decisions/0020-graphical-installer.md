# 0020 — A graphical installer: LARP-Setup.exe over install.ps1

**Status:** accepted (2026-12-09, by the owner: "a real .exe, even unsigned") — builds on
[0017](0017-box-and-extensions.md) (step 7, the one-click installer).

## Context

Installing LARP meant double-clicking `Install LARP.cmd`: a PowerShell console with English text,
`[y/N]` questions and a disk list to type into. Friends got there, but the console looks like a
script, its errors were easy to miss, and the real cases of December 2026 (a restart needed,
virtualization off in the BIOS, a WSL too old, a hard disk, an install left half-way) were each
a wall of text. The owner asked for a clean, complete launcher in LARP's look.

## Decision

1. **One window, `LARP Setup`** (`box/windows/Setup.cs`, WinForms painted in "Jade & Tide",
   French when Windows is in French, else English), a wizard in four steps shown at the top:
   **Welcome** (what this PC has: Windows, WSL, virtualization, space, an open LARP window),
   **Options** (a new install: the disk as cards with free space and SSD/HDD, the Linux user name,
   the Ricing extension on or off; an update: what will happen; both: open LARP at the end),
   **Installation** (the steps, a percentage and a bar, the current action, and the log itself
   in a pane beside them, colored, scrollable), **Done** (what to do next), or *Restart now*, or
   what failed in plain words with *Make a report* (`larp report`) and *Open the log*
   (`%LOCALAPPDATA%\LARP\install.log`). It installs or updates: the same file does both.
2. **It does not reimplement the installer.** `install.ps1` stays the one place that installs; the
   window runs it hidden with `-Yes` (and `-Location`, `-User`, `-Extensions none` from the
   Options page), after `install.ps1
   -Probe`, which prints what the first page shows and changes nothing. With `LARP_SETUP_GUI=1`
   the scripts print `@@` lines (step, need restart, fail reason, done) the window reads; nothing
   changes for the console.
3. **A real .exe, built with no SDK.** The C# compiler of the .NET Framework (every Windows 10
   and 11, already used for `LARP.exe`). Two builds of the same source by
   `box/windows/build-setup.ps1`:
   - **`LARP-Setup.exe`** attached to each release by CI (`release.yml`, a Windows runner): LARP is
     inside it (a zip resource of what `install.ps1` copies), unpacked to
     `%LOCALAPPDATA%\LARP\setup\payload` when it starts. Download it, double-click it: no zip to
     extract.
   - **`Install LARP.cmd`** in a clone or a source zip: builds the window without the payload in a
     few seconds and opens it on that folder. With options, or if the build fails, it runs
     `install.ps1` in the console as before.
4. **Unsigned, on purpose for now.** A downloaded unsigned exe gets SmartScreen's "Windows protected
   your PC" once (*More info › Run anyway*); the README says so. The exe asks for no administrator
   rights (`asInvoker`); only `wsl --install` asks, as before. To stay clear of antivirus
   heuristics, PowerShell is started with `-File` (never `-EncodedCommand`) and nothing is
   downloaded by the exe itself. Signing (a certificate, or Azure Trusted Signing) is left for when
   the repository is public.

## Consequences

- Windows 10 21H2+ and 11 both work: .NET Framework 4.8 and its compiler are part of them.
- The CI builds `LARP-Setup.exe` on every push (Windows job) and keeps it 14 days as a run
  artifact, and checks that `install.ps1 -Probe` answers.
- A new question in `install.ps1` must have a `-Yes` answer and, if the user should choose, a
  `-Probe` line and a place in the window; a new way to fail should get a `@@fail` reason.

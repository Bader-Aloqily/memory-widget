# Memory Widget: a free macOS menu bar RAM and memory monitor

[![Latest release](https://img.shields.io/github/v/release/Bader-Aloqily/memory-widget)](../../releases/latest)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
![Apple silicon + Intel](https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-lightgrey)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

**Is your Mac slow because it's out of memory?** Memory Widget answers that from the menu bar. It shows your **RAM usage**, the kernel's **memory pressure**, how much **swap** (disk used as memory) is in use, and **which apps are using the most memory**, all in plain language, without opening Activity Monitor.

<img src="docs/screenshot.png" width="340" alt="Memory Widget, a macOS menu bar app showing RAM usage, memory pressure, swap and the apps using the most memory">

It sits in the menu bar as a coloured dot and a percentage:

- 🟢 **Memory is fine.** Slowness isn't coming from memory.
- 🟡 **Memory is tight.** The Mac is using the disk as extra memory (swap), which is slower.
- 🔴 **Out of memory.** This is why your Mac is slow. Close the biggest app, or restart.

## Features

- **Live RAM usage** in the menu bar, updated every 3 seconds.
- **Memory breakdown:** apps, macOS itself (wired), compressed memory, cache and free space, each explained in one line.
- **Swap monitor.** How much disk is being used as memory, which is the usual reason a Mac feels slow.
- **Memory pressure** read straight from the macOS kernel, the same signal Activity Monitor's graph uses.
- **Top memory users, grouped by app.** Chrome's, Brave's or VS Code's dozens of helper processes add up to one line.
- **10-minute history chart.**
- **Start at login** switch.
- **Lightweight and private:** about 30 MB, no permissions, no network, no tracking. A single Swift file you can read in five minutes.

## Install

Requires macOS 13 (Ventura) or later, including Sonoma, Sequoia and Tahoe. Works on Apple silicon and Intel Macs.

### Option 1: download

1. Download `MemoryWidget.zip` from the [latest release](../../releases/latest) and unzip it.
2. Drag **Memory Widget** into your Applications folder.
3. The first time you open it, macOS will warn that the developer can't be verified, because the app isn't notarized by Apple. Right-click the app, choose **Open**, then **Open** again. Or run this once in Terminal:
   ```bash
   xattr -dr com.apple.quarantine "/Applications/Memory Widget.app"
   ```

### Option 2: build from source

Needs the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Bader-Aloqily/memory-widget.git
cd memory-widget
./build.sh           # builds into ~/Applications and opens it
./build.sh --login   # same, and starts it at every login
```

## Start at login

Click the widget and turn on **Start at login**. You can also manage it in System Settings → General → Login Items.

## Uninstall

Click the widget, turn off **Start at login**, click **Close widget**, then delete the app.

## A real example

On 6 December 2026, a 16 GB MacBook Pro (M1 Pro) felt slow. Memory Widget showed **9.4 GB of a 10 GB swap file in use** and 5.7 GB of compressed memory, with only 1.5 GB of cache left. The cause was not one big app. It was the pile: a browser with about 50 helper processes (3.7 GB), five idle AI coding sessions (about 2 GB) and 13 forgotten local dev servers. After closing the idle sessions and the dev servers and restarting, swap went to **0 MB** and memory pressure went back to green.

## FAQ

### Why is my Mac so slow?
A Mac usually slows down because it has run out of RAM. macOS then compresses memory and moves the overflow to the disk as swap, and both make apps wait. Memory Widget shows this directly: a yellow or red dot plus several GB under "Disk used as memory" means memory is the cause. Close the biggest app on its list, or restart to empty the swap.

### How do I see RAM usage in the Mac menu bar?
macOS has no built-in menu bar RAM indicator. Memory Widget, a free open-source app, adds one: a coloured dot and the percentage of RAM in use. Click it for a breakdown of app, system, compressed and cached memory, the swap in use and the apps using the most memory. It works on macOS 13 and later, on Apple silicon and Intel.

### What is memory pressure on a Mac?
Memory pressure is how hard macOS has to work to find free RAM. It's a better health sign than "memory used", because macOS deliberately fills spare RAM with cache. Green means there's room. Yellow means macOS is compressing memory and swapping. Red means it's out of memory. Memory Widget takes its colour from the kernel's own pressure level, the same signal behind Activity Monitor's graph.

### What is swap on a Mac, and is it bad?
Swap is disk space macOS uses as overflow memory when RAM is full. A few hundred MB is normal. Several GB means apps are waiting on the disk, which shows up as lag and spinning beach balls. Swap only empties after a restart or once memory frees up. Memory Widget shows swap as "Disk used as memory", next to how big your RAM is.

### Is there a free alternative to iStat Menus for memory?
Yes. Memory Widget is a free, MIT-licensed menu bar app focused only on memory. iStat Menus is a paid suite and Stats is a free all-in-one monitor. Memory Widget does less, on purpose: one coloured status, a plain-language explanation of where memory went, and the apps using the most of it, with every app's helper processes grouped together.

### Why does my browser use so much memory on a Mac?
Chrome, Brave, Edge and Electron apps like VS Code split each tab and extension into separate helper processes, so Activity Monitor lists dozens of entries that look small one by one. Memory Widget adds an app's helpers together, so "Brave Browser 3.7 GB" shows up as one line and you can see the real total.

## How the numbers are read

The categories match Activity Monitor's Memory tab. The sources are `host_statistics64` (memory categories), `vm.swapusage` (swap), `kern.memorystatus_vm_pressure_level` (the kernel's own pressure level, which sets the dot colour) and `proc_pid_rusage` (each app's memory footprint). macOS background services owned by the system can't be read without admin rights, so they aren't listed under Biggest users.

## License

MIT

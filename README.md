# Memory Widget

A tiny macOS menu bar app that answers one question: **is my Mac slow because it's out of memory?**

It sits in the menu bar as a coloured dot and a percentage. Click it for a plain-language breakdown.

<img src="docs/screenshot.png" width="340" alt="Memory Widget panel">

- 🟢 **Memory is fine.** Slowness isn't coming from memory.
- 🟡 **Memory is tight.** The Mac is using the disk as extra memory (swap), which is slower.
- 🔴 **Out of memory.** This is why your Mac is slow. Close the biggest app, or restart.

The panel shows:

- **Memory bar.** Apps, macOS itself, "squeezed" (compressed) memory, cache and free space, with a one-line explanation of each.
- **Disk used as memory.** How much swap is in use. More swap means a slower Mac, and a restart empties it.
- **Last 10 minutes.** A small chart of memory use.
- **Biggest users.** The top apps, with all of an app's helper processes added together (all of Brave's or Chrome's helpers count as one line).

It refreshes every 3 seconds, uses about 30 MB, needs no permissions and sends nothing anywhere.

## Install

Requires macOS 13 (Ventura) or later. Works on Apple silicon and Intel Macs.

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

## How the numbers are read

The categories match Activity Monitor's Memory tab. The sources are `host_statistics64` (memory categories), `vm.swapusage` (swap), `kern.memorystatus_vm_pressure_level` (the kernel's own pressure level, which sets the dot colour) and `proc_pid_rusage` (each app's memory footprint). macOS background services owned by the system can't be read without admin rights, so they aren't listed under Biggest users.

## License

MIT

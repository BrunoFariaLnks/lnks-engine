# LNKS Engine

The private PS5 streaming engine behind **LNKS CONSOLE** in LNKS MEDIA.

It streams a PS5 to a Windows PC and is driven by LNKS CONSOLE, which starts it, picks the picture mode and controls it during play. You never open it by hand.

## What it adds
- **Smart Fill** (default): the game stays sharp and natural in the middle, and the sides of an ultrawide monitor fill with the game's own soft colour and light. No black bars, nothing looks stretched.
- **Smart Fill+ Memory** (experimental): the side fill follows the camera as it turns.
- **Ambient**, **Panorama**, **Original**, **Zoom** and **Stretch** picture modes.
- **Auto crop** for games that show their own black bars inside the picture.
- Borderless full screen on the monitor LNKS is on, with the LNKS Console window title.
- A local control channel (`--control-pipe`) so LNKS CONSOLE can press PS, Create and Options, mute the mic, set the volume, switch picture modes, read live stats and end the stream.

## Command line
```
lnks-engine.exe --exit-app-on-stream-exit --smartfill [--dualsense] [--control-pipe=<name>] stream <nickname> <host>
```
Picture flags: `--smartfill`, `--smartfill-memory`, `--ambient`, `--panorama`, `--fullscreen` (original), `--zoom`, `--stretch`.

## Building
Windows x64 builds run on GitHub Actions: `Build LNKS Engine (Windows x64, MSYS2)` builds the portable zip from the `lnks` branch.

## Credits and licence
LNKS Engine is a modified version of [chiaki-ng](https://github.com/chiaki-ng/chiaki-ng), which continues [Chiaki](https://git.sr.ht/~thestr4ng3r/chiaki) by Florian Märkl and contributors. All credit for the original remote play client goes to its authors and contributors.

It is free software under the GNU Affero General Public License v3 (with the OpenSSL exception), the same licence as chiaki-ng. The full licence texts are in [COPYING](COPYING) and [LICENSES/](LICENSES/). The source of these modifications is this repository.

This project is not endorsed or certified by Sony Interactive Entertainment LLC.

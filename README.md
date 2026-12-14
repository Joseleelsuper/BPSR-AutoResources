# BPSR-AutoResources

Automates Life Skill resource farming in Blue Protocol: Star Resonance using pixel detection and mouse and keyboard input.

## What it does

AutoResources checks the visible resource buttons for the selected mode before clicking. When several resources are nearby, it skips Focused buttons in Normal mode, even on the first click.

When the selected action is no longer available, the script waits for gathering to finish, opens the line list with **P** and picks a random available line. It skips the current line, Full and Pending lines, and counts each line only once. If it cannot find a valid destination, it waits before retrying.

## Quick start

1. Run [AutoResources.ahk](./AutoResources.ahk) with AutoHotkey v2 or use **AutoResources.exe** from the [latest release](https://github.com/Joseleelsuper/BPSR-AutoResources/releases/latest).
2. Open the game and move to the resource-farming area.
3. Keep the game in the foreground. Press **F9** for Normal or **F8** for Focused. Press the same key again to pause, or the other key to switch modes.

## Hotkeys

- **F8**: toggle Focused farming mode.
- **F9**: toggle Normal farming mode.
- **F10**: exit the script.

## Requirements and compatibility

- Windows.
- To run the source file, install [AutoHotkey v2.0.19](https://github.com/AutoHotkey/AutoHotkey/releases/tag/v2.0.19).
- Keep the game window visible with **P** bound to the line selector. The script follows the window when you move or resize it. Tests covered 17 window sizes from 640×480 to 1920×1080 with the default English HUD, plus full screen at 1920×1080.
- If the game runs elevated, use AutoHotkey's **Run with UI access** option to run the source script.

## License

This project is licensed under the MIT License. See [LICENSE](./LICENSE).

## Support

Join the [DaoPalace Discord server](https://discord.gg/brwaAZktrn) and find Joseleelsuper.
# win4wine4arch

A terminal app that sets up [win4wine](https://github.com/mikuta0407/win4wine), by
[mikuta0407](https://github.com/mikuta0407), on Arch Linux as a desktop of its own, which you pick on
the login screen next to your usual one (Plasma, GNOME...).

win4wine runs the real taskbar, Start menu and folder windows of Windows XP on Wine, taken from your
own Windows XP ISO. It can also run ReactOS's desktop (free, downloaded for you, no Windows needed)
or Windows 7's (from your own ISO; experimental). Your Linux apps are in its Start menu too.

All of that is win4wine's own work; this app only sets it up and looks after it (see
[Credits](#credits)).

## What you need

- Arch Linux, or a distribution built on it, on a 64-bit Intel or AMD computer
- An account that can use `sudo`
- About 10 GB of free space, and an internet connection
- For Windows XP: the ISO of a Windows XP Professional SP3 CD (32-bit), English or Japanese.
  For Windows 7: the ISO of a Windows 7 SP1 DVD (64-bit). Keep the ISO afterwards.

## Install

Copy this line into a terminal and press Enter:

```bash
curl -fsSL https://raw.githubusercontent.com/goseahawk/win4wine4arch/main/install.sh | bash
```

It installs the app and starts it. Run the same line again any time to update the app.

## Use

Run it in a terminal as yourself (not with `sudo`):

```bash
win4wine4arch
```

It asks which desktop you want, its look and text size, shows a summary, and starts when you type
`yes`. Setting up builds Wine from its source: about an hour on a laptop. You can stop it with
Ctrl+C; running it again carries on where it stopped.

When it's done, log out, choose the new desktop on the login screen (for example "XP Shell (Wine,
X11)"), and log in as usual. To go back, choose your usual desktop there again.

Your touchpad and mouse work there as you set them in Plasma (tap to click, scrolling and so on).
Pointer speed and swapping the buttons are the Windows desktop's own: Control Panel, Mouse.

Run `win4wine4arch` again any time to:

- set up another of the three desktops
- add a Wayland session to the login screen (for example "XP Shell (Wine, Wayland)"): the same
  desktop on Wayland, where each monitor can have its own scale. win4wine calls it more
  experimental than the X11 one, which stays there too
- change the look or text size
- update win4wine to its newest version
- repair it (for example after a big system update, when it says Wine needs building again)
- remove it

## What it changes

It puts win4wine in `~/win4wine` and runs win4wine's own setup, which installs the Arch packages it
needs (about 2.5 GB, with `pacman -S`; it never upgrades the whole system), builds Wine in
`~/win4wine`, and adds the desktop to the login screen without replacing your login screen. If you
have no login screen yet, it sets up LightDM. It also adds small scripts that run when you log in
to win4wine (X11 or Wayland): one gives your touchpad and mouse the settings you chose in Plasma, and
one, on a laptop with its lid closed and a monitor plugged in, switches the laptop's screen off so the
taskbar is on the monitor. "Remove it" takes everything outside your home folder away again, and asks
before deleting `~/win4wine`. The Arch packages stay.

## Tested

A first setup of the ReactOS desktop, changing its look, repairing, and removing and putting it back,
on Arch's packages of 1 December 2026 in a test system; its session started on a virtual screen, and
SDDM listed it. Adding its Wayland session, on the same packages: it started through SDDM's start-up
script on two virtual screens, and the closed-lid fix switched one of them off. The Windows XP and
Windows 7 paths, and the rest of the menu, are tested only with stand-ins (`tests/mocktest.sh`, run as
root on a scratch computer). The touchpad settings were tried on a virtual touchpad with Arch's X
server, in a test computer; for the Wayland session, only that they reach its settings. Not yet tried
on a real computer.

## Credits

win4wine is made by [mikuta0407](https://github.com/mikuta0407), with the contributors thanked in
[its README][contributors], among them [AshesTom](https://github.com/AshesTom), who added its Arch
Linux support. Running Windows' own desktop on Linux is their work. win4wine4arch is a separate,
unofficial helper that only installs win4wine on Arch and looks after it; win4wine's developers
haven't made or reviewed it. If you like win4wine, give [its repository][win4wine] a star.

[contributors]: https://github.com/mikuta0407/win4wine/blob/master/.github/readme/README.en.md#contributors
[win4wine]: https://github.com/mikuta0407/win4wine

## License

MIT; see [LICENSE](LICENSE). win4wine itself is LGPL-2.1-or-later, and is downloaded from its own
repository when you run this app.

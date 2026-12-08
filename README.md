# win4wine4arch

A terminal app that sets up [win4wine](https://github.com/mikuta0407/win4wine) on Arch Linux as a
desktop of its own, which you pick on the login screen next to your usual one (Plasma, GNOME...).

win4wine runs the real taskbar, Start menu and folder windows of Windows XP on Wine, taken from your
own Windows XP ISO. It can also run ReactOS's desktop (free, downloaded for you, no Windows needed)
or Windows 7's (from your own ISO; experimental). Your Linux apps are in its Start menu too.

win4wine is someone else's project; this app only sets it up and looks after it.

## What you need

- Arch Linux, or a distribution built on it, on a 64-bit Intel or AMD computer
- An account that can use `sudo`
- About 10 GB of free space, and an internet connection
- For Windows XP: the ISO of a Windows XP Professional SP3 CD (32-bit), English or Japanese.
  For Windows 7: the ISO of a Windows 7 SP1 DVD (64-bit). Keep the ISO afterwards.

## Install

```bash
git clone https://github.com/goseahawk/win4wine4arch.git
```

```bash
sudo install -m 755 win4wine4arch/win4wine4arch /usr/local/bin/
```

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

Run `win4wine4arch` again any time to:

- set up another of the three desktops
- change the look or text size
- update win4wine to its newest version
- repair it (for example after a big system update, when it says Wine needs building again)
- remove it

## What it changes

It puts win4wine in `~/win4wine` and runs win4wine's own setup, which installs the Arch packages it
needs (about 2.5 GB, with `pacman -S`; it never upgrades the whole system), builds Wine in
`~/win4wine`, and adds the desktop to the login screen without replacing your login screen. If you
have no login screen yet, it sets up LightDM. It also adds a small script that runs when you log in
to win4wine: on a laptop with its lid closed and a monitor plugged in, it switches the laptop's
screen off so the taskbar is on the monitor. "Remove it" takes everything outside your home folder
away again, and asks before deleting `~/win4wine`. The Arch packages stay.

## Tested

A first setup of the ReactOS desktop, changing its look, repairing, and removing and putting it back,
on Arch's packages of 1 December 2026 in a test system; its session started on a virtual screen, and
SDDM listed it. The Windows XP and Windows 7 paths, and the rest of the menu, are tested only with
stand-ins (`tests/mocktest.sh`, run as root on a scratch computer). Not yet tried on a real computer.

## License

MIT; see [LICENSE](LICENSE). win4wine itself is LGPL-2.1-or-later, and is downloaded from its own
repository when you run this app.

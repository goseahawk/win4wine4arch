#!/bin/bash
# Mock tests of win4wine4arch: a fake win4wine (its setup.sh records its options and leaves what the
# real one leaves), a fake system under WIN4WINE4ARCH_ROOT, sudo that just runs the command. Each case
# drives the app through a pseudo-terminal (drive.py) as a normal user and checks output and files.
#   mocktest.sh APP
set -uo pipefail
APP=$(realpath "$1")
T=$(cd "$(dirname "$0")" && pwd)
TD=/var/tmp/win4wine4arch-mock   # the test user (not root) needs to reach it
U=4242   # the test user's uid
pass=0 fail=0 failed=()

ok() { echo "  ok: $*"; pass=$((pass + 1)); }
bad() { echo "  FAIL: $*"; fail=$((fail + 1)); failed+=("$CASE: $*"); }
has() { if grep -q -- "$1" "$TD/out.txt"; then ok "says: $1"; else bad "doesn't say: $1"; fi; }
hasnt() { if grep -q -- "$1" "$TD/out.txt"; then bad "says: $1"; else ok "doesn't say: $1"; fi; }
notcalls() { if grep -q -- "$1" "$TD/home/setup-calls" 2>/dev/null; then bad "setup.sh got: $1"; else ok "setup.sh didn't get: $1"; fi; }
callsx() { if grep -qx -- "setup.sh $1" "$TD/home/setup-calls" 2>/dev/null; then ok "setup.sh got exactly: $1"; else bad "setup.sh didn't get exactly: $1 (got: $(cat "$TD/home/setup-calls" 2>/dev/null))"; fi; }
calls() { if grep -q -- "$1" "$TD/home/setup-calls" 2>/dev/null; then ok "setup.sh got: $1"; else bad "setup.sh didn't get: $1 (got: $(tail -1 "$TD/home/setup-calls" 2>/dev/null))"; fi; }
exists() { if [[ -e $1 ]]; then ok "exists: ${1#"$TD"/}"; else bad "missing: ${1#"$TD"/}"; fi; }
gone() { if [[ ! -e $1 ]]; then ok "gone: ${1#"$TD"/}"; else bad "still there: ${1#"$TD"/}"; fi; }
status_is() { if [[ $STATUS == "$1" ]]; then ok "exit $1"; else bad "exit $STATUS, wanted $1"; fi; }

fresh() {   # a new fake system, home and win4wine
  rm -rf "$TD"; mkdir -p "$TD"/{root,home,bin,iso}
  local r=$TD/root
  mkdir -p "$r"/usr/bin "$r"/etc/systemd/system "$r"/usr/share/{xsessions,wayland-sessions} "$r"/usr/local/bin \
    "$r"/run/kirkus "$r"/var/lib/pacman "$r"/sys/class/power_supply "$r"/sys/class/drm "$r"/usr/lib/systemd/system
  printf '#!/bin/sh\nexit 0\n' > "$r/usr/bin/pacman"; chmod +x "$r/usr/bin/pacman"
  : > "$r/etc/arch-release"
  printf 'VERSION=26.12.03\nARCH_DATE=2026-12-01\n' > "$r/etc/kirk-release"
  : > "$r/usr/lib/systemd/system/sddm.service"
  ln -s "$r/usr/lib/systemd/system/sddm.service" "$r/etc/systemd/system/display-manager.service"
  printf '[Desktop Entry]\nName=Plasma (Wayland)\nTryExec=/usr/bin/startplasma-wayland\n' > "$r/usr/share/wayland-sessions/plasma.desktop"
  : > "$r/run/kirkus/lock"
  # fake win4wine upstream: a bare repository with one commit
  mkdir -p "$TD/src"/{scripts,session,greeter}
  # win4wine's session entries, as its session/*.desktop are
  for e in "xp-shell:XP Shell:XP-Shell" "reactos-shell:ReactOS Shell:ReactOS-Shell" \
           "windows7-shell:Windows 7 Shell:Windows7-Shell"; do
    IFS=: read -r id name dn <<< "$e"
    printf '[Desktop Entry]\nName=%s (Wine, X11)\nExec=/usr/local/bin/%s-session\nTryExec=/usr/local/bin/%s-session\nType=Application\nDesktopNames=%s;\n' \
      "$name" "$id" "$id" "$dn" > "$TD/src/session/$id.desktop"
    printf '[Desktop Entry]\nName=%s (Wine, Wayland)\nExec=/usr/local/bin/%s-wayland-session\nTryExec=/usr/local/bin/%s-wayland-session\nType=Application\nDesktopNames=%s;\n' \
      "$name" "$id" "$id" "$dn" > "$TD/src/session/$id-wayland.desktop"
  done
  : > "$TD/src/session/install.sh"
  cat > "$TD/src/scripts/setup.sh" <<'EOF'
#!/bin/bash
# fake setup.sh: records its options, and leaves what the real one leaves
echo "setup.sh $*" >> "$HOME/setup-calls"
shell=xp
args=("$@")
while (($#)); do case $1 in --shell) shell=$2; shift 2 ;; *) shift ;; esac; done
if [[ -n ${FAKE_SETUP_FAIL:-} ]]; then echo "fake setup: failing"; exit 1; fi
root=$(cd "$(dirname "$0")/.." && pwd)
case $shell in
  xp) cfg=session.json pm=prefix/xp-shell.json id=xp-shell ;;
  reactos) cfg=reactos-session.json pm=prefix-reactos/reactos-shell.json id=reactos-shell ;;
  win7) cfg=win7-session.json pm=prefix-win7/win7-shell.json id=windows7-shell ;;
esac
r=$WIN4WINE4ARCH_ROOT
mkdir -p "$HOME/.config/win4wine" "$root/.local/${pm%/*}" "$root/.local/wine-install/bin" "$r/usr/share/icons/win4wine-$shell"
echo '{}' > "$HOME/.config/win4wine/$cfg"; echo '{}' > "$root/.local/$pm"
printf '#!/bin/sh\necho wine-11.0\n' > "$root/.local/wine-install/bin/wine"; chmod +x "$root/.local/wine-install/bin/wine"
cp "$root/session/$id.desktop" "$r/usr/share/xsessions/"
printf '#!/bin/sh\n' > "$r/usr/local/bin/$id-session"; chmod +x "$r/usr/local/bin/$id-session"
if [[ " ${args[*]} " == *" --wayland "* ]]; then
  mkdir -p "$root/.local/labwc-install/bin"
  printf '#!/bin/sh\n' > "$root/.local/labwc-install/bin/labwc"; chmod +x "$root/.local/labwc-install/bin/labwc"
  cp "$root/session/$id-wayland.desktop" "$r/usr/share/wayland-sessions/"
  printf '#!/bin/sh\n' > "$r/usr/local/bin/$id-wayland-session"; chmod +x "$r/usr/local/bin/$id-wayland-session"
fi
echo "fake setup: done ($shell)"
EOF
  chmod +x "$TD/src/scripts/setup.sh"
  for f in account_setup samba_setup; do
    printf 'import sys, pathlib\npathlib.Path.home().joinpath("undo-calls").open("a").write("%s " + " ".join(sys.argv[1:]) + "\\n")\n' "$f" \
      > "$TD/src/session/$f.py"
  done
  printf '#!/bin/sh\necho greeter "$@" >> "$HOME/undo-calls"\n' > "$TD/src/greeter/install.sh"; chmod +x "$TD/src/greeter/install.sh"
  git -c init.defaultBranch=master init -q "$TD/src"
  git -C "$TD/src" add -A && git -C "$TD/src" -c user.name=t -c user.email=t@t commit -q -m one
  git clone -q --bare "$TD/src" "$TD/upstream.git"
  # mocks: sudo runs the command; systemd-inhibit notes it and runs it
  printf '#!/bin/bash\nwhile [[ ${1:-} == -* ]]; do [[ $1 == -v ]] && { echo sudo-v >> "$HOME/sudo-calls"; exit 0; }; shift; done\n(($#)) || exit 0\necho "sudo $*" >> "$HOME/sudo-calls"\nexec "$@"\n' > "$TD/bin/sudo"
  printf '#!/bin/bash\nwhile [[ ${1:-} == --* ]]; do shift; done\n[[ $1 == true ]] || echo "inhibit $*" >> "$HOME/inhibit-calls"\nexec "$@"\n' > "$TD/bin/systemd-inhibit"
  chmod +x "$TD/bin/"*
  # ISOs: a fake XP CD (sparse, with an ISO 9660 descriptor), one too small, one that isn't an ISO
  truncate -s 650M "$TD/iso/My XP.iso"; printf 'CD001' | dd of="$TD/iso/My XP.iso" bs=1 seek=32769 conv=notrunc 2>/dev/null
  truncate -s 10M "$TD/iso/small.iso"
  truncate -s 650M "$TD/iso/notiso.img"
  truncate -s 3G "$TD/iso/win7.iso"; printf 'CD001' | dd of="$TD/iso/win7.iso" bs=1 seek=32769 conv=notrunc 2>/dev/null
  chown -R "$U:$U" "$TD"
}

# run STEPS [ENV=VALUE...]: the app as the test user, typing STEPS (drive.py's format, one per line)
run() {
  local steps=$1; shift
  printf '%s\n' "$steps" > "$TD/steps"
  : > "$TD/raw.txt"; chown "$U:$U" "$TD/raw.txt" "$TD/steps"
  # from the test user's home, as a person would start it (git won't run in a folder it can't reach)
  ( cd "$TD/home" && python3 "$T/drive.py" "$TD/raw.txt" "$TD/steps" -- setpriv --reuid=$U --regid=$U --clear-groups \
    env -i HOME="$TD/home" PATH="$TD/bin:/usr/local/bin:/usr/bin:/bin" TERM=xterm LANG=C.UTF-8 \
    WIN4WINE4ARCH_ROOT="$TD/root" WIN4WINE4ARCH_REPO="$TD/upstream.git" WIN4WINE4ARCH_DIR="$TD/home/win4wine" \
    "$@" bash "$APP" > "$TD/drive.txt" 2>&1 )
  STATUS=$?
  sed 's/\x1b\[[0-9;]*[A-Za-z]//g; s/\r//g' "$TD/raw.txt" > "$TD/out.txt"
  if grep -q '^drive:' "$TD/drive.txt"; then bad "$(cat "$TD/drive.txt")"; echo "----- output:"; tail -20 "$TD/out.txt"; echo "-----"; fi
}
# as_user COMMAND...: as the test user (git won't work in another user's repository)
as_user() { ( cd "$TD/home" && setpriv --reuid=$U --regid=$U --clear-groups env -i HOME="$TD/home" PATH=/usr/bin:/bin "$@" ); }
section() { CASE=$1; echo; echo "== $1"; }

# ---------------------------------------------------------------------------------------------------
section "refuses root"
fresh
python3 "$T/drive.py" "$TD/raw.txt" <(echo wait) -- env -i HOME=/root PATH=/usr/bin:/bin WIN4WINE4ARCH_ROOT="$TD/root" bash "$APP" >/dev/null 2>&1; STATUS=$?
sed 's/\x1b\[[0-9;]*[A-Za-z]//g; s/\r//g' "$TD/raw.txt" > "$TD/out.txt"
status_is 1; has "Run win4wine4arch as yourself, not with sudo"

section "not Arch"
fresh; rm "$TD/root/usr/bin/pacman"
run "wait"; status_is 1; has "is for Arch Linux"

section "inside a win4wine desktop"
fresh
run "wait" XDG_CURRENT_DESKTOP=XP-Shell; status_is 1; has "Run win4wine4arch from Plasma"; has '"Plasma (Wayland)" on the login screen'

section "a win4wine desktop running elsewhere"
fresh
setpriv --reuid=$U --regid=$U --clear-groups bash -c "exec -a 'python3 $TD/home/win4wine/session/supervisor.py --config $TD/home/.config/win4wine/reactos-session.json' sleep 30" &
sleeper=$!; sleep 1
run "wait"; status_is 1; has '"ReactOS Shell (Wine, X11)" is running'
kill $sleeper 2>/dev/null; wait $sleeper 2>/dev/null

section "first setup: Windows XP, ISO checks, classic look, 120 dpi"
fresh
mkdir -p "$TD/root/sys/class/power_supply/BAT0" "$TD/root/sys/class/power_supply/ADP1"
echo Battery > "$TD/root/sys/class/power_supply/BAT0/type"; echo Mains > "$TD/root/sys/class/power_supply/ADP1/type"
echo 0 > "$TD/root/sys/class/power_supply/ADP1/online"
chown -R $U:$U "$TD/root/sys"
run "expect Type a number:
send 1
expect ISO file:
send $TD/iso/nothing-here.iso
expect ISO file:
send $TD/iso/small.iso
expect ISO file:
send $TD/iso/notiso.img
expect ISO file:
send $TD/iso
expect ISO file:
send '$TD/iso/My XP.iso'
expect Type a number \[1\]:
send 2
expect Type a number \[1\]:
send 2
expect Type yes to start:
send yes
timeout 60
wait"
status_is 0
has "Running on battery: plug the charger in"
has "There's nothing at that path."
has "That's too small to be a Windows XP CD or DVD."
has "That doesn't look like a CD or DVD image (ISO)."
has "That folder has no I386 folder in it"
has "Desktop:        Windows XP, the classic look, text at 120 dpi"
has "From:           $TD/iso/My XP.iso"
has 'adds "XP Shell (Wine, X11)"; Plasma stays as it is'
has "The tested version isn't on GitHub any more"
calls "--shell xp --no-greeter --theme classic --dpi 120 --media $TD/iso/My XP.iso"
has "Done: Windows XP is on the login screen"
has 'click the name at the bottom left ("Plasma (Wayland)")'
has 'until it says "XP Shell (Wine, X11)"'
exists "$TD/root/usr/local/libexec/win4wine4arch-screens"; exists "$TD/root/etc/X11/xinit/xinitrc.d/60-win4wine4arch-screens.sh"
exists "$TD/root/usr/local/libexec/win4wine4arch-input"; exists "$TD/root/etc/X11/xinit/xinitrc.d/61-win4wine4arch-input.sh"
if [[ -x $TD/root/usr/local/libexec/win4wine4arch-input ]] &&
   python3 -c 'import sys; compile(open(sys.argv[1]).read(), sys.argv[1], "exec")' "$TD/root/usr/local/libexec/win4wine4arch-input"; then
  ok "the touchpad helper is a working Python program"; else bad "the touchpad helper isn't a working Python program"; fi
if grep -qx '\[ -x /usr/local/libexec/win4wine4arch-input \] && /usr/local/libexec/win4wine4arch-input &' "$TD/root/etc/X11/xinit/xinitrc.d/61-win4wine4arch-input.sh"; then
  ok "the touchpad hook starts the helper in the background"; else bad "the touchpad hook is wrong"; fi
if grep -q "inhibit ./scripts/setup.sh" "$TD/home/inhibit-calls" 2>/dev/null; then ok "setup.sh ran under systemd-inhibit"; else bad "setup.sh didn't run under systemd-inhibit"; fi
if grep -q "^XP_MEDIA=$TD/iso/My XP.iso$" "$TD/home/.config/win4wine4arch.conf"; then ok "remembers the ISO"; else bad "doesn't remember the ISO"; fi
if grep -q "^PENDING=" "$TD/home/.config/win4wine4arch.conf"; then bad "PENDING left behind"; else ok "nothing pending"; fi

section "menu: change the look, ISO moved"
mv "$TD/iso/My XP.iso" "$TD/iso/moved.iso"
: > "$TD/home/setup-calls"
run "expect Type a number:
send 3
expect Type a number \[3\]:
send
expect Type a number \[5\]:
send 1
expect ISO file:
send ~/../iso/moved.iso
timeout 60
wait"
status_is 0
has 'Windows XP   on the login screen as "XP Shell (Wine, X11)"'
has "It needs the ISO again. It was at $TD/iso/My XP.iso, which isn't there any more."
calls "--shell xp --no-greeter --dpi 96 --media $TD/iso/moved.iso"
notcalls "--theme"
has 'looks like that from your next login to "XP Shell (Wine, X11)"'

section "an older setup gets the session helpers"
rm -f "$TD/root/usr/local/libexec/win4wine4arch-screens" "$TD/root/etc/X11/xinit/xinitrc.d/61-win4wine4arch-input.sh"
run "expect Type a number:
send 7
wait"
status_is 0; has "Adding to win4wine's desktops"
has "Your Plasma touchpad and mouse settings (tap to click, scrolling...) work there too."
has "The taskbar goes on your monitor when the laptop's lid is closed."
has "It needs your password to add this."
exists "$TD/root/usr/local/libexec/win4wine4arch-screens"; exists "$TD/root/etc/X11/xinit/xinitrc.d/61-win4wine4arch-input.sh"
rm -f "$TD/root/usr/local/libexec/win4wine4arch-input"
run "expect Type a number:
send 7
wait"
status_is 0; has "Your Plasma touchpad and mouse settings"; hasnt "lid is closed"
exists "$TD/root/usr/local/libexec/win4wine4arch-input"
run "expect Type a number:
send 7
wait"
status_is 0; hasnt "Adding to"; hasnt "Updating win4wine4arch"
echo "# from an older win4wine4arch" >> "$TD/root/usr/local/libexec/win4wine4arch-input"
run "expect Type a number:
send 7
wait"
status_is 0; hasnt "Adding to"; has "Updating win4wine4arch's part of win4wine's desktops"; has "It needs your password to update it."
if grep -q "from an older" "$TD/root/usr/local/libexec/win4wine4arch-input"; then bad "the old helper stayed"; else ok "the helper was updated"; fi

section "menu: nothing to change"
run "expect Type a number:
send 3
expect Type a number \[3\]:
send
expect Type a number \[5\]:
send
wait"
status_is 0; has "Nothing to change."

section "menu: add a Wayland session"
: > "$TD/home/setup-calls"
run "expect Type a number:
send 2
expect Add it\? \[Y/n\]
send
timeout 60
wait"
status_is 0
has "2) Add a Wayland session to the login screen"
has 'This adds "XP Shell (Wine, Wayland)" to the login screen, next to "XP Shell (Wine, X11)".'
callsx "--shell xp --no-greeter --wayland --media $TD/iso/moved.iso"
has 'Done: "XP Shell (Wine, Wayland)" is on the login screen'
has 'until it says "XP Shell (Wine, Wayland)"'
has '"XP Shell (Wine, X11)" stays there too: choose it if the Wayland one gives you trouble.'
exists "$TD/root/usr/share/wayland-sessions/xp-shell-wayland.desktop"
exists "$TD/root/usr/local/libexec/win4wine4arch-wayland"; exists "$TD/root/etc/profile.d/win4wine4arch-wayland.sh"
if [[ -x $TD/root/usr/local/libexec/win4wine4arch-wayland ]] &&
   python3 -c 'import sys; compile(open(sys.argv[1]).read(), sys.argv[1], "exec")' "$TD/root/usr/local/libexec/win4wine4arch-wayland"; then
  ok "the Wayland helper is a working Python program"; else bad "the Wayland helper isn't a working Python program"; fi
if sh -n "$TD/root/etc/profile.d/win4wine4arch-wayland.sh" && grep -qx '      /usr/local/libexec/win4wine4arch-wayland "\$\$" </dev/null & ;;' "$TD/root/etc/profile.d/win4wine4arch-wayland.sh"; then
  ok "the Wayland hook starts the helper in the background"; else bad "the Wayland hook is wrong"; fi
if grep -q "^WAYLAND=xp$" "$TD/home/.config/win4wine4arch.conf"; then ok "notes the Wayland session"; else bad "doesn't note the Wayland session"; fi

section "menu: lists the Wayland session"
run "expect Type a number:
send 6
wait"
status_is 0
has 'and "XP Shell (Wine, Wayland)"'; hasnt "Add a Wayland session"; hasnt "won't start"

section "an older setup with a Wayland session gets the Wayland helper"
rm -f "$TD/root/usr/local/libexec/win4wine4arch-wayland"
run "expect Type a number:
send 6
wait"
status_is 0; has "Adding to win4wine's desktops"
has "The closed-lid fix and your touchpad settings work in the Wayland session too."
hasnt "lid is closed."; hasnt "Your Plasma touchpad"
exists "$TD/root/usr/local/libexec/win4wine4arch-wayland"

section "the Wayland session won't start without its labwc"
mv "$TD/home/win4wine/.local/labwc-install" "$TD/home/win4wine/.local/labwc-away"
run "expect Type a number:
send 6
wait"
status_is 0; has '"XP Shell (Wine, Wayland)" won.t start: choose Repair'
mv "$TD/home/win4wine/.local/labwc-away" "$TD/home/win4wine/.local/labwc-install"

section "menu: another desktop (ReactOS), Wine already built"
: > "$TD/home/setup-calls"
mkdir -p "$TD/root/sys/class/drm/card1-eDP-1"
echo connected > "$TD/root/sys/class/drm/card1-eDP-1/status"; echo 2560x1600 > "$TD/root/sys/class/drm/card1-eDP-1/modes"
python3 -c "import sys; e=bytearray(128); e[21]=29; e[22]=18; open(sys.argv[1],'wb').write(e)" "$TD/root/sys/class/drm/card1-eDP-1/edid"
chown -R $U:$U "$TD/root/sys"
run "expect Type a number:
send 1
expect 2\) Windows 7
expect Type a number:
send 1
expect Type a number \[1\]:
send 3
expect Type a number \[4\]:
send
expect Type yes to start:
send yes
timeout 60
wait"
status_is 0
has "1) ReactOS"; hasnt "1) Windows XP"
has "Double (192 dpi), for high-resolution screens   (suggested for this screen)"
has "with the Wine already built there"
calls "--shell reactos --no-greeter --theme lunar --dpi 192"
has "Done: ReactOS is on the login screen"

section "Windows 7 fails part way, then carries on"
: > "$TD/home/setup-calls"
run "expect Type a number:
send 1
expect Type a number:
send 1
expect ISO file:
send $TD/iso/win7.iso
expect Type a number \[4\]:
send 1
expect Type yes to start:
send yes
timeout 60
wait" FAKE_SETUP_FAIL=1
status_is 1
has "Setting up Windows 7 stopped with an error"
hasnt "Look"
calls "--shell win7 --no-greeter --media $TD/iso/win7.iso"
: > "$TD/home/setup-calls"
run "expect Carry on where it stopped\? \[Y/n\]
send
expect Type yes to start:
send yes
timeout 60
wait"
status_is 0
has "Setting up Windows 7 didn't finish"
calls "--shell win7 --no-greeter --media $TD/iso/win7.iso"
has "Done: Windows 7 is on the login screen"

section "menu: all three set up, one missing from the login screen"
rm "$TD/root/usr/share/xsessions/reactos-shell.desktop"
run "expect Type a number:
send 6
wait"
status_is 0
has "ReactOS      set up, but not on the login screen: choose Repair"
hasnt "Set up another desktop"

section "menu: a Wayland session for one of two"
: > "$TD/home/setup-calls"
run "expect Type a number:
send 1
expect Which one gets a Wayland session\?
expect Type a number:
send 2
expect Add it\? \[Y/n\]
send n
wait"
status_is 0
has "1) ReactOS"; has "2) Windows 7"; hasnt "3) Windows XP"
has 'This adds "Windows 7 Shell (Wine, Wayland)" to the login screen'
has "Nothing was changed."
if [[ -s $TD/home/setup-calls ]]; then bad "setup.sh ran"; else ok "setup.sh didn't run"; fi

section "menu: repair, Wine's libraries gone, the new build fails"
mkdir -p "$TD/home/win4wine/.local/wine-build-release/include"
printf '#define SONAME_LIBC "libc.so.6"\n#define SONAME_LIBGONE "libkirk-gone.so.9"\n#define SONAME_LIBODBC "libodbc.so"\n' > "$TD/home/win4wine/.local/wine-build-release/include/config.h"
chown -R $U:$U "$TD/home/win4wine/.local"
: > "$TD/home/setup-calls"
run "expect Type a number:
send 4
expect Repair now\? \[Y/n\]
send y
timeout 60
wait" FAKE_SETUP_FAIL=1
status_is 1
has "A system update replaced libraries its Wine uses: choose Repair"
has "(libkirk-gone.so.9)"; hasnt "libc.so.6"; hasnt "libodbc"
exists "$TD/home/win4wine/.local/wine-install/bin/wine"
gone "$TD/home/win4wine/.local/wine-install.old"

section "menu: repair works"
: > "$TD/home/setup-calls"
run "expect Type a number:
send 4
expect Repair now\? \[Y/n\]
send
timeout 60
wait"
status_is 0
calls "--shell xp"; calls "--shell reactos"; calls "--shell win7"
callsx "--shell xp --no-greeter --media $TD/iso/moved.iso --wayland"; callsx "--shell reactos --no-greeter"
exists "$TD/root/usr/share/xsessions/reactos-shell.desktop"
gone "$TD/home/win4wine/.local/wine-install.old"
has "It needs your password for win4wine's setup, which checks its Arch packages and system files."
has '"ReactOS Shell (Wine, X11)" is on the login screen.'

section "menu: update, newest already"
rm -rf "$TD/home/win4wine/.local/wine-build-release"
run "expect Type a number:
send 3
wait"
status_is 0; has "You have the newest win4wine."

section "menu: update to a newer win4wine"
as_user git -C "$TD/src" -c user.name=t -c user.email=t@t commit -q --allow-empty -m two
as_user git -C "$TD/src" push -q "$TD/upstream.git" master
chown -R $U:$U "$TD/upstream.git"
: > "$TD/home/setup-calls"
run "expect Type a number:
send 3
expect Update now\? \[y/N\]
send y
timeout 60
wait"
status_is 0
has "1 newer changes on GitHub"
calls "--shell xp"; calls "--shell reactos"; calls "--shell win7"
if [[ $(as_user git -C "$TD/home/win4wine" log -1 --format=%s) == two ]]; then ok "checkout at the newest"; else bad "checkout not updated"; fi
has "The new version runs from your next login."

section "waits for a kirkus update"
( flock -x "$TD/root/run/kirkus/lock" sleep 12 ) &
locker=$!; sleep 1
: > "$TD/home/setup-calls"
run "expect Type a number:
send 4
expect Repair now\? \[Y/n\]
send
timeout 90
wait"
wait $locker 2>/dev/null
status_is 0; has "Waiting for a system update to finish first..."; calls "--shell xp"

section "a stale pacman lock"
: > "$TD/root/var/lib/pacman/db.lck"
run "expect Type a number:
send 4
expect Repair now\? \[Y/n\]
send
timeout 60
wait"
status_is 1; has "pacman's lock file /var/lib/pacman/db.lck is left over"
rm -f "$TD/root/var/lib/pacman/db.lck"

section "Ctrl+C before anything starts"
run "expect Type a number:
ctrlc
wait"
has "Stopped. Nothing was changed."

section "menu: remove, keep the folder"
run "expect Type a number:
send 5
expect Remove it\? \[y/N\]
send y
expect Delete .* too\? \[y/N\]
send n
wait"
status_is 0
has '"XP Shell (Wine, X11)" and "XP Shell (Wine, Wayland)" and "ReactOS Shell (Wine, X11)" and "Windows 7 Shell (Wine, X11)"'
gone "$TD/root/usr/share/xsessions/xp-shell.desktop"; gone "$TD/root/usr/local/bin/reactos-shell-session"
gone "$TD/root/usr/share/wayland-sessions/xp-shell-wayland.desktop"; gone "$TD/root/usr/local/bin/xp-shell-wayland-session"
gone "$TD/root/usr/local/libexec/win4wine4arch-wayland"; gone "$TD/root/etc/profile.d/win4wine4arch-wayland.sh"
gone "$TD/root/usr/share/icons/win4wine-xp"
gone "$TD/root/usr/local/libexec/win4wine4arch-screens"; gone "$TD/root/etc/X11/xinit/xinitrc.d/60-win4wine4arch-screens.sh"
gone "$TD/root/usr/local/libexec/win4wine4arch-input"; gone "$TD/root/etc/X11/xinit/xinitrc.d/61-win4wine4arch-input.sh"
if grep -q "account_setup --undo --root $TD/root" "$TD/home/undo-calls" 2>/dev/null; then ok "User Accounts helper undone"; else bad "User Accounts helper not undone"; fi
exists "$TD/home/win4wine"; has "Kept. To put it back on the login screen, run win4wine4arch and choose Repair."
has "It needs your password to take it off the login screen and remove its system files."

section "after removing: the menu offers repair"
run "expect Type a number:
send 6
wait"
status_is 0; has "set up, but not on the login screen: choose Repair"

section "after removing: repair puts them back"
: > "$TD/home/setup-calls"
run "expect Type a number:
send 4
expect Repair now\? \[Y/n\]
send
timeout 60
wait"
status_is 0
calls "--shell xp"; calls "--shell reactos"; calls "--shell win7"
has '"XP Shell (Wine, X11)" is on the login screen.'; has '"Windows 7 Shell (Wine, X11)" is on the login screen.'
exists "$TD/root/usr/share/xsessions/reactos-shell.desktop"
callsx "--shell xp --no-greeter --media $TD/iso/moved.iso --wayland"
exists "$TD/root/usr/share/wayland-sessions/xp-shell-wayland.desktop"; exists "$TD/root/usr/local/libexec/win4wine4arch-wayland"

section "menu: remove again"
run "expect Type a number:
send 5
expect Remove it\? \[y/N\]
send y
expect Delete .* too\? \[y/N\]
send n
wait"
status_is 0; gone "$TD/root/usr/share/xsessions/reactos-shell.desktop"

section "menu: remove, delete the folder"
run "expect Type a number:
send 5
expect Remove it\? \[y/N\]
send y
expect Delete .* too\? \[y/N\]
send y
wait"
status_is 0
gone "$TD/home/win4wine"; gone "$TD/home/.config/win4wine"; gone "$TD/home/.config/win4wine4arch.conf"

section "after deleting: a first setup again"
run "expect Which desktop\?
expect Type a number:
send 2
expect Type a number \[1\]:
send
expect Type a number \[4\]:
send
expect Type yes to start:
send no
wait"
status_is 0; has "Nothing was changed."; has "1) Windows XP"

section "a folder in the way"
mkdir -p "$TD/home/win4wine"; echo mine > "$TD/home/win4wine/notes.txt"; chown -R $U:$U "$TD/home/win4wine"
run "expect Type a number:
send 2
expect Type a number \[1\]:
send
expect Type a number \[4\]:
send
expect Type yes to start:
send yes
wait"
status_is 1; has "is in the way: it isn't a copy of win4wine"; exists "$TD/home/win4wine/notes.txt"

section "not enough space"
rm -rf "$TD/home/win4wine"
mkdir -p "$TD/small"; mount -t tmpfs -o size=1G tmpfs "$TD/small"; mkdir -p "$TD/small/h"; chown -R $U:$U "$TD/small"
run "wait" WIN4WINE4ARCH_DIR="$TD/small/h/win4wine"
umount "$TD/small"
status_is 1; has "Setting it up needs about 10 GB free"

section "no display manager (plain Arch)"
rm "$TD/root/etc/systemd/system/display-manager.service" "$TD/root/etc/kirk-release"
run "expect Type a number:
send 2
expect Type a number \[1\]:
send
expect Type a number \[4\]:
send
expect Type yes to start:
send yes
timeout 60
wait"
status_is 0
has "there's none yet, so LightDM's is set up"
has 'choose "ReactOS Shell (Wine, X11)" as the session'

echo
echo "passed $pass, failed $fail"
for f in "${failed[@]}"; do echo "  $f"; done
(( fail == 0 ))

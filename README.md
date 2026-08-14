# wallpaper-shuffler

Dual-monitor wallpaper shuffler for Ubuntu 24.04 / GNOME. Picks a random
portrait image and a random landscape image, crops/resizes each to fit its
monitor, composites them into one spanned wallpaper, and sets it via
`gsettings`.

## Layout

This is tuned to one specific dual-monitor setup:

| Monitor | Resolution  | Orientation | Position on canvas |
|---------|-------------|-------------|---------------------|
| HDMI-0  | 1080x1920   | Portrait    | `+0+0`               |
| DP-0    | 2560x1440   | Landscape   | `+1080+256`          |

Canvas size: `3640x1920` (the 256px vertical offset on DP-0 comes from the
`xrandr` layout — adjust it if your monitor alignment differs).

If your monitor resolutions, positions, or vertical offset are different,
edit the constants at the top of `shuffle-wallpapers.sh`
(`PORTRAIT_W/H`, `LANDSCAPE_W/H`, `DESKTOP_W/H`, and the `-geometry`
values in the final `convert` call).

## Image folders

```
~/Pictures/wallpapers/vertical/     # portrait images (goes on HDMI-0, left)
~/Pictures/wallpapers/widescreen/   # landscape images (goes on DP-0, right)
```

Supported formats: jpg, jpeg, png, webp, bmp.

Output is written to `~/Pictures/wallpapers/generated/current.jpg`.

## Dependencies

- **bash** (uses `mapfile`, `$RANDOM`)
- **ImageMagick** — provides the `convert` command used to resize/crop/composite
  ```
  sudo apt install imagemagick
  ```
- **GNOME** with `gsettings` available (part of a standard GNOME desktop;
  used to set `org.gnome.desktop.background`)
- **coreutils** — `shuf`, `mktemp`, `find` (present by default on Ubuntu)

## Usage

```bash
./shuffle-wallpapers.sh
```

Or, since `~/bin` is on `PATH` and `~/bin/shuffle-wallpapers.sh` is symlinked
to this script:

```bash
shuffle-wallpapers.sh
```

### Run on a schedule

To shuffle automatically, add a cron entry or a systemd user timer, e.g.
every 30 minutes via cron:

```
*/30 * * * * DISPLAY=:0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus /home/jrkre/development/wallpaper-shuffler/shuffle-wallpapers.sh
```

(`DISPLAY` and `DBUS_SESSION_BUS_ADDRESS` are required for `gsettings` to
reach your running GNOME session from a cron job.)

## Troubleshooting

- **"ERROR: No portrait/landscape images found"** — check that the folders
  above exist and contain supported image files.
- **Images end up on the wrong side** — `vertical/` must contain portrait
  images and `widescreen/` must contain landscape images; the folder names
  are just labels, the script trusts what's inside them.
- **Wallpaper doesn't visually update** — GNOME sometimes needs
  `picture-uri`/`picture-uri-dark` to actually change value to redraw; the
  script always regenerates `current.jpg` in place, which normally works,
  but toggling `gsettings set org.gnome.desktop.background picture-options`
  can force a refresh if it seems stuck.

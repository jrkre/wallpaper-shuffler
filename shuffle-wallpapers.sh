#!/bin/bash

# ============================================================
# Dual-monitor wallpaper shuffler for Ubuntu 24.04 / GNOME
#
# HDMI-0: 1080x1920 portrait
# DP-0:   2560x1440 landscape
# Desktop: 3640x1920
# ============================================================

PORTRAIT_DIR="$HOME/Pictures/wallpapers/vertical"
LANDSCAPE_DIR="$HOME/Pictures/wallpapers/widescreen"
OUTPUT="$HOME/Pictures/wallpapers/generated/current.jpg"

# Monitor dimensions
PORTRAIT_W=1080
PORTRAIT_H=1920

LANDSCAPE_W=2560
LANDSCAPE_H=1440

DESKTOP_W=3640
DESKTOP_H=1920

# Make sure the output directory exists
mkdir -p "$HOME/Pictures/wallpapers/generated"

# Get available images
mapfile -t PORTRAITS < <(
    find "$PORTRAIT_DIR" -type f \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
       -o -iname '*.webp' -o -iname '*.bmp' \) \
    | shuf
)

mapfile -t LANDSCAPES < <(
    find "$LANDSCAPE_DIR" -type f \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
       -o -iname '*.webp' -o -iname '*.bmp' \) \
    | shuf
)

# Check that we actually have images
if [ "${#PORTRAITS[@]}" -eq 0 ]; then
    echo "ERROR: No portrait images found in:"
    echo "  $PORTRAIT_DIR"
    exit 1
fi

if [ "${#LANDSCAPES[@]}" -eq 0 ]; then
    echo "ERROR: No landscape images found in:"
    echo "  $LANDSCAPE_DIR"
    exit 1
fi

# Pick random images
PORTRAIT="${PORTRAITS[RANDOM % ${#PORTRAITS[@]}]}"
LANDSCAPE="${LANDSCAPES[RANDOM % ${#LANDSCAPES[@]}]}"

echo "Portrait:  $(basename "$PORTRAIT")"
echo "Landscape: $(basename "$LANDSCAPE")"

# Temporary files
PORTRAIT_TMP=$(mktemp --suffix=.jpg)
LANDSCAPE_TMP=$(mktemp --suffix=.jpg)
COMBINED_TMP=$(mktemp --suffix=.jpg)

cleanup() {
    rm -f "$PORTRAIT_TMP" "$LANDSCAPE_TMP" "$COMBINED_TMP"
}
trap cleanup EXIT

# Prepare portrait image
convert "$PORTRAIT" \
    -auto-orient \
    -resize "${PORTRAIT_W}x${PORTRAIT_H}^" \
    -gravity center \
    -crop "${PORTRAIT_W}x${PORTRAIT_H}+0+0" \
    +repage \
    "$PORTRAIT_TMP"

# Prepare landscape image
convert "$LANDSCAPE" \
    -auto-orient \
    -resize "${LANDSCAPE_W}x${LANDSCAPE_H}^" \
    -gravity center \
    -crop "${LANDSCAPE_W}x${LANDSCAPE_H}+0+0" \
    +repage \
    "$LANDSCAPE_TMP"

# Create the full desktop canvas.
#
# HDMI-0:
#   x=0, y=0
#
# DP-0:
#   x=1080, y=256
#
# The 256px vertical offset comes directly from xrandr.
convert \
    -size "${DESKTOP_W}x${DESKTOP_H}" \
    xc:black \
    "$PORTRAIT_TMP" \
        -geometry +0+0 \
        -composite \
    "$LANDSCAPE_TMP" \
        -geometry +1080+256 \
        -composite \
    "$COMBINED_TMP"

# Move the completed image into place atomically
mv "$COMBINED_TMP" "$OUTPUT"

# Tell GNOME to use one wallpaper spanning both displays
gsettings set org.gnome.desktop.background picture-options 'spanned'

gsettings set org.gnome.desktop.background picture-uri \
    "file://$OUTPUT"

gsettings set org.gnome.desktop.background picture-uri-dark \
    "file://$OUTPUT"

echo "Wallpaper updated."

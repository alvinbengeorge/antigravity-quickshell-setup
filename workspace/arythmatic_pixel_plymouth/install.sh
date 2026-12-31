#!/usr/bin/env bash
set -euo pipefail

THEME_NAME="arythmatic-pixel"
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST_DIR="/usr/share/plymouth/themes/${THEME_NAME}"

echo "Installing ${THEME_NAME} Plymouth theme..."
sudo mkdir -p "${DEST_DIR}"
sudo cp "${SRC_DIR}"/arythmatic-pixel.plymouth \
        "${SRC_DIR}"/arythmatic-pixel.script \
        "${SRC_DIR}"/logo_amber.png \
        "${SRC_DIR}"/logo_white.png \
        "${SRC_DIR}"/halo-*.png \
        "${SRC_DIR}"/glow-*.png \
        "${SRC_DIR}"/bar_track.png \
        "${SRC_DIR}"/bar_fill.png \
        "${SRC_DIR}"/bar_glider.png \
        "${SRC_DIR}"/dot.png \
        "${DEST_DIR}/"

sudo plymouth-set-default-theme "${THEME_NAME}" -R
echo "Done! '${THEME_NAME}' is now active and initramfs has been rebuilt."
echo "Reboot to see it live (or inspect preview.gif)."

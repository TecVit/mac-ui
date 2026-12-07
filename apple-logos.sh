#!/usr/bin/env bash
# Troca o logo do Ubuntu pela maçã no boot (Plymouth) e na tela de login (GDM).
# Uso: sudo ./apple-logos.sh          (aplicar)
#      sudo ./apple-logos.sh --revert (voltar ao Ubuntu)
set -euo pipefail
[ "$EUID" -eq 0 ] || { echo "Rode com sudo."; exit 1; }

DIR="$(cd "$(dirname "$0")" && pwd)"
THEME=/usr/share/plymouth/themes/mac
LOGO=/usr/share/pixmaps/mac-ui-apple.png
GDMCONF=/etc/gdm3/greeter.dconf-defaults

if [ "${1:-}" = "--revert" ]; then
  update-alternatives --remove default.plymouth "$THEME/mac.plymouth" 2>/dev/null || true
  rm -rf "$THEME" "$LOGO"
  sed -i "s|^logo='$LOGO'|#logo='/usr/share/images/vendor-logos/logo-text-version-64.png'|" "$GDMCONF"
  update-initramfs -u
  echo "Revertido. Reinicie para ver."
  exit 0
fi

# Boot: copia o tema bgrt do Ubuntu, com a maçã no centro e a bolinha girando embaixo
mkdir -p "$THEME"
cp /usr/share/plymouth/themes/spinner/*.png "$THEME/"
cp "$DIR/assets/apple-128.png" "$THEME/watermark.png"
sed -e "s|^ImageDir=.*|ImageDir=$THEME|" \
    -e "s|^WatermarkVerticalAlignment=.*|WatermarkVerticalAlignment=.45|" \
    -e "s|^UseFirmwareBackground=true|UseFirmwareBackground=false|" \
    -e "s|^Name=BGRT|Name=Mac|" \
    /usr/share/plymouth/themes/bgrt/bgrt.plymouth > "$THEME/mac.plymouth"
update-alternatives --install /usr/share/plymouth/themes/default.plymouth default.plymouth "$THEME/mac.plymouth" 150
update-alternatives --set default.plymouth "$THEME/mac.plymouth"
update-initramfs -u

# Login: maçã no lugar do logo do Ubuntu embaixo da tela
cp "$DIR/assets/apple-64.png" "$LOGO"
sed -i "s|^#\?logo=.*|logo='$LOGO'|" "$GDMCONF"

echo "Pronto. Reinicie para ver a maçã no boot e no login."

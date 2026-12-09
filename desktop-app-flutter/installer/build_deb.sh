#!/bin/bash
set -euo pipefail

VER="1.9.2"
STAGE="/root/pkgstage"
BUNDLE_SRC="/root/work/desktop-app-flutter/build/linux/x64/release/bundle"
ICON_SRC="/root/work/desktop-app-flutter/installer/hatchway_icon.png"
OUT_DIR="/root/out"

rm -rf "$STAGE"
mkdir -p "$STAGE/DEBIAN"
mkdir -p "$STAGE/opt/hatchway"
mkdir -p "$STAGE/usr/bin"
mkdir -p "$STAGE/usr/share/applications"
mkdir -p "$STAGE/usr/share/icons/hicolor/256x256/apps"

cp -r "$BUNDLE_SRC"/. "$STAGE/opt/hatchway/"
cp "$ICON_SRC" "$STAGE/usr/share/icons/hicolor/256x256/apps/hatchway.png"

cat > "$STAGE/usr/bin/hatchway" <<'LAUNCHER'
#!/bin/sh
exec /opt/hatchway/hatchway_desktop "$@"
LAUNCHER

cat > "$STAGE/usr/share/applications/hatchway.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Hatchway
Comment=Gestor de proyectos y cotizaciones de Plicdreft
Exec=/opt/hatchway/hatchway_desktop
Icon=hatchway
Terminal=false
Categories=Office;Development;
DESKTOP

cat > "$STAGE/DEBIAN/control" <<CONTROL
Package: hatchway
Version: $VER
Section: utils
Priority: optional
Architecture: amd64
Maintainer: Plicdreft <plicdreft@gmail.com>
Depends: libgtk-3-0, libglib2.0-0, libsecret-1-0, libjsoncpp25
Description: Hatchway - gestor de proyectos Plicdreft
 Aplicacion de escritorio para gestionar proyectos, cotizaciones,
 catalogo de precios y blog del portafolio de Plicdreft.
CONTROL

chmod -R u+rwX,go+rX,go-w "$STAGE/opt" "$STAGE/usr"
chmod 0755 "$STAGE/opt/hatchway/hatchway_desktop" "$STAGE/usr/bin/hatchway"
chmod 0755 "$STAGE/DEBIAN"
chmod 0644 "$STAGE/DEBIAN/control"

mkdir -p "$OUT_DIR"
dpkg-deb --build --root-owner-group "$STAGE" "$OUT_DIR/Hatchway-Linux-${VER}-Setup.deb"
echo "BUILD_OK"
ls -la "$OUT_DIR"

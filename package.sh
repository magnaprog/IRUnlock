#!/bin/bash
# Make the installer on macOS. Usage: bash package.sh [FOLDER]
set -euo pipefail
umask 022
out=${1:-.}
mkdir -p "$out"
out=$(cd "$out" && pwd -P)
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
root=$work/root
built=$(bash build.sh | tail -1)
mkdir -p "$root/Applications" "$root/usr/local/libexec"
chmod 775 "$root/Applications" # as it is on every Mac
mv "$built/HelloID.app" "$root/Applications/"
install -m 755 "$built/ux582-face" "$root/usr/local/libexec/"
install -m 444 "$built/pam_ux582_face.so" "$root/usr/local/libexec/"
rm -r "$built"
pkgbuild --analyze --root "$root" "$work/parts.plist"
# Otherwise the installer replaces a copy in another folder and leaves this one out.
plutil -replace 0.BundleIsRelocatable -bool NO "$work/parts.plist"
pkgbuild --root "$root" --component-plist "$work/parts.plist" --scripts Installer --identifier local.ux582.helloid.pkg --version 0.1.0 --ownership recommended "$work/part.pkg"
cat > "$work/distribution.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
    <title>HelloID</title>
    <options customize="never" require-scripts="false" hostArchitectures="x86_64"/>
    <domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>
    <volume-check><allowed-os-versions><os-version min="12.0"/></allowed-os-versions></volume-check>
    <choices-outline><line choice="all"/></choices-outline>
    <choice id="all"><pkg-ref id="local.ux582.helloid.pkg"/></choice>
    <pkg-ref id="local.ux582.helloid.pkg"><must-close><app id="local.ux582.helloid"/></must-close>part.pkg</pkg-ref>
</installer-gui-script>
XML
productbuild --distribution "$work/distribution.xml" --package-path "$work" "$out/HelloID-0.1.0.pkg"

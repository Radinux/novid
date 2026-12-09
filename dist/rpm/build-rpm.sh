#!/usr/bin/env bash
# Builds the novid and novid-gtk .rpm packages into target/rpm.
#
# Run on the oldest Fedora release to support (the binaries need its glibc
# or newer). Needs cargo (Rust >= 1.92), rpm-build, clang, pam-devel,
# dbus-devel, gettext and curl; the ONNX models must be in models/
# (dist/fetch-models.sh). ONNX Runtime is bundled in /usr/lib/facelock.
#
#   RPM_RELEASE=2 dist/rpm/build-rpm.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
HERE="$ROOT/dist/rpm"

ORT_VERSION="1.24.1"
ORT_SHA_x86_64="9142552248b735920f9390027e4512a2cacf8946a1ffcbe9071a5c210531026f"
ORT_SHA_aarch64="0f56edd68f7602df790b68b874a46b115add037e88385c6c842bb763b39b9f89"

VERSION="$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml | head -n1)"
ARCH="$(uname -m)"
LIBDIR="$(rpm --eval '%{_libdir}')"
OUT="$ROOT/target/rpm"
WORK="$ROOT/target/rpm-build"

case "$ARCH" in
  x86_64) ort_arch=x64; ort_sha="$ORT_SHA_x86_64" ;;
  aarch64) ort_arch=aarch64; ort_sha="$ORT_SHA_aarch64" ;;
  *) echo "no ONNX Runtime build for $ARCH" >&2; exit 1 ;;
esac
MODELS="face_detection_yunet_2026may.onnx face_recognition_sface_2021dec.onnx MiniFASNetV2.onnx MiniFASNetV1SE.onnx"
for m in $MODELS; do
  [ -f "models/$m" ] || { echo "models/$m missing: run dist/fetch-models.sh" >&2; exit 1; }
done

rm -rf "$WORK" && mkdir -p "$WORK" "$OUT"

echo "==> Building (cargo)"
cargo build --release --locked -p facelockd -p facelock -p pam-facelock
t="$ROOT/target/release"

ort="onnxruntime-linux-$ort_arch-$ORT_VERSION"
if ! echo "$ort_sha  target/$ort.tgz" | sha256sum -c --status 2>/dev/null; then
  echo "==> Downloading ONNX Runtime $ORT_VERSION"
  curl -fL# --retry 3 -o "target/$ort.tgz" \
    "https://github.com/microsoft/onnxruntime/releases/download/v$ORT_VERSION/$ort.tgz"
  echo "$ort_sha  target/$ort.tgz" | sha256sum -c --status || { echo "ONNX Runtime checksum mismatch" >&2; exit 1; }
fi
tar -xzf "target/$ort.tgz" -C "$WORK"

# -- stage both packages in one tree; the spec's %files splits them --------

s="$WORK/stage"
install -Dm755 "$t/facelockd" "$s/usr/bin/facelockd"
install -Dm755 "$t/facelock" "$s/usr/bin/facelock"
install -Dm755 "$t/libpam_facelock.so" "$s$LIBDIR/security/pam_facelock.so"
install -Dm644 dist/systemd/facelockd.service "$s/usr/lib/systemd/system/facelockd.service"
install -Dm644 dist/dbus/org.facelock.Daemon1.service "$s/usr/share/dbus-1/system-services/org.facelock.Daemon1.service"
install -Dm644 dist/dbus/org.facelock.Daemon1.conf "$s/usr/share/dbus-1/system.d/org.facelock.Daemon1.conf"
install -Dm644 dist/polkit/org.facelock.policy "$s/usr/share/polkit-1/actions/org.facelock.policy"
install -Dm644 dist/config.toml "$s/etc/facelock/config.toml"
for m in $MODELS; do install -Dm644 -t "$s/usr/share/facelock/models" "models/$m"; done
install -Dm755 "$WORK/$ort/lib/libonnxruntime.so.$ORT_VERSION" "$s/usr/lib/facelock/libonnxruntime.so.$ORT_VERSION"
ln -s "libonnxruntime.so.$ORT_VERSION" "$s/usr/lib/facelock/libonnxruntime.so"
strip --strip-unneeded "$s/usr/bin/facelockd" "$s/usr/bin/facelock" "$s$LIBDIR/security/pam_facelock.so"

install -Dm755 gtk/facelock-gtk "$s/usr/bin/facelock-gtk"
install -Dm644 -t "$s/usr/share/facelock-gtk/facelock_gtk" gtk/facelock_gtk/*.py
install -Dm644 gtk/data/org.facelock.Facelock.desktop "$s/usr/share/applications/org.facelock.Facelock.desktop"
install -Dm644 gtk/data/icons/org.facelock.Facelock.svg "$s/usr/share/icons/hicolor/scalable/apps/org.facelock.Facelock.svg"
install -Dm644 gtk/data/icons/facelock-keyring-symbolic.svg "$s/usr/share/icons/hicolor/symbolic/apps/facelock-keyring-symbolic.svg"
for po in gtk/po/*.po; do
  lang="$(basename "$po" .po)"
  mkdir -p "$s/usr/share/locale/$lang/LC_MESSAGES"
  msgfmt -o "$s/usr/share/locale/$lang/LC_MESSAGES/facelock-gtk.mo" "$po"
done

install -Dm644 "$WORK/$ort/LICENSE" "$s/usr/share/licenses/novid/LICENSE.onnxruntime"
install -Dm644 dist/debian/copyright "$s/usr/share/licenses/novid/copyright"

echo "==> Building the packages (rpmbuild)"
rpmbuild -bb "$HERE/novid.spec" \
  --define "_topdir $WORK/rpmbuild" \
  --define "_rpmdir $OUT" \
  --define "_build_name_fmt %%{NAME}-%%{VERSION}-%%{RELEASE}.%%{ARCH}.rpm" \
  --define "novid_version $VERSION" \
  --define "novid_release ${RPM_RELEASE:-1}" \
  --define "novid_stage $s"
ls -l "$OUT"

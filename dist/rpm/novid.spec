# Packages files staged by dist/rpm/build-rpm.sh (cargo cannot fetch crates
# inside a mock/koji build, and the models are downloaded separately).
# Build with that script, not with rpmbuild directly.

%global debug_package %{nil}
%global _build_id_links none
# The bundled ONNX Runtime is private to facelockd: don't offer it to others.
%global __provides_exclude_from ^/usr/lib/facelock/.*$
%global __requires_exclude ^libonnxruntime\\.so.*$

Name:           novid
Version:        %{novid_version}
Release:        %{novid_release}%{?dist}
Summary:        IR face authentication with liveness detection
License:        GPL-3.0-or-later AND MIT AND Apache-2.0
URL:            https://github.com/Radinux/novid
Provides:       facelock = %{version}-%{release}
Requires:       dbus
Requires:       polkit
Requires:       systemd
Requires:       pam

%description
Unlock sudo, the GDM login and lock screen, and polkit prompts with your
face, using a Windows Hello style infrared camera (or a colour webcam with
an anti-photo check). Your password keeps working everywhere as a fallback.
Optionally unlocks the GNOME keyring at login with the password sealed by
the TPM.

This package has the daemon, the PAM module and the command-line client.

%package gtk
Summary:        GTK app to manage NovID face profiles
BuildArch:      noarch
Provides:       facelock-gtk = %{version}-%{release}
Requires:       novid = %{version}-%{release}
Requires:       python3
Requires:       python3-gobject
Requires:       gtk4 >= 4.16
Requires:       libadwaita >= 1.6

%description gtk
Guided enrollment, a live recognition test, and switches for where face
authentication is used (sudo, login screen, polkit, keyring unlock).

%install
cp -a %{novid_stage}/. %{buildroot}/

%post
if [ -d /run/systemd/system ]; then
  systemctl daemon-reload || :
  systemctl reload dbus.service 2>/dev/null || :
  # A running daemon keeps the old binary until it is restarted.
  systemctl try-restart facelockd.service || :
fi

%preun
if [ "$1" -eq 0 ]; then
  # Take facelock out of /etc/pam.d before pam_facelock.so goes away, so no
  # PAM stack is left pointing to a missing module.
  /usr/bin/facelockd --disable-pam || :
  if [ -d /run/systemd/system ]; then
    systemctl stop facelockd.service || :
  fi
fi

%postun
if [ "$1" -eq 0 ] && [ -d /run/systemd/system ]; then
  systemctl daemon-reload || :
fi

%files
%license %{_datadir}/licenses/novid/LICENSE.onnxruntime
%license %{_datadir}/licenses/novid/copyright
%{_bindir}/facelockd
%{_bindir}/facelock
%{_libdir}/security/pam_facelock.so
%{_unitdir}/facelockd.service
%{_datadir}/dbus-1/system-services/org.facelock.Daemon1.service
%{_datadir}/dbus-1/system.d/org.facelock.Daemon1.conf
%{_datadir}/polkit-1/actions/org.facelock.policy
%dir %{_sysconfdir}/facelock
%config(noreplace) %{_sysconfdir}/facelock/config.toml
%{_datadir}/facelock
/usr/lib/facelock

%files gtk
%{_bindir}/facelock-gtk
%{_datadir}/facelock-gtk
%{_datadir}/applications/org.facelock.Facelock.desktop
%{_datadir}/icons/hicolor/scalable/apps/org.facelock.Facelock.svg
%{_datadir}/icons/hicolor/symbolic/apps/facelock-keyring-symbolic.svg
%{_datadir}/locale/*/LC_MESSAGES/facelock-gtk.mo

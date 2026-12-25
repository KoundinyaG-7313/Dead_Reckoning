%define __strip /bin/true
%define _build_id_links none
%define debug_package %{nil}
%define _binary_payload w2.xzdio

Name:           dead-reckoning
Version:        %{?_app_version}%{!?_app_version:2.0.0}
Release:        1%{?dist}
Summary:        Dead Reckoning — The Detour: Cascade Exclusion Zone
License:        GPL-3.0-only
URL:            https://github.com/KoundinyaG-7313/Dead_Reckoning
BuildArch:      x86_64
AutoReqProv:    no

%description
Grounded analog 1998 Pacific Northwest survival horror and dead-reckoning
exploration game built in Godot 4 Forward+ across a 64 x 64 km basin.
Original code/scenes/shaders are GPL-3.0-only with Section 7 additional terms.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/opt/dead-reckoning
mkdir -p %{buildroot}/usr/bin
mkdir -p %{buildroot}/usr/share/applications
mkdir -p %{buildroot}/usr/share/icons/hicolor/256x256/apps
mkdir -p %{buildroot}/usr/share/doc/dead-reckoning

cp -p %{_sourcedir}/DeadReckoning.x86_64 %{buildroot}/opt/dead-reckoning/
cp -p %{_sourcedir}/DeadReckoning.pck %{buildroot}/opt/dead-reckoning/
chmod 0755 %{buildroot}/opt/dead-reckoning/DeadReckoning.x86_64
chmod 0644 %{buildroot}/opt/dead-reckoning/DeadReckoning.pck

cat > %{buildroot}/usr/bin/dead-reckoning <<'EOF'
#!/bin/sh
exec /opt/dead-reckoning/DeadReckoning.x86_64 "$@"
EOF
chmod 0755 %{buildroot}/usr/bin/dead-reckoning

cp -p %{_sourcedir}/dead-reckoning.desktop %{buildroot}/usr/share/applications/dead-reckoning.desktop
cp -p %{_sourcedir}/dead-reckoning.png %{buildroot}/usr/share/icons/hicolor/256x256/apps/dead-reckoning.png
cp -p %{_sourcedir}/README.md %{_sourcedir}/LICENSE %{_sourcedir}/NOTICE %{_sourcedir}/TERMS_AND_CONDITIONS.md %{buildroot}/usr/share/doc/dead-reckoning/

%files
%attr(0755, root, root) /opt/dead-reckoning/DeadReckoning.x86_64
%attr(0644, root, root) /opt/dead-reckoning/DeadReckoning.pck
%attr(0755, root, root) /usr/bin/dead-reckoning
%attr(0644, root, root) /usr/share/applications/dead-reckoning.desktop
%attr(0644, root, root) /usr/share/icons/hicolor/256x256/apps/dead-reckoning.png
%doc /usr/share/doc/dead-reckoning/README.md
%license /usr/share/doc/dead-reckoning/LICENSE
%license /usr/share/doc/dead-reckoning/NOTICE
%license /usr/share/doc/dead-reckoning/TERMS_AND_CONDITIONS.md

%post
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi

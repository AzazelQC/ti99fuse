#!/bin/bash
set -e

PKG_NAME="ti99fuse"
VERSION="2.04.1"
ARCH="amd64"
BUILD_DIR="pkg_build"
DEB_FILE="${PKG_NAME}_${VERSION}_${ARCH}.deb"

# 1. Ensure output directories exist
mkdir -p bin

# 2. Compile FreeBASIC source into bin/ti99fuse
echo "Compiling src/ti99fuse.bas..."
fbc -mt -g -Wc "-D_FILE_OFFSET_BITS=64" src/ti99fuse.bas -x bin/ti99fuse

# 3. Create clean Debian package staging tree
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}/DEBIAN"
mkdir -p "${BUILD_DIR}/usr/local/bin"
mkdir -p "${BUILD_DIR}/usr/share/doc/${PKG_NAME}"

# 4. Copy binary and documentation
cp bin/ti99fuse "${BUILD_DIR}/usr/local/bin/ti99fuse"
chmod 755 "${BUILD_DIR}/usr/local/bin/ti99fuse"

if [ -f README.md ]; then
    cp README.md "${BUILD_DIR}/usr/share/doc/${PKG_NAME}/README.md"
fi

if [ -f LICENSE ]; then
    cp LICENSE "${BUILD_DIR}/usr/share/doc/${PKG_NAME}/copyright"
fi

# 5. Generate DEBIAN/control metadata
cat <<EOF > "${BUILD_DIR}/DEBIAN/control"
Package: ${PKG_NAME}
Version: ${VERSION}
Section: otherosfs
Priority: optional
Architecture: ${ARCH}
Depends: libc6, libfuse2, fuse, passwd
Maintainer: ti99fuse development project <ti99fuse@localhost>
Description: Userspace FUSE filesystem driver for TI-99/4A and Geneve 9640 images
 Mounts TI-99/4A floppy (.dsk) and Geneve 9640 hard drive (.hd/.img) images
 with full subdirectory support as read-only Linux directories.
 Automatically detokenizes TI BASIC, Extended BASIC, and INT/VAR 254 programs,
 decodes DIS/VAR and DIS/FIX records into plain text, and maps TI file types
 to 994xx system groups.
EOF

chmod 644 "${BUILD_DIR}/DEBIAN/control"

# 6. Generate DEBIAN/postinst to create 994xx file-type groups in /etc/group
cat <<'EOF' > "${BUILD_DIR}/DEBIAN/postinst"
#!/bin/sh
set -e

if [ "$1" = "configure" ]; then
    GROUPADD_BIN="/usr/sbin/groupadd"
    [ -x "$GROUPADD_BIN" ] || GROUPADD_BIN="/sbin/groupadd"

    add_ti_group() {
        grp_name="$1"
        grp_gid="$2"
        if ! /usr/bin/getent group "$grp_name" >/dev/null 2>&1; then
            if ! /usr/bin/getent group "$grp_gid" >/dev/null 2>&1; then
                "$GROUPADD_BIN" --gid "$grp_gid" "$grp_name"
            else
                "$GROUPADD_BIN" "$grp_name"
            fi
        fi
    }

    add_ti_group 994dir   99400
    add_ti_group 994prog  99401
    add_ti_group 994df80  99402
    add_ti_group 994df128 99403
    add_ti_group 994dfix  99404
    add_ti_group 994dv80  99405
    add_ti_group 994dv254 99406
    add_ti_group 994dvar  99407
    add_ti_group 994if128 99408
    add_ti_group 994ifix  99409
    add_ti_group 994iv254 99410
    add_ti_group 994ivar  99411
fi

exit 0
EOF

chmod 755 "${BUILD_DIR}/DEBIAN/postinst"

# 7. Generate DEBIAN/postrm to clean up 994xx groups on package purge
cat <<'EOF' > "${BUILD_DIR}/DEBIAN/postrm"
#!/bin/sh
set -e

if [ "$1" = "purge" ]; then
    GROUPDEL_BIN="/usr/sbin/groupdel"
    [ -x "$GROUPDEL_BIN" ] || GROUPDEL_BIN="/sbin/groupdel"

    for grp_name in 994dir 994prog 994df80 994df128 994dfix 994dv80 994dv254 994dvar 994if128 994ifix 994iv254 994ivar; do
        if /usr/bin/getent group "$grp_name" >/dev/null 2>&1; then
            "$GROUPDEL_BIN" "$grp_name" || true
        fi
    done
fi

exit 0
EOF

chmod 755 "${BUILD_DIR}/DEBIAN/postrm"

# 8. Build the .deb archive and clean staging directory
echo "Building ${DEB_FILE}..."
dpkg-deb --root-owner-group --build "${BUILD_DIR}" "${DEB_FILE}"
rm -rf "${BUILD_DIR}"

echo "Done! Created ${DEB_FILE}"

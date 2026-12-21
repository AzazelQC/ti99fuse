#!/bin/bash
set -e

PKG_NAME="ti99fuse"
VERSION="1.0.0"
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
ln -s /opt/ti99fuse/bin/ti99fuse "${BUILD_DIR}/usr/local/bin/ti99fuse"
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
Depends: libc6, libfuse2, fuse
Maintainer: ti99fuse development project <ti99fuse@localhost>
Description: Userspace FUSE filesystem driver for TI-99/4A disk images
 Mounts TI-99/4A V9T9 sector-dump .dsk images as read-only Linux directories.
 Automatically detokenizes TI BASIC, Extended BASIC, and INT/VAR 254 programs
 and decodes DIS/VAR, DIS/FIX, INT/VAR, and INT/FIX records into plain text.
EOF

chmod 644 "${BUILD_DIR}/DEBIAN/control"

# 6. Build the .deb archive and clean staging directory
echo "Building ${DEB_FILE}..."
dpkg-deb --root-owner-group --build "${BUILD_DIR}" "${DEB_FILE}"
rm -rf "${BUILD_DIR}"

echo "Done! Created ${DEB_FILE}"


# ti99fuse

A userspace FUSE driver in FreeBASIC (libfuse 2.6+) that mounts TI-99/4A and Geneve 9640 floppy (.dsk) and hard drive (.hd, .img) images as read-only Linux directories.

Browse disk images with `ls`, read programs and text records directly with `cat`, and extract files with `cp` without external conversion tools.

---

## Features

- **Native Linux FUSE Mount:** Implements `getattr`, `readdir`, `open`, and `read` callbacks directly in FreeBASIC using 64-bit Linux C ABI `stat` and `fuse_operations` bindings.
- **On-the-Fly TI BASIC & Extended BASIC Detokenizer:** Automatically detokenizes standard `PROGRAM` images as well as large `INT/VAR 254` (`0xABCD`) Extended BASIC / Myarc ABASIC files into readable ASCII source listings.
- **Automatic Record Decoding:** Unpacks `DIS/VAR`, `DIS/FIX`, `INT/VAR`, and `INT/FIX` files into standard Linux `\n`-delimited text files.
- **Lossless Binary Fallback:** Pure machine-code binaries (such as Geneve 9640 loaders and SysTex executables) are preserved intact with valid 128-byte `TIFILES` headers prepended.
- **Live Disk Catalog Display:** Decodes File Descriptor Record (FDR) status flags (`PROGRAM`, `DIS/VAR 80`, `INT/VAR 254`, protected flags, and sector counts) upon mounting.
- **Safe Read-Only Access:** Source `.dsk` images are opened read-only and cannot be modified through the mount point.  Will mount both V9T9 and PC99 Images (autodetected)

---

## Prerequisites

- **Linux (x86_64)**
- **FreeBASIC Compiler (`fbc`)**
- **`libfuse2` development headers** (`libfuse-dev` on Debian/Ubuntu, `fuse-devel` on Fedora/RHEL)

Install dependencies on Debian/Ubuntu:

```bash
sudo apt update
sudo apt install libfuse-dev
```

---

## Building

Compile `ti99fuse.bas` with FreeBASIC's multithreaded runtime (`-mt`) and 64-bit file offset support (`-D_FILE_OFFSET_BITS=64`):

```bash
fbc -mt -g -Wc "-D_FILE_OFFSET_BITS=64" ti99fuse.bas
```

---

## Usage

### 1. Create a Mount Point
Create an empty directory owned by your user:

```bash
mkdir -p /tmp/ti99
```

### 2. Mount a `.dsk` Image
Pass the path to your V9T9 `.dsk` sector image and the mount directory:

```bash
./ti99fuse path/to/image.dsk /tmp/ti99
./ti99fuse path/to/harddisk.hd /tmp/ti99
```

*(Note: By default, `ti99fuse` runs in foreground debug mode (`-f`) and prints the disk catalog to your terminal. Open a second terminal to interact with the mounted files.)*

### 3. Browse and Extract Files
In a second terminal:

```bash
# List files on the TI-99/4A disk
ls -la /tmp/ti99

# Read a detokenized BASIC program or decoded text file
cat /tmp/ti99/LOAD

# Copy files out to your Linux filesystem
cp /tmp/ti99/* ~/extracted_ti99/
```

### 4. Unmount
When finished, unmount cleanly using `fusermount`:

```bash
fusermount -u /tmp/ti99
```

---

## Limitations

- **Read-Only:** Write operations (`create`, `write`, `unlink`, `truncate`) are not currently implemented.
- **Image Formats:** Supports V9T9 sector dumps, PC99 FM/MFM track dumps, and raw .hd/.img hard drive images; HFE flux images are not supported.

- **Architecture:** Struct layouts (`stat_t` = 144 bytes) target 64-bit `x86_64` Linux.

---

## AI Assistance Disclosure

Portions of this project—including the 64-bit `libfuse` C ABI struct definitions, TI-99/4A File Descriptor Record (FDR) cluster parsing, and Extended BASIC / `INT/VAR 254` detokenization routines—were developed with significant assistance from AI tools.

---

## License

Copyright (C) 2026 **ti99fuse development project**

This program is free software: you can redistribute it and/or modify it under the terms of the **GNU General Public License v3.0** (or any later version) as published by the Free Software Foundation. See the `LICENSE` file or <https://gnu.org> for details.


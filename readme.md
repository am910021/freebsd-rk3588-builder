# FreeBSD RK3588 Image Builder

[Traditional Chinese](readme_zh-TW.md)

Build the following for RK3588 SBCs on a FreeBSD amd64 host:

- U-Boot 2026.07
- The `if_rge.ko` kernel module package
- A FreeBSD arm64 SD card image

The currently supported board is `nanopc-t6-lts`.

## Build Host Requirements

The builder is tested on a FreeBSD 14.3 amd64 host. Install the required
packages with `pkg` only:

```sh
pkg install -y git aarch64-none-elf-gcc gmake bison swig \
    python3 py312-setuptools py312-more-itertools py312-pyelftools
```

FreeBSD base provides the remaining host tools, including `cc`, `flex`,
`openssl`, `dtc`, `make`, `makefs`, `mdconfig`, and `gpart`.

Verify the two non-obvious U-Boot requirements with:

```sh
swig -version
python3 -c 'import elftools, setuptools'
```

Do not install Python 3.8, `ensurepip`, pipenv, or pip-managed build modules.
The scripts use the packaged `/usr/local/bin/python3`; U-Boot uses SWIG for
`pylibfdt` and pyelftools for the Rockchip FIT image assembled by binman.

## Quick Start

Clone the builder, select the board, and run the five build scripts in the
exact order shown below. Each step produces inputs consumed by a later step.

```sh
git clone https://github.com/am910021/freebsd-rk3588-builder.git
cd freebsd-rk3588-builder
export BOARD=nanopc-t6-lts
```

```text
checkout.sh -> build-u-boot-2026.07-complete.sh -> build-freebsd-release.sh -> build-ports.sh -> make-freebsd14-image.sh
```

```sh
./checkout.sh
./build-u-boot-2026.07-complete.sh
./build-freebsd-release.sh
./build-ports.sh
./make-freebsd14-image.sh
```

## Directory Layout

```text
freebsd-rk3588-builder/
|-- boards/                         Board-specific settings, DTS, menu, Port patches, and file overlays
|-- output/                         Deliverable artifacts
|   `-- 14.3-p16/                   Images, txz archives, and checksums
|-- src/
|   |-- freebsd-src/
|   |-- ports/
|   |-- rkbin/
|   `-- u-boot-2026.07/
|-- work/                           Rebuildable objects and intermediate artifacts
|   |-- obj/
|   `-- uboot-2026.07-16m/
|-- builder.conf                    Shared settings
|-- checkout.sh                     Fetch and update source repositories
|-- build-freebsd-release.sh        Build FreeBSD base.txz and kernel.txz
|-- build-u-boot-2026.07-complete.sh
|-- build-ports.sh                  Build target FreeBSD packages from ports
`-- make-freebsd14-image.sh
```

`src/`, `work/`, and `output/` are not tracked by the builder Git repository.

## Configuration

Shared defaults are in `builder.conf`. Board-specific settings are in:

```text
boards/nanopc-t6-lts/board.conf
boards/g98/board.conf
```

All settings can be overridden with environment variables. Common settings:

```sh
export BOARD=nanopc-t6-lts
# or: export BOARD=g98
FIRMWARE_MIB=16
ESP_SIZE_MIB=256
INSTALLER_ESP_SIZE_MIB=50
SWAP_SIZE_MIB=512
ROOT_SIZE_MIB=1024
IMAGE_TAIL_MIB=96
JOBS=16
```

`builder.conf` does not provide a default board. The U-Boot and image build
scripts stop immediately when `BOARD` is not set. The board build examples
below assume that the preceding `export` command has been run.

Set `SWAP_SIZE_MIB=0` to omit the swap partition, making the root filesystem
`p3`. A value greater than zero keeps swap on `p3` and root on `p4`.

The root filesystem defaults to UFS. Allocate at least 2 GiB when building a
ZFS root image:

```sh
env ROOTFS_TYPE=zfs ROOT_SIZE_MIB=2048 \
    ./make-freebsd14-image.sh
```

The NanoPC-T6 LTS board settings use `nanopc_t6` as the ZFS pool and
`nanopc_t6/ROOT/default` as the bootfs. Override the pool name with
`ZFS_POOL_NAME`.

Each board uses the same outer layout: `board.conf`, `assets/`, `dts/`, and
optional `loader.conf` and `hooks.sh` files. `hooks.sh` contains function
definitions only; common scripts call the hooks that the board provides and
treat missing hooks as no-ops. Each board specifies a FreeBSD DTS derived from
the upstream U-Boot DTS:

```sh
FREEBSD_DTS=${BOARD_DIR}/dts/rk3588-nanopc-t6-lts-freebsd.dts
```

The U-Boot control DTB is built from the defconfig selected by `board.conf`.
G98 keeps its not-yet-upstream board files under `boards/g98/u-boot/`; the
build uses a temporary source clone to apply them without modifying
`src/u-boot-2026.07`. The vendor 2017 runtime DTB is no longer embedded.

Git sources can follow a branch or be pinned to a commit:

```sh
FREEBSD_URL=https://github.com/am910021/freebsd-src.git
UBOOT_URL=https://github.com/am910021/u-boot.git
RKBIN_URL=https://github.com/am910021/rkbin.git
PORTS_URL=https://github.com/am910021/rk3588-ports.git
UBOOT_BRANCH=yuri/rk3588
UBOOT_COMMIT=
PORTS_BRANCH=main
PORTS_COMMIT=
RKBIN_BRANCH=master
RKBIN_COMMIT=
```

A non-empty `*_COMMIT` overrides the corresponding `*_BRANCH` and resets the
clean repository to that exact commit.

## Step 1: Fetch Sources

```sh
cd /root/freebsd-rk3588-builder
BOARD=nanopc-t6-lts ./checkout.sh
```

`checkout.sh` forcibly restores every existing source repository to its
configured remote branch or pinned commit after a successful fetch. It removes
local commits, tracked changes, untracked files, and ignored files without a
backup. `BOARD` selects board-level build settings and does not affect
synchronization of the four source repositories.

## Build Artifacts

A complete image requires:

```text
output/14.3-p16/sets/base-14.3-p16_<commit>.txz
output/14.3-p16/sets/kernel-14.3-p16_<commit>.txz
output/14.3-p16/ports/realtek-rge-kmod-<version>.pkg
output/14.3-p16/uboot-2026.07/16m/nanopc-t6-lts/
```

`base.txz` and `kernel.txz` come from the current FreeBSD arm64 release build.
They are produced by step 3 using the builder source and object directories.

Default paths:

```sh
FREEBSD_SRC_DIR=${BUILDER_ROOT}/src/freebsd-src
FREEBSD_OBJ_VERSION=14.3-p16  # Derived automatically from sys/conf/newvers.sh
FREEBSD_OBJ_ROOT=${BUILDER_ROOT}/work/obj/${FREEBSD_OBJ_VERSION}
FREEBSD_OBJ=${FREEBSD_OBJ_ROOT}/arm64.aarch64
KERNBUILDDIR=${FREEBSD_OBJ}/sys/RK3588-NORE
```

`build-ports.sh` builds every origin in the selected board's `PORT_ORIGINS`
with the same FreeBSD object tree and arm64 toolchain. Its optional
`board_ports_publish_extra_packages` hook publishes runtime packages that do
not come from this Ports tree. Image assembly consumes only these outputs and
never builds ports itself.

Before a Port is built, board-only patches matching
`boards/<board>/ports/<category>/<port>/files/patch-*` are passed to the
standard Ports `EXTRA_PATCHES` mechanism.  G98 uses this for its PCB-specific
RTL8125B and YT9215S LED profiles; the shared driver repositories remain
board-neutral.

## Step 2: Build U-Boot

`FIRMWARE_MIB` in `builder.conf` selects the firmware size. Run:

```sh
./build-u-boot-2026.07-complete.sh
```

Supported values:

```text
FIRMWARE_MIB=16
FIRMWARE_MIB=32
```

Output:

```text
output/14.3-p16/uboot-2026.07/16m/nanopc-t6-lts/
|-- idbloader.img
|-- u-boot.itb
|-- uboot-control.dtb
|-- freebsd-runtime.dtb
|-- logo.bmp
|-- logo.img
|-- nanopc-t6-lts-uboot-16m-mmc.bin
|-- nanopc-t6-lts-uboot-16m-spi.bin
|-- firmware-update-mmc.bin
|-- firmware-update-spi.bin
|-- uboot-spi-update.request
|-- FIRMWARE-LAYOUT.txt
|-- BUILD-INFO.txt
`-- SHA256SUMS
```

The same bundle remains under `work/nanopc-t6-lts-uboot-2026.07-16m/`.
`work/<board>-uboot-latest` points to that board's most recently completed
bundle. The image builder instead reads the published board/capacity directory
under `output/`. The compatibility link
`work/uboot-latest` still points to the most recently completed bundle across
all boards; do not use it to select artifacts for a different board.

Every board bundle contains both complete external-flashing images:
`<board>-uboot-<size>m-mmc.bin` for eMMC/SD and
`<board>-uboot-<size>m-spi.bin` for SPI NOR. It also contains the corresponding
environment-preserving online-update payloads, `firmware-update-mmc.bin` and
`firmware-update-spi.bin`. All four images contain the same U-Boot features,
but their raw Rockchip boot layouts are not interchangeable. The installer
always uses the complete MMC image for its GPT firmware partition.

U-Boot discovers `/EFI/FreeBSD/loader.efi` on eMMC, SD, USB, NVMe, and
SATA/SCSI, in that order, and builds the menu dynamically. Persistent menu
settings are kept in U-Boot's redundant raw environment.

The installed `rk3588-uboot-tools` command writes a validated request to the
mounted ESP. Multiple settings can be changed in one transaction:

```sh
rk3588-uboot-tools set \
    freebsd_default_boot=usb0:2 \
    bootmenu_delay=5 \
    'bootmenu_title=*** FreeBSD U-Boot Boot Menu ***'
```

On marker-aware targets, the same tool validates the board, boot medium,
capacity, image size, version marker, and SHA-256 before staging a one-shot
update on the ESP:

```sh
rk3588-uboot-tools upgrade verify firmware-update-mmc.bin
rk3588-uboot-tools upgrade firmware-update-mmc.bin
```

Use `firmware-update-spi.bin` instead only when U-Boot itself runs from SPI.
The fixed target marker is `MMC` for eMMC/SD and `SPI` for SPI NOR; a mismatch
is rejected before the request is removed or storage is written.

U-Boot verifies the request and image again, selects MMC or SPI from its own
boot storage, preserves its raw environment, and compares the complete written
range before resetting. Unsupported targets are rejected before files are
staged.

Allowed settings are `freebsd_default_boot`, `bootmenu_title`,
`bootmenu_delay`, and `logo_delay`. The first valid request found in eMMC,
SD, USB, NVMe, then SATA/SCSI order is applied at the next startup. U-Boot
saves the raw environment only when a value changed, then removes every
`/uboot-env.request` found on initialized storage. A failed environment save
leaves every request in place.

### Device Trees

The control DTB in the U-Boot FIT is built directly from the U-Boot 2026.07
source. The builder only disables the `TOOLS_MKEFICAPSULE` host tool, which is
not part of the target firmware, so the FreeBSD build host does not require
additional GnuTLS headers.

The board `FREEBSD_DTS` includes the upstream U-Boot 2026.07 DTS and adds the
crypto node, low-frequency CPU OPPs, USB3-A configuration, and fixed Type-C
host mode required by FreeBSD. The resulting `freebsd-runtime.dtb` is copied
to the ESP and passed to FreeBSD `loader.efi` by U-Boot. Type-C host mode is
compiled directly into the DTB, so a runtime DTBO is no longer required.

### idbloader

The standard U-Boot build directly produces `idbloader.img`:

```sh
gmake O=<build-dir> \
    BL31="${UBOOT_BL31}" \
    ROCKCHIP_TPL="${UBOOT_ROCKCHIP_TPL}"
```

The defaults use verified rkbin commit
`feab2172b40f831a1f0c0e2eacc348c19ea2f780`, BL31 v1.48, and DDR TPL v1.18.
Updating rkbin requires another complete cold-boot test.

### Firmware Layout

16 MiB:

```text
0-8 MiB       Reserved for idbloader/SPL; idbloader starts at LBA 0x40
8-12 MiB      u-boot.itb at LBA 0x4000
12-15.5 MiB   Raw logo area
15.5-16 MiB   Redundant U-Boot environment reserve
```

32 MiB:

```text
0-8 MiB       Reserved for idbloader/SPL
8-12 MiB      Reserved for u-boot.itb
12-31.5 MiB   Raw logo and firmware expansion area
31.5-32 MiB   Redundant U-Boot environment reserve
```

The primary/redundant environments are 64 KiB at `0xf80000`/`0xf90000` for
16 MiB and `0x1f80000`/`0x1f90000` for 32 MiB. Update images end at the
selected primary environment offset, so neither copy is overwritten.

`uboot-spi-update.request` records the matching image size and SHA-256. The
builder leaves both update files in the output bundle; it does not copy the
request to an EFI System Partition. Use `rk3588-uboot-tools upgrade` to verify
and stage them only when an SPI update should run at the next boot.

Update-capable boards embed a board/capacity identity and a separate fixed
target marker (`MMC` or `SPI`) in each image. Before removing the one-shot
request, U-Boot checks both markers against its own boot medium. Same-capacity
updates are allowed; eMMC/SD 16-to-32 MiB and every 32-to-16 MiB transition are
rejected. SPI 16-to-32 MiB migration support is present, but its physical test
is intentionally deferred. The version is diagnostic and does not block
same-capacity upgrades or downgrades.

The current R81 bundle includes the raw logo, HDMI/vidconsole, FreeBSD EFI
boot, and a built-in three-second U-Boot menu:

```text
NanoPC-T6-LTS-2026.07-R81-LOGO
```

## Step 3: Build FreeBSD Base and Kernel

```sh
cd /root/freebsd-rk3588-builder
./build-freebsd-release.sh
```

Set `NO_CLEAN=YES` to reuse existing world, kernel, and release objects:

```sh
NO_CLEAN=YES ./build-freebsd-release.sh
```

The script uses:

- `src/freebsd-src`
- `work/obj/<FreeBSD version>/arm64.aarch64`
- `FREEBSD_KERNCONF` from the selected board's `board.conf`

Output:

```text
output/<FreeBSD version>/sets/base-<version>_<commit>.txz
output/<FreeBSD version>/sets/base-live-<version>_<commit>.txz
output/<FreeBSD version>/sets/kernel-<version>_<commit>.txz
```

The versioned `base-live-*.txz` is staged from the same world objects with
`MK_TOOLCHAIN=no MK_TESTS=no MK_DEBUG_FILES=no MK_LIB32=no`
`MK_INSTALLLIB=no MK_MAN=no MK_DICT=no`. Installer images unpack it
for the live root, but carry the complete `base-*.txz` in `/usr/freebsd-dist`
for target-system installation. Non-installer images still unpack the complete
base archive.

## Step 4: Build Ports

```sh
./build-ports.sh
```

Output:

```text
output/<FreeBSD version>/ports/pkg-<version>.pkg
output/<FreeBSD version>/ports/rk3588-installer-<version>.pkg
output/<FreeBSD version>/ports/rk3588-uboot-tools-<version>.pkg
output/<FreeBSD version>/ports/realtek-rge-kmod-<version>.pkg
output/<FreeBSD version>/ports/nanopc-t6-lts/rtlbt-firmware-<version>.pkg
output/<FreeBSD version>/ports/g98/realtek-rge-kmod-<version>.pkg
output/<FreeBSD version>/ports/g98/motorcomm-yt921x-kmod-<version>.pkg
```

Each package also has an adjacent `.pkg.sha256` file. Run `build-ports.sh`
once per board: `BOARD=g98 ./build-ports.sh` and
`BOARD=nanopc-t6-lts ./build-ports.sh`. Shared packages are published to
`ports/`; board-specific packages are kept separate even when they have the
same name and version. NanoPC uses the shared Realtek package; G98 uses its
board-patched package. `build-ports.sh` builds the local `pkg`, driver, and
installer ports. Board hooks add other runtime packages: NanoPC-T6-LTS fetches the
architecture-neutral `rtlbt-firmware` package from the configured official
FreeBSD pkg repository; G98 does not fetch or package Bluetooth firmware.

For `BOARD=g98`, it also applies the G98-only patches under `boards/g98/ports/`
while building the affected driver packages.  Other boards do not see these
patches.

## Step 5: Build the FreeBSD Image

Use the default inputs from `builder.conf`:

```sh
./make-freebsd14-image.sh
```

The optional positional arguments may instead supply exact `base.txz`,
`kernel.txz`, board driver package and output image paths. The defaults read
from `sets/`, `ports/<board>/` and `uboot-<version>/<capacity>/<board>/`, then
write to `images/`.

Both `build-u-boot-2026.07-complete.sh` and the image builder use
`FIRMWARE_MIB` from `builder.conf`; it does not need to be passed separately.

### Installer package and payload

`PORT_ORIGINS` and `INSTALLER=YES` are independent:

- Including `sysutils/rk3588-installer` in `PORT_ORIGINS` installs the
  `rk3588-installer` package into the image.
- The image and every installed target include `rk3588-uboot-tools`; the
  installer carries its package in the offline payload.
- After a successful installation, `rk3588-install` uses that tool to write a
  one-shot request on the new ESP and makes the installed eMMC, SD, USB, NVMe,
  or SATA disk U-Boot's default target at the next startup.
- `INSTALLER=YES` embeds `base.txz`, `kernel.txz`, firmware, DTB, and the
  offline packages. It does not install the installer package by itself.
- The installer UFS root is sized from the assembled live system and offline
  payload, with at least 100 MiB available after image construction; the
  fixed `ROOT_SIZE_MIB` applies only to non-installer images. Installer images
  use `INSTALLER_ESP_SIZE_MIB` (50 MiB by default) and a 1 MiB GPT tail.
  The live-image minimum is 4 MiB; smaller values fail before image creation.
  Set it at build time, for example `INSTALLER_ESP_SIZE_MIB=64 BOARD=g98
  INSTALLER=YES ./make-freebsd14-image.sh`. Installed targets still use
  `ESP_SIZE_MIB` (256 MiB by default). If the user elects to install U-Boot,
  the installer asks for the target ESP size (default 64 MiB, minimum 48 MiB).
- `boards/<board>/hooks.sh` selects the hardware packages installed in the
  live image and copied into its installer payload. NanoPC-T6-LTS includes
  if_rge and RTL Bluetooth firmware; G98 includes if_rge and YT921x.
- Installer payload `*.pkg` files are installed together with offline
  `pkg add`. Packages below `payload/non-registered/` are extracted without
  package-database registration; both current boards place if_rge there.
- `rk3588-installer` itself remains a live-image package and is not copied to
  the target payload.
- The image and installer payload include the locally built `pkg` package.
  This prevents the base-system pkg bootstrap stub from requiring a network
  connection before local packages can be installed.

An image with only `INSTALLER=YES` becomes usable after installing the
`rk3588-installer` package later. An image containing only the package has no
payload, so `rk3588-install` reports the missing payload and refuses to
install.

### RAM installer over TFTP

After building the release and Ports, opt in with `RAMBOOT=YES`:

```sh
BOARD=g98 INSTALLER=YES RAMBOOT=YES ./make-freebsd14-image.sh
```

The RAM installer build writes `*-ramboot.efi.gz` and `*-ramboot.dtb` directly.
For a disk installer image, run the command separately with `RAMBOOT=NO`.
Use the EFI and DTB for the selected board. The
EFI binary contains the live system and offline installation payload. At
boot, it copies `/usr/local`, the package database, and the package cache to
a shared 1 GiB tmpfs. Packages installed in the RAM installer are temporary.
RAM boot requires the arm64 buildworld tree and rk3588-installer 0.6.18
or newer. If you configure `UBOOT_FDT_OVERLAYS`, install `fdtoverlay`
on the build host to merge them into the RAM boot DTB.

Put the compressed EFI and DTB on a TFTP server. From U-Boot CLI on G98, use the
working Ethernet interface and replace the server address and filenames:

```text
setenv autoload no
dhcp
setenv serverip 192.0.2.10
if tftpboot 0x12000000 board-installer-ramboot.dtb; then
    if tftpboot 0x80000000 board-installer-ramboot.efi.gz; then
        if unzip 0x80000000 0x40000000 0x40000000; then
            bootefi 0x40000000:${filesize} 0x12000000
        fi
    fi
fi
```

The example requires U-Boot `unzip` and allows an uncompressed EFI up to
1 GiB. Keep the compressed source and decompression destination separate.
`unzip` sets `${filesize}` to the uncompressed size for `bootefi`.

The installer starts from a writable `/dev/md0` and uses its bundled
installation files after boot.

For the experimental single-file EFI, see [Single-file RAM installer over TFTP](#single-file-ram-installer-over-tftp).

### Disk layout

The image builder and `rk3588-install` generate new GPT partition GUIDs and
use `/dev/gptid/<GUID>` for UFS root, ESP, and swap references. Filesystem and
GPT labels remain descriptive only, so duplicate labels cannot redirect boot.

Default image layout:

Partition 1 uses RK3588 firmware type GUID
`b88672e6-80ac-46b0-b8b4-627b87f63119`, not `freebsd-boot`.
`gpart show` displays its raw type (`!GUID`); `gpart show -l` displays
`rk3588_firmware`. The ESP remains the standard `efi` type.

```text
0-16 MiB       GPT metadata and p1 rk3588_firmware
16-272 MiB     p2 EFI System Partition
272-784 MiB    p3 FreeBSD swap
784-1808 MiB   p4 FreeBSD UFS root
1808-1904 MiB  Unallocated space for growfs
```

Omit the swap partition:

```sh
env SWAP_SIZE_MIB=0 ./make-freebsd14-image.sh
```

This applies to both UFS and ZFS. The script sets `growfs_swap_size="0"` to
prevent first-boot `growfs` from automatically creating a swap partition.

Corresponding layout:

```text
0-16 MiB       GPT metadata and p1 rk3588_firmware
16-272 MiB     p2 EFI System Partition
272-1296 MiB   p3 FreeBSD UFS root
1296-1392 MiB  Unallocated space for growfs
```

The image installs:

- `/EFI/FreeBSD/loader.efi`
- `FREEBSD_DTB`
- The built-in U-Boot 2026.07 boot menu
- `if_rge.ko`
- `growfs_enable="YES"`
- `boot_multicons="YES"`
- `console="comconsole,efi"`

The following files are generated next to the output image:

```text
<image>.sha256
<image>.build-info.txt
```

## Writing and Validation

Confirm the target device name again before writing. This operation
overwrites the entire target device:

```sh
dd if=output/<FreeBSD version>/images/<image>.img of=/dev/daX bs=1m conv=sync status=progress
sync
```

After changing U-Boot, rkbin, any DTB, or the FreeBSD kernel, verify at least:

1. UART shows the DDR, SPL, and U-Boot 2026.07 version markers.
2. HDMI displays the logo before the U-Boot menu.
3. The U-Boot menu countdown is three seconds.
4. The FreeBSD loader menu is visible on both HDMI and UART.
5. FreeBSD mounts the UFS root, or `zfs:nanopc_t6/ROOT/default`.
6. `if_rge.ko` loads and networking works.

## U-Boot firmware install, disable, and enable commands

`rkspi install` is available in the U-Boot source, but not yet in a
released image. Run it at the **U-Boot CLI**, not in a FreeBSD shell. The
`<interface> <device:partition>` pair identifies the **source file**; the
destination is always the board's SPI NOR. Check the source partition with
`ls` first (initialize USB with `usb start` if needed):

```text
=> ls mmc 0:2 /
=> rkspi install mmc 0:2 /nanopc-t6-lts-uboot-16m-spi.bin
=> rkspi install mmc 0:2 /firmware-update-spi.bin
=> usb start
=> ls usb 0:2 /
=> rkspi install usb 0:2 /firmware-update-spi.bin
```

The complete `*-uboot-16m-spi.bin` image resets the SPI environment; the
shorter `firmware-update-spi.bin` installs U-Boot while preserving it. The
command identifies the mode by validated file length, not filename. It checks
the board, SPI target/layout, image size against actual flash capacity, asks
for the literal confirmation `INSTALL SPI`, then reads the written bytes back.
It does not create an automatic update request or reboot. 16M-to-32M migration
is **not** an install operation; use the existing SPI update/upgrade path.

The same U-Boot source provides the `rkboot` command for SPI, eMMC,
and SD. `disable` operates only on the U-Boot currently running; `enable`
names the other boot medium. `mmc 0`/`mmc 1` are **U-Boot** device numbers; confirm them with
`mmc list`, not FreeBSD's `/dev/mmcsd*` numbering:

```text
=> rkboot disable
=> rkboot enable spi
=> rkboot enable mmc 0
```

`disable` changes only the four-byte `RKNS` BootROM signature at offset
`0x8000` of the running firmware. It requires another matching, apparently
bootable SPI/eMMC/SD image, asks for `DISABLE BOOT`, and verifies read-back.
`enable` requires the selected firmware to have a zeroed signature, a matching
board/media/layout marker and valid FIT, and a different currently running
U-Boot with a valid signature. It writes only the built-in four-byte `RKNS`
signature, asks for `ENABLE BOOT`, and verifies read-back. For
SPI, enabling preserves the rest of its 4 KiB erase sector while erasing and
rewriting that sector. Neither command reboots automatically or replaces the
rest of the target firmware. Use `rkspi install` if the target firmware is
missing or corrupted, not `rkboot enable`.

Checking an alternate image cannot guarantee BootROM fallback. SPI install
and self-disable with eMMC fallback passed on NanoPC-T6-LTS; SPI re-enable
remains untested. Do **not** try SPI disable on G98 without a proven alternate
boot source (its eMMC is unpopulated). NanoPC eMMC self-disable, SD fallback,
and re-enable also passed U-Boot CLI testing on 2026-09-17. The commands,
fallback evidence, and backups are recorded in
`feature/rk3588-uboot-manual-spi-install-and-removal.md` in the project log.

## Single-file RAM installer over TFTP

The experimental G98 build puts the compressed FreeBSD installer and the
board DTB in one ARM64 EFI file. It requires U-Boot with working TFTP and the
EFI Device Tree Fixup Protocol. The loader allocates space for decompression
and applies the board DTB during boot.

### Build and publish the EFI

Use the builder and FreeBSD source branches named `work/ramboot-self-extract`.
With the release archives and Ports packages available, run this from the
builder directory.

```sh
BOARD=g98 INSTALLER=YES RAMBOOT=YES RAMBOOT_SELF_EXTRACT=YES ./make-freebsd14-image.sh
```

Copy the generated `*-ramboot.efi` to the TFTP server's root directory as
`ramboot.efi`. That is the only installer file the server needs for this
workflow. Use the artifact built for your board.

### Configure networking in U-Boot

Restart G98 and select **U-Boot CLI** from the boot menu. These examples use
`eth1`, the connected port in the G98 test. Select the interface that is
connected on your board. Replace the example IP addresses with your own.

With DHCP, disable automatic file loading and wait for the lease before
setting the TFTP server address.

```text
setenv ethact eth1
setenv autoload no
setenv autostart no
if dhcp; then setenv serverip 192.0.2.10; fi
```

For a static IP on the same subnet as the server, set the addresses directly.

```text
setenv ethact eth1
setenv autostart no
setenv ipaddr 192.0.2.20
setenv netmask 255.255.255.0
setenv serverip 192.0.2.10
```

### Boot the installer

```text
if tftpboot ${loadaddr} ramboot.efi; then bootefi ${loadaddr}:${filesize}; fi
```

`${loadaddr}` is supplied by U-Boot, and TFTP sets `${filesize}` to the EFI
file size. On the tested G98, the loader reports
`RAM boot: decompressed UFS and installed board DTB` and boots FreeBSD from
`/dev/md0`. The installer then offers **Install**, **Shell**, and
**Live System**. These commands boot from RAM for the current session.

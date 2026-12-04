#!/bin/sh

set -eu

BUILDER_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

if grep -Eq '^[[:space:]]*(if|then|else|elif|fi|case|esac|for|while|until|[A-Za-z_][A-Za-z0-9_]*\(\))([[:space:]]|$)' \
    "${BUILDER_ROOT}/builder.conf" || grep -q '\$(' "${BUILDER_ROOT}/builder.conf"; then
	echo "builder.conf must contain settings only" >&2
	exit 1
fi

# check_board BOARD ZFS_POOL KERNCONF [FIRMWARE_COMPAT]
# Input example: check_board g98-v2 g98 RK3588-NORE G98-V2:SPI:16M
# Output: returns success when the common loader derives the expected settings.
check_board()
{
	board=$1
	pool=$2
	kernconf=$3
	env -i PATH="${PATH}" BUILDER_ROOT="${BUILDER_ROOT}" BOARD="${board}" \
	    EXPECTED_POOL="${pool}" EXPECTED_KERNCONF="${kernconf}" \
	    EXPECTED_COMPAT="${4:-}" sh -ec '
		. "${BUILDER_ROOT}/lib/builder-common.sh"
		builder_load_configuration
		test "${ZFS_POOL_NAME}" = "${EXPECTED_POOL}"
		test "${INSTALLER_ZFS_POOL_NAME}" = "${BOARD}_installer"
		test "${FREEBSD_KERNCONF}" = "${EXPECTED_KERNCONF}"
		test -n "${FREEBSD_OBJ_VERSION}"
		test -n "${FREEBSD_SRC_COMMIT}"
		test "${UBOOT_VERSION}" = 2026.10
		test "${UBOOT_SRC_DIR}" = "${SRC_ROOT}/u-boot"
		test "${VERSION_OUTPUT_ROOT}" = "${OUTPUT_ROOT}/${FREEBSD_OBJ_VERSION}"
		test "${UBOOT_OUTPUT_DIR}" = "${VERSION_OUTPUT_ROOT}/uboot-${UBOOT_VERSION}/${FIRMWARE_MIB}m/${BOARD}"
		if [ -n "${EXPECTED_COMPAT}" ]; then
			test "${UBOOT_FIRMWARE_COMPAT}" = "${EXPECTED_COMPAT}"
			test -f "${FREEBSD_DTS}"
			test -d "${UBOOT_SOURCE_FILES_DIR}"
			test -r "${UBOOT_SOURCE_PATCH_DIR}/0003-g98-rtl8125-led-profile.patch"
			test -r "${BOARD_DIR}/ports/net/realtek-rge-kmod/files/patch-g98-led-profile"
		else
			test -z "${UBOOT_SOURCE_PATCH_DIR}"
		fi
	'
}

check_board g98 g98 RK3588-NORE G98:SPI:16M
check_board g98-v1 g98 RK3588-NORE G98-V1:SPI:16M
check_board g98-v2 g98 RK3588-NORE G98-V2:SPI:16M
check_board nanopc-t6-lts nanopc_t6 RK3588-NORE

echo "builder configuration selftest passed"

#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
#
# PROVIDE: ramboot_pkg_tmpfs
# REQUIRE: FILESYSTEMS
# BEFORE: ldconfig

. /etc/rc.subr

name=ramboot_pkg_tmpfs
start_cmd=ramboot_pkg_tmpfs_start
stop_cmd=:

ramboot_pkg_tmpfs_start()
(
	set -e -o pipefail
	staging=/.ramboot-pkg
	dirs="/usr/local /var/db/pkg /var/cache/pkg"
	# All three paths share the same quota and retain their normal pkg semantics.
	mkdir -p "${staging}" /var/cache/pkg
	mount -t tmpfs -o size=1g,mode=0755 tmpfs "${staging}"
	mounted=
	trap 'for target in ${mounted}; do umount "${target}" || :; done
	    umount "${staging}" || :' EXIT
	(cd / && tar -cpf - usr/local var/db/pkg var/cache/pkg) |
	    tar -xpf - -C "${staging}"
	for target in ${dirs}; do
		mount -t nullfs "${staging}${target}" "${target}"
		mounted="${target} ${mounted}"
	done
	trap - EXIT
)

load_rc_config "${name}"
run_rc_command "$1"

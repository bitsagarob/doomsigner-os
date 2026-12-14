#!/bin/sh
# Post-build step shared by every board: cross-compiles the C library of the
# handwritten seed reader (Haller-1) into the app at /opt/src. The app loads it
# through ctypes and has no other implementation of it, so the build fails here
# when the library is not produced.
#
# Buildroot runs post-build scripts after it copies the rootfs overlays (the app
# included) into TARGET_DIR, with BR2_CONFIG and HOST_DIR exported. The CPU flags
# are the board's own BR2_GCC_TARGET_* values, the ones every package was built with.

set -eu

native="${1}/opt/src/seedsigner/helpers/handwriting/native"

config_value() {
	sed -n "s/^$1=\"\(.*\)\"\$/\1/p" "${BR2_CONFIG}"
}

cpu=$(config_value BR2_GCC_TARGET_CPU)
fpu=$(config_value BR2_GCC_TARGET_FPU)
float_abi=$(config_value BR2_GCC_TARGET_FLOAT_ABI)
vendor=$(config_value BR2_TOOLCHAIN_BUILDROOT_VENDOR)
: "${cpu:?BR2_GCC_TARGET_CPU is not set in ${BR2_CONFIG}}"
: "${vendor:?BR2_TOOLCHAIN_BUILDROOT_VENDOR is not set in ${BR2_CONFIG}}"
cflags_arch="-mcpu=${cpu}${fpu:+ -mfpu=${fpu}}${float_abi:+ -mfloat-abi=${float_abi}}"

set -- "${HOST_DIR}/bin/"*-"${vendor}"-linux-*-gcc
if [ $# -ne 1 ] || [ ! -x "$1" ]; then
	echo "ERROR: expected one Buildroot cross compiler in ${HOST_DIR}/bin, found: $*" >&2
	exit 1
fi
cc=$1

# A library already in the overlay (a host build in the app checkout, or a
# --no-clean build) would look up to date to make.
rm -f "${native}/libhandwriting.so"
make -C "${native}" CC="${cc}" CFLAGS_ARCH="${cflags_arch}"

if [ ! -f "${native}/libhandwriting.so" ]; then
	echo "ERROR: ${native}/libhandwriting.so was not built" >&2
	exit 1
fi

# Buildroot strips every other target binary before the overlay is copied, so it
# never sees this one: strip it the same way (STRIPCMD of package/Makefile.in).
"${cc%gcc}strip" --remove-section=.comment --remove-section=.note "${native}/libhandwriting.so"

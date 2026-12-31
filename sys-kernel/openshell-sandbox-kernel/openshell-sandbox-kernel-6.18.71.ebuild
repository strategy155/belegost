# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# Current main commit hash of openshell
OPENSHELL_KERNEL_COMMIT="293706456f0462592cb152e9f628d9a70e2cbbbf"

inherit toolchain-funcs

DESCRIPTION="OpenShell microVM guest kernel built from sandbox-kernels kconfig fragments"
HOMEPAGE="https://github.com/ai-openshell/sandbox-kernels"
SRC_URI="
	https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-${PV%.*}.tar.xz
	https://cdn.kernel.org/pub/linux/kernel/v6.x/patch-${PV}.xz
	https://github.com/ai-openshell/sandbox-kernels/archive/${OPENSHELL_KERNEL_COMMIT}.tar.gz
		-> sandbox-kernels-${OPENSHELL_KERNEL_COMMIT}.gh.tar.gz
"

S="${WORKDIR}/linux-${PV%.*}"
FRAGDIR="${WORKDIR}/sandbox-kernels-${OPENSHELL_KERNEL_COMMIT}/linux"

# Kernel + fragments
LICENSE="GPL-2 Apache-2.0"
SLOT="0"
KEYWORDS="~amd64"

# we shouldn't strip / bincheck, and test's anyway are not on the host
RESTRICT="binchecks strip test"

# gentoo strips btf, we force it with pahole
BDEPEND="
	app-alternatives/bc
	app-alternatives/cpio
	dev-lang/perl
	dev-util/pahole
	sys-devel/bison
	sys-devel/flex
	virtual/libelf
"

# we add tc-aware toolchains, following kernel eclass practices
# the explicit arch is needed because default kernel of tc is x86
kmake() {
	emake \
		ARCH=x86_64 \
		CC="$(tc-getCC)" HOSTCC="$(tc-getBUILD_CC)" \
		LD="$(tc-getLD)" AR="$(tc-getAR)" NM="$(tc-getNM)" \
		OBJCOPY="$(tc-getOBJCOPY)" STRIP="$(tc-getSTRIP)" \
		KBUILD_BUILD_USER=openshell KBUILD_BUILD_HOST=gentoo \
		"$@"
}

src_prepare() {
	eapply "${WORKDIR}"/patch-${PV}
	eapply_user
}

src_configure() {
	# cat pattern is nix manufactured replication , allnoconfig is borrowed from minimal kernel creation
	local merged="${T}/fragment.config"
	cat "${FRAGDIR}"/base.config \
		"${FRAGDIR}"/isolation.config \
		"${FRAGDIR}"/virtio.config \
		"${FRAGDIR}"/security.config \
		"${FRAGDIR}"/hardening.config \
		"${FRAGDIR}"/bpf.config \
		"${FRAGDIR}"/x86_64.config > "${merged}" || die
	echo "# CONFIG_MODULES is not set" >> "${merged}"

	kmake KCONFIG_ALLCONFIG="${merged}" allnoconfig

	# openshell upstream postBuild checks, verbatim
	if grep '^CONFIG_' "${merged}" | grep --invert-match --line-regexp --fixed-strings --file=.config; then
		die "kernel config dropped options requested by the fragments"
	fi
	if sed --quiet 's/^# \(CONFIG_.*\) is not set$/\1=/p' "${merged}" | grep --fixed-strings --file=- .config; then
		die "kernel config turned on options the fragments disable"
	fi

	# libkrun expects gzip bzimage payload
	grep --quiet --line-regexp 'CONFIG_KERNEL_GZIP=y' .config ||
		die "guest kernel is not gzip-compressed"
}

src_compile() {
	# bzimage is the target format
	kmake bzImage
}

src_install() {
	# rpm/deb ported to gentoo
	insinto /usr/lib/openshell
	newins arch/x86/boot/bzImage vm-kernel
	newins .config vm-kernel.config
}

pkg_postinst() {
	elog "OpenShell VM driver: restart the gateway"
	elog "(systemctl --user restart openshelld) after this upgrade"
	elog "so the driver re-records the kernel image."
}

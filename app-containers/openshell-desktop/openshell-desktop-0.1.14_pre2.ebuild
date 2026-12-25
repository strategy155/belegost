# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# First desktop tag. Build-pins core v0.1.14-pre.2 (flake.lock,
# Cargo.lock rev a1efbb38); the launch protocol (driver-sdk,
# driver-launch) is unchanged between core v0.1.13 and v0.1.14-pre.2,
# so the drivers pair with both gateways.
OPENSHELL_DESKTOP_TAG="v0.1.14-pre.2"
RUST_MIN_VER="1.94.0"

# crates.io deps vendored at the tag (menegroth workflow, cf.
# openshell-0.1.7 and zed/gentoo-crate-dist for the same flow);
# regenerate: CARGO_HOME=<writable> cargo vendor --locked.
CRATES=""

# Core platform crates the tag's Cargo.lock resolves from the git
# source (32-crate closure); regenerate per bump with pycargoebuild
# (cf. app-editors/zed).
OPENSHELL_CORE_COMMIT="a1efbb3839b857683b4602704b532e02757537a5"
OPENSHELL_CORE_CRATES=(
	openshell-binary-identity
	openshell-bootstrap
	openshell-core
	openshell-credential-issuer
	openshell-crypto
	openshell-driver-db-credstore
	openshell-driver-kubernetes-secrets
	openshell-driver-launch
	openshell-driver-sdk
	openshell-driver-vault
	openshell-extension-core
	openshell-gateway-interceptors
	openshell-isolation-interface
	openshell-ocsf
	openshell-otel
	openshell-otel-test-support
	openshell-policy
	openshell-policy-runtime-interface
	openshell-policy-schema
	openshell-prover
	openshell-providers
	openshell-sandbox-backend
	openshell-server
	openshell-spiffe
	openshell-spire
	openshell-supervisor
	openshell-supervisor-control
	openshell-supervisor-middleware
	openshell-supervisor-middleware-builtins
	openshell-supervisor-network
	openshell-supervisor-process
	openshell-vfio
)

declare -A GIT_CRATES=()
for crate in "${OPENSHELL_CORE_CRATES[@]}"; do
	GIT_CRATES[${crate}]="https://github.com/ai-openshell/openshell;${OPENSHELL_CORE_COMMIT};openshell-%commit%/crates/${crate}"
done

inherit cargo

DESCRIPTION="OpenShell desktop drivers"
HOMEPAGE="https://github.com/ai-openshell/desktop https://docs.nvidia.com/openshell/"

SRC_URI="
	https://github.com/ai-openshell/desktop/archive/${OPENSHELL_DESKTOP_TAG}.tar.gz -> ${P}.tar.gz
	https://github.com/strategy155/menegroth/releases/download/${PN}-${PV}/${PN}-${PV}-crates.tar.xz
	${CARGO_CRATE_URIS}
"
S="${WORKDIR}/desktop-${OPENSHELL_DESKTOP_TAG#v}"

# Apache-2.0 upstream; the vendored tree adds its own tokens.
LICENSE="Apache-2.0"
SLOT="0"
KEYWORDS="~amd64"

# Z3 must trigger recompilation, and be present at runtime and buildtime.
RDEPEND="app-misc/openshell sci-mathematics/z3:="
DEPEND="sci-mathematics/z3:="
# Sadly no eclass available for protoc-enabled bulids.
BDEPEND="dev-libs/protobuf[protoc(+)] dev-build/cmake virtual/pkgconfig"

# rustc does not consume *FLAGS from make.conf (bugs 796887, 913908);
# scoped to openshelld plus the three gateway-launched driver binaries.
QA_FLAGS_IGNORED="usr/bin/openshelld usr/libexec/openshell/openshell-driver-docker usr/libexec/openshell/openshell-driver-podman usr/libexec/openshell/openshell-driver-vm"

# The driver e2e suites drive live docker/podman daemons.
RESTRICT="test"

pkg_setup() {
	export PROTOC="${BROOT}/usr/bin/protoc"
	rust_pkg_setup
}

src_configure() {
	# Frozen parameter is needed due to the git cloning.
	cargo_src_configure --frozen
}

src_install() {
	# path magic is due the way how cargo acts with the workspaces.
	cargo_src_install --path crates/openshell-driver-docker
	cargo_src_install --path crates/openshell-driver-podman
	cargo_src_install --path crates/openshell-driver-vm
	cargo_src_install --path crates/openshell-desktop
	einstalldocs

	# Drivers land in the gateway search path (cf. app-emulation/virtiofsd
	# for the libexec relocation; docker-buildx/docker-compose for the
	# plugin-directory model).
	dodir /usr/libexec/openshell
	mv "${ED}"/usr/bin/openshell-driver-docker "${ED}"/usr/libexec/openshell/ || die
	mv "${ED}"/usr/bin/openshell-driver-podman "${ED}"/usr/libexec/openshell/ || die
	mv "${ED}"/usr/bin/openshell-driver-vm "${ED}"/usr/libexec/openshell/ || die
}

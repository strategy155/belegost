# Copyright 2027 strategy155
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit go-module

DESCRIPTION="MCP server that gives AI assistants access to Kubernetes and OpenShift"
HOMEPAGE="https://github.com/containers/kubernetes-mcp-server"
# Vendor tarball is packed by the maintainer; the script is:
#   go -C ${P} mod vendor
#   tar --create --xz --file=${P}-vendor.tar.xz ${P}/vendor
SRC_URI="
	https://github.com/containers/kubernetes-mcp-server/archive/refs/tags/v${PV}.tar.gz
		-> ${P}.tar.gz
	https://github.com/strategy155/menegroth/releases/download/${P}/${P}-vendor.tar.xz
"

# go-licenses report + segmentio/asm manual MIT-0
LICENSE="Apache-2.0 BSD BSD-2 ISC MIT MIT-0 MPL-2.0"
SLOT="0"
KEYWORDS="~amd64"

# minimum by go.mod
BDEPEND=">=dev-lang/go-1.26.10"

src_compile() {
	# binary needs no C; the tag is packed as the version
	local -x CGO_ENABLED=0
	local version_variable="github.com/containers/kubernetes-mcp-server/pkg/version.Version"
	ego build -ldflags "-X ${version_variable}=v${PV}" ./cmd/kubernetes-mcp-server
}

src_test() {
	# pkg/mcp downloads a Kubernetes API server, the skipped test needs DNS
	local packages=( $(ego list ./... | grep --invert-match '/pkg/mcp$') )
	ego test "${packages[@]}" -skip '^TestHasKiali_DiscoverFromCR$'
}

src_install() {
	dobin kubernetes-mcp-server
	insinto /etc/kubernetes-mcp-server
	doins "${FILESDIR}"/config.toml
	einstalldocs
}

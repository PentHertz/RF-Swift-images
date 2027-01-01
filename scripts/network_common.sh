#!/bin/bash

# ---------------------------------------------------------------------------
# VPN tools
# ---------------------------------------------------------------------------

function wireguard_install() {
    goodecho "[+] Installing WireGuard tools"
    install_dependencies "wireguard-tools"
}

function openvpn_install() {
    goodecho "[+] Installing OpenVPN"
    install_dependencies "openvpn"
}

function tailscale_install() {
    goodecho "[+] Installing Tailscale"
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    installfromnet "curl" "-fsSL" "https://tailscale.com/install.sh" "-o" "/root/thirdparty/tailscale_install.sh"
    chmod +x /root/thirdparty/tailscale_install.sh
    APT_SYSTEMCTL_START=false /root/thirdparty/tailscale_install.sh
}

function netbird_install() {
    goodecho "[+] Installing Netbird"
    
    # Netbird does not provide RISC-V64 packages yet
    if [ "$(uname -m)" = "riscv64" ]; then
        criticalecho-noexit "[-] Netbird is not yet available for RISC-V64, skipping."
        return 0
    fi
    
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    installfromnet "curl" "-fsSL" "https://pkgs.netbird.io/install.sh" "-o" "/root/thirdparty/netbird_install.sh"
    chmod +x /root/thirdparty/netbird_install.sh
    /root/thirdparty/netbird_install.sh
}

function vpn_tools_install() {
    goodecho "[+] Installing all VPN tools (WireGuard, OpenVPN, Tailscale, Netbird)"
    wireguard_install
    openvpn_install
    tailscale_install
    netbird_install
}

# ---------------------------------------------------------------------------
# Network tools
# ---------------------------------------------------------------------------

function nmap_soft_install() {
	goodecho "[+] Installing Nmap from package manager"
	install_dependencies "nmap"
}

function hping3_soft_install() {
    goodecho "[+] Installing hping3"
    install_dependencies "hping3"
}

function arping_soft_install() {
    goodecho "[+] Installing arping"
    install_dependencies "arping"
}

function wireshark_soft_install() {
	goodecho "[+] Installing Wireshark from package manager"
	echo "wireshark-common wireshark-common/install-setuid boolean true" | sudo debconf-set-selections
	install_dependencies "wireshark"
}

function metasploit_soft_install() {
    # Get system architecture
    ARCH=$(uname -m)
    
    # Check if architecture is supported
    if [[ "$ARCH" == "x86_64" ]] || [[ "$ARCH" == "amd64" ]] || [[ "$ARCH" == "aarch64" ]] || [[ "$ARCH" == "arm64" ]]; then
        goodecho "[+] Installing Metasploit for $ARCH architecture"
        [ -d /root/thirdparty ] || mkdir /root/thirdparty
        cd /root/thirdparty
        curl https://raw.githubusercontent.com/rapid7/metasploit-omnibus/master/config/templates/metasploit-framework-wrappers/msfupdate.erb > msfinstall
        chmod 755 msfinstall
        sudo ./msfinstall
        # Neutralize Rapid7's apt repo once metasploit is installed. Its CDN
        # intermittently serves a mismatched InRelease/Packages.gz pair
        # ("File has unexpected size (430 != 429). Mirror sync in progress?")
        # during metasploit-framework rebuilds, which hard-fails `apt-fast update`
        # in EVERY image built FROM this one (network, ad, ...). The framework is
        # already installed under /opt; the repo is only needed for apt-path
        # `msfupdate`. Re-enable by restoring the .list (rebuild the image to
        # pick up a fresh metasploit).
        for _msf_list in /etc/apt/sources.list.d/*metasploit*.list; do
            [ -e "$_msf_list" ] && sudo mv "$_msf_list" "${_msf_list}.disabled"
        done
    else
        criticalecho-noexit "[-] Unsupported architecture: $ARCH"
        criticalecho-noexit "[-] Metasploit installation is only supported on amd64/x86_64 and arm64/aarch64"
    fi
}

function tshark_soft_install() {
	goodecho "[+] Installing TShark from package manager"
	install_dependencies "tshark"
}

function impacket_soft_install() {
	goodecho "[+] Installing Impacket from package manager"
	install_dependencies "python3-impacket"
}

function autorecon_soft_install() {
	goodecho "[+] Installing Autorecon from GitHub with PIP"
    ARCH=$(uname -m)
    
    if [ "$ARCH" = "x86_64" ] || [ "$ARCH" = "amd64" ]; then # TODO: do not compile in arm64
	   pipx install git+https://github.com/Tib3rius/AutoRecon.git
    fi
}

function responder_soft_install() {
	goodecho "[+] Installing Responder from GitHub"
	[ -d /opt/network ] || mkdir -p /opt/network
	cd /opt/network
    ARCH=$(uname -m)
    
    if [ "$ARCH" = "x86_64" ] || [ "$ARCH" = "aarch64" ] || [ "$ARCH" = "arm64" ]; then
        gitinstall "https://github.com/lgandx/Responder.git" "responder_soft_install"
        cd Responder
        pip3install -r requirements.txt
    else
        goodecho "[-] Unsupported architecture: $ARCH" # TODO: check why RISC-V is failling
    fi
}

function kismet_soft_install() {
    goodecho "[+] Installing Kismet from source"
    kismet_soft_install_fromsource
}

function kismet_soft_install_fromsource() {
	goodecho "[+] Installing Kismet dependencies"
	[ -d /rftools ] || mkdir -p /rftools
	cd /rftools
	check_and_install_lib "librtlsdr-dev librtlsdr0" "librtlsdr"
	install_dependencies "libsqlite3-dev ubertooth build-essential git libwebsockets-dev pkg-config zlib1g-dev libnl-3-dev libnl-genl-3-dev libcap-dev libpcap-dev libnm-dev libdw-dev libsqlite3-dev libprotobuf-dev libprotobuf-c-dev protobuf-compiler protobuf-c-compiler libsensors-dev libusb-1.0-0-dev python3 python3-setuptools python3-protobuf python3-requests python3-serial python3-usb python3-dev python3-websockets libubertooth-dev libbtbb-dev libmosquitto-dev"
	goodecho "[+] Installing Kismet"
	installfromnet "git" "clone" "https://www.kismetwireless.net/git/kismet.git"
	cd kismet
	./configure --enable-bladerf --enable-wifi-coconut --enable-btgeiger --enable-python-tools
	make
	make -j$(nproc)
	make suidinstall
	make forceconfigs
	make install
}

function gowitnes_soft_install() {
    goodecho "[+] Installing gowitness"
    ARCH=$(uname -m)
    
    if [ "$ARCH" = "x86_64" ] || [ "$ARCH" = "amd64" ]; then # TODO: takes forever to compile on arm64
        export GOPROXY=https://proxy.golang.org,direct
        export GOSUMDB=sum.golang.org
        go install github.com/sensepost/gowitness@latest
    fi
}

function webcopilot_soft_install() {
    goodecho "[+] Installing webcopilot"
    if [ "$(uname -m)" = "riscv64" ]; then #TODO: compilation too slow for now
        criticalecho-noexit "[!] Skipping WebCopilot install on RISC-V64 (not supported)"
        return 0
    fi
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/FlUxIuS/webcopilot.git" "webcopilot_soft_install"
    cd webcopilot
    chmod +x install.sh
    ./install.sh
}

function subenum_soft_install() {
    goodecho "[+] Installing SubEnum"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/FlUxIuS/SubEnum.git" "subenum_soft_install"
    cd SubEnum
    chmod +x setup.sh
	./setup.sh
	ln -s $(pwd)/subenum.sh /usr/sbin/subenum.sh
}

function mbtget_soft_install() {
    goodecho "[+] Installing mbtget"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/sourceperl/mbtget.git" "mbtget_soft_install"
    cd mbtget
    perl Makefile.PL
    make
	make install
}

function ettercap_soft_install() {
    goodecho "[+] Installing ettercap"
    install_dependencies "ettercap-text-only"
}

function isc_dhcp_server_soft_install() {
    goodecho "[+] Installing isc-dhcp-server"
    install_dependencies "isc-dhcp-server"
}

function lighttpd_soft_install() {
    goodecho "[+] Installing lighttpd"
    install_dependencies "lighttpd"
}

function crunch_soft_install() {
    goodecho "[+] Installing crunch"
    install_dependencies "crunch"
}

function bettercap_soft_install() {
	goodecho "[+] Installing bettercap"
	rm -rf ~/.cache/go-build #TODO: trying to solve build exit for ARM on GitHub
	ensure_go
	export GOPROXY=https://proxy.golang.org,direct
	install_dependencies "libnetfilter-queue-dev"
	[ -d /rftools/bluetooth ] || mkdir -p /rftools/bluetooth
	cd /rftools/bluetooth
	gitinstall "https://github.com/bettercap/bettercap.git"
	cd bettercap
	make build
	make install
	# make install puts it in /usr/local/bin; the /usr/bin link is kept for scripts
	# that call it there (it used to point at a misspelled /rftools/bluetoot/ path).
	ln -sf /rftools/bluetooth/bettercap/bettercap /usr/bin/bettercap
}

function sipvicious_soft_install() {
    goodecho "[+] Installing SIP Vicious"
    install_dependencies "libxml2-dev libxslt1-dev"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/EnableSecurity/sipvicious.git" "sipvicious_soft_install"
    cd sipvicious
    pip3install .
}

function voipire_soft_install() {
    goodecho "[+] Installing VoIPire"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/CR-DMcDonald/voipire.git" "voipire_soft_install"
    cd voipire
    cargo build --release
    ln -s $(pwd)/target/release/voipire /usr/bin/voipire
}

function sippts_soft_install() {
    goodecho "[+] Installing SIPPTS" #TODO: not valid yet on RISCV64
    if [[ "$ARCH" == "x86_64" ]] || [[ "$ARCH" == "amd64" ]] || [[ "$ARCH" == "aarch64" ]] || [[ "$ARCH" == "arm64" ]]; then
        [ -d /opt/network ] || mkdir -p /opt/network
        cd /opt/network
        gitinstall "https://github.com/Pepelux/sippts.git" "sippts_soft_install"
        cd sippts
        pip3install .
    fi
}

function netexec_soft_install() {
    goodecho "[+] Installing NetExec"
    install_dependencies "pipx git"
    pipx ensurepath
    # NetExec pulls in aardwolf, whose Rust extension (rlers) builds against
    # pyo3-ffi 0.23.5, which supports Python <= 3.13. resolute's system Python is
    # 3.14, so the build fails. When uv is available, provision a compatible
    # Python 3.13 and install NetExec into a pipx venv that uses it.
    if command -v uv >/dev/null 2>&1; then
        goodecho "[+] Installing NetExec with pipx on uv-provisioned Python 3.13"
        uv python install 3.13
        pipx install --python "$(uv python find 3.13)" git+https://github.com/Pennyw0rth/NetExec
    else
        pipx install git+https://github.com/Pennyw0rth/NetExec
    fi
    ln -sf /root/.local/bin/netexec /usr/sbin/netexec
}

function donpapi_soft_install() {
    goodecho "[+] Installing DonPAPI"
    install_dependencies "pipx git"
    pipx install git+https://github.com/FlUxIuS/DonPAPI
    ln -s /root/.local/bin/DonPAPI /usr/sbin/DonPAPI
}

function donpwner_soft_install() {
    goodecho "[+] Installing DonPwner"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/FlUxIuS/DonPwner.git" "donpwner_soft_install"
}

function above_soft_install() {
    goodecho "[+] Installing Above"
    install_dependencies "python3-scapy python3-colorama python3-setuptools"
    pipx install git+https://github.com/caster0x00/above.git
    ln -s  /root/.local/bin/above /usr/sbin/above
}

# Cracking tools
function hashcat_soft_install() {
	# Used to install pixiewps (copy-paste slip, defined twice); pixiewps has its own
	# pixiewps_soft_install. pocl gives hashcat a CPU OpenCL device in containers
	# without a GPU runtime; a GPU still needs the host's OpenCL/CUDA runtime.
	goodecho "[+] Installing hashcat"
	install_dependencies "hashcat pocl-opencl-icd"
}

function seclist_soft_install() {
    goodecho "[+] Installing SecList resources"
    [ -d /opt/fuzzing ] || mkdir -p /opt/fuzzing
    cd /opt/fuzzing
    gitinstall "https://github.com/danielmiessler/SecLists.git" "seclist_soft_install"
}

function johnjumbo_soft_install() {
    goodecho "[+] Installing johnjumbo"
    [ -d /opt/crack ] || mkdir -p /opt/crack
    cd /opt/crack
    install_dependencies "libdb-dev"
    gitinstall "https://github.com/openwall/john.git" "john_soft_install"
    cd john
    cd src
    ./configure
    make -j$(nproc)
    make install
    cd ../run
    #pip3install -r requirements.txt
    cp *.py /usr/local/bin
    ln -s $(pwd)/john /usr/local/bin/JohnJumbo
}

function caido_soft_install() {
    goodecho "[+] Installing Caido Desktop"
    install_dependencies "libnss3"
    ARCH=$(uname -m)
    
    # Map architecture names to Caido's naming convention
    case "$ARCH" in
        x86_64|amd64)
            CAIDO_ARCH="x86_64"
            ;;
        aarch64|arm64)
            CAIDO_ARCH="aarch64"
            ;;
        *)
            criticalecho-noexit "[!] Error: Unsupported architecture: $ARCH"
            criticalecho-noexit "[!] Supported architectures: x86_64, aarch64/arm64"
            exit 0
            ;;
    esac
    
    goodecho "[+] Detected architecture: $ARCH -> Using Caido $CAIDO_ARCH"
    
    # Install required dependencies
    install_dependencies "curl jq tar"
    
    # Create directory structure
    [ -d /security ] || mkdir /security
    cd /security
    mkdir -p Caido
    cd Caido
    
    # Get the latest release and download appropriate desktop version
    goodecho "[+] Fetching latest Caido desktop release information..."
    CAIDO_URL=$(curl -s https://api.caido.io/releases/latest | jq -r ".links[] | select(.display == \"Linux Desktop ${CAIDO_ARCH} (tar.gz)\") | .link")
    
    if [ -z "$CAIDO_URL" ] || [ "$CAIDO_URL" = "null" ]; then
        criticalecho-noexit "[!] Error: Could not fetch Caido desktop download URL for architecture $CAIDO_ARCH"
        exit 0
    fi
    
    goodecho "[+] Downloading Caido Desktop from: $CAIDO_URL"
    curl -L "$CAIDO_URL" -o caido-desktop.tar.gz
    
    # Verify download
    if [ ! -f caido-desktop.tar.gz ] || [ ! -s caido-desktop.tar.gz ]; then
        criticalecho-noexit "[!] Error: Failed to download Caido Desktop or file is empty"
        exit 0
    fi
    
    # Extract
    goodecho "[+] Extracting Caido Desktop..."
    tar -xf caido-desktop.tar.gz
    rm caido-desktop.tar.gz
    
    # Find the caido binary and make it executable
    CAIDO_BINARY=$(find . -name "caido" -type f)
    if [ -z "$CAIDO_BINARY" ]; then
        criticalecho-noexit "[!] Error: Could not find caido binary in extracted files"
        exit 0
    fi
    
    chmod +x "$CAIDO_BINARY"
    
    # Create wrapper script with --no-sandbox flag
    goodecho "[+] Creating Caido launcher script..."
    cat > /usr/bin/caido << 'EOF'
#!/bin/bash
cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
CAIDO_DIR="/security/Caido"
CAIDO_BINARY=$(find "$CAIDO_DIR" -name "caido" -type f)
exec "$CAIDO_BINARY" --no-sandbox "$@"
EOF
    
    chmod +x /usr/bin/caido
    
    goodecho "[+] Caido Desktop installed successfully"
    goodecho "[+] Usage: caido (launches with --no-sandbox automatically)"
}

function hetty_soft_install() {
    # Hetty (https://github.com/dstotijn/hetty) is an HTTP toolkit for security
    # research: an MITM proxy with a web UI, in the same family as Caido/Burp. It
    # ships as a self-contained static binary (CGO_ENABLED=0) with the admin UI
    # embedded, so install the prebuilt release binary and verify its SHA-256 rather
    # than building the Next.js frontend + Go binary from source.
    goodecho "[+] Installing Hetty (HTTP toolkit for security research)"
    install_dependencies "curl jq tar"
    ARCH=$(uname -m)

    # Map the architecture to Hetty's release naming convention.
    case "$ARCH" in
        x86_64|amd64)
            HETTY_ARCH="x86_64"
            ;;
        aarch64|arm64)
            HETTY_ARCH="arm64"
            ;;
        *)
            criticalecho-noexit "[!] Unsupported architecture for Hetty: $ARCH (need x86_64 or arm64)"
            exit 0
            ;;
    esac

    # Resolve the latest release tag (e.g. v0.7.0); asset names drop the leading 'v'.
    HETTY_TAG=$(curl -s https://api.github.com/repos/dstotijn/hetty/releases/latest | jq -r .tag_name)
    if [ -z "$HETTY_TAG" ] || [ "$HETTY_TAG" = "null" ]; then
        criticalecho-noexit "[!] Could not resolve the latest Hetty release"
        exit 0
    fi
    HETTY_VER="${HETTY_TAG#v}"
    HETTY_BASE="https://github.com/dstotijn/hetty/releases/download/${HETTY_TAG}"
    HETTY_TARBALL="hetty_${HETTY_VER}_Linux_${HETTY_ARCH}.tar.gz"

    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty || exit
    rm -rf hetty_install && mkdir hetty_install && cd hetty_install

    goodecho "[+] Downloading Hetty ${HETTY_TAG} (${HETTY_ARCH})"
    installfromnet "curl" "-fL" "-o" "${HETTY_TARBALL}" "${HETTY_BASE}/${HETTY_TARBALL}"
    installfromnet "curl" "-fL" "-o" "checksums.txt" "${HETTY_BASE}/checksums.txt"
    if [ ! -s "${HETTY_TARBALL}" ]; then
        criticalecho-noexit "[!] Hetty download failed or empty: ${HETTY_TARBALL}"
        exit 0
    fi

    # Verify the published SHA-256 checksum; a mismatch is a tamper signal -> fatal.
    goodecho "[+] Verifying Hetty SHA-256 checksum"
    if ! grep "${HETTY_TARBALL}$" checksums.txt | sha256sum -c - ; then
        criticalecho-noexit "[!] Hetty checksum verification FAILED for ${HETTY_TARBALL}"
        cd /root/thirdparty && rm -rf hetty_install
        exit 1
    fi

    tar -xf "${HETTY_TARBALL}"
    HETTY_BIN=$(find . -name hetty -type f | head -1)
    if [ -z "$HETTY_BIN" ]; then
        criticalecho-noexit "[!] hetty binary not found in the release tarball"
        exit 0
    fi
    install -m 0755 "$HETTY_BIN" /usr/local/bin/hetty
    cd /root/thirdparty && rm -rf hetty_install
    goodecho "[+] Hetty installed: $(command -v hetty) (proxy + web UI on :8080)"
}

# OWASP ZAP (Zed Attack Proxy): intercepting proxy and DAST scanner, the open
# alternative to Burp Suite for device web UIs and companion-app APIs. The Linux release is pure Java
# with no bundled JRE, so every architecture installs the same tarball, checked against its SHA-256,
# and runs it on Ubuntu's OpenJDK 21: ZAP 2.17 needs Java 17 or later, 2.18 raises that to 21, and
# Java 25 support is not released yet. openjdk-21-jre adds the AWT/X11 libraries the desktop UI
# needs on top of openjdk-21-jre-headless, which is all -cmd and -daemon use.
# Headless use: `zap -cmd ...` (inline: -quickurl <url> -quickout <report>), the automation framework
# (`zap -cmd -autorun <plan.yaml>`), or daemon mode with the API (`zap -daemon -host 127.0.0.1 -port 8090`).
ZAP_VERSION="2.17.1"   # known-good (with the SHA256 below); the build takes the newest release
ZAP_SHA256="422ef5424c291a6ed7154894e83df3f4e6fbad511465c0ceaf0fc47b0eb24a58"

function zaproxy_soft_install() {
    goodecho "[+] Installing OWASP ZAP"
    install_dependencies "openjdk-21-jre-headless openjdk-21-jre"
    local ver sha new_sha tmp jh
    sha="$ZAP_SHA256"
    ver=$(latest_release_version zaproxy/zaproxy "$ZAP_VERSION" \
        "https://github.com/zaproxy/zaproxy/releases/download/v@V@/ZAP_@V@_Linux.tar.gz")
    if [ "$ver" != "$ZAP_VERSION" ]; then
        # The SHA-256 from ZapVersions.xml, the release feed ZAP's own update check reads
        new_sha=$(curl -fsSL --max-time 30 "https://raw.githubusercontent.com/zaproxy/zap-admin/master/ZapVersions.xml" 2>/dev/null \
            | awk -v f="<file>ZAP_${ver}_Linux.tar.gz</file>" \
                'index($0, f) {hit = 1; next} hit && /<hash>/ {sub(/.*<hash>SHA-256:/, ""); sub(/<\/hash>.*/, ""); print; exit}' || true)
        if [ -n "$new_sha" ]; then
            sha="$new_sha"
        else
            note_version_fallback zaproxy/zaproxy "no SHA-256 for ZAP_${ver}_Linux.tar.gz in ZapVersions.xml" "$ZAP_VERSION"
            ver="$ZAP_VERSION"
        fi
    fi
    tmp=$(mktemp -d)
    if ! installfromnet curl -fsSL -o "$tmp/zap.tar.gz" \
            "https://github.com/zaproxy/zaproxy/releases/download/v${ver}/ZAP_${ver}_Linux.tar.gz"; then
        record_build_failure "net" "zaproxy" "download failed (ZAP_${ver}_Linux.tar.gz)"
        rm -rf "$tmp"; return 0
    fi
    if ! echo "${sha}  $tmp/zap.tar.gz" | sha256sum -c - > /dev/null; then
        record_build_failure "net" "zaproxy" "checksum mismatch (ZAP_${ver}_Linux.tar.gz)"
        rm -rf "$tmp"; return 0
    fi
    rm -rf /opt/zaproxy
    mkdir -p /opt/zaproxy
    if ! tar -xzf "$tmp/zap.tar.gz" -C /opt/zaproxy --strip-components=1 --no-same-owner \
        || [ ! -f /opt/zaproxy/zap.sh ]; then
        record_build_failure "other" "zaproxy" "unexpected archive layout (ZAP_${ver}_Linux.tar.gz)"
        rm -rf "$tmp"; return 0
    fi
    rm -rf "$tmp"
    chmod 755 /opt/zaproxy/zap.sh
    # A wrapper rather than a link: it picks Java 21 even when a newer default java is installed
    # (patator's default-jre brings Java 25)
    cat > /usr/local/bin/zap << 'EOF'
#!/bin/sh
# OWASP ZAP (/opt/zaproxy), on OpenJDK 21 unless JAVA_HOME is set.
# Headless: zap -cmd -quickurl <url> -quickout /abs/report.html, zap -cmd -autorun /abs/plan.yaml
# (automation framework), zap -daemon -host 127.0.0.1 -port 8090 (API). zap.sh changes to
# /opt/zaproxy before it starts ZAP, so give file arguments as absolute paths.
# The desktop UI needs X11 or Wayland forwarding.
if [ -z "${JAVA_HOME:-}" ]; then
    for d in /usr/lib/jvm/java-21-openjdk-*; do
        if [ -x "$d/bin/java" ]; then
            JAVA_HOME="$d"; PATH="$d/bin:$PATH"; export JAVA_HOME PATH
            break
        fi
    done
fi
exec /opt/zaproxy/zap.sh "$@"
EOF
    chmod 755 /usr/local/bin/zap
    ln -sf /usr/local/bin/zap /usr/local/bin/zap.sh
    jh=$(ls -d /usr/lib/jvm/java-21-openjdk-* 2> /dev/null | head -n1 || true)
    if [ -z "$jh" ] || ! "$jh/bin/java" -version > /dev/null 2>&1; then
        record_build_failure "apt" "zaproxy" "OpenJDK 21 runtime not found; zap needs Java 17+ as the default java"
    fi
    goodecho "[+] OWASP ZAP ${ver} installed in /opt/zaproxy (zap, zap.sh)"
    return 0
}

# Open Suite (open-web-security): proxy-first web testing suite (Proxy, Repeater, Intruder,
# Collaborator, Sequencer, Decoder, Comparer) with the ZAP engine for crawling and scanning,
# AGPL-3.0. Its Linux AppImage, built and uploaded by its GitHub Actions workflow, bundles a Java
# runtime, the engine and a testing Chromium. Releases are timestamped (several a day) with a
# SHA256SUMS each: builds take the newest, verify the AppImage against that release's
# SHA256SUMS, and record the tag in /opt/opensuite/RELEASE. amd64 only: the arm64 AppImage needs
# the distribution's Chromium and chromedriver, which Ubuntu ships as a snap only.
# Collaborator uses ProjectDiscovery's public interactsh servers (oast.*), like nuclei; the
# engine runs with ZAP's -silent, so it makes no update or telemetry requests of its own.
function opensuite_soft_install() {
    goodecho "[+] Installing Open Suite (web security testing suite)"
    if [ "$(uname -m)" != "x86_64" ]; then
        criticalecho-noexit "[-] Open Suite: amd64 only here (the arm64 AppImage needs a non-snap Chromium), skipping on $(uname -m)"
        return 0
    fi
    # What the bundled Chromium and the Java GUI load from the system
    install_dependencies "curl libnss3 libgbm1 libasound2t64 libatk-bridge2.0-0t64 libatk1.0-0t64 libxkbcommon0 libxcomposite1 libxdamage1 libxrandr2 libcups2t64 libpango-1.0-0 libcairo2 libxrender1 libxi6 libxtst6 libdrm2 libxres1 fonts-liberation"
    local repo="https://github.com/open-web-security/open-suite" tag tmp app="opensuite-linux-x64.appimage"
    # The newest release's tag, read once from the /releases/latest redirect, so the AppImage and
    # SHA256SUMS come from the same release even when a newer one is published meanwhile
    tag=$(curl -fsSL -o /dev/null -w '%{url_effective}' -L "$repo/releases/latest" 2> /dev/null | sed -n 's#.*/releases/tag/##p')
    if [ -z "$tag" ]; then
        record_build_failure "net" "opensuite" "could not resolve the newest release"
        return 0
    fi
    tmp=$(mktemp -d)
    if ! installfromnet curl -fsSL -o "$tmp/SHA256SUMS" "$repo/releases/download/$tag/SHA256SUMS" \
        || ! installfromnet curl -fsSL -o "$tmp/$app" "$repo/releases/download/$tag/$app"; then
        record_build_failure "net" "opensuite" "download failed ($tag)"
        rm -rf "$tmp"; return 0
    fi
    if ! (cd "$tmp" && grep " ${app}\$" SHA256SUMS | sha256sum -c - > /dev/null); then
        record_build_failure "net" "opensuite" "checksum mismatch ($app, $tag)"
        rm -rf "$tmp"; return 0
    fi
    # No FUSE in a container: unpack the AppImage instead of mounting it
    chmod 755 "$tmp/$app"
    if ! (cd "$tmp" && "./$app" --appimage-extract > /dev/null) || [ ! -x "$tmp/squashfs-root/AppRun" ]; then
        record_build_failure "other" "opensuite" "AppImage extraction failed ($tag)"
        rm -rf "$tmp"; return 0
    fi
    rm -rf /opt/opensuite
    mv "$tmp/squashfs-root" /opt/opensuite
    rm -rf "$tmp"
    echo "$tag" > /opt/opensuite/RELEASE
    printf '#!/bin/sh\nexec /opt/opensuite/AppRun "$@"\n' > /usr/local/bin/opensuite
    chmod 755 /usr/local/bin/opensuite
    # Chromium refuses to run as root with its sandbox: turn on the app's own setting (Settings >
    # Tools > Browser > run without a sandbox) for root, written with the bundled Java so the
    # java.util.prefs store gets its exact layout
    tmp=$(mktemp -d)
    cat > "$tmp/SetPref.java" << 'EOF'
public class SetPref {
    public static void main(String[] a) throws Exception {
        java.util.prefs.Preferences p = java.util.prefs.Preferences.userRoot().node("opensuite.v1");
        p.put("browser.noSandbox", "true");
        p.flush();
    }
}
EOF
    /opt/opensuite/usr/lib/runtime/bin/java "$tmp/SetPref.java" 2> /dev/null \
        || record_build_failure "other" "opensuite" "could not preset browser.noSandbox"
    rm -rf "$tmp"
    # The bundled Java starts and runs Open Suite's main() (--print-scale prints and exits headless)
    if JAVA_TOOL_OPTIONS=-Dopensuite.probe=1 opensuite --print-scale 2>&1 | grep -q "Picked up JAVA_TOOL_OPTIONS"; then
        goodecho "[+] Open Suite ${tag} installed in /opt/opensuite (opensuite)"
    else
        record_build_failure "other" "opensuite" "opensuite --print-scale did not start ($tag)"
    fi
    return 0
}

# CVEDeck (HACKER2025998/cvedeck, MIT): an offline desktop library of public vulnerabilities,
# exploits and patches (NVD, KEV, EPSS, Exploit-DB, Metasploit, nuclei, ATT&CK, Vulhub, OSV) with
# an optional AI assistant (Anthropic, OpenAI or Gemini key, stored in its database). Nothing is
# bundled: the first start downloads about 0.7 GB of feeds (no API key needed), then every 12 h
# (Settings, or `cvedeck --sync` headless). A young single-maintainer project: the release .deb,
# built by its GitHub Actions from the v0.2.0 tag, was reviewed on 2026-12-14 (no updater, only
# the documented data sources and AI APIs) and is pinned by SHA-256. Re-review before bumping.
# amd64 only (no other Linux builds upstream).
CVEDECK_VERSION="0.2.0"
CVEDECK_SHA256="60ef6917513f4cdd563dafcac0634ac1a6c43dbcde37628deb41c8d088a68c29"   # reviewed 2026-12-14

function cvedeck_soft_install() {
    goodecho "[+] Installing CVEDeck ${CVEDECK_VERSION} (offline vulnerability and exploit library)"
    if [ "$(uname -m)" != "x86_64" ]; then
        criticalecho-noexit "[-] CVEDeck: amd64 only upstream, skipping on $(uname -m)"
        return 0
    fi
    install_dependencies "curl python3"
    local deb="CVEDeck_${CVEDECK_VERSION}_amd64.deb" tmp data
    tmp=$(mktemp -d)
    if ! installfromnet curl -fsSL -o "$tmp/$deb" \
            "https://github.com/HACKER2025998/cvedeck/releases/download/v${CVEDECK_VERSION}/$deb"; then
        record_build_failure "net" "cvedeck" "download failed ($deb)"
        rm -rf "$tmp"; return 0
    fi
    if ! echo "${CVEDECK_SHA256}  $tmp/$deb" | sha256sum -c - > /dev/null; then
        record_build_failure "net" "cvedeck" "checksum mismatch ($deb)"
        rm -rf "$tmp"; return 0
    fi
    # Pulls libwebkit2gtk-4.1-0 and libgtk-3-0 from Ubuntu
    if ! DEBIAN_FRONTEND=noninteractive installfromnet apt-get install -y "$tmp/$deb"; then
        record_build_failure "apt" "cvedeck" "apt install of $deb failed"
        rm -rf "$tmp"; return 0
    fi
    rm -rf "$tmp"
    # WebKitGTK as root in a container: its bubblewrap sandbox cannot create namespaces, and the
    # DMABUF renderer paints blank windows over forwarded X11. Both stay overridable.
    cat > /usr/local/bin/cvedeck << 'EOF'
#!/bin/sh
export WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS="${WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS:-1}"
export WEBKIT_DISABLE_DMABUF_RENDERER="${WEBKIT_DISABLE_DMABUF_RENDERER:-1}"
exec /usr/bin/cvedeck "$@"
EOF
    chmod 755 /usr/local/bin/cvedeck
    # Let CVEDeck create its (empty) database, querying it headless, then turn off its automatic
    # AI write-ups: once a key is saved they run on every sync (up to 12 model calls each).
    # Settings > AI turns them back on.
    data="$HOME/.local/share/io.github.hacker2025998.cvedeck"
    mkdir -p "$data"
    if /usr/bin/cvedeck --versions rfswift probe 2> /dev/null | grep -q "^rfswift probe: 0 vulns"; then
        python3 - "$data/cvedeck.db" << 'PY' || record_build_failure "other" "cvedeck" "could not preset ai_auto=0"
import sqlite3, sys
c = sqlite3.connect(sys.argv[1])
c.execute("INSERT INTO settings (key, value) VALUES ('ai_auto', '0') "
          "ON CONFLICT(key) DO UPDATE SET value = excluded.value")
c.commit()
PY
        goodecho "[+] CVEDeck installed: cvedeck (first start downloads about 0.7 GB of feeds)"
    else
        record_build_failure "other" "cvedeck" "cvedeck --versions did not run (${CVEDECK_VERSION})"
    fi
    return 0
}

function beef_soft_install() {
    colorecho "[+] Installing BeEF"
    export TERM=xterm
    
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    # Create a wrapper script
    cat > /usr/local/bin/beef << 'EOF'
#!/bin/bash
cd /opt/network/beef
exec ./beef "$@"
EOF
    chmod +x /usr/local/bin/beef
    # ./install rewrites the tracked Gemfile.lock, which blocks the `git pull` when
    # an image built on top of one that already has BeEF installs it again
    if [ -d beef ]; then git -C beef checkout -- Gemfile.lock || true; fi
    gitinstall "https://github.com/beefproject/beef" "beef_soft_install"
    cd beef
    yes | ./install || true  # Ignore SIGPIPE exit code
    
    colorecho "[+] BeEF installed successfully"
}

function asleap_soft_install() {
    colorecho "[+] Installing asleap dependencies"
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    git clone https://github.com/besser82/libxcrypt.git
    cd libxcrypt
    ./autogen.sh
    ./configure
    make -j $(nproc)
    make install
    colorecho "[+] Installing asleap now!"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/FlUxIuS/asleap.git" "asleap_soft_install" "des_fix"
    cd asleap
    # asleap's Makefile hardcodes `CFLAGS =`, shadowing the toolchain's relaxing
    # CFLAGS from corebuild.docker, and its `asleap` target references $(CFLAGS)
    # but not $(CPPFLAGS). So asleap.c is compiled without the -Wno-* flags (only
    # the object files, built via make's implicit rule, pick up $(CPPFLAGS)), and
    # GCC 14+ rejects the signal(SIGINT, cleanup) handler mismatch as a hard
    # error. Inject the flags via CC (like 5Greplay) so the Makefile's own CFLAGS
    # are preserved.
    make CC="gcc -Wno-incompatible-pointer-types -Wno-int-conversion -Wno-implicit-function-declaration"
    ln -s $(pwd)/asleap /usr/local/bin/asleap
}

function trufflehog_script_install() {
    # Check architecture
    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64|amd64)
            ARCH_NORMALIZED="amd64"
            ;;
        aarch64|arm64)
            ARCH_NORMALIZED="arm64"
            ;;
        *)
            criticalecho-noexit "[-] Unsupported architecture: $ARCH"
            return 0
            ;;
    esac
    
    curl -sSfL https://raw.githubusercontent.com/trufflesecurity/trufflehog/main/scripts/install.sh | sh -s -- -b /usr/local/bin
}

function burpsuite_community_install() { # TODO: only working well on x86_64 with the GUI :/
    local version="${1:-2026.12.4}"
    local install_dir="/opt/burpsuite"
    local arch=$(uname -m)
    
    colorecho "[+] Installing Burp Suite Community Edition v${version} for ${arch}"
    
    # Create installation directory if it doesn't exist
    if [ ! -d "$install_dir" ]; then
        sudo mkdir -p "$install_dir"
    fi
    
    # Check if already installed
    if [ -f "${install_dir}/BurpSuiteCommunity" ] || [ -f "${install_dir}/burpsuite_community.jar" ]; then
        colorecho "[!] Burp Suite Community Edition appears to be already installed at ${install_dir}"
        read -p "Do you want to reinstall? (y/n): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            goodecho "[+] Skipping Burp Suite installation"
            return 0
        fi
    fi
    
    # Architecture-specific installation
    case "$arch" in
        x86_64|amd64)
            # Use official installer for x86_64
            local download_url="https://portswigger.net/burp/releases/download?product=desktop&version=${version}&type=Linux"
            local installer_file="/tmp/burpsuite_community_linux_v${version}.sh"
            
            colorecho "[+] Downloading Burp Suite Community Edition installer..."
            installfromnet "curl" "-L" "-o" "${installer_file}" "${download_url}"
            
            if [ ! -f "$installer_file" ]; then
                criticalecho "[-] Failed to download Burp Suite installer"
            fi
            
            chmod +x "$installer_file"
            
            colorecho "[+] Running Burp Suite installer (unattended mode)..."
            sudo "$installer_file" -q -dir "$install_dir" || {
                criticalecho-noexit "[-] Installation failed"
                rm -f "$installer_file"
                return 1
            }
            
            rm -f "$installer_file"
            
            if [ -f "${install_dir}/BurpSuiteCommunity" ]; then
                sudo ln -sf "${install_dir}/BurpSuiteCommunity" /usr/local/bin/burpsuite 2>/dev/null || true
            fi
            ;;
            
        aarch64|arm64)
            colorecho "[+] ARM64 detected - installing JAR with compatible JRE"
            install_burpsuite_jar "$version" "$install_dir" "arm64"
            ;;
            
        riscv64)
            colorecho "[+] RISC-V64 detected - installing JAR with compatible JRE"
            install_burpsuite_jar "$version" "$install_dir" "riscv64"
            ;;
            
        *)
            colorecho "[!] Unsupported architecture: ${arch}"
            colorecho "[+] Attempting JAR installation with system JRE..."
            install_burpsuite_jar "$version" "$install_dir" "generic"
            ;;
    esac
    
    # Log installation
    if [ ! -d "/var/lib/db/" ]; then
        sudo mkdir -p /var/lib/db/
    fi
    echo "burpsuite:${install_dir}:binary" | sudo tee -a /var/lib/db/rfswift_github.lst > /dev/null
    
    goodecho "[+] Burp Suite Community Edition v${version} installed successfully!"
    goodecho "[+] Launch with: burpsuite"
}

function install_burpsuite_jar() {
    local version="$1"
    local install_dir="$2"
    local arch_type="$3"
    local jar_url="https://portswigger-cdn.net/burp/releases/download?product=community&version=${version}&type=Jar"
    local jar_file="${install_dir}/burpsuite_community.jar"
    
    # Install appropriate JRE
    colorecho "[+] Installing Java Runtime Environment..."
    case "$arch_type" in
        arm64)
            # For ARM64 - prefer native packages
            if command -v apt-get &> /dev/null; then
                sudo apt-get update && sudo apt-get install -y openjdk-17-jre-headless || \
                sudo apt-get install -y openjdk-11-jre-headless
            elif command -v apk &> /dev/null; then
                sudo apk add --no-cache openjdk17-jre || sudo apk add --no-cache openjdk11-jre
            elif command -v yum &> /dev/null; then
                sudo yum install -y java-17-openjdk-headless || sudo yum install -y java-11-openjdk-headless
            fi
            ;;
        riscv64)
            # For RISC-V64 - limited JRE options
            colorecho "[!] RISC-V64 JRE support is limited. Attempting installation..."
            if command -v apt-get &> /dev/null; then
                sudo apt-get update && sudo apt-get install -y openjdk-17-jre-headless || \
                sudo apt-get install -y openjdk-11-jre-headless
            elif command -v apk &> /dev/null; then
                sudo apk add --no-cache openjdk17-jre || sudo apk add --no-cache openjdk11-jre
            fi
            ;;
        *)
            # Generic - try to install any available JRE
            if command -v apt-get &> /dev/null; then
                sudo apt-get update && sudo apt-get install -y default-jre-headless
            elif command -v apk &> /dev/null; then
                sudo apk add --no-cache openjdk17-jre
            elif command -v yum &> /dev/null; then
                sudo yum install -y java-17-openjdk-headless
            fi
            ;;
    esac
    
    # Verify Java is available
    if ! command -v java &> /dev/null; then
        criticalecho "[-] Failed to install Java Runtime Environment"
    fi
    
    # Download JAR file
    colorecho "[+] Downloading Burp Suite JAR..."
    installfromnet "curl" "-L" "-o" "${jar_file}" "${jar_url}"
    
    if [ ! -f "$jar_file" ]; then
        criticalecho "[-] Failed to download Burp Suite JAR"
    fi
    
    # Create wrapper script
    colorecho "[+] Creating launcher script..."
    sudo tee "${install_dir}/BurpSuiteCommunity" > /dev/null <<'EOF'
#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec java -jar "${SCRIPT_DIR}/burpsuite_community.jar" "$@"
EOF
    
    sudo chmod +x "${install_dir}/BurpSuiteCommunity"
    sudo ln -sf "${install_dir}/BurpSuiteCommunity" /usr/local/bin/burpsuite 2>/dev/null || true
    
    # Verify installation
    if [ ! -f "$jar_file" ] || [ ! -f "${install_dir}/BurpSuiteCommunity" ]; then
        criticalecho "[-] Installation verification failed"
    fi
}

function argus_soft_install_fromsource() {
    goodecho "[+] Installing Argus - Information Gathering & Reconnaissance"
    if [ "$(uname -m)" = "riscv64" ]; then # TODO: fix that for RISC-V 64
        criticalecho-noexit "[!] Skipping Argus install on RISC-V64 (build too slow)"
        return 0
    fi
    install_dependencies "libxml2-dev libxslt1-dev"
    # lxml has no cp314 wheel yet, so pipx builds it from source where GCC 15
    # rejects the Cython-generated C (-Wincompatible-pointer-types is now a hard
    # error). Relax the promoted-to-error diagnostics just for this build.
    CFLAGS="${CFLAGS:-} -Wno-incompatible-pointer-types -Wno-int-conversion -Wno-implicit-function-declaration" \
        pipx install argus-recon \
        || record_build_failure "pip" "argus-recon" "pipx install failed (lxml source build on py3.14?)"
    [ -e /root/.local/bin/argus ] && ln -sf /root/.local/bin/argus /usr/sbin/argus
}

function sniffnet_soft_install_fromsource() {
    # Sniffnet (https://sniffnet.app) network traffic monitor, built from source
    # with cargo. Needs libpcap (capture), ALSA (notification sounds) and
    # fontconfig (GUI text). cargo/rust come from corebuild's rust_tools.
    goodecho "[+] Installing Sniffnet (from source)"
    install_dependencies "libpcap-dev libasound2-dev libfontconfig1-dev pkg-config"
    [ -d /nettools ] || mkdir -p /nettools
    cd /nettools
    gitinstall "https://github.com/GyulyVGC/sniffnet.git" "sniffnet_soft_install_fromsource"
    if [ ! -d sniffnet ]; then
        record_build_failure "git" "sniffnet" "clone failed"
        return 1
    fi
    cd sniffnet
    # Sniffnet follows the newest stable Rust (Option::map_or_default needs 1.98), while
    # corebuild's toolchain is the stable release of the day corebuild was built. When that one
    # is older than the Rust upstream's Dockerfile builds with, build with upstream's version as
    # a temporary toolchain, removed afterwards.
    local want have tc=""
    want=$(sed -n 's/^FROM rust:\([0-9][0-9.]*\).*/\1/p' Dockerfile 2> /dev/null | head -n1)
    have=$(rustc --version 2> /dev/null | awk '{print $2}')
    if [ -n "$want" ] && [ "$(printf '%s\n' "$want" "$have" | sort -V | head -n1)" != "$want" ]; then
        goodecho "[+] Sniffnet: building with Rust $want (default toolchain: ${have:-none})"
        if ! command -v rustup > /dev/null 2>&1; then
            record_build_failure "toolchain" "sniffnet" "no rustup to install Rust $want; trying ${have:-the default}"
        elif installfromnet rustup toolchain install "$want" --profile minimal; then
            tc="$want"
        else
            record_build_failure "toolchain" "sniffnet" "rustup could not install Rust $want; trying ${have:-the default}"
        fi
    fi
    if cargo ${tc:+"+$tc"} build --release; then
        install -m 0755 target/release/sniffnet /usr/local/bin/sniffnet
        goodecho "[+] Sniffnet installed: /usr/local/bin/sniffnet"
    else
        record_build_failure "build" "sniffnet" "cargo build --release failed"
    fi
    # The build tree is a few GB and the binary is installed
    rm -rf target
    [ -n "$tc" ] && rustup toolchain uninstall "$tc" > /dev/null 2>&1
    return 0
}

function curlie_soft_install_fromsource() {
    goodecho "[+] Installing curlie"
    export GOSUMDB=sum.golang.org
    export GOPROXY=https://proxy.golang.org,direct
    go install github.com/rs/curlie@latest
    ln -s /root/go/bin/curlie /usr/sbin/curlie
}

function vortix_soft_install_fromsource() {
    goodecho "[+] Installing Vortix for real-time telemetry"
    # Private rustup in /tmp (newest stable), removed afterwards. corebuild's toolchain in
    # /root/.rustup and /root/.cargo stays: later builds (sniffnet, rustscan) use it.
    export RUSTUP_HOME=/tmp/rustup
    export CARGO_HOME=/tmp/cargo
    export PATH="$CARGO_HOME/bin:$PATH"
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
    # --locked uses vortix's published Cargo.lock instead of resolving transitive
    # deps to their newest versions. Without it cargo pulls time 0.3.48, whose
    # added impl trips a coherence false-positive (E0119) in ratatui-widgets
    # 0.3.1's blanket From impl. Pin the version too for reproducibility.
    cargo install --locked --version 0.4.1 vortix
    cp "$CARGO_HOME/bin/vortix" /usr/local/bin/
    rm -rf /tmp/rustup /tmp/cargo
}

function netwatch_soft_install_fromsource() {
    goodecho "[+] Installing NetWatch"
    # Private rustup in /tmp (newest stable), removed afterwards. corebuild's toolchain in
    # /root/.rustup and /root/.cargo stays: later builds (sniffnet, rustscan) use it.
    export RUSTUP_HOME=/tmp/rustup
    export CARGO_HOME=/tmp/cargo
    export PATH="$CARGO_HOME/bin:$PATH"
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
    cargo install netwatch-tui
    cp "$CARGO_HOME/bin/netwatch" /usr/local/bin/
    rm -rf /tmp/rustup /tmp/cargo
}

function wiretapper_soft_install_fromsource() {
    goodecho "[+] Installing WireTapper"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/h9zdev/WireTapper.git" "wiretapper_soft_install_fromsource"
    cd WireTapper
    python3 -m venv venv
    source venv/bin/activate
    pip install -r WireTapper.txt
    deactivate
    rm -f /usr/sbin/WireTapper
    cat <<'EOF' > /usr/sbin/WireTapper
#!/bin/bash
# Usage: WireTapper [wigle_api_name] [wigle_api_token] [opencellid_key] [shodan_key]
# Or set env vars: WIGLE_API_NAME, WIGLE_API_TOKEN, OPENCELLID_API_KEY, SHODAN_API_KEY
source /opt/network/WireTapper/venv/bin/activate
cd /opt/network/WireTapper
exec python3 app-env.py
EOF
    chmod +x /usr/sbin/WireTapper
}

function snitch_soft_install() {
    goodecho "[+] Installing snitch"
    export GOSUMDB=sum.golang.org
    export GOPROXY=https://proxy.golang.org,direct
    go install github.com/karol-broda/snitch@latest
    ln -s /root/go/bin/snitch /usr/sbin/snitch
}

function sslyze_soft_install() { # TODO: make it work with RISC-V
    goodecho "[+] Installing sslyze"
    ARCH=$(uname -m)
    if [ "$ARCH" != "riscv64" ]; then
            pipx install sslyze
            pipx ensurepath
    else
        echo "[!] Skipping sslyze: nassl not supported on riscv64"
    fi
}

function netcatopenbsd_soft_install() {
    goodecho "[+] Installing Netcat (openbsd)"
    install_dependencies "netcat-openbsd" 
}

function tailcat_soft_install() {
    goodecho "[+] Installing Tailcat (encrypted netcat over Tailscale's data plane)"
    export GOPROXY=https://proxy.golang.org,direct
    export GOSUMDB=sum.golang.org

    # Keep the container reproducible and aligned with RF-Swift-nix. Avoid
    # @latest: Tailcat is moving quickly and may raise its minimum Go version.
    local tailcat_rev="c04c5afee401df40e620db8ae108e957ae07bcd9"
    installfromnet "env" "GOBIN=/usr/local/bin" "go" "install" "github.com/tailscale/tailcat/cmd/tailcat@${tailcat_rev}"

    if ! command -v tailcat >/dev/null 2>&1; then
        record_build_failure "go" "tailcat" "build failed at ${tailcat_rev}"
        return 1
    fi
    # Tailcat currently prints valid help but exits non-zero. The binary's
    # presence above is the installation check; do not abort the Docker RUN
    # chain merely because of that CLI help convention.
    tailcat --help >/dev/null 2>&1 || true
}

function telnet_soft_install() {
    goodecho "[+] Installing Telnet"
    install_dependencies "telnet" 
}

function titus_soft_install() {
    goodecho "[+] Installing titus"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    export GOSUMDB=sum.golang.org
    export GOPROXY=https://proxy.golang.org,direct
    gitinstall "https://github.com/praetorian-inc/titus.git" "titus_soft_install"
    cd titus

    ARCH=$(uname -m)
    if [ "$ARCH" = "riscv64" ]; then
        # libhyperscan-dev/vectorscan not available on riscv64
        # build-pure is the official fallback (slower scanning, no hyperscan dep)
        # make install-burp triggers make build internally -> vectorscan check fails
        goodecho "[+] Building titus without vectorscan (riscv64 fallback)"
        make build-pure
        make install
        ln -sf /root/.titus/titus /usr/sbin/titus
        install_dependencies "default-jre-headless"
        goodecho "[!] Skipping make install-burp on riscv64 (requires vectorscan)"
    else
        make build
        make install
        ln -sf /root/.titus/titus /usr/sbin/titus
        # Gradle 8.5 (bundled in titus/burp) only supports Java <= 21, but
        # resolute ships Java 25 as default-jre. Install JDK 21 and point the
        # burp Gradle build at it; keep it best-effort since burp is optional.
        install_dependencies "openjdk-21-jdk-headless"
        JAVA21_HOME=$(ls -d /usr/lib/jvm/java-21-openjdk* 2>/dev/null | head -n1)
        if [ -n "$JAVA21_HOME" ]; then
            JAVA_HOME="$JAVA21_HOME" PATH="$JAVA21_HOME/bin:$PATH" make install-burp \
                || record_build_failure "make" "titus/burp" "Gradle shadowJar failed (Java 25 / Gradle 8.5 mismatch)"
        else
            record_build_failure "make" "titus/burp" "JDK 21 not found; skipping burp Gradle build on Java 25"
        fi
    fi
}

function brutus_soft_install() {
    goodecho "[+] Installing brutus"
    export GOSUMDB=sum.golang.org
    export GOPROXY=https://proxy.golang.org,direct
    go install github.com/praetorian-inc/brutus/cmd/brutus@latest
    ln -s ~/go/bin/brutus /usr/sbin/brutus
    ln -s ~/go/bin/nabuu /usr/sbin/nabuu
}

function whosthere_soft_install() {
    goodecho "[+] Installing whosthere"
    export GOSUMDB=sum.golang.org
    export GOPROXY=https://proxy.golang.org,direct
    go install github.com/ramonvermeulen/whosthere@latest
    ln -s /root/go/bin/whosthere /usr/local/bin/whosthere
}

function nerva_soft_install() {
    goodecho "[+] Installing nerva"
    export GOSUMDB=sum.golang.org
    export GOPROXY=https://proxy.golang.org,direct
    go install github.com/praetorian-inc/nerva/cmd/nerva@latest
    ln -s ~/go/bin/nerva /usr/bin/nerva
}

function trippy_soft_install() {
    goodecho "[+] Installing trippy"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/fujiapple852/trippy.git" "trippy_soft_install"
    cd trippy
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
    export PATH="$HOME/.cargo/bin:$PATH"
    cargo install trippy --locked
}

function mic_soft_install() {
    goodecho "[+] Installing mic"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    export GOSUMDB=sum.golang.org
    export GOPROXY=https://proxy.golang.org,direct
    gitinstall "https://github.com/djnnvx/mic.git" "mic_soft_install"
    cd mic
    go build -o mic .
    ln -s $(pwd)/mic /usr/bin/mic
}

function betterleaks_soft_install() {
    goodecho "[+] Installing betterleaks"
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    export GOSUMDB=sum.golang.org
    export GOPROXY=https://proxy.golang.org,direct
    gitinstall "https://github.com/betterleaks/betterleaks.git" "betterleaks_soft_install"
    cd betterleaks
    make build
    mkdir -p /opt/network/betterleaks
    cp betterleaks /opt/network/betterleaks
    ln -s /opt/network/betterleaks /usr/local/bin/betterleaks
}

function hexhttp_soft_install() {
    goodecho "[+] Installing HExHTTP"
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    gitinstall "https://github.com/c0dejump/HExHTTP.git" "hexhttp_soft_install"
    cd HExHTTP
    pipx install .
    pipx ensurepath
}

function reconftw_soft_install() {
    goodecho "[+] Installing reconftw"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    export GOSUMDB=sum.golang.org
    export GOPROXY=https://proxy.golang.org,direct
    gitinstall "https://github.com/six2dez/reconftw.git" "reconftw_soft_install"
    cd reconftw
    ./install.sh --verbose
    ln -s $(pwd)/reconftw.sh /usr/sbin/reconftw
}

function cryptocondor_soft_install() {
    goodecho "[+] Installing crypto-condor"
    pipx install crypto-condor
    pipx ensurepath
}

function nmapautomator_soft_install() {
    goodecho "[+] Installing nmapAutomator"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/21y4d/nmapAutomator.git" "nmapautomator_soft_install"
    ln -s $(pwd)/nmapAutomator.sh /usr/sbin/nmapAutomator
}

function install_pyGoldenGMSA() {
    goodecho "[+] Installing pyGoldenGMSA"
    [ -d /opt/network ] || mkdir -p /opt/network
    install_dependencies "libldap2-dev libsasl2-dev"
    cd /opt/network
    gitinstall "https://github.com/felixbillieres/pyGoldenGMSA.git" "install_pyGoldenGMSA"
    cd pyGoldenGMSA
    python3 -m venv venv
    source venv/bin/activate
    pip install -r requirements.txt
    deactivate

    # Create wrapper script
    cat <<'EOF' > /usr/local/bin/pygoldengmsa
#!/bin/bash
source /opt/network/pyGoldenGMSA/venv/bin/activate
python3 /opt/network/pyGoldenGMSA/main.py "$@"
EOF
    chmod +x /usr/local/bin/pygoldengmsa
}

function tetsuo_h3sec_soft_install() {
    goodecho "[+] Installing tetsuo-h3sec"

    # Build quictls (OpenSSL with QUIC support)
    goodecho "[+] Building quictls/openssl"
    git clone --depth 1 -b openssl-3.1.5+quic https://github.com/quictls/openssl.git /opt/quictls
    cd /opt/quictls
    ./config --prefix=/opt/quictls/install
    make -j$(nproc)
    make install_sw install_ssldirs

    # Make quictls available at runtime
    echo "/opt/quictls/install/lib64" > /etc/ld.so.conf.d/quictls.conf
    ldconfig

    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/tetsuo-ai/tetsuo-h3sec.git" "tetsuo_h3sec_soft_install"
    cd tetsuo-h3sec

    export OPENSSL_ROOT_DIR=/opt/quictls/install
    export PKG_CONFIG_PATH="/opt/quictls/install/lib64/pkgconfig:$PKG_CONFIG_PATH"

    # Build tetsuo-pulse (required dependency)
    cmake -S tetsuo-pulse -B tetsuo-pulse/build \
        -DENABLE_TLS=ON \
        -DOPENSSL_ROOT_DIR=/opt/quictls/install \
        -DOPENSSL_INCLUDE_DIR=/opt/quictls/install/include \
        -DCMAKE_C_FLAGS="-Wno-error=unused-value"
    cmake --build tetsuo-pulse/build -j$(nproc)
    # Build the scanner
    cmake -S scanner -B scanner/build \
        -DOPENSSL_ROOT_DIR=/opt/quictls/install \
        -DOPENSSL_INCLUDE_DIR=/opt/quictls/install/include \
        -DCMAKE_C_FLAGS="-Wno-error=unused-value"
    cmake --build scanner/build -j$(nproc)

    ln -s $(pwd)/scanner/build/h3sec /usr/local/bin/
}

function sstimap_soft_install() {
    goodecho "[+] Installing SSTImap"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/vladko312/SSTImap.git" "sstimap_soft_install"
    cd SSTImap
    python3 -m venv venv
    source venv/bin/activate
    pip install -r requirements.txt
    deactivate
    # Create wrapper script
    cat <<'EOF' > /usr/local/bin/sstimap
#!/bin/bash
source /opt/network/SSTImap/venv/bin/activate
python3 /opt/network/SSTImap/sstimap.py "$@"
EOF
    chmod +x /usr/local/bin/sstimap
}

function sqlmap_soft_install() {
    goodecho "[+] Installing sqlmap"
    [ -d /opt/web ] || mkdir -p /opt/web
    cd /opt/web
    gitinstall "https://github.com/sqlmapproject/sqlmap.git" "install_sqlmap"
    # Create wrapper script
    cat <<'EOF' > /usr/local/bin/sqlmap
#!/bin/bash
python3 /opt/web/sqlmap/sqlmap.py "$@"
EOF
    chmod +x /usr/local/bin/sqlmap
}

function ssrfmap_soft_install() {
    goodecho "[+] Installing SSRFmap (automatic SSRF fuzzer/exploitation)"
    install_dependencies "python3-venv git"
    [ -d /opt/network ] || mkdir -p /opt/network
    cd /opt/network
    gitinstall "https://github.com/swisskyrepo/SSRFmap.git" "ssrfmap_soft_install"
    if [ -d SSRFmap ]; then
        cd SSRFmap
        # Upstream moved from requirements.txt to pyproject.toml + uv.lock (an app, `package = false`,
        # default groups lint/test): sync only the runtime deps into ./venv, the path the wrapper uses
        if [ -f uv.lock ] && command -v uv > /dev/null; then
            UV_PROJECT_ENVIRONMENT=venv installfromnet uv sync --frozen --no-default-groups \
                || record_build_failure "pip" "SSRFmap" "uv sync failed"
        elif [ -f requirements.txt ]; then
            python3 -m venv venv
            rfswift_pip ./venv/bin/python install -r requirements.txt \
                || record_build_failure "pip" "SSRFmap" "requirements install failed"
        else
            record_build_failure "pip" "SSRFmap" "neither uv.lock (with uv) nor requirements.txt to install from"
        fi
        cat > /usr/local/bin/ssrfmap <<EOF
#!/bin/bash
cd /opt/network/SSRFmap && exec ./venv/bin/python ssrfmap.py "\$@"
EOF
        chmod +x /usr/local/bin/ssrfmap
    else
        record_build_failure "git" "SSRFmap" "clone failed"
    fi
}

function graphqlmap_soft_install() {
    goodecho "[+] Installing GraphQLmap (GraphQL endpoint scripting engine)"
    install_dependencies "pipx git"; pipx ensurepath
    pipx install git+https://github.com/swisskyrepo/GraphQLmap \
        || record_build_failure "pip" "GraphQLmap" "pipx install failed"
    [ -e /root/.local/bin/graphqlmap ] && ln -sf /root/.local/bin/graphqlmap /usr/sbin/graphqlmap
}

# ---------------------------------------------------------------------------
# Pivoting / tunnelling
# ---------------------------------------------------------------------------
function ligolo_ng_soft_install() {
    goodecho "[+] Installing ligolo-ng (ligolo-proxy + ligolo-agent)"
    go_install_tool "ligolo-ng proxy" "github.com/nicocha30/ligolo-ng/cmd/proxy@latest" "ligolo-proxy"
    go_install_tool "ligolo-ng agent" "github.com/nicocha30/ligolo-ng/cmd/agent@latest" "ligolo-agent"
}

function chisel_soft_install() {
    goodecho "[+] Installing chisel"
    go_install_tool "chisel" "github.com/jpillora/chisel@latest" "chisel"
}

function proxychains_soft_install() {
    goodecho "[+] Installing proxychains-ng"
    install_dependencies "proxychains4"
}

# ---------------------------------------------------------------------------
# Scanning / brute force
# ---------------------------------------------------------------------------
function hydra_soft_install() {
    goodecho "[+] Installing THC-Hydra"
    install_dependencies "hydra"
}

# patator (lanjelot): modular brute-forcer, `patator <module> ...` (ftp_login, ssh_login,
# telnet_login, smtp_login, http_fuzz, snmp_login, mysql_login, ...). Ubuntu package; its
# default-jre dependency serves the keystore_pass module. Two of its recommends are added:
# python3-zombie-telnetlib (telnetlib left Python in 3.13; telnet_login needs it) and ike-scan
# (ike_enum). rdp_login (freerdp3-x11) is left out.
function patator_soft_install() {
    goodecho "[+] Installing patator"
    install_dependencies "patator python3-zombie-telnetlib ike-scan"
}

# hashID (psypanda): identifies the hash type of a sample, with the matching hashcat mode
# (-m) and John the Ripper format (-j); the successor of hash-identifier. Ubuntu package.
function hashid_soft_install() {
    goodecho "[+] Installing hashID"
    install_dependencies "hashid"
}

function masscan_soft_install() {
    goodecho "[+] Installing masscan"
    install_dependencies "masscan"
}

function rustscan_soft_install() {
    goodecho "[+] Installing RustScan (cargo)"
    export PATH="/root/.cargo/bin:${PATH}"
    if command -v cargo > /dev/null 2>&1 && cargo install --locked rustscan; then
        ln -sf /root/.cargo/bin/rustscan /usr/local/bin/rustscan
    else
        record_build_failure "build" "rustscan" "cargo install failed"
    fi
    return 0
}

function feroxbuster_soft_install() {
    goodecho "[+] Installing feroxbuster (upstream release binary)"
    install_dependencies "unzip"
    local asset tmp
    case "$(uname -m)" in
        x86_64|amd64)  asset="x86_64-linux-feroxbuster.zip" ;;
        aarch64|arm64) asset="aarch64-linux-feroxbuster.zip" ;;
        *) record_build_failure "download" "feroxbuster" "no upstream build for $(uname -m)"; return 0 ;;
    esac
    tmp=$(mktemp -d)
    if installfromnet wget -q -O "$tmp/ferox.zip" "https://github.com/epi052/feroxbuster/releases/latest/download/$asset" \
        && unzip -o -q "$tmp/ferox.zip" -d "$tmp" && [ -f "$tmp/feroxbuster" ]; then
        install -m 0755 "$tmp/feroxbuster" /usr/local/bin/feroxbuster
    else
        record_build_failure "download" "feroxbuster" "release download failed"
    fi
    rm -rf "$tmp"
    return 0
}

# Nuclei is pinned on purpose (engine and templates), it does not float to the newest release:
# on 2027-01-01 a stolen ProjectDiscovery token shipped credential-stealing templates, validly
# signed, in nuclei-templates v10.5.6, and the signing key leaked. Bump only after reviewing
# the template diff (look for new `code:` and `javascript:` blocks), never on a signature alone.
NUCLEI_VERSION="3.11.1"   # released 2026-08-08
NUCLEI_SHA256_AMD64="ea63d4ae232808cd7c6bc00d0142428e231fab59dae01042246097d195835ab6"
NUCLEI_SHA256_ARM64="8044e3d9768ba0a744b2872c1a87e813006f013da97ca9f50f7661a4203bec07"
NUCLEI_TEMPLATES_VERSION="10.5.5"   # released 2026-12-27, last release before the compromise
NUCLEI_TEMPLATES_COMMIT="7d56adf81c64cc2473d828efbbf728b926667db1"

# Fetch exactly commit $1 of nuclei-templates into $2. Git checks the content against the
# commit hash, so a moved or re-created tag cannot change what gets installed.
function _nuclei_templates_fetch() {
    rm -rf "$2"
    git init -q "$2" \
        && git -C "$2" fetch -q --depth 1 https://github.com/projectdiscovery/nuclei-templates.git "$1" \
        && git -C "$2" checkout -q --detach FETCH_HEAD \
        && [ "$(git -C "$2" rev-parse HEAD)" = "$1" ]
}

function nuclei_soft_install() {
    # Nuclei (ProjectDiscovery): template-based vulnerability scanner (HTTP, DNS, TCP, SSL,
    # headless...). Pinned release binary on amd64/arm64, pinned `go install` elsewhere; the
    # community templates go into ~/nuclei-templates with automatic updates turned off.
    # `nuclei -ut` still updates them by hand, to whatever upstream serves at that moment.
    goodecho "[+] Installing Nuclei ${NUCLEI_VERSION} (templates ${NUCLEI_TEMPLATES_VERSION})"
    install_dependencies "unzip git"
    local arch="" sha="" tmp asset
    case "$(uname -m)" in
        x86_64|amd64)  arch="amd64"; sha="$NUCLEI_SHA256_AMD64" ;;
        aarch64|arm64) arch="arm64"; sha="$NUCLEI_SHA256_ARM64" ;;
    esac
    tmp=$(mktemp -d)
    if [ -n "$arch" ]; then
        asset="nuclei_${NUCLEI_VERSION}_linux_${arch}.zip"
        if installfromnet wget -q -O "$tmp/$asset" "https://github.com/projectdiscovery/nuclei/releases/download/v${NUCLEI_VERSION}/${asset}" \
            && echo "${sha}  $tmp/$asset" | sha256sum -c - \
            && unzip -o -q "$tmp/$asset" nuclei -d "$tmp"; then
            install -m 0755 "$tmp/nuclei" /usr/local/bin/nuclei
        else
            record_build_failure "download" "nuclei" "v${NUCLEI_VERSION} download or SHA256 check failed"
        fi
    else
        go_install_tool "nuclei" "github.com/projectdiscovery/nuclei/v3/cmd/nuclei@v${NUCLEI_VERSION}" "nuclei"
    fi

    local templates="$HOME/nuclei-templates" conf="$HOME/.config/nuclei"
    if installfromnet _nuclei_templates_fetch "$NUCLEI_TEMPLATES_COMMIT" "$tmp/templates"; then
        rm -rf "$tmp/templates/.git"
        # Re-run in an existing container: keep the old directory, it may hold the user's files.
        if [ -e "$templates" ]; then mv "$templates" "${templates}.old-$(date +%Y%m%d%H%M%S)"; fi
        mv "$tmp/templates" "$templates"
        mkdir -p "$conf"
        # Tell nuclei which templates are installed, else it treats them as missing or outdated
        cat > "$conf/.templates-config.json" << EOF
{"nuclei-templates-directory":"$templates","nuclei-templates-version":"v${NUCLEI_TEMPLATES_VERSION}"}
EOF
        # Default exclusions (DoS, fuzzing, brute force...): `nuclei -ut` normally copies this file
        cp -f "$templates/.nuclei-ignore" "$conf/.nuclei-ignore" \
            || record_build_failure "copy" "nuclei-templates" ".nuclei-ignore missing: risky templates not excluded"
    else
        record_build_failure "git" "nuclei-templates" "commit ${NUCLEI_TEMPLATES_COMMIT} not fetched"
    fi
    # Same as passing -duc on every run: no silent template or engine update check.
    mkdir -p "$conf"
    if ! grep -qs '^disable-update-check:' "$conf/config.yaml"; then
        printf '\ndisable-update-check: true\n' >> "$conf/config.yaml"
    fi
    rm -rf "$tmp"
    return 0
}

# ---------------------------------------------------------------------------
# Recent-CVE exploit PoCs — for authorized testing only (your lab, in-scope targets).
# Installed, never executed at build. Each repo is pinned to the commit that was
# statically reviewed (no install hooks, exfil, obfuscation or credential access);
# bump a pin only after re-reviewing the diff. See docs/network-exploit-pocs.md.
# ---------------------------------------------------------------------------
EXPLOITS_DIR=/opt/network/exploits
NUCLEI_CUSTOM_TEMPLATES=/opt/network/nuclei-templates-custom

# One clone attempt into a clean destination (a retry after a partial clone would
# otherwise fail on "destination path already exists").
function _exploit_git_clone() {
    rm -rf "$2"
    git clone -q "$1" "$2"
}

# Clone $1 into $EXPLOITS_DIR/$3 and check out the reviewed commit $2. On any failure
# the checkout is removed (never leave an unreviewed HEAD behind) and it returns 1.
function exploit_clone_pinned() {
    local url="$1" sha="$2" dest="$3"
    [ -d "$EXPLOITS_DIR" ] || mkdir -p "$EXPLOITS_DIR"
    cd "$EXPLOITS_DIR" || return 1
    if ! installfromnet _exploit_git_clone "$url" "$dest"; then
        record_build_failure "git" "$dest" "clone failed"
        return 1
    fi
    if ! git -C "$dest" checkout -q "$sha"; then
        record_build_failure "git" "$dest" "reviewed commit $sha not found upstream"
        rm -rf "$dest"
        return 1
    fi
    return 0
}

function sip2shell_soft_install() {
    # CVE-2026-116779: FreeSWITCH mod_sofia 'api' chat proto -> OS command execution via one
    # SIP MESSAGE. Logic bug (no crash risk). Pure-stdlib Python + a nuclei template.
    goodecho "[+] Installing SIP2Shell (CVE-2026-116779) - authorized testing only"
    exploit_clone_pinned "https://github.com/DeathShotXD/SIP2Shell.git" \
        "4b21b7b65bb45c602463826f24bcd272378df81a" "SIP2Shell" || return 0
    cat > /usr/sbin/sip2shell << 'EOF'
#!/bin/bash
# SIP2Shell - FreeSWITCH SIP MESSAGE RCE (CVE-2026-116779). Authorized testing only.
exec python3 /opt/network/exploits/SIP2Shell/sip2shell.py "$@"
EOF
    chmod +x /usr/sbin/sip2shell
    # Its nuclei template (a plain `network:` SIP matcher, no `code:` block) goes in a custom
    # dir so `nuclei -ut` never overwrites it: nuclei -t /opt/network/nuclei-templates-custom
    mkdir -p "$NUCLEI_CUSTOM_TEMPLATES"
    cp -f "$EXPLOITS_DIR/SIP2Shell/nuclei/"*.yaml "$NUCLEI_CUSTOM_TEMPLATES/" \
        || record_build_failure "copy" "SIP2Shell" "nuclei template copy failed"
    return 0
}

function nginx_http2_poc_soft_install() {
    # CVE-2026-123007: NGINX HTTP/2 integer underflow (sfewer-r7 / Rapid7). The RCE is
    # build-specific (profiles/) and runs as the nginx worker; simple-trigger-poc.py only triggers.
    goodecho "[+] Installing CVE-2026-123007 NGINX HTTP/2 PoC - authorized testing only"
    exploit_clone_pinned "https://github.com/sfewer-r7/CVE-2026-123007.git" \
        "ebff45f1b52e70f135fcdb70e3eb334095680fd3" "CVE-2026-123007" || return 0
    cd "$EXPLOITS_DIR/CVE-2026-123007"
    python3 -m venv venv
    if ! rfswift_pip venv/bin/python install -q -r exploit/requirements.txt; then
        record_build_failure "pip" "CVE-2026-123007" "exploit requirements install failed"
    fi
    cat > /usr/sbin/nginx-http2-poc << 'EOF'
#!/bin/bash
# CVE-2026-123007 NGINX HTTP/2 integer-underflow exploit. Authorized testing only.
# Trigger-only check: /opt/network/exploits/CVE-2026-123007/simple-trigger-poc.py
cd /opt/network/exploits/CVE-2026-123007/exploit
exec /opt/network/exploits/CVE-2026-123007/venv/bin/python exploit.py "$@"
EOF
    chmod +x /usr/sbin/nginx-http2-poc
    return 0
}

function nginx2root_soft_install() {
    # Censys Research isolated-lab reproductions of the nginx2root set (CVE-2026-113425,
    # -121810, -123633, -123634) — a different CVE set from CVE-2026-123007 above.
    goodecho "[+] Installing nginx2root lab suite (Censys Research) - authorized testing only"
    exploit_clone_pinned "https://github.com/Censys-Research/nginx2root.git" \
        "332d951069bd37e50b317c5b2c2fca607dd17341" "nginx2root" || return 0
    cd "$EXPLOITS_DIR/nginx2root"
    python3 -m venv venv
    if ! rfswift_pip venv/bin/python install -q "click>=8.1" "pydantic>=2.0" "rich>=13.0"; then
        record_build_failure "pip" "nginx2root" "dependency install failed"
    fi
    cat > /usr/sbin/nginx2root << 'EOF'
#!/bin/bash
# Censys nginx2root isolated-lab reproduction suite. Authorized testing only.
cd /opt/network/exploits/nginx2root
exec /opt/network/exploits/nginx2root/venv/bin/python compatibility_runner.py "$@"
EOF
    chmod +x /usr/sbin/nginx2root
    return 0
}

# Opt-in (not in the default network build): memory-corruption PoCs that crash the target.
function php2shell_soft_install() {
    # CVE-2026-109618/109619: PHP session handling -> 5 RCE chains (UAF chains crash PHP
    # workers). Pure-stdlib scripts under scanner/, exploit/, poc/; detection rules in detection/.
    goodecho "[+] Installing php2shell PoC (CVE-2026-109618/109619) - crash risk, authorized testing only"
    exploit_clone_pinned "https://github.com/ikow/php2shell-poc.git" \
        "caffb96b0a165eb3796828a9a1dc7445ec7ff77d" "php2shell-poc" || return 0
    goodecho "[i] php2shell: start with scanner/check.py in $EXPLOITS_DIR/php2shell-poc"
    return 0
}

function brotli2crash_soft_install() {
    # CVE-2026-111497: Node.js zlib Brotli decoder crash reachable over HTTP (HTTP2Shell /
    # Brotli). poc/craft_payloads.py builds payloads; detection/check_version.sh checks nodes.
    goodecho "[+] Installing brotli2crash PoC (CVE-2026-111497) - crash risk, authorized testing only"
    exploit_clone_pinned "https://github.com/ikow/brotli2crash.git" \
        "6e0b5f1428f22d9a1fd2e5b8058791b6914e44c5" "brotli2crash" || return 0
    goodecho "[i] brotli2crash: poc/ and detection/ in $EXPLOITS_DIR/brotli2crash"
    return 0
}

# ---------------------------------------------------------------------------
# Exploit collections and frameworks: mature, maintained projects that track upstream
# (deliberately not pinned). Each wrapper notes how to refresh it in a running container.
# ---------------------------------------------------------------------------
NETWORK_SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# One shallow clone attempt into a clean destination.
function _shallow_git_clone() {
    rm -rf "$2"
    git clone -q --depth 1 "$1" "$2"
}

function exploitdb_soft_install() {
    # Exploit-DB (OffSec): offline archive of public exploits/shellcodes + searchsploit.
    # Shallow clone (~360 MB). Its bundled .searchsploit_rc already points at /opt/exploitdb
    # and is found through the symlink. Update: searchsploit -u. `--nmap` needs xmllint.
    goodecho "[+] Installing Exploit-DB + searchsploit"
    install_dependencies "git jq libxml2-utils"
    if ! installfromnet _shallow_git_clone "https://gitlab.com/exploit-database/exploitdb.git" /opt/exploitdb; then
        record_build_failure "git" "exploitdb" "clone failed"
        return 0
    fi
    ln -sf /opt/exploitdb/searchsploit /usr/local/bin/searchsploit
    return 0
}

function commix_soft_install() {
    # commix: automated command-injection detection/exploitation (stdlib + bundled thirdparty/).
    goodecho "[+] Installing commix"
    [ -d /opt/network ] || mkdir -p /opt/network
    if ! installfromnet _shallow_git_clone "https://github.com/commixproject/commix.git" /opt/network/commix; then
        record_build_failure "git" "commix" "clone failed"
        return 0
    fi
    cat > /usr/sbin/commix << 'EOF'
#!/bin/bash
# commix - command injection exploitation. Authorized testing only.
# Update: git -C /opt/network/commix pull
exec python3 /opt/network/commix/commix.py "$@"
EOF
    chmod +x /usr/sbin/commix
    return 0
}

function routersploit_soft_install() {
    # RouterSploit: exploitation framework for embedded devices (routers, cameras, IoT).
    goodecho "[+] Installing RouterSploit"
    [ -d /opt/network ] || mkdir -p /opt/network
    if ! installfromnet _shallow_git_clone "https://github.com/threat9/routersploit.git" /opt/network/routersploit; then
        record_build_failure "git" "routersploit" "clone failed"
        return 0
    fi
    cd /opt/network/routersploit
    python3 -m venv venv
    # Python >= 3.13 has no telnetlib; RouterSploit falls back to telnetlib3, which is only in
    # its dev requirements, so add it explicitly. SNMP uses the pysnmp 7 asyncio API.
    if ! rfswift_pip venv/bin/python install -q -r requirements.txt telnetlib3; then
        record_build_failure "pip" "routersploit" "dependency install failed"
    fi
    cat > /usr/sbin/rsf << 'EOF'
#!/bin/bash
# RouterSploit console. Authorized testing only.
# Update: git -C /opt/network/routersploit pull
cd /opt/network/routersploit
exec /opt/network/routersploit/venv/bin/python rsf.py "$@"
EOF
    chmod +x /usr/sbin/rsf
    ln -sf /usr/sbin/rsf /usr/sbin/routersploit
    return 0
}

function poc_in_github_soft_install() {
    # nomi-sec/PoC-in-GitHub: daily JSON index (one file per CVE) of public PoC repos.
    # Lookup only - nothing is ever cloned from it automatically; the repos it lists are
    # unvetted. `poc-lookup CVE-...` queries it, `poc-lookup --update` refreshes it.
    goodecho "[+] Installing the PoC-in-GitHub index + poc-lookup"
    [ -d /opt/network ] || mkdir -p /opt/network
    if ! installfromnet _shallow_git_clone "https://github.com/nomi-sec/PoC-in-GitHub.git" /opt/network/PoC-in-GitHub; then
        record_build_failure "git" "PoC-in-GitHub" "clone failed"
        return 0
    fi
    install -m 0755 "$NETWORK_SCRIPTS_DIR/network/poc-lookup" /usr/sbin/poc-lookup
    return 0
}

function enum4linux_ng_soft_install() {
    goodecho "[+] Installing enum4linux-ng"
    install_dependencies "smbclient ldap-utils"
    pipx_install_tool "enum4linux-ng" "git+https://github.com/cddmp/enum4linux-ng" "enum4linux-ng"
}

# The tools AutoRecon's default plugins shell out to (it is installed on its own with pipx)
function autorecon_tools_soft_install() {
    goodecho "[+] Installing AutoRecon helper tools"
    install_dependencies "gobuster nikto whatweb sslscan dnsrecon smbmap onesixtyone snmp smbclient"
    feroxbuster_soft_install
    enum4linux_ng_soft_install
}

function mitmproxy_soft_install() {
    goodecho "[+] Installing mitmproxy"
    pipx_install_tool "mitmproxy" "mitmproxy" "mitmproxy"
    local b
    for b in mitmdump mitmweb; do
        [ -e "/root/.local/bin/$b" ] && ln -sf "/root/.local/bin/$b" "/usr/local/bin/$b"
    done
    return 0
}

# ---------------------------------------------------------------------------
# Cloud-posture audit of IoT back ends. OPT-IN: they are large (whole cloud SDKs), so
# general_network.docker leaves them commented. Install in a running container:
#   cd /root/scripts && ./entrypoint.sh prowler_soft_install    (or scoutsuite_ / checkov_)
# Each is its own uv tool (own venv, so their pinned SDK sets never collide), on the Python its
# upstream container uses, with --no-cache so uv keeps no second copy of the wheels. Builds take the
# newest PyPI release. amd64 and arm64 install from wheels; on riscv64 some dependencies
# (cryptography, grpcio, rustworkx) have no wheels and build from source, which can fail.
# ---------------------------------------------------------------------------

# cloud_uv_tool_install <name> <python> <PyPI package> <command>
function cloud_uv_tool_install() {
    local name="$1" py="$2" pkg="$3" cmd="$4" target
    goodecho "[+] Installing ${name} (uv tool, Python ${py})"
    if ! command -v uv > /dev/null; then
        record_build_failure "toolchain" "$name" "uv unavailable"
        return 0
    fi
    if ! installfromnet uv tool install --force --no-cache --python "$py" "$pkg"; then
        record_build_failure "pip" "$name" "uv tool install $pkg failed"
        return 0
    fi
    # uv links the package's commands into ~/.local/bin; the tool venv's bin is the fallback
    target="$HOME/.local/bin/$cmd"
    [ -e "$target" ] || target="$(uv tool dir 2> /dev/null || echo "$HOME/.local/share/uv/tools")/$pkg/bin/$cmd"
    if [ ! -e "$target" ]; then
        record_build_failure "pip" "$name" "$cmd missing after uv tool install $pkg"
        return 0
    fi
    ln -sf "$target" "/usr/local/bin/$cmd"
    "/usr/local/bin/$cmd" --help > /dev/null 2>&1 \
        || record_build_failure "other" "$name" "$cmd --help failed after install"
    return 0
}

# Prowler: security best-practice and compliance checks (CIS, NIST, ISO 27001, ...) for
# AWS, Azure, GCP, Kubernetes, Microsoft 365 and more: `prowler aws`, `prowler azure --az-cli-auth`.
# Python 3.12, as its upstream container.
function prowler_soft_install() {
    cloud_uv_tool_install "prowler" "3.12" "prowler" "prowler"
}

# ScoutSuite (NCC Group): multi-cloud security audit (AWS, Azure, GCP, Alibaba Cloud, OCI)
# that writes an offline HTML report: `scout aws`. Its latest release (5.14.0, 2024) declares
# Python 3.9 to 3.11 and pins old SDK versions, so Python 3.11.
function scoutsuite_soft_install() {
    cloud_uv_tool_install "ScoutSuite" "3.11" "scoutsuite" "scout"
}

# Checkov (Prisma Cloud / Bridgecrew): static analysis of infrastructure as code
# (Terraform, CloudFormation, Kubernetes, Helm, Dockerfiles, ARM, Serverless) from back-end repos or
# firmware: `checkov -d <dir>`. Python 3.11, as its upstream container.
function checkov_soft_install() {
    cloud_uv_tool_install "checkov" "3.11" "checkov" "checkov"
}

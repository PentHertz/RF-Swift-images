#!/bin/bash

# Bluetooth Classic and LE
function esp32_bluetooth_classic_sniffer_soft_install () {
	goodecho "[+] Installing esp32_bluetooth_classic_sniffer"
	[ -d /rftools/bluetooth ] || mkdir -p /rftools/bluetooth
    cd /rftools/bluetooth
    gitinstall "https://github.com/FlUxIuS/esp32_bluetooth_classic_sniffer.git" "esp32_bluetooth_classic_sniffer_soft_install"
    cd esp32_bluetooth_classic_sniffer
    ./requirements.sh
    ./build.sh
    ln -s $(pwd)/BTSnifferBREDR.py /usr/sbin/BTSnifferBREDR
}

function blueztools_soft_install() {
	goodecho "[+] Installing bluez tools"
	install_dependencies "bluez bluez-tools bluez-hcidump bluez-btsco bluez-obexd libbluetooth-dev"
}

function mirage_soft_install() {
    goodecho "[+] Installing mirage dependencies"
    echo apt-fast keyboard-configuration/variant string "English (US)" | debconf-set-selections
    echo apt-fast keyboard-configuration/layout string "English (US)" | debconf-set-selections
    echo apt-fast console-setup/codeset47 string "Guess optimal character set" | debconf-set-selections
    echo apt-fast console-setup/charmap47 string "UTF-8" | debconf-set-selections
    install_dependencies "libpcsclite-dev pcsc-tools kmod kbd python3-pip python3-build"
    pip3install "keyboard"
    pip3install "pycryptodomex"
    goodecho "[+] Installing Mirage"
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty
    # Mirage 1.3 (PentHertz/mirage2): RCayre/mirage, deprecated upstream, ported to Python 3.12+ and
    # scapy 2.6-2.8. It runs on the system Python, whose readline is GNU readline: uv's standalone
    # Pythons use libedit, where Tab completion in Mirage's interpreter did nothing. The venv sees
    # the system site-packages so that matplotlib (with numpy, pillow, contourpy) and psutil come
    # from Ubuntu: riscv64 has no wheels for them and would build them from source. scapy is not
    # pinned: Mirage 1.3 works with scapy 2.5 to 2.8, so it uses the image's scapy if there is one
    # (Ubuntu's python3-scapy) and pip installs the newest one otherwise.
    install_dependencies "python3-venv python3-matplotlib python3-psutil"
    rm -rf /opt/mirage-env mirage2
    if ! python3 -m venv --system-site-packages /opt/mirage-env; then
        record_build_failure "python" "mirage" "python3 -m venv failed"
        return 0
    fi
    if ! installfromnet git clone https://github.com/PentHertz/mirage2.git \
        || ! installfromnet rfswift_pip /opt/mirage-env/bin/python install ./mirage2; then
        record_build_failure "pip" "mirage" "install of PentHertz/mirage2 failed"
        return 0
    fi
    # Loads every protocol stack and lists the modules; HOME is a scratch directory so that
    # ~/.mirage is not written into the image
    local tmp listing
    tmp=$(mktemp -d)
    listing=$(HOME="$tmp" /opt/mirage-env/bin/mirage --list 2>&1 || true)
    grep -q "ble_scan" <<< "$listing" \
        || record_build_failure "other" "mirage" "mirage --list does not list the modules"
    rm -rf "$tmp"
    
    goodecho "[+] Creating mirage wrapper script"
    cat > /usr/sbin/mirage << 'EOF'
#!/bin/bash

# Mirage wrapper script
# This script activates the mirage virtual environment, runs mirage with all passed arguments,
# then deactivates the environment when finished

# Check if the virtual environment exists
if [ ! -d "/opt/mirage-env" ]; then
    echo "Error: Mirage virtual environment not found at /opt/mirage-env"
    echo "Please run the mirage installation script first."
    exit 1
fi

# Activate the virtual environment
source /opt/mirage-env/bin/activate

# Check if mirage is installed and run it with all passed arguments
if [ -f "/opt/mirage-env/bin/mirage" ]; then
    # Try direct executable first
    /opt/mirage-env/bin/mirage "$@"
    exit_code=$?
elif command -v mirage >/dev/null 2>&1; then
    # Try mirage command (should be available after activating venv)
    mirage "$@"
    exit_code=$?
else
    # Fall back to running as Python module
    /opt/mirage-env/bin/python -m mirage "$@"
    exit_code=$?
fi

# Deactivate the virtual environment
deactivate

# Exit with the same code as mirage
exit $exit_code
EOF

    # Make the wrapper script executable
    chmod +x /usr/sbin/mirage
    
    goodecho "[+] Mirage installation completed successfully"
    goodecho "[+] You can now run 'mirage' from anywhere on the system"
    [ -d /rftools/bluetooth/firmwares ] || mkdir -p /rftools/bluetooth/firmwares
    cd /rftools/bluetooth/firmwares
    goodecho "[+] Downloading firmwares for Mirage"
    mkdir Btlejack_microbit_ble400
    cd Btlejack_microbit_ble400
    installfromnet "wget" "https://github.com/virtualabs/btlejack/archive/refs/tags/v2.1.1.zip"
    cd ..
    mkdir Injectable_NRF52840
    cd Injectable_NRF52840
    installfromnet "wget" "https://github.com/RCayre/injectable-firmware/releases/download/v1.0/pca10059.hex"
    installfromnet "wget" "https://github.com/RCayre/injectable-firmware/releases/download/v1.0/mdk-dongle.hex"
    cd ..
    mkdir NRFSniffer
    cd NRFSniffer
    installfromnet "wget" "https://nsscprodmedia.blob.core.windows.net/prod/software-and-other-downloads/desktop-software/nrf-sniffer/sw/nrf_sniffer_for_bluetooth_le_4.1.1.zip"
}

function sniffle_soft_install() {
    # Get current architecture
    local arch=$(uname -m)
    
    # Only proceed if architecture is x86_64, amd64, arm64, or aarch64
    if [[ "$arch" == "x86_64" ]] || [[ "$arch" == "amd64" ]] || [[ "$arch" == "arm64" ]] || [[ "$arch" == "aarch64" ]]; then
        goodecho "[+] Installing Sniffle with OpenDroneID decoder/encoder"
        [ -d /rftools/bluetooth ] || mkdir -p /rftools/bluetooth
        cd /rftools/bluetooth
        install_dependencies "gfortran"
        installfromnet "git" "clone" "https://github.com/bkerler/Sniffle.git"
        cd Sniffle/python_cli
        pip3install -r requirements.txt
        # numpy<2.0 override removed: Sniffle's python_cli only uses stable numpy
        # APIs that are unchanged in numpy 2.x, and its own requirements pull scipy,
        # which on Python 3.14 is a cp314 wheel built against numpy 2.x -- pinning
        # numpy<2 (no cp314 wheel; slow 1.26 source build) would break that scipy.
        [ -d /rftools/bluetooth/firmwares/Sniffle ] || mkdir -p /rftools/bluetooth/firmwares/Sniffle
        cd /rftools/bluetooth/firmwares/Sniffle
        goodecho "[+] Downloading firmwares for Sniffle"
        local SNIFFLE_FW_VERSION="1.11.0"  # known-good; the build takes the newest release
        local fw fw_urls=()
        local fws="sniffle_cc1352p1_cc2652p1 sniffle_cc1352p1_cc2652p1_1M sniffle_cc1352p7 sniffle_cc1352p7_1M
            sniffle_cc1352r1 sniffle_cc1354p10 sniffle_cc2651p3 sniffle_cc2652r1 sniffle_cc2652r7
            sniffle_cc2652rb sniffle_cc2652rb_1M"
        for fw in $fws; do fw_urls+=("https://github.com/nccgroup/Sniffle/releases/download/v@V@/${fw}.hex"); done
        # newest release only if it still ships every board image above
        SNIFFLE_FW_VERSION=$(latest_release_version nccgroup/Sniffle "$SNIFFLE_FW_VERSION" "${fw_urls[@]}")
        for fw in $fws; do
            installfromnet "wget" "https://github.com/nccgroup/Sniffle/releases/download/v${SNIFFLE_FW_VERSION}/${fw}.hex"
        done
    else
        goodecho "[!] Skipping Sniffle installation: unsupported architecture ($arch)"
    fi
}
function bluesploit_soft_install() {
    goodecho "[+] Installing BlueSploit from sources"
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty
    install_dependencies "bluetooth bluez libbluetooth-dev"
    gitinstall "https://github.com/V33RU/bluesploit.git" "bluesploit_soft_installfromsource"
    cd bluesploit
    # Filter out pybluez2 - broken build system, use bleak for BLE instead
    grep -v "pybluez2" requirements.txt > requirements_filtered.txt
    pip3install -r requirements_filtered.txt
    pip3install "rich cmd2 scapy bleak"
    chmod +x bluesploit.py
    ln -sf "$(pwd)/bluesploit.py" /usr/local/bin/bluesploit
    mkdir -p data/wordlists data/oui data/profiles data/signatures
    for i in $(seq -w 0 9999); do echo "$i"; done > data/wordlists/pins_4digit.txt
}

function bluing_soft_install() {
    echo "[+] Installing bluing"
    
    install_dependencies "software-properties-common libgirepository1.0-dev libgirepository-2.0-dev libcairo2-dev libdbus-1-dev libbluetooth-dev pkg-config python3-dev"
    
    # bluing needs Python 3.10: uv provides it on amd64/arm64/riscv64 (python-build-standalone),
    # replacing the riscv64 CPython source build and the deadsnakes PPA.
    if ! uv python install 3.10; then
        record_build_failure "python" "bluing" "uv python install 3.10 failed"
        return 0
    fi

    [ -d /rftools/bluetooth/bluing ] || mkdir -p /rftools/bluetooth/bluing
    cd /rftools/bluetooth/bluing
    # --seed puts pip in the venv for the pip installs below; --clear keeps rebuilds non-interactive
    uv venv --clear --seed --python 3.10 bluing
    source bluing/bin/activate
    
    pip install --upgrade pip
    
    # Install ALL quarantined dependencies with --no-deps first (they depend on each other)
    echo "[+] Installing quarantined dependencies from direct URLs..."
    pip install --no-deps https://files.pythonhosted.org/packages/80/47/a9e2dfc8acb8a134fed62b0ef28282229728c99f63ae957b4bad20b907a7/xpycommon-0.0.25-py3-none-any.whl
    pip install --no-deps https://files.pythonhosted.org/packages/c5/6b/ecc4a62772fd2af49b0c5245b0beef9fe7b01f1ea642c2a69c859783ace1/bthci-0.0.44-py3-none-any.whl
    pip install --no-deps https://files.pythonhosted.org/packages/e0/b8/4339dfd7b98360510f0efb1d8f1b475a4e289f1f4a3e7ffd50ddeb0bd030/btl2cap-0.0.11-py3-none-any.whl
    pip install --no-deps https://files.pythonhosted.org/packages/8d/38/77e3f4f3eae7cb5950d0993a5ead81993f86e45b97691177df44b4586056/btatt-0.0.19-py3-none-any.whl
    pip install --no-deps https://files.pythonhosted.org/packages/bd/19/a8f9bd80e40654bf5f170a60cc98e00a64bfc3f8d3fc40804a23a50b7651/btgatt-0.0.22-py3-none-any.whl
    pip install --no-deps https://files.pythonhosted.org/packages/3a/3d/2467113e463f903cf9fe12f621744c1fab634d9f95e654fa3ad05c793281/btsm-0.0.16-py3-none-any.whl
    
    # Now install their non-quarantined dependencies
    echo "[+] Installing remaining dependencies..."
    pip install configobj ntplib pkginfo dbus-python PyGObject
    
    # Install bluing from GitHub (quarantined deps already satisfied)
    pip install --no-deps git+https://github.com/fO-000/bluing.git
    
    # Install bluing's other dependencies
    pip install docopt bluepy halo pyserial
    
    deactivate
    
    # Create wrapper script to run bluing directly
    cat > /usr/local/bin/bluing << 'EOF'
#!/bin/bash
source /rftools/bluetooth/bluing/bluing/bin/activate
exec bluing "$@"
EOF
    chmod +x /usr/local/bin/bluing
    
    echo "[+] Bluing installed - run 'bluing' directly"
}

function bdaddr_soft_install() {
	goodecho "[+] Installing bdaddr"
	[ -d /rftools/bluetooth ] || mkdir /rftools/bluetooth
	cd /rftools/bluetooth
	installfromnet "git" "clone" "https://github.com/thxomas/bdaddr"
	cd bdaddr
	make
	ln -s $(pwd)/bdaddr /usr/bin/bdaddr
}

function bluekit_soft_install() {
	goodecho "[+] Installing BlueKit"
	[ -d /rftools/bluetooth ] || mkdir /rftools/bluetooth
	cd /rftools/bluetooth
	installfromnet "git" "clone" "https://github.com/sgxgsx/BlueToolkit.git"
	cd BlueToolkit
	chmod +x ./install.sh
	./install.sh || record_build_failure "build" "BlueToolkit" "install.sh failed"
	return 0
}

### Bluetooth Exploits
function CVE_2025_36911_whisperpair_install() {
    goodecho "[+] Installing WhisperPair cli"
    [ -d /rftools/bluetooth/exploits ] || mkdir /rftools/bluetooth/exploits
    cd /rftools/bluetooth/exploits
    gitinstall "https://github.com/PentHertz/CVE-2025-36911-exploit.git" "CVE_2025_36911_whisperpair_install"
    cd CVE-2025-36911-exploit
    pip3install bleak cryptography
}

function race_toolkit_exploit_install() {
    goodecho "[+] Installing race-toolkit for CVE-2025-20700, CVE-2025-20701, and CVE-2025-20702"
    [ -d /rftools/bluetooth/exploits ] || mkdir /rftools/bluetooth/exploits
    cd /rftools/bluetooth/exploits
    gitinstall "https://github.com/auracast-research/race-toolkit.git" "race_toolkit_exploit_install"
    cd race-toolkit
    pip3install -r requirements.txt
}

function pybluez_soft_install() {
    goodecho "[+] Installing pybluez "
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty
    install_dependencies "bluez-tools bluez-hcidump libbluetooth-dev git gcc python3-pip python3-setuptools python3-pydbus"
    gitinstall "https://github.com/pybluez/pybluez.git" "pybluez_soft_install"
    cd pybluez
    pip3install .
}

function blueducky_soft_install() {
    goodecho "[+] Installing BlueDucky"
    [ -d /rftools/bluetooth/exploits ] || mkdir -p /rftools/bluetooth/exploits
    cd /rftools/bluetooth/exploits
    gitinstall "https://github.com/pentestfunctions/BlueDucky.git" "blueducky_soft_install"
    cd BlueDucky
    python3 -m venv venv
    source venv/bin/activate
    sed -i '/PyBluez/d' requirements.txt
    sed -i '/pybluez/d' requirements.txt
    sed -i '/pyobjc/d' requirements.txt
    sed -i '/setuptools/d' requirements.txt
    pip3 install -r requirements.txt
    deactivate
    cat << 'EOF' > /usr/sbin/BlueDucky
#!/bin/bash
cd /rftools/bluetooth/exploits/BlueDucky
source venv/bin/activate
python3 BlueDucky.py "$@"
EOF
    chmod +x /usr/sbin/BlueDucky
}

function breaktooth_soft_install() {
    goodecho "[+] Installing Breaktooth"
    [ -d /rftools/bluetooth/exploits ] || mkdir /rftools/bluetooth/exploits
    cd /rftools/bluetooth/exploits
    gitinstall "https://github.com/FlUxIuS/breaktooth-unofficial.git" "breaktooth_soft_install"
}

function caeruleus_soft_install() {
    # Caeruleus: single Go binary for the whole BLE assessment workflow on
    # Linux/BlueZ (scan, GATT enumerate, read/write/notify, fuzz, structured
    # assess) with JSON/JSONL output. BlueZ runtime deps already come with the
    # bluetooth image; it's pure Go so `go install` covers every arch (upstream
    # prebuilt binaries are amd64/arm64 only).
    goodecho "[+] Installing Caeruleus (BLE toolkit)"
    ensure_go
    if command -v go >/dev/null 2>&1; then
        GOBIN=/usr/local/bin go install github.com/praetorian-inc/caeruleus/cmd/caeruleus@latest \
            && goodecho "[+] Caeruleus installed: /usr/local/bin/caeruleus" \
            || record_build_failure "build" "caeruleus" "go install failed"
    else
        record_build_failure "build" "caeruleus" "go toolchain unavailable"
    fi
}


function blerp_soft_install() {
    goodecho "[+] Installing BLERP - BLE Re-Pairing Attacks PoC (NDSS 26')"
    install_dependencies "tio bluez"
    [ -d /rftools/bluetooth/exploits ] || mkdir -p /rftools/bluetooth/exploits
    cd /rftools/bluetooth/exploits
    gitinstall "https://github.com/FlUxIuS/blerp.git" "blerp_soft_install"
    cd blerp
    # Download pre-built firmware from release
    local BLERP_VER="v1.0.0"
    local RELEASE_URL="https://github.com/FlUxIuS/blerp/releases/download/${BLERP_VER}"
    mkdir -p firmware
    goodecho "[+] Downloading pre-built firmware ${BLERP_VER}"
    for f in bleshell-${BLERP_VER}.elf bleshell-${BLERP_VER}.hex bleshell-${BLERP_VER}.img \
             blehci-${BLERP_VER}.elf blehci-${BLERP_VER}.hex blehci-${BLERP_VER}.img; do
        installfromnet "wget" "-q" "-O" "firmware/$f" "${RELEASE_URL}/$f"
    done
    goodecho "[+] Firmware downloaded to $(pwd)/firmware/"
    # Python venv to avoid conflicts with system Scapy (BLERP uses a custom Scapy fork)
    goodecho "[+] Creating isolated Python venv for BLERP"
    python3 -m venv .venv
    source .venv/bin/activate
    pip install --upgrade pip setuptools wheel
    pip install -r python-host/requirements.txt
    deactivate
    # Convenience wrapper for MitM attack
    cat > /usr/local/bin/blerp-mitm <<'EOF'
#!/bin/bash
BLERP_DIR="/rftools/bluetooth/exploits/blerp"
exec "${BLERP_DIR}/.venv/bin/python" "${BLERP_DIR}/python-host/mitm.py" "$@"
EOF
    chmod +x /usr/local/bin/blerp-mitm
    goodecho "[+] BLERP installed:"
    goodecho "    Firmware: $(pwd)/firmware/"
    goodecho "    Flash:    nrfjprog --program firmware/bleshell-${BLERP_VER}.hex --sectorerase --snr <SERIAL>"
    goodecho "    MitM:     sudo blerp-mitm --help"
}

# RFID package
function proxmark3_soft_install() {
    set +e # TODO: debug that function
    set +o pipefail

    goodecho "[+] Installing proxmark3 dependencies"
    install_dependencies "git ca-certificates build-essential pkg-config libreadline-dev"
    install_dependencies "gcc-arm-none-eabi libnewlib-dev qtbase5-dev libbz2-dev liblz4-dev libbluetooth-dev libpython3-dev libssl-dev libgd-dev"

    goodecho "[+] Installing proxmark3"
    [ -d /rftools/rfid ] || mkdir -p /rftools/rfid
    cd /rftools/rfid || return 1

    if [ -d proxmark3/.git ]; then
        goodecho "[+] proxmark3 already cloned, updating"
        cd proxmark3/ || return 1
        installfromnet "git" "pull" "--ff-only"
    else
        installfromnet "git" "clone" "https://github.com/RfidResearchGroup/proxmark3.git"
        cd proxmark3/ || return 1
    fi

    local pm3dir
    pm3dir="$(pwd)"

    # A stale wrapper written through a symlink can clobber the repo's own pm3.
    # Restore it before building so we never compile against a poisoned tree.
    if [ -f pm3 ] && head -n 5 pm3 | grep -q "exec .*${pm3dir}/pm3"; then
        goodecho "[+] Repairing pm3 clobbered by a previous wrapper"
        git checkout -- pm3 || installfromnet "git" "checkout" "--" "pm3"
    fi

    goodecho "[+] Building proxmark3"
    make clean && make -j"$(nproc)"

    if [ ! -x "${pm3dir}/client/proxmark3" ]; then
        badecho "[-] proxmark3 build failed, no client binary, skipping wrappers"
        set -e
        set -o pipefail
        return 1
    fi

    goodecho "[+] Creating pm3 wrappers"
    local variant target
    for variant in "" "-flash" "-flash-all" "-flash-bootrom" "-flash-fullimage"; do
        target="${pm3dir}/pm3${variant}"
        [ -x "${target}" ] || continue

        # rm first: redirection follows symlinks and would write through to the target
        rm -f "/usr/local/bin/pm3${variant}"
        cat > "/usr/local/bin/pm3${variant}" <<EOF
#!/usr/bin/env bash
# Wrapper: pm3 resolves its install dir from \$0, so exec the real script
# rather than symlinking it from /usr/local/bin.
target="${target}"
if [ "\$(readlink -f "\${target}")" = "\$(readlink -f "\${BASH_SOURCE[0]}")" ]; then
    echo "[!!] pm3${variant} wrapper points at itself, refusing to exec" >&2
    exit 1
fi
exec "\${target}" "\$@"
EOF
        chmod +x "/usr/local/bin/pm3${variant}"
    done

    goodecho "[+] Verifying pm3"
    pm3 --version || badecho "[-] pm3 built but did not run cleanly"

    set -e
    set -o pipefail
}

function proxmark5_soft_install() {
    set +e # TODO: debug that function
    set +o pipefail

    goodecho "[+] Installing proxmark5 dependencies"
    install_dependencies "git ca-certificates build-essential pkg-config libreadline-dev"
    install_dependencies "gcc-arm-none-eabi libnewlib-dev qtbase5-dev libbz2-dev liblz4-dev libbluetooth-dev libpython3-dev libssl-dev libgd-dev"

    goodecho "[+] Installing proxmark5"
    [ -d /rftools/rfid ] || mkdir -p /rftools/rfid
    cd /rftools/rfid || return 1

    if [ -d proxmark5/.git ]; then
        goodecho "[+] proxmark5 already cloned, updating"
        cd proxmark5/ || return 1
        installfromnet "git" "pull" "--ff-only"
    else
        installfromnet "git" "clone" "https://github.com/RfidResearchGroup/proxmark3.git" "proxmark5"
        cd proxmark5/ || return 1
    fi

    local pm3dir
    pm3dir="$(pwd)"

    # A stale wrapper written through a symlink can clobber the repo's own pm3.
    # Restore it before building so we never compile against a poisoned tree.
    if [ -f pm3 ] && head -n 5 pm3 | grep -q "exec .*${pm3dir}/pm3"; then
        goodecho "[+] Repairing pm3 clobbered by a previous wrapper"
        git checkout -- pm3 || installfromnet "git" "checkout" "--" "pm3"
    fi

    goodecho "[+] Building proxmark5 (PLATFORM=PM5)"
    make clean && make -j"$(nproc)" PLATFORM=PM5

    if [ ! -x "${pm3dir}/client/proxmark3" ]; then
        badecho "[-] proxmark5 build failed, no client binary, skipping wrappers"
        set -e
        set -o pipefail
        return 1
    fi

    goodecho "[+] Creating pm5 wrappers"
    local variant target
    for variant in "" "-flash" "-flash-all" "-flash-bootrom" "-flash-fullimage"; do
        target="${pm3dir}/pm3${variant}"
        [ -x "${target}" ] || continue

        # rm first: redirection follows symlinks and would write through to the target
        rm -f "/usr/local/bin/pm5${variant}"
        cat > "/usr/local/bin/pm5${variant}" <<EOF
#!/usr/bin/env bash
# Wrapper: pm3 aborts on an unknown \$0 and resolves its install dir from it,
# so exec the real script rather than symlinking it under another name.
target="${target}"
if [ "\$(readlink -f "\${target}")" = "\$(readlink -f "\${BASH_SOURCE[0]}")" ]; then
    echo "[!!] pm5${variant} wrapper points at itself, refusing to exec" >&2
    exit 1
fi
exec "\${target}" "\$@"
EOF
        chmod +x "/usr/local/bin/pm5${variant}"
    done

    goodecho "[+] Verifying pm5"
    pm5 --version || badecho "[-] pm5 built but did not run cleanly"

    set -e
    set -o pipefail
}

function libnfc_soft_install() {
	goodecho "[+] Installing libnfc dependencies"
	install_dependencies "autoconf libtool libusb-dev libpcsclite-dev build-essential pcsc-tools"
	goodecho "[+] Installing libnfc"
	install_dependencies "libnfc-dev libnfc-bin"
}

function libfreeware_soft_install() {
    goodecho "[+] Installing libfreeware"
    install_dependencies "libfreefare-bin libfreefare-dev"
}

function mfoc_soft_install() {
	goodecho "[+] Installing mfoc"
	install_dependencies "mfoc"
}

function mfcuk_soft_install() {
	goodecho "[+] Installing mfcuk"
	install_dependencies "mfcuk"
}

function mfread_soft_install() {
	goodecho "[+] Installing mfread dependencies"
	pip3install "bitstring"
	install_dependencies "gcc-arm-none-eabi libnewlib-dev qtbase5-dev libbz2-dev liblz4-dev libbluetooth-dev libpython3-dev libssl-dev libgd-dev"
	goodecho "[+] Installing mfdread"
	[ -d /rftools/rfid ] || mkdir -p /rftools/rfid
	cd /rftools/rfid
	installfromnet "git" "clone" "https://github.com/zhovner/mfdread.git"
}

function rfidler_soft_install() {
    # Check if architecture is x86_64 or amd64
    if [[ "$(uname -m)" == "x86_64" || "$(uname -m)" == "amd64" ]]; then
        echo "[+] Installing rfidler dependencies"
        
        cd /tmp
        gitinstall "https://github.com/AdamLaurie/mphidflash.git" "mphidflash"
        
        cd mphidflash
        sudo make install64
        
        [ -d /rftools/rfid ] || mkdir -p /rftools/rfid
        
        cd /rftools/rfid
        gitinstall "https://github.com/AdamLaurie/RFIDler.git" "RFIDler"
    else
        echo "This function is only supported on x86_64/amd64 architectures. Skipping installation."
    fi
}

function miLazyCracker_soft_install() {
	install_dependencies "mfoc"
	[ -d /rftools/rfid ] || mkdir -p /rftools/rfid
	cd /rftools/rfid
	goodecho "[+] Cloning miLazyCracker repo"
	gitinstall "https://github.com/nfc-tools/miLazyCracker.git" "miLazyCracker"
	cd miLazyCracker
	#[ -f craptev1-v1.1.tar.xz ] || installfromnet "wget" "https://web.archive.org/web/20190221140220if_/https://www2.vaneay.fr/mifare/craptev1-v1.1.tar.xz"
	#[ -f crapto1-v3.3.tar.xz ] || installfromnet "wget" "https://web.archive.org/web/20190221140255if_/https://www2.vaneay.fr/mifare/crapto1-v3.3.tar.xz"
	[ -f crapto1-v3.3.tar.xz ] || installfromnet "wget" "https://github.com/PentHertz/rfid-proj/releases/download/v0/crapto1-v3.3.tar.xz"
	[ -f craptev1-v1.1.tar.xz ] || installfromnet "wget" "https://github.com/PentHertz/rfid-proj/releases/download/v0/craptev1-v1.1.tar.xz"
	goodecho "[+] Installing crypto1_bs for miLazyCracker"
	gitinstall "https://github.com/aczid/crypto1_bs" "crypto1_bs"
	cd crypto1_bs
	git reset --hard
    git clean -dfx
    # patch initially done against commit 89de1ba5:
    if patch -p1 < ../crypto1_bs.diff; then
    echo "Patch applied successfully."
	else
	    echo "Patch failed? Continuing with the script..."
	    # Optionally, log more details about the failure or handle it specifically
	fi
    tar Jxvf ../craptev1-v1.1.tar.xz
    mkdir crapto1-v3.3
    tar Jxvf ../crapto1-v3.3.tar.xz -C crapto1-v3.3
    # Replace the original CFLAGS line with conditional statements for different architectures
	sed -i '/^CFLAGS =/c\
	ifeq ($(shell uname -m), riscv64)\n\
	    CFLAGS = -std=gnu99 -O3 -march=rv64gc\n\
	else ifeq ($(shell uname -m), aarch64)\n\
	    CFLAGS = -std=gnu99 -O3 -march=armv8-a\n\
	else\n\
	    CFLAGS = -std=gnu99 -O3 -march=native\n\
	endif' Makefile
    make
    sudo cp -a libnfc_crypto1_crack /usr/local/bin
}

function nfcpy_soft_install() {
    goodecho "[+] Installing nfcpy"
    pip3install nfcpy
}

function chameleon_ultra_soft_install() {
    goodecho "[+] Installing ChameleonUltra CLI"
    [ -d /rftools/nfc ] || mkdir -p /rftools/nfc
    cd /rftools/nfc
    gitinstall "https://github.com/RfidResearchGroup/ChameleonUltra.git" "chameleon_ultra_soft_install"
    cd ChameleonUltra/software
    # uv.lock already pins every version and hash: keep upstream's lock, no release-age limit
    if ! env -u UV_EXCLUDE_NEWER uv sync; then
        record_build_failure "python" "ChameleonUltra CLI" "uv sync failed"
        return 0
    fi
    cd src
    mkdir -p build && cd build
    # Native key-recovery helpers (nested, hardnested, ...) used by the CLI; the CLI
    # itself still works without them.
    if ! { cmake .. && make && make install; }; then
        record_build_failure "build" "ChameleonUltra native helpers" "cmake/make failed; key-recovery commands unavailable"
    fi
    cd /rftools/nfc/ChameleonUltra/software
    cat << 'EOF' > /usr/sbin/chameleon_cli
#!/bin/bash
cd /rftools/nfc/ChameleonUltra/software/script
uv run chameleon_cli_main.py "$@"
EOF
    chmod +x /usr/sbin/chameleon_cli
}


# Wi-Fi Package
function common_nettools() {
	install_dependencies "iproute2 hostapd dnsmasq"
	echo apt-fast macchanger/automatically_run  boolean false | debconf-set-selections
	installfromnet "apt-fast" "install" "-y" "-q" "macchanger"
	echo apt-fast wireshark-common/install-setuid boolean true | debconf-set-selections
	installfromnet "apt-fast" "install" "-y" "-q" "tshark"
}

function reaver_soft_install() {
	goodecho "[+] Installing reaver"
	install_dependencies "reaver"
}

function aircrack_soft_install() {
    if [[ "$(uname -m)" == "x86_64" || "$(uname -m)" == "amd64" ]]; then
        goodecho "[+] Installing aircrack-ng"
        install_dependencies "aircrack-ng"
    else
        aircrack_soft_installfromsource
    fi
}

function aircrack_soft_installfromsource() {
    goodecho "[+] Installing aircrack-ng from sources"
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty
    install_dependencies "build-essential autoconf automake libtool pkg-config libnl-3-dev libnl-genl-3-dev libssl-dev ethtool shtool rfkill zlib1g-dev libpcap-dev libsqlite3-dev libpcre2-dev libhwloc-dev libcmocka-dev hostapd wpasupplicant tcpdump screen iw usbutils expect"
    gitinstall "https://github.com/aircrack-ng/aircrack-ng.git" "aircrack_soft_installfromsource"
    cd aircrack-ng
    ./autogen.sh
    ./configure
    make -j$(nproc) && make install
}

function bully_soft_install() {
    if [[ "$(uname -m)" == "x86_64" || "$(uname -m)" == "amd64" ]]; then
        goodecho "[+] Installing bully"
        install_dependencies "bully"
    else
        bully_soft_installfromsource
    fi
}

function bully_soft_installfromsource() {
    goodecho "[+] Installing bully from sources"
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty
    gitinstall "https://github.com/aanarchyy/bully.git" "bully_soft_installfromsource"
    cd bully/src
    make -j$(nproc) && make install
}

function mdk4_soft_installfromsource() {
    goodecho "[+] Installing mdk4 from sources"
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty
    install_dependencies "pkg-config libnl-3-dev libnl-genl-3-dev libpcap-dev"
    gitinstall "https://github.com/aircrack-ng/mdk4.git" "mdk4_soft_installfromsource"
    cd mdk4
    make -j$(nproc) && make install
}

function wifipumpkin3_soft_install() {
    goodecho "[+] Installing wifipumpkin3"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    cd /rftools/wifi
    install_dependencies "python3-dev libssl-dev libffi-dev build-essential python3"
    ARCH=$(uname -m)
    if [ "$ARCH" = "aarch64" ]; then
        goodecho "[+] ARM64: installing PyQt5 from system packages (no Linux aarch64 wheel exists on PyPI)"
        install_dependencies "python3-pyqt5 python3-pyqt5.qtwebengine python3-pyqt5.qtwebsockets"
    fi
    gitinstall "https://github.com/P0cL4bs/wifipumpkin3.git" "wifipumpkin3_soft_install"
    cd wifipumpkin3
    which uv || curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.cargo/bin:$PATH"
    if [ "$ARCH" = "aarch64" ]; then
        # System-site-packages lets the venv see apt-installed PyQt5
        uv venv --system-site-packages /rftools/wifi/wifipumpkin3/.venv
        # Patch out PyQt5 from deps so uv doesn't try to pull it from PyPI
        sed -i 's/PyQt5==5\.15\.2/PyQt5>=5.15.0/g' setup.py 2>/dev/null || true
        sed -i 's/PyQt5==5\.15\.2/PyQt5>=5.15.0/g' requirements.txt 2>/dev/null || true
        sed -i 's/pyqt5==5\.15\.2/PyQt5>=5.15.0/gi' setup.cfg 2>/dev/null || true
        uv pip install --python /rftools/wifi/wifipumpkin3/.venv/bin/python \
            --no-build-isolation \
            --no-deps \
            .
        # Install remaining deps excluding PyQt5 manually
        uv pip install --python /rftools/wifi/wifipumpkin3/.venv/bin/python \
            dnslib twisted scapy cryptography netifaces dhcplib urwid setuptools
    else
        uv venv /rftools/wifi/wifipumpkin3/.venv
        uv pip install --python /rftools/wifi/wifipumpkin3/.venv/bin/python .
    fi
    uv pip install --python /rftools/wifi/wifipumpkin3/.venv/bin/python setuptools
    ln -sf /rftools/wifi/wifipumpkin3/.venv/bin/captiveflask /usr/sbin/captiveflask
    ln -sf /rftools/wifi/wifipumpkin3/.venv/bin/evilqr3 /usr/sbin/evilqr3
    ln -sf /rftools/wifi/wifipumpkin3/.venv/bin/phishkin3 /usr/sbin/phishkin3
    ln -sf /rftools/wifi/wifipumpkin3/.venv/bin/sslstrip3 /usr/sbin/sslstrip3
    ln -sf /rftools/wifi/wifipumpkin3/.venv/bin/wifipumpkin3 /usr/sbin/wifipumpkin3
}

function pixiewps_soft_install() {
	goodecho "[+] Installing pixiewps"
	install_dependencies "pixiewps"
}

function hcxdumptool_soft_install() {
	goodecho "[+] Installing hcxdumptool"
	install_dependencies "hcxdumptool"
}

function hcxtools_soft_install() {
	goodecho "[+] Installing hcxtools"
	[ -d /rftools/wifi ] || mkdir -p /rftools/wifi
	cd /rftools/wifi
	gitinstall "https://github.com/ZerBea/hcxtools.git" "hcxtools_soft_install"
	cd hcxtools
	make -j$(nproc)
	make install
	ln -s /usr/bin/hcxpcapngtool /usr/bin/hcxpcaptool
}

function mdk3_soft_install() {
	goodecho "[+] Installing mdk3"
	install_dependencies "mdk3"
}

function wpa3_dragonslayer_soft_install() {
	goodecho "[+] Installing dragonslayer"
	[ -d /rftools/wifi/wpa3 ] || mkdir -p /rftools/wifi/wpa3
	cd /rftools/wifi/wpa3
	install_dependencies "libnl-3-dev libnl-genl-3-dev pkg-config libssl-dev net-tools git libdbus-1-dev"
	gitinstall "https://github.com/vanhoefm/dragonslayer.git" "wpa3_dragonslayer_soft_install"
	cd dragonslayer
	cd dragonslayer
	./build.sh
}

function wpa3_dragonforce_soft_install() {
	goodecho "[+] Installing dragonforce"
	[ -d /rftools/wifi/wpa3 ] || mkdir -p /rftools/wifi/wpa3
	cd /rftools/wifi/wpa3
	gitinstall "https://github.com/FlUxIuS/dragonforce.git" "wpa3_dragonforce_soft_install"
	cd dragonforce
	./build.sh
}

function wpa3_dragondrain_and_time_soft_install() {
	goodecho "[+] Installing dragondrain-and-time"
	[ -d /rftools/wifi/wpa3 ] || mkdir -p /rftools/wifi/wpa3
	cd /rftools/wifi/wpa3
	install_dependencies "autoconf automake libtool shtool libssl-dev pkg-config"
	gitinstall "https://github.com/vanhoefm/dragondrain-and-time.git" "wpa3_dragondrain_and_time_soft_install"
	cd dragondrain-and-time
	autoreconf -i
	CFLAGS="$CFLAGS -fcommon" ./configure
	make -j$(nproc)
}

function wpa3_wacker_soft_install() {
	goodecho "[+] Installing Wacker WPA3"
	[ -d /rftools/wifi/wpa3 ] || mkdir -p /rftools/wifi/wpa3
	cd /rftools/wifi/wpa3
	gitinstall "https://github.com/blunderbuss-wctf/wacker.git" "wpa3_wacker_soft_install"
	cd wacker
	install_dependencies "pkg-config libnl-3-dev gcc libssl-dev libnl-genl-3-dev"
	cp defconfig wpa_supplicant-2.10/wpa_supplicant/.config
	git apply wpa_supplicant.patch
	cd wpa_supplicant-2.10/wpa_supplicant
	make -j$(nproc)
}

function Pyrit_soft_install() { #TODO: tofix for total Python3 support
	goodecho "[+] Installing Pyrit"
	[ -d /rftools/wifi ] || mkdir -p /rftools/wifi
	cd /rftools/wifi
	pip3install "psycopg2-binary"
	install_dependencies "scapy"
	gitinstall "https://github.com/JPaulMora/Pyrit.git" "Pyrit_soft_install"
	cd Pyrit
	pip3install .
}

function eaphammer_soft_install() {
	goodecho "[+] Installing eaphammer"
	[ -d /rftools/wifi ] || mkdir -p /rftools/wifi
	cd /rftools/wifi
	gitinstall "https://github.com/s0lst1c3/eaphammer.git" "eaphammer_soft_install"
    install_dependencies "libnl-3-dev libnl-genl-3-dev libnl-route-3-dev libssl-dev libsqlite3-dev pkg-config build-essential"
	cd eaphammer/
	./ubuntu-unattended-setup
	pip3install -r pip.req
}

function fluxion_soft_install() {
    goodecho "[+] Installing Fluxion"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    cd /rftools/wifi
    gitinstall "https://github.com/FluxionNetwork/fluxion.git" "fluxion_soft_install"
    install_dependencies "bc cowpatty dsniff php-cgi psmisc"
    cd fluxion
}

function airgeddon_soft_install() { # TODO: still hostapd-wpe missing
	goodecho "[+] Installing airgeddon"
	[ -d /rftools/wifi ] || mkdir -p /rftools/wifi
	cd /rftools/wifi
	gitinstall "https://github.com/v1s1t0r1sh3r3/airgeddon.git" "airgeddon_soft_install"
	cd airgeddon/
	install_dependencies "crunch mdk4 isc-dhcp-server hostapd lighttpd hashcat ettercap-text-only john"
	goodecho "[+] Installing pluggins for airgeddon"
	# Create a wrapper script
	cat > /usr/local/sbin/airgeddon << 'EOF'
#!/bin/bash
cd /rftools/wifi/airgeddon
exec ./airgeddon.sh "$@"
EOF
    chmod +x /usr/local/sbin/airgeddon
	gitinstall "https://github.com/OscarAkaElvis/airgeddon-plugins.git" "airgeddon_soft_install"
	cp -R airgeddon-plugins/wpa3_online_attack/* plugins/
	cp -R airgeddon-plugins/allchars_captiveportal/* plugins/
	cp -R airgeddon-plugins/realtek_chipset_fixer/* plugins/
}

function wifite2_soft_install () {
	goodecho "[+] Installing wifite2"
	[ -d /rftools/wifi ] || mkdir -p /rftools/wifi
	cd /rftools/wifi
	# derv82/wifite2 is frozen since 2018; kimocoder's fork is the maintained one
	gitinstall "https://github.com/kimocoder/wifite2.git" "wifite2_soft_install" || return 0
	pipx_install_tool "wifite2" "/rftools/wifi/wifite2" "wifite"
	# pipx leaves the bundled wordlist behind; put it where wifite looks by default
	mkdir -p /usr/local/share/dict/wordlists
	cp wifite2/wordlists/*.txt /usr/local/share/dict/wordlists/
}

function wifit3_soft_install () {
	goodecho "[+] Installing wifit3"
	# libusb-package (hard dependency) only ships x86_64/aarch64 wheels and no sdist
	ARCH=$(uname -m)
	if [[ "$ARCH" != "x86_64" && "$ARCH" != "aarch64" ]]; then
		record_build_failure "pip" "wifit3" "libusb-package has no wheel for $ARCH"
		return 0
	fi
	pipx_install_tool "wifit3" "git+https://github.com/derv82/wifit3.git" "wifit3"
}

function roguehostapd_soft_install () {
	goodecho "[+] Installing roguehostapd"
	[ -d /rftools/wifi ] || mkdir -p /rftools/wifi
	cd /rftools/wifi
	gitinstall "https://github.com/FlUxIuS/roguehostapd.git" "roguehostapd_soft_install"
	cd roguehostapd
	python3 setup.py install
}

function wifiphisher_soft_install () {
	goodecho "[+] Installing wifiphisher"
	[ -d /rftools/wifi ] || mkdir -p /rftools/wifi
	cd /rftools/wifi
	gitinstall "https://github.com/wifiphisher/wifiphisher.git" "wifiphisher_soft_install"
	cd wifiphisher
	python3 setup.py install
	pip3install "pyric tornado"
}

function hostapdmana_soft_install () {
	goodecho "[+] Installing hostapd-mana"
	install_dependencies "build-essential git libnl-genl-3-dev libssl-dev"
	[ -d /rftools/wifi ] || mkdir -p /rftools/wifi
	cd /rftools/wifi
	gitinstall "https://github.com/FlUxIuS/hostapd-mana.git" "hostapdmana_soft_install"
	cd hostapd-mana
	make -C hostapd
	ln -s $(pwd)/hostapd/hostapd /usr/local/bin/hostapd-mana
}

function hostapdwpe_soft_install () {
    goodecho "[+] Installing hostapd-wpe"
    install_dependencies "build-essential wget git libnl-genl-3-dev libnl-3-dev libssl-dev libsqlite3-dev pkg-config"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    cd /rftools/wifi

    # Newest hostapd that aircrack-ng has a WPE patch for (the patch is what makes it
    # hostapd-wpe); known-good otherwise.
    local HOSTAPD_VERSION="2.11" hv_latest
    hv_latest=$(curl -fsSL --max-time 30 https://w1.fi/releases/ 2>/dev/null \
        | grep -oE 'hostapd-[0-9]+\.[0-9]+(\.[0-9]+)?\.tar\.gz' | grep -oE '[0-9]+(\.[0-9]+)+' | sort -V | tail -n1 || true)
    HOSTAPD_VERSION=$(pick_version hostapd "$hv_latest" "$HOSTAPD_VERSION" \
        "https://raw.githubusercontent.com/aircrack-ng/aircrack-ng/master/patches/wpe/hostapd-wpe/hostapd-@V@-wpe.patch" \
        "https://w1.fi/releases/hostapd-@V@.tar.gz")
    wget "https://raw.githubusercontent.com/aircrack-ng/aircrack-ng/master/patches/wpe/hostapd-wpe/hostapd-${HOSTAPD_VERSION}-wpe.patch"
    wget "https://w1.fi/releases/hostapd-${HOSTAPD_VERSION}.tar.gz"
    tar -zxf "hostapd-${HOSTAPD_VERSION}.tar.gz"
    cd "hostapd-${HOSTAPD_VERSION}"

    # -f = non-interactive (no prompts), --forward = skip already-applied hunks
    patch -p1 -f --forward < "../hostapd-${HOSTAPD_VERSION}-wpe.patch" || true

    cd hostapd
    if make -j"$(nproc)"; then
        ln -sf $(pwd)/hostapd-wpe /usr/local/bin/hostapd-wpe
        ln -sf $(pwd)/hostapd-wpe.conf /etc/hostapd-wpe.conf
    else
        record_build_failure "build" "hostapd-wpe" "patched hostapd build failed"
    fi
    return 0
}

function sparrowwifi_sdr_soft_install() {
    goodecho "[+] Installing sparrow-wifi with SDR support"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    cd /rftools/wifi

    # System Qt5 packages.
    # (Dropped python3-sip-dev: it no longer exists on resolute -- "Unable to locate
    # package" -- and sparrow-wifi doesn't need it. It's a run-in-place app that only
    # imports PyQt5 at runtime; PyQt5 comes prebuilt from python3-pyqt5/.qtchart/.qsci
    # and the SIP runtime lib is pulled in as their dependency. The -dev SIP package
    # only matters for *building* bindings, which this app never does.)
    install_dependencies "python3-pyqt5 \
        python3-pyqt5.qtchart \
        python3-pyqt5.qtsvg \
        python3-pyqt5.qsci \
        libqt5charts5 \
        qt5-qmake \
        qtbase5-dev \
        pyqt5-dev \
        pyqt5-dev-tools \
        python3-pip \
        python3-tk \
        python3-setuptools \
        gpsd \
        gpsd-clients"

    gitinstall "https://github.com/ghostop14/sparrow-wifi.git" "sparrowwifi_sdr_soft_install"
    cd sparrow-wifi

    grep -v -i "pyqt\|pyqtchart\|sip" requirements.txt | \
        pip3 install -r /dev/stdin --break-system-packages

    pip3install "gps3 dronekit python-dateutil matplotlib"

    pip3install "manuf"
    pip3 install --upgrade manuf --break-system-packages
}

function krackattacks_script_soft_install () {
	[ -d /rftools/wifi ] || mkdir -p /rftools/wifi
	cd /rftools/wifi
	install_dependencies "libnl-3-dev libnl-genl-3-dev pkg-config libssl-dev net-tools git sysfsutils python3-venv iw"
	goodecho "[+] Cloning and installing krackattacks-scripts"
	gitinstall "https://github.com/vanhoefm/krackattacks-scripts.git" "krackattacks-scripts.git"
	cd krackattacks-scripts/krackattack
	./build.sh
	./pysetup.sh
}

function fernwificracker_soft_install() {
    goodecho "[+] Installing Fern WiFi Cracker"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    cd /rftools/wifi
    install_dependencies "aircrack-ng"
    gitinstall "https://github.com/savio-code/fern-wifi-cracker.git" "fernwificracker_soft_install"
    cd fern-wifi-cracker
    cd Fern-Wifi-Cracker

    # Create wrapper script
    cat > /usr/sbin/Fern-Wifi-Cracker << 'EOF'
#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FERN_DIR="/rftools/wifi/fern-wifi-cracker/Fern-Wifi-Cracker"

# Change to the Fern directory and execute
cd "$FERN_DIR"
exec python3 execute.py "$@"
EOF

    # Make wrapper executable
    chmod +x /usr/sbin/Fern-Wifi-Cracker
    goodecho "[+] Fern WiFi Cracker wrapper installed"
}

function airgorah_soft_install() {
    # Airgorah: GTK4 Wi-Fi auditing GUI (scan, deauth, handshake/PMKID capture,
    # cracking). Since 0.9.0 the GUI drives a separate privileged airgorah-agent
    # that must sit in the same directory as the GUI binary, so both workspace
    # crates are installed side by side. Run as root (as in RF-Swift) the GUI
    # starts the agent directly, without pkexec (X11 only, not Wayland).
    goodecho "[+] Installing airgorah"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    cd /rftools/wifi
    # Required at runtime: iw, ip, macchanger, xterm (corebuild); aircrack-ng and crunch are optional
    install_dependencies "libgtk-4-1 dbus-x11 wireshark-common iproute2 iw mdk4 crunch macchanger"
    install_dependencies "dbus build-essential pkg-config libgtk-4-dev libglib2.0-dev"
    gitinstall "https://github.com/martin-olivier/airgorah.git" "airgorah_soft_install" || return 0
    if ! command -v cargo > /dev/null 2>&1; then
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
        . "/root/.cargo/env"
    fi
    # Pre-0.9 images installed the GUI alone into ~/.cargo/bin, which is first in
    # PATH and would shadow the new install (and has no agent next to it)
    cargo uninstall airgorah > /dev/null 2>&1 || true
    cd /rftools/wifi/airgorah
    local tdir crate
    # Shared target dir: the agent reuses airgorah-common built for the GUI
    tdir=$(mktemp -d)
    for crate in gui agent; do
        CARGO_TARGET_DIR="$tdir" cargo install --locked --force --root /usr/local --path "crates/$crate" \
            || CARGO_TARGET_DIR="$tdir" cargo install --force --root /usr/local --path "crates/$crate" \
            || record_build_failure "build" "airgorah-$crate" "cargo install failed"
    done
    rm -rf "$tdir"
    return 0
}

function macstealer_soft_install() {
    goodecho "[+] Installing MacStealer"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    install_dependencies "libnl-3-dev libnl-genl-3-dev libnl-route-3-dev libssl-dev libdbus-1-dev pkg-config build-essential net-tools aircrack-ng rfkill"
    cd /rftools/wifi
    gitinstall "https://github.com/vanhoefm/macstealer.git" "macstealer_soft_install"
    cd macstealer/research
    ./build.sh
    ./pysetup.sh
    # Create wrapper script
    cat <<'EOF' > /usr/local/bin/macstealer
#!/bin/bash
cd /rftools/wifi/macstealer/research
source venv/bin/activate
python3 /rftools/wifi/macstealer/research/macstealer.py "$@"
EOF
    chmod +x /usr/local/bin/macstealer
}

function mdk4_soft_install() {
    goodecho "[+] Installing mdk4"
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty
    ARCH=$(uname -m)
    if [ "$ARCH" = "aarch64" ] || [ "$ARCH" = "arm64" ]; then
        # No arm64 package available, build from source
        install_dependencies "libpcap-dev libnl-3-dev libnl-genl-3-dev build-essential"
        gitinstall "https://github.com/aircrack-ng/mdk4" "mdk4_soft_install"
        cd mdk4
        make -j"$(nproc)"
        make install
    fi
}

## Other softs

function whad_soft_install () {
	goodecho "[+] Installing WHAD from PIP"
	pipx install "whad"
    pipx ensurepath
}

function rfquak_soft_install () {
	# RFQuack pins its Python dependencies, PlatformIO included, for Python ^3.10 in
	# requirements.pip (with hashes). Those 2022 pins do not install on the image's
	# Python 3.14 (PyYAML 6.0 has no wheel there and its sdist fails with Cython 3:
	# "'build_ext' object has no attribute 'cython_sources'"), which also left `pio`
	# missing for the firmware build. Use a uv-managed Python 3.10 in a private venv,
	# like mirage: the client (`rfq`, `rq`) and PlatformIO both live there.
	goodecho "[+] Installing RFQuack"
	local venv=/opt/rfquack-env
	if ! uv python install 3.10; then
		record_build_failure "python" "RFQuack" "uv python install 3.10 failed"
		return 0
	fi
	[ -d /rftools ] || mkdir -p /rftools
	cd /rftools
	if [ ! -d RFQuack ] && ! installfromnet git clone --recursive https://github.com/rfquack/RFQuack; then
		record_build_failure "net" "RFQuack" "git clone failed"
		return 0
	fi
	cd RFQuack
	if ! uv venv --clear --seed --python 3.10 "$venv" \
		|| ! uv pip install --python "$venv/bin/python" -r requirements.pip \
		|| ! uv pip install --python "$venv/bin/python" --no-deps .; then
		record_build_failure "pip" "RFQuack" "client or PlatformIO install failed (Python 3.10 venv)"
		return 0
	fi
	local cmd
	for cmd in rfq rq; do
		ln -sf "$venv/bin/$cmd" "/usr/local/bin/$cmd"
	done
	# Firmware image (PlatformIO fetches the board toolchain on the first build)
	PATH="$venv/bin:$PATH" make clean build || record_build_failure "build" "RFQuack" "firmware build failed"
	return 0
}

function artemis_soft_install () {
    # AresValley Artemis: radio-signal identification database and app (SIGINT reference).
    # Command: `Artemis`. Not Stanford Trinity's ARTEMIS red-team agent, which is
    # `artemis-redteam` in the llm image.
    # Check system architecture
    ARCH=$(uname -m)
    if [[ "$ARCH" != "x86_64" && "$ARCH" != "amd64" && "$ARCH" != "aarch64" && "$ARCH" != "arm64" ]]; then
        echo "[-] Unsupported architecture: $ARCH"
        exit 0
    fi

    install_dependencies "libxcb-cursor-dev"

    goodecho "[+] Installing Artemis"
    [ -d /rftools/docs ] || mkdir -p /rftools/docs
    cd /rftools/docs
    gitinstall "https://github.com/AresValley/Artemis.git" "artemis_soft_install"
    cd Artemis
    # Official install flow (https://aresvalley.github.io/Artemis/run_from_source/):
    # Artemis is a uv project (pyproject.toml + uv.lock); `uv sync` sets up the
    # venv with pinned deps and `uv run python -m artemis` launches the app.
    which uv || curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
    goodecho "[+] Installing Artemis dependencies with uv sync"
    # uv.lock already pins every version and hash: keep upstream's lock, no release-age limit
    env -u UV_EXCLUDE_NEWER uv sync
    cat > /usr/sbin/Artemis <<'EOF'
#!/bin/bash
export PATH="/root/.local/bin:/root/.cargo/bin:$PATH"
cd /rftools/docs/Artemis
exec uv run python -m artemis "$@"
EOF
    chmod +x /usr/sbin/Artemis
    goodecho "[+] Artemis (AresValley signal identification) installed: run 'Artemis'."
}

function airsnitch_soft_install() {
    goodecho "[+] Installing AirSnitch"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    cd /rftools/wifi
    install_dependencies "libnl-3-dev libnl-genl-3-dev libnl-route-3-dev libssl-dev libdbus-1-dev pkg-config build-essential net-tools python3-venv aircrack-ng rfkill git dnsmasq tcpreplay macchanger"
    gitinstall "https://github.com/vanhoefm/airsnitch.git" "airsnitch_soft_install"
    cd airsnitch
    # Compile modified hostap
    bash setup.sh
    cd airsnitch/research
    bash build.sh
    bash pysetup.sh
    goodecho "[+] AirSnitch installed. Use 'airsnitch' wrapper to run."
}

# ---------------------------------------------------------------------------
# Wi-Fi: WPA-Enterprise tooling
# ---------------------------------------------------------------------------
function wpa_sycophant_soft_install() {
    goodecho "[+] Installing wpa_sycophant (EAP relay client, pairs with hostapd-mana's enable_sycophant)"
    install_dependencies "build-essential pkg-config libnl-3-dev libnl-genl-3-dev libnl-route-3-dev libssl-dev libdbus-1-dev libreadline-dev"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    cd /rftools/wifi
    gitinstall "https://github.com/sensepost/wpa_sycophant.git" "wpa_sycophant_soft_install" || true
    if [ -d wpa_sycophant ] && make -C wpa_sycophant/wpa_supplicant -j"$(nproc)"; then
        cat > /usr/local/bin/wpa_sycophant <<'WRAP'
#!/bin/bash
cd /rftools/wifi/wpa_sycophant && exec ./wpa_sycophant.sh "$@"
WRAP
        chmod +x /usr/local/bin/wpa_sycophant
    else
        record_build_failure "build" "wpa_sycophant" "modified wpa_supplicant build failed"
    fi
    return 0
}

function eap_buster_soft_install() {
    goodecho "[+] Installing EAP_buster (lists the EAP methods a WPA-Enterprise network accepts)"
    install_dependencies "wpasupplicant"
    [ -d /rftools/wifi ] || mkdir -p /rftools/wifi
    cd /rftools/wifi
    gitinstall "https://github.com/blackarrowsec/EAP_buster.git" "eap_buster_soft_install" || true
    if [ -f EAP_buster/EAP_buster.sh ]; then
        chmod +x EAP_buster/EAP_buster.sh
        cat > /usr/local/bin/EAP_buster <<'WRAP'
#!/bin/bash
cd /rftools/wifi/EAP_buster && exec ./EAP_buster.sh "$@"
WRAP
        chmod +x /usr/local/bin/EAP_buster
    else
        record_build_failure "git" "EAP_buster" "clone failed"
    fi
    return 0
}

# ---------------------------------------------------------------------------
# Bluetooth
# ---------------------------------------------------------------------------
function crackle_soft_install() {
    goodecho "[+] Installing crackle (BLE legacy pairing key recovery)"
    install_dependencies "build-essential git libpcap-dev"
    [ -d /rftools/bluetooth ] || mkdir -p /rftools/bluetooth
    cd /rftools/bluetooth
    gitinstall "https://github.com/mikeryan/crackle.git" "crackle_soft_install" || true
    if [ -d crackle ] && make -C crackle && make -C crackle install; then
        goodecho "[+] crackle installed"
    else
        record_build_failure "build" "crackle" "make failed"
    fi
    return 0
}

function sweyntooth_soft_install() {
    goodecho "[+] Staging SweynTooth BLE test suite (needs an nRF52840 dongle flashed with the bundled firmware)"
    install_dependencies "python3-venv python3-dev build-essential"
    [ -d /rftools/bluetooth/exploits ] || mkdir -p /rftools/bluetooth/exploits
    cd /rftools/bluetooth/exploits
    gitinstall "https://github.com/Matheus-Garbelini/sweyntooth_bluetooth_low_energy_attacks.git" "sweyntooth_soft_install" || true
    if [ -d sweyntooth_bluetooth_low_energy_attacks ]; then
        cd sweyntooth_bluetooth_low_energy_attacks
        python3 -m venv .venv
        rfswift_pip ./.venv/bin/python install -r requirements.txt \
            || record_build_failure "pip" "sweyntooth" "requirements install failed"
        # BLESMPServer (libs/smp_server), the C++ SMP extension esp32_hci_desync.py imports, built
        # into the venv. Upstream's install script calls `make build`, a target its Makefile does not
        # have, and its `make install` runs whatever `python` is first on PATH.
        installfromnet rfswift_pip ./.venv/bin/python install ./libs/smp_server \
            && ./.venv/bin/python -c 'import BLESMPServer' \
            || record_build_failure "build" "sweyntooth smp_server" "BLESMPServer build failed"
        rm -rf libs/smp_server/build libs/smp_server/*.egg-info
        goodecho "[+] SweynTooth staged in $(pwd): ./.venv/bin/python <test>.py <serial port> <target address>"
    else
        record_build_failure "git" "sweyntooth" "clone failed"
    fi
    return 0
}

# ---------------------------------------------------------------------------
# RFID / NFC / smartcards
# ---------------------------------------------------------------------------
function mfoc_hardnested_soft_install() {
    goodecho "[+] Installing mfoc-hardnested"
    install_dependencies "build-essential autoconf autoconf-archive automake libtool pkg-config libnfc-dev liblzma-dev git"
    [ -d /rftools/rfid ] || mkdir -p /rftools/rfid
    cd /rftools/rfid
    gitinstall "https://github.com/nfc-tools/mfoc-hardnested.git" "mfoc_hardnested_soft_install" || true
    if [ -d mfoc-hardnested ] && ( cd mfoc-hardnested && autoreconf -vis && ./configure && make -j"$(nproc)" && make install ); then
        goodecho "[+] mfoc-hardnested installed"
    else
        record_build_failure "build" "mfoc-hardnested" "autotools build failed"
    fi
    return 0
}

function smartcard_tools_soft_install() {
    goodecho "[+] Installing PC/SC tools and GlobalPlatformPro (gp)"
    install_dependencies "pcscd pcsc-tools libpcsclite-dev libccid default-jre-headless"
    [ -d /rftools/rfid/gp ] || mkdir -p /rftools/rfid/gp
    if installfromnet wget -q -O /rftools/rfid/gp/gp.jar "https://github.com/martinpaljak/GlobalPlatformPro/releases/latest/download/gp.jar"; then
        cat > /usr/local/bin/gp <<'WRAP'
#!/bin/bash
exec java -jar /rftools/rfid/gp/gp.jar "$@"
WRAP
        chmod +x /usr/local/bin/gp
    else
        record_build_failure "download" "GlobalPlatformPro" "gp.jar download failed"
    fi
    return 0
}

function flipper_zero_soft_install() {
    goodecho "[+] Installing ufbt and qFlipper (Flipper Zero)"
    pipx_install_tool "ufbt" "ufbt" "ufbt"
    local QFLIPPER_VERSION="1.3.3"
    if [ "$(uname -m)" != "x86_64" ]; then
        goodecho "[!] qFlipper's AppImage is only published for x86_64; skipping it on $(uname -m)"
        return 0
    fi
    # known-good above; the build takes the newest GitHub release (AppImage comes from Flipper's CDN)
    QFLIPPER_VERSION=$(latest_release_version flipperdevices/qFlipper "$QFLIPPER_VERSION" \
        "https://update.flipperzero.one/builds/qFlipper/@V@/qFlipper-x86_64-@V@.AppImage")
    [ -d /rftools/rfid/qFlipper ] || mkdir -p /rftools/rfid/qFlipper
    cd /rftools/rfid/qFlipper
    # Extracted rather than run as an AppImage: no FUSE in containers
    if installfromnet wget -q -O qFlipper.AppImage "https://update.flipperzero.one/builds/qFlipper/${QFLIPPER_VERSION}/qFlipper-x86_64-${QFLIPPER_VERSION}.AppImage" \
        && chmod +x qFlipper.AppImage && ./qFlipper.AppImage --appimage-extract > /dev/null && [ -x squashfs-root/AppRun ]; then
        rm -f qFlipper.AppImage
        cat > /usr/local/bin/qFlipper <<'WRAP'
#!/bin/bash
exec /rftools/rfid/qFlipper/squashfs-root/AppRun "$@"
WRAP
        chmod +x /usr/local/bin/qFlipper
    else
        record_build_failure "download" "qFlipper" "AppImage download/extract failed"
    fi
    return 0
}

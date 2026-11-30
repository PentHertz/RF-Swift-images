#!/bin/bash

function dsview_install() {
    goodecho "[+] Installing DSView"
    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64)  DEB_ARCH="amd64" ;;
        aarch64) DEB_ARCH="arm64" ;;
        riscv64) DEB_ARCH="riscv64" ;;
        *)
            criticalecho-noexit "[-] DSView: unsupported architecture $ARCH, skipping"
            return 0
            ;;
    esac
    DSVIEW_VERSION="1.3.4"  # known-good; the build takes the newest PentHertz/DSView release
    DSVIEW_VERSION=$(latest_release_version PentHertz/DSView "$DSVIEW_VERSION" \
        "https://github.com/PentHertz/DSView/releases/download/v@V@/dsview_@V@-1_${DEB_ARCH}.deb")
    DEB_NAME="dsview_${DSVIEW_VERSION}-1_${DEB_ARCH}.deb"
    DEB_URL="https://github.com/PentHertz/DSView/releases/download/v${DSVIEW_VERSION}/${DEB_NAME}"
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty
    installfromnet "wget" "${DEB_URL}"
    dpkg -i "${DEB_NAME}" || apt-get install -f -y
    rm -f "${DEB_NAME}"
}

function dsview_install_fromsources() {
    goodecho "[+] Installing DSView for DSLogic"
    install_dependencies "libfftw3-dev"
    ldconfig
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    installfromnet "git" "clone" "https://github.com/DreamSourceLab/DSView.git"
    cd DSView
    mkdir build
    cd build
    cmake ..
    make -j$(nproc)
    make install
}

function avrdude_install() {
	goodecho "[+] Installing AVRDude"
	install_dependencies "avrdude avrdude-doc"
}

function dfu_util_install() {
    goodecho "[+] Installing dfu-util"
    install_dependencies "dfu-util"
}

function flashrom_install() {
    goodecho "[+] Installing flashrom"
    install_dependencies "meson pciutils usbutils libpci-dev libusb-dev libftdi1 libftdi-dev zlib1g-dev subversion libusb-1.0-0-dev"
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    installfromnet "git" "clone" "https://github.com/flashrom/flashrom.git"
    cd flashrom
    meson setup builddir
    meson compile -C builddir
    meson install -C builddir
}

function pulseview_install_fromsources() {
    goodecho "[+] Installing Sigrok pulseview"
    install_dependencies "sdcc libzip-dev libglibmm-2.4-dev libieee1284-3-dev libnettle8"
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    git clone https://github.com/FlUxIuS/sigrok-util.git
    cd sigrok-util/cross-compile/linux
    
    # Patch to skip libsigrokdecode tests on ARM64 (known issue)
    if [ "$(uname -m)" = "aarch64" ]; then
        goodecho "[*] Patching libsigrokdecode build for ARM64"
        # Find and replace the make check line specifically in the libsigrokdecode section
        sed -i '/libsigrokdecode/,/^[[:space:]]*$/s/make check/make check || true/' sigrok-cross-linux
    fi
    
    ./sigrok-cross-linux
}

function pulseview_install() {
    goodecho "[+] Installing PulseView (sigrok stack)"
    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64)  DEB_ARCH="amd64" ;;
        aarch64) DEB_ARCH="arm64" ;;
        riscv64) DEB_ARCH="riscv64" ;;
        *)
            criticalecho-noexit "[-] PulseView: unsupported architecture $ARCH, skipping"
            return 0
            ;;
    esac
    PULSEVIEW_VERSION="0.4.4"  # known-good; the build takes the newest PentHertz/pulseview release
    PULSEVIEW_VERSION=$(latest_release_version PentHertz/pulseview "$PULSEVIEW_VERSION" \
        "https://github.com/PentHertz/pulseview/releases/download/v@V@/sigrok-pulseview_@V@-1_${DEB_ARCH}.deb")
    DEB_NAME="sigrok-pulseview_${PULSEVIEW_VERSION}-1_${DEB_ARCH}.deb"
    DEB_URL="https://github.com/PentHertz/pulseview/releases/download/v${PULSEVIEW_VERSION}/${DEB_NAME}"
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
    cd /root/thirdparty
    installfromnet "wget" "${DEB_URL}"
    dpkg -i "${DEB_NAME}" || apt-get install -f -y
    udevadm control --reload-rules && udevadm trigger
    rm -f "${DEB_NAME}"
}

function openocd_install() {
    goodecho "[+] Installing Sigrok OpenOCD"
    install_dependencies "libjaylink-dev libgpiod-dev libhidapi-dev libjim-dev"
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    git clone https://github.com/openocd-org/openocd.git
    cd openocd
    ./bootstrap
    ./configure \
      --enable-maintainer-mode \
      --enable-parport \
      --enable-parport-ppdev \
      --enable-parport-giveio \
      --enable-jtag_vpi \
      --enable-usb_blaster_libftdi \
      --enable-amtjtagaccel \
      --enable-ft2232_libftdi \
      --enable-ft2232_ftd2xx \
      --enable-ftdi \
      --enable-stlink \
      --enable-ti-icdi \
      --enable-ulink \
      --enable-osbdm \
      --enable-opendous \
      --enable-aice \
      --enable-usbprog \
      --enable-rlink \
      --enable-armjtagew \
      --enable-cmsis-dap \
      --enable-cmsis-dap-v2 \
      --enable-kitprog \
      --enable-usb-blaster-2 \
      --enable-presto_libftdi \
      --enable-openjtag_ftdi \
      --enable-jlink \
      --enable-buspirate \
      --enable-remote-bitbang \
      --enable-sysfsgpio \
      --enable-bcm2835gpio \
      --enable-imx_gpio \
      --enable-esp-usb-jtag \
      --enable-xlnx-pcie-xvc \
      --enable-linuxgpiod \
      --enable-dmem-adv \
      --enable-boundary-scan \
      --disable-werror
    make -j$(nproc)
    make install
}

function dsl2sigrok_install() {
    goodecho "[+] Installing dsl2sigrok"
    install_dependencies "libzip-dev"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    git clone https://github.com/FlUxIuS/dsl2sigrok.git
    cd dsl2sigrok
    gcc -Wall -Wextra -Werror -O3 -o dsl2sigrok main.c zip_helper.c -lm -lzip
    ln -s "$(pwd)/dsl2sigrok" /usr/bin/dsl2sigrok
}

function hydranfc_trace_plugin_install() {
    goodecho "[+] Installing HydraNFC trace plugin"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    git clone https://github.com/hydrabus/hydranfc_v2_sniffer_decoder.git
    # Link the decoder into whichever sigrok decoder dirs exist (DSView's 4DSL
    # path and/or the stock libsigrokdecode path); best-effort if neither present.
    local src; src="$(pwd)/hydranfc_v2_sniffer_decoder"
    local linked=0 d
    for d in /usr/share/libsigrokdecode4DSL/decoders /usr/share/libsigrokdecode/decoders; do
        [ -d "$d" ] && ln -sf "$src" "$d/" && linked=1
    done
    [ "$linked" -eq 1 ] || record_build_failure "build" "hydranfc-trace-plugin" "no sigrok decoder dir present to link into"
}

function arduino_ide_install() {
    ARCH=$(uname -m)
    if [ "$ARCH" != "x86_64" ] && [ "$ARCH" != "amd64" ]; then
        criticalecho-noexit "[!] Error: This script only supports x86_64/amd64 architecture."
        criticalecho-noexit "[!] Current architecture: $ARCH"
        exit 0
    fi
    
    goodecho "[+] Installing Arduino IDE for x86_64 with AppImage"
    IDE_VERSION="2.3.11"  # known-good; the build takes the newest release
    IDE_VERSION=$(latest_release_version arduino/arduino-ide "$IDE_VERSION" \
        "https://downloads.arduino.cc/arduino-ide/arduino-ide_@V@_Linux_64bit.AppImage")
    avrdude_install
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    mkdir -p Arduino
    cd Arduino
    install_dependencies "openjdk-11-jre libfuse2 libnss3 libsecret-1-0"
    wget "https://downloads.arduino.cc/arduino-ide/arduino-ide_${IDE_VERSION}_Linux_64bit.AppImage"
    chmod +x "arduino-ide_${IDE_VERSION}_Linux_64bit.AppImage"
    
    # Create launcher script in /usr/sbin/
    goodecho "[+] Creating launcher script at /usr/sbin/arduino"
    cat > /usr/sbin/arduino << EOL
#!/bin/bash
/hardware/Arduino/arduino-ide_${IDE_VERSION}_Linux_64bit.AppImage --no-sandbox "\$@"
EOL
    chmod +x /usr/sbin/arduino
    goodecho "[+] Installation complete. You can now run Arduino IDE with 'arduino' command."
}

function logic2_saleae_install() {
    goodecho "[+] Installing Logic 2 for Saleae"
    ARCH=$(uname -m)
    if [ "$ARCH" != "x86_64" ] && [ "$ARCH" != "amd64" ]; then
        criticalecho-noexit "[!] Error: This script only supports x86_64/amd64 architecture."
        criticalecho-noexit "[!] Current architecture: $ARCH"
        exit 0
    fi
    LOGIC_VERSION="2.4.49"
    install_dependencies "libfftw3-dev"
    # Electron runtime libraries Logic.bin links against (not bundled in the AppImage)
    install_dependencies "libnspr4 libnss3 libglib2.0-0t64 libatk1.0-0t64 libatk-bridge2.0-0t64 libatspi2.0-0t64 \
        libcups2t64 libdbus-1-3 libcairo2 libpango-1.0-0 libgtk-3-0t64 libx11-6 libxcomposite1 libxdamage1 \
        libxext6 libxfixes3 libxrandr2 libxcb1 libxkbcommon0 libgbm1 libexpat1 libudev1 libasound2t64"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    mkdir -p Saleae
    cd Saleae
    
    # Download the AppImage
    wget "https://downloads2.saleae.com/logic2/Logic-${LOGIC_VERSION}-linux-x64.AppImage"
    chmod +x "Logic-${LOGIC_VERSION}-linux-x64.AppImage"
    
    # Extract the AppImage to avoid needing FUSE in containers
    goodecho "[+] Extracting AppImage (avoiding FUSE requirement)..."
    ./Logic-${LOGIC_VERSION}-linux-x64.AppImage --appimage-extract
    if [ ! -x squashfs-root/AppRun ]; then
        record_build_failure "build" "Logic 2 (Saleae)" "AppImage extraction failed: squashfs-root/AppRun missing"
        return
    fi

    # Launch through the AppImage's AppRun, which resolves the binary from the
    # bundled .desktop entry (the layout moved from squashfs-root/Logic to
    # usr/lib/logic/ in 2.4.x), always with --no-sandbox
    cat > /usr/local/bin/Logic << 'EOF'
#!/bin/bash
exec /hardware/Saleae/squashfs-root/AppRun --no-sandbox "$@"
EOF
    chmod +x /usr/local/bin/Logic

    # Also keep the original command name for compatibility
    ln -sf /usr/local/bin/Logic /usr/local/bin/Logic-2-Saleae
    
    # Optional: Create additional convenience aliases
    ln -sf /usr/local/bin/Logic /usr/local/bin/logic
    ln -sf /usr/local/bin/Logic /usr/local/bin/logic2
    
    goodecho "[+] Logic 2 installed successfully!"
    goodecho "[+] You can now run it with: Logic (or logic, logic2)"
    goodecho "[+] The --no-sandbox flag is automatically applied"
}

function seergdb_install() {
    goodecho "[+] Installing SeerGDB GUI"
    install_dependencies "libqt6opengl6-dev libqt6charts6-dev libqt6svg6-dev libqt6opengl6-dev libqt6charts6-dev libqt6svg6-dev"
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    git clone https://github.com/epasveer/seer.git
    cd seer/src
    cd build
    cmake -DQTVERSION=QT6 ..
    make -j$(nproc) seergdb
    make install
    ln -s /usr/local/bin/seergdb /usr/bin/seergdb
}

function openFPGALoader_install() {
    goodecho "[+] Installing openFPGALoader"
    install_dependencies "libftdi1-dev"
    [ -d /root/thirdparty ] || mkdir /root/thirdparty
    cd /root/thirdparty
    cmake_clone_and_build "https://github.com/trabucayre/openFPGALoader.git" "build" "" "" "openFPGALoader_install"
}

# keystone-engine for mtkclient on aarch64: PyPI has wheels for x86 only, and its source release
# (0.9.2, 2020) sets a CMake policy CMake 4 removed (CMP0051 OLD), on every architecture. keystone's
# master builds with CMake 4 and GCC 15 since this commit ("Fix build compatibility with CMake 4,
# GCC 15, and MSVC"): the Python binding is built from it, bundled LLVM included.
KEYSTONE_PY_COMMIT="0d9567f08c0c23e8f604b2cad3d49450c93cfb40"   # master, 2026-07-18

function mtkclient_install() {
    ARCH=$(uname -m)

    case "$ARCH" in
        x86_64|amd64)
            goodecho "[+] Architecture: x86_64"
            goodecho "[+] Installing mtkclient for x86_64"
            ;;
        aarch64|arm64)
            goodecho "[+] Architecture: aarch64"
            goodecho "[+] Installing mtkclient for aarch64"
            ;;
        *)
            criticalecho-noexit "[-] Unsupported architecture: $ARCH"
            atuin_soft_fromsource_install
            exit 0
            ;;
    esac
    goodecho "[+] Installing mtkclient"
    install_dependencies "python3 git libusb-1.0-0 python3-pip libfuse2"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    gitinstall "https://github.com/bkerler/mtkclient.git" "mtkclient_install"
    cd mtkclient
    if [ "$ARCH" = "aarch64" ] || [ "$ARCH" = "arm64" ]; then
        # keystone-engine has no aarch64 wheel, and PyPI's source release does not build with
        # CMake 4: build it from keystone's git (KEYSTONE_PY_COMMIT), then install the other
        # requirements and mtkclient without re-resolving keystone-engine from PyPI. If the
        # build fails, mtkclient still runs, without its keystone (assembler) features.
        grep -ivE '^[[:space:]]*keystone-engine[[:space:]]*$' requirements.txt > /tmp/mtkclient-reqs.txt
        pip3install -r /tmp/mtkclient-reqs.txt
        rm -f /tmp/mtkclient-reqs.txt
        pip3install "git+https://github.com/keystone-engine/keystone.git@${KEYSTONE_PY_COMMIT}#subdirectory=bindings/python" \
            || record_build_failure "pip" "keystone-engine (mtkclient)" "source build from keystone ${KEYSTONE_PY_COMMIT:0:10} failed"
        pip3install --no-deps .
    else
        pip3install -r requirements.txt
        pip3install .
    fi
}

function esptool_install() {
    goodecho "[+] Installing ESP tool"
    pipx install esptool
    ln -s /root/.local/bin/esp_rfc2217_server.py /usr/sbin/esp_rfc2217_server.py
    ln -s /root/.local/bin/espefuse.py /usr/sbin/espefuse.py
    ln -s /root/.local/bin/espsecure.py /usr/sbin/espsecure.py
    ln -s /root/.local/bin/esptool.py /usr/sbin/esptool.py
}

function ngscopeclient_install() {
    goodecho "[+] Installing ngscopeclient"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    install_dependencies "build-essential git cmake pkgconf libgtk-3-dev libsigc++-2.0-dev libyaml-cpp-dev catch2 libglfw3-dev curl xzip libhidapi-dev"
    install_dependencies "libvulkan-dev glslang-dev glslang-tools spirv-tools glslc"
    install_dependencies "liblxi-dev libtirpc-dev"
    install_dependencies "texlive texlive-fonts-extra texlive-extra-utils"
    installfromnet "git" "clone" "--recursive" "https://github.com/ngscopeclient/scopehal-apps.git"
    cd scopehal-apps
    mkdir -p build
    cd build
    # RISC-V GCC doesn't support -mtune=native / -march=native
    export CXXFLAGS="${CXXFLAGS//-mtune=native/}"
    export CFLAGS="${CFLAGS//-mtune=native/}"
    cmake .. -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF \
        -DCMAKE_C_FLAGS_RELEASE="-O2 -DNDEBUG" \
        -DCMAKE_CXX_FLAGS_RELEASE="-O2 -DNDEBUG"
    make -j$(nproc) || {
        criticalecho-noexit "[-] ngscopeclient build failed (known issue on RISC-V), skipping"
        return 0
    }
    ln -s /hardware/scopehal-apps/build/src/ngscopeclient/ngscopeclient /usr/bin/ngscopeclient
}

function pyhydrabus_install() {
    goodecho "[+] Installing Python3 module for HydraBus"
    pip3install pyHydrabus
}

function spitkey_install() {
    goodecho "[+] Installing Python3 module for HydraBus"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    gitinstall "https://github.com/en4rab/SPITkey.git" "spitkey_install"
    cd SPITkey
    pip3install -r requirements.txt
}

function spitpm_trace_plugin_install() {
    goodecho "[+] Installing SPITPM Trace plugin"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    gitinstall "https://github.com/ghecko/libsigrokdecoder_spi-tpm.git" "spitpm_trace_plugin_install"
    # Link the decoder into whichever sigrok decoder dirs exist (DSView's 4DSL
    # path and/or the stock libsigrokdecode path); best-effort if neither present.
    local src; src="$(pwd)/libsigrokdecoder_spi-tpm"
    local linked=0 d
    for d in /usr/share/libsigrokdecode4DSL/decoders /usr/share/libsigrokdecode/decoders; do
        [ -d "$d" ] && ln -sf "$src" "$d/" && linked=1
    done
    [ "$linked" -eq 1 ] || record_build_failure "build" "spitpm-trace-plugin" "no sigrok decoder dir present to link into"
}

function slogic_pulseview_install_fromsources() {
    goodecho "[+] Installing Sipeed SLogic PulseView (prefix-isolated in /opt/slogic)"
    SLOGIC_PREFIX="/opt/slogic"
    SLOGIC_PKG="$SLOGIC_PREFIX/lib/pkgconfig"
    SLOGIC_PYPATH="$SLOGIC_PREFIX/lib/python3/dist-packages"

    install_dependencies "sdcc libzip-dev libglibmm-2.4-dev libieee1284-3-dev nettle-dev \
        libglib2.0-dev libusb-1.0-0-dev libftdi1-dev libtool automake autoconf \
        libboost-all-dev libqt5svg5-dev qtbase5-dev qttools5-dev \
        swig python3-dev check doxygen"

    mkdir -p "$SLOGIC_PREFIX" "$SLOGIC_PYPATH"
    [ -d /root/thirdparty/slogic-build ] && rm -rf /root/thirdparty/slogic-build
    mkdir -p /root/thirdparty/slogic-build
    cd /root/thirdparty/slogic-build

    # Build Sipeed's forked libsigrok (slogic-dev branch)
    goodecho "[+] Building Sipeed libsigrok (slogic-dev)"
    installfromnet "git" "clone" "--depth=1" "-b" "slogic-dev" "https://github.com/sipeed/libsigrok.git"
    cd libsigrok
    ./autogen.sh
    mkdir -p build && cd build
    PKG_CONFIG_PATH="$SLOGIC_PKG" ../configure --prefix="$SLOGIC_PREFIX"
    make -j$(nproc)
    PYTHONPATH="$SLOGIC_PYPATH" make install
    cd /root/thirdparty/slogic-build

    # Build libsigrokdecode
    goodecho "[+] Building libsigrokdecode for SLogic"
    installfromnet "git" "clone" "--depth=1" "https://github.com/sigrokproject/libsigrokdecode.git"
    cd libsigrokdecode
    ./autogen.sh
    mkdir -p build && cd build
    PKG_CONFIG_PATH="$SLOGIC_PKG" ../configure --prefix="$SLOGIC_PREFIX"
    make -j$(nproc)
    make install
    cd /root/thirdparty/slogic-build

    # Build PulseView linked against Sipeed's libsigrok
    goodecho "[+] Building PulseView for SLogic"
    installfromnet "git" "clone" "--depth=1" "https://github.com/sigrokproject/pulseview.git"
    cd pulseview
    mkdir -p build && cd build
    PKG_CONFIG_PATH="$SLOGIC_PKG" cmake \
        -DCMAKE_INSTALL_PREFIX:PATH="$SLOGIC_PREFIX" \
        -DCMAKE_PREFIX_PATH="$SLOGIC_PREFIX" \
        -DDISABLE_WERROR=y \
        ..
    make -j$(nproc)
    make install
    cd /root/thirdparty/slogic-build

    # Create wrapper script
    goodecho "[+] Creating slogic-pulseview launcher"
    cat > /usr/local/bin/slogic-pulseview << 'WRAPPER'
#!/bin/bash
export LD_LIBRARY_PATH="/opt/slogic/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_DATA_DIRS="/opt/slogic/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"
exec /opt/slogic/bin/pulseview "$@"
WRAPPER
    chmod +x /usr/local/bin/slogic-pulseview

    # Create sigrok-cli wrapper too
    if [ -f "$SLOGIC_PREFIX/bin/sigrok-cli" ]; then
        cat > /usr/local/bin/slogic-cli << 'WRAPPER'
#!/bin/bash
export LD_LIBRARY_PATH="/opt/slogic/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_DATA_DIRS="/opt/slogic/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"
exec /opt/slogic/bin/sigrok-cli "$@"
WRAPPER
        chmod +x /usr/local/bin/slogic-cli
    fi

    # Cleanup build sources
    rm -rf /root/thirdparty/slogic-build
    goodecho "[+] SLogic PulseView installed. Use 'slogic-pulseview' to launch."
}

function pythonfindus_install() {
    goodecho "[+] Installing Python3 module for PicoGlitcher"
    ARCH=$(uname -m)
    if [ "$ARCH" = "riscv64" ]; then
        # scipy (findus dep) requires gfortran + BLAS/LAPACK to build from source
        # pandas/scipy/numpy from apt avoids hours-long QEMU source compilation
        install_dependencies "gfortran libopenblas-dev liblapack-dev python3-numpy python3-pandas python3-scipy python3-matplotlib"
        pip3install --no-deps findus
        pip3install adafruit-ampy pyserial plotly dash dash_bootstrap_components dash_ag_grid setuptools
    else
        pip3install "findus"
    fi
}

function pythonrd6006_install() {
    goodecho "[+] Installing Python3 module for rd6006"
    pip3install rd6006
}

function serial_tools_install() {
    goodecho "[+] Installing serial terminals (picocom, minicom, tio) and a baud-rate finder"
    install_dependencies "picocom minicom tio python3-serial"
    cat > /usr/local/bin/baudrate <<'WRAP'
#!/usr/bin/env python3
"""Cycle through common baud rates on a serial port and show what comes in.
Usage: baudrate /dev/ttyUSB0 [-t SECONDS]   (Ctrl-C to stop; 'ok' = mostly printable)"""
import argparse, sys, time
import serial

RATES = [115200, 57600, 38400, 19200, 9600, 4800, 2400, 1200, 230400, 460800, 921600]
ap = argparse.ArgumentParser()
ap.add_argument("port")
ap.add_argument("-t", type=float, default=2.0, help="seconds to listen per rate (default 2)")
a = ap.parse_args()
try:
    for rate in RATES:
        with serial.Serial(a.port, rate, timeout=0.2) as s:
            print(f"\n=== {rate} baud ===", flush=True)
            end = time.time() + a.t
            while time.time() < end:
                data = s.read(256)
                if data:
                    printable = sum(32 <= b < 127 or b in (9, 10, 13) for b in data) / len(data)
                    sys.stdout.write(("ok " if printable > 0.9 else "?? ") + data.decode("ascii", "replace"))
                    sys.stdout.flush()
except KeyboardInterrupt:
    pass
WRAP
    chmod +x /usr/local/bin/baudrate
}

function pyftdi_install() {
    goodecho "[+] Installing pyftdi (SPI/I2C/JTAG/UART over FT232H, FT2232H boards such as the Tigard)"
    install_dependencies "libusb-1.0-0 python3-dev"
    pip3install pyftdi || true
    return 0
}

function chipwhisperer_install() {
    goodecho "[+] Installing the ChipWhisperer Python package"
    install_dependencies "libusb-1.0-0-dev python3-dev build-essential"
    pip3install chipwhisperer || true
    return 0
}

function glasgow_install() {
    goodecho "[+] Installing the Glasgow Interface Explorer CLI"
    install_dependencies "pipx git libusb-1.0-0"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    gitinstall "https://github.com/GlasgowEmbedded/glasgow.git" "glasgow_install" || true
    if [ -d glasgow/software ]; then
        pipx ensurepath > /dev/null 2>&1 || true
        pipx install "/hardware/glasgow/software[builtin-toolchain]" \
            || record_build_failure "pip" "glasgow" "pipx install failed"
        [ -e /root/.local/bin/glasgow ] && ln -sf /root/.local/bin/glasgow /usr/local/bin/glasgow
    else
        record_build_failure "git" "glasgow" "clone failed"
    fi
    return 0
}

# MediaTek Wi-Fi firmware reverse-engineering tools (github.com/MtkWifiRev).
# Mtk79ICAP (MT7921 as an SDR) lives in the sdr_hacks image instead.
function mtkwifitools_install() {
    goodecho "[+] Installing MtkWifiTools (MediaTek Wi-Fi firmware RE tools)"
    install_dependencies "build-essential linux-libc-dev"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    gitinstall "https://github.com/MtkWifiRev/MtkWifiTools.git" "mtkwifitools_install" || return 0
    cd MtkWifiTools
    mkdir -p bin
    # Single-file host tools (libc + Linux UAPI headers, no build system).
    # Most sources include BOTH linux/byteorder/little_endian.h and big_endian.h,
    # which define the same static inline helpers -> redefinition errors. All
    # image arches are little-endian, so pre-define big_endian.h's include guard.
    # -fpermissive: GCC 14+ made implicit-decl/int-conversion/pointer errors fatal.
    local cflags="-std=gnu17 -O2 -w -fpermissive -I. -D_LINUX_BYTEORDER_BIG_ENDIAN_H"
    local src name failed=""
    # dump_gen4.c calls open(..., O_CREAT | O_WRONLY) without a mode, which glibc's
    # _FORTIFY_SOURCE rejects at compile time: build a fixed copy (checkout untouched)
    mkdir -p bin/.src
    sed 's/O_CREAT | O_WRONLY)/O_CREAT | O_WRONLY, 0644)/' dump_gen4.c > bin/.src/dump_gen4.c
    for src in add_wf_region.c clc_parser.c crc_brute.c bin/.src/dump_gen4.c extract_fw.c \
               mapperremapper.c mt7921_split.c MT7961Merge.c MT7981Merge.c MTKMerge.c \
               mtkmerge_mt7981_w_rom_patch.c mtk_region_customizer.c \
               patch_add_region_advanced.c patch_add_region_fixed.c PatchIncorporator.c \
               patch_ram_merger.c patch_reader.c patch_splitter.c cmd_to_realid/mtk_real_cmd.c; do
        name=$(basename "$src" .c)
        if gcc $cflags -o "bin/$name" "$src"; then
            ln -sf "/hardware/MtkWifiTools/bin/$name" "/usr/local/bin/$name"
        else
            failed="$failed $name"
        fi
    done
    [ -z "$failed" ] || record_build_failure "build" "MtkWifiTools" "gcc failed:$failed"

    # ramreader/barepatcher: live NDS32 RAM read/patch through mt76 debugfs. They
    # link the repo's prebuilt x86-64 static binutils 2.38 (nds32 libopcodes), so
    # x86_64 only; bfd.h needs ansidecl.h/diagnostics.h from binutils-dev.
    if [ "$(uname -m)" != "x86_64" ]; then
        goodecho "[!] MtkWifiTools: ramreader/barepatcher skipped on $(uname -m) (bundled libbfd is x86-64 only)"
        return 0
    fi
    install_dependencies "binutils-dev wget"
    local bflags="-std=gnu17 -O2 -w -fpermissive -static -I./include"
    if ( cd ramreader && mkdir -p build && gcc $bflags -o build/ramreader src/ramreader.c \
            libs/libopcodes.a libs/libbfd.a libs/libiberty.a libs/libz.a ); then
        ln -sf /hardware/MtkWifiTools/ramreader/build/ramreader /usr/local/bin/mtk_ramreader
    else
        record_build_failure "build" "MtkWifiTools-ramreader" "static link with bundled x86 binutils 2.38 failed"
    fi
    # barepatcher.c includes <dis-asm.h> but the bundle ships it as disasm.h; without
    # this link the newer system dis-asm.h (4-arg init_disassemble_info) is used.
    if ( cd barepatcher && ln -sf disasm.h include/dis-asm.h && mkdir -p build compiler binary_output && \
         gcc $bflags -o build/barepatcher src/barepatcher.c \
            libs/x86/libopcodes.a libs/x86/libbfd.a libs/x86/libiberty.a libs/x86/libz.a ); then
        cat > /usr/local/bin/mtk_barepatcher <<'EOF'
#!/bin/sh
# Edit /hardware/MtkWifiTools/barepatcher/code_output/nds32_code.c first.
# Needs the NDS32 toolchain: run mtk_nds32_toolchain_fetch once.
cd /hardware/MtkWifiTools/barepatcher && exec ./build/barepatcher "$@"
EOF
        cat > /usr/local/bin/mtk_nds32_toolchain_fetch <<'EOF'
#!/bin/sh
# On demand: prebuilt NDS32 gcc used by barepatcher (x86-64 host, ~68 MB).
set -e
cd /hardware/MtkWifiTools/barepatcher/compiler
wget -q --show-progress https://github.com/VincentZWC/prebuilt-nds32-toolchain/releases/download/20180521/nds32le-linux-glibc-v3-upstream.tar.gz
tar -xf nds32le-linux-glibc-v3-upstream.tar.gz && rm -f nds32le-linux-glibc-v3-upstream.tar.gz
EOF
        chmod +x /usr/local/bin/mtk_barepatcher /usr/local/bin/mtk_nds32_toolchain_fetch
    else
        record_build_failure "build" "MtkWifiTools-barepatcher" "static link with bundled x86 binutils 2.38 failed"
    fi
    return 0
}

function mtkicaptool_install() {
    # icaptool itself runs on a rooted MT6769 Android phone (built with the NDK);
    # the PC side is the TCP spectrum plotter
    goodecho "[+] Installing MtkICAPtool (MediaTek Android ICAP spectrum: PC-side plotter)"
    install_dependencies "python3-numpy python3-matplotlib python3-tk adb"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    gitinstall "https://github.com/MtkWifiRev/MtkICAPtool.git" "mtkicaptool_install" || return 0
    cat > /usr/local/bin/mtk_icap_plot <<'EOF'
#!/bin/sh
# icaptool runs on a rooted MT6769 phone (see /hardware/MtkICAPtool/README.md).
# First: adb forward tcp:9090 tcp:9090 ; then on the phone: icaptool -i1 / -i11 / -i2
exec python3 /hardware/MtkICAPtool/plot_spectrum_tcp.py "$@"
EOF
    chmod +x /usr/local/bin/mtk_icap_plot
    return 0
}

function mtkcsidump_install() {
    # The CSIdump server runs on an OpenWrt One / mt7981 router (prebuilt in the
    # upstream v0.1 release); the PC side is the live CSI GUI client
    goodecho "[+] Installing MtkCSIdump (CSI GUI client)"
    install_dependencies "python3-pyqt5 python3-pyqtgraph python3-numpy"
    python3 -c 'import pyqtgraph' 2>/dev/null || pip3install --no-deps pyqtgraph || true
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    gitinstall "https://github.com/MtkWifiRev/MtkCSIdump.git" "mtkcsidump_install" || return 0
    cat > /usr/local/bin/mtk_csi_client <<'EOF'
#!/bin/sh
# Router (OpenWrt One, binaries from the upstream v0.1 release): CSIdump phy0-sta0 <rate> <port>
# Usage: mtk_csi_client <router ip> <udp port>
exec python3 /hardware/MtkCSIdump/csi_udp_client_gui.py "$@"
EOF
    chmod +x /usr/local/bin/mtk_csi_client
    return 0
}

function mtkmon_install() {
    # Nexmon port to NDS32 (MediaTek Wi-Fi firmware patching). Sources only:
    # building patches needs the x86-64 NDS32 gcc 8 toolchain (cd buildtools && make),
    # then make -C buildtools/gcc-nexmon-plugin; source setup_env.sh; make in patches/<chip>/...
    goodecho "[+] Cloning MtkMon (Nexmon port for MediaTek Wi-Fi firmware)"
    install_dependencies "gawk"
    [ -d /hardware ] || mkdir /hardware
    cd /hardware
    gitinstall "https://github.com/MtkWifiRev/MtkMon.git" "mtkmon_install" || return 0
    return 0
}

# zteOnu: opens the factory / telnet mode of ZTE ONUs (GPON/XGS-PON fibre terminals) through their
# webFac HTTP interface (port 8080), then logs in over telnet to check the temporary credentials it
# got. `zteonu -i 192.168.1.1` prints them; `--telnet` also makes root telnet permanent
# (root / Zte521) by restarting telnetd, `--telnet-restart` by rebooting. The device only accepts
# some client MACs (`-m 00:07:29:55:35:57` historically). Pure Go: built from the release tag with
# the image's Go, modules checked against the Go checksum database, on every architecture.
ZTEONU_VERSION="0.1.3"   # known-good; the build takes the newest release
function zteonu_install() {
    goodecho "[+] Installing zteOnu (ZTE ONU factory / telnet mode)"
    ensure_go
    if ! command -v go > /dev/null 2>&1; then
        record_build_failure "toolchain" "zteonu" "go unavailable"
        return 0
    fi
    local version tmp
    version=$(latest_release_version Septrum101/zteOnu "$ZTEONU_VERSION")
    tmp=$(mktemp -d)
    if installfromnet env GOBIN="$tmp" go install -trimpath \
            -ldflags "-s -w -X github.com/septrum101/zteOnu/version.version=${version}" \
            "github.com/septrum101/zteOnu@v${version}" \
        && install -m 755 "$tmp/zteOnu" /usr/local/bin/zteonu; then
        ln -sf zteonu /usr/local/bin/zteOnu
        zteonu version | grep -q "ZteONU ${version}" \
            || record_build_failure "other" "zteonu" "zteonu version does not report ${version}"
        goodecho "[+] zteOnu ${version} installed: zteonu -i <ONU ip>"
    else
        record_build_failure "build" "zteonu" "go install of ${version} failed"
    fi
    rm -rf "$tmp"
    return 0
}

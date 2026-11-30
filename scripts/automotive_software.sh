#!/bin/bash

function canutils_soft_install() {
	goodecho "[+] Installing can-utils"
	installfromnet "apt-fast" "-y" "install" "can-utils"
}

function cantact_soft_install() {
	goodecho "[+] Installing cantact dependencies"
	installfromnet "apt-fast" "-y" "install" "cargo"
	goodecho "[+] Installing cantact"
	installfromnet "cargo" "install" "cantact"
}

function caringcaribou_soft_install() {
	goodecho "[+] Cloning and installing caringcaribou"
	[ -d /root/thirdparty ] || mkdir /root/thirdparty
	cd /root/thirdparty
	installfromnet "git" "clone" "https://github.com/CaringCaribou/caringcaribou.git"
	cd caringcaribou
	python3 setup.py install
}

function savvycan_soft_install() {
	goodecho "[+] Cloning and installing SavvyCAN"
	# Qt5 serialbus is gone in Ubuntu 26.04 - SavvyCAN now builds against Qt6
	install_dependencies "cmake qt6-base-dev qt6-declarative-dev qt6-serialport-dev qt6-serialbus-dev qt6-tools-dev libqt6serialbus6"
	[ -d /automotive ] || mkdir /automotive
	cd /automotive
	installfromnet "git" "clone" "https://github.com/collin80/SavvyCAN.git"
	cd SavvyCAN
	# Qt 6.10 removed QSerialPort::{Parity,Framing,BreakCondition}Error and QChar(uchar);
	# upstream master still uses them (PR removing the enums was closed unmerged)
	sed -i '/case QSerialPort::ParityError:/,/break;/d; /case QSerialPort::FramingError:/,/break;/d; /case QSerialPort::BreakConditionError:/,/break;/d' connections/lawicel_serial.cpp
	sed -i 's/mBuildLine.append(c);/mBuildLine.append(QChar(c));/' connections/lawicel_serial.cpp
	sed -i 's/std::min(frame.payload().length(), 8)/std::min<qsizetype>(frame.payload().length(), 8)/' canframemodel.cpp
	sed -i -e 's/#include <QRegExp>/#include <QRegularExpression>/' \
		-e 's/QRegExp re(/QRegularExpression re(/' \
		-e 's/if (re.indexIn(file) != -1) {/QRegularExpressionMatch rem = re.match(file);\n        if (rem.hasMatch()) {/' \
		-e 's/codes << re.cap(1);/codes << rem.captured(1);/' mainsettingsdialog.cpp
	sed -i 's/maxCount = std::max(maxCount, graph.x.count());/maxCount = std::max<qsizetype>(maxCount, graph.x.count());/' re/graphingwindow.cpp
	# PR #450 (merged 2026-10-14) still uses the pre-refactor multiplexLow/HighValue fields
	sed -i 's/(val >= sig->multiplexLowValue) && (val <= sig->multiplexHighValue)/sig->isValueMatchingMultiplex(val)/' dbc/dbc_classes.cpp
	# Upstream builds with CMake now (as its CI does): SavvyCAN.pro is stale, it misses
	# sources added since (searchwindow, croplogdialog, handler_factory) and links the
	# Windows-only libopengl32 unconditionally, so qmake6 no longer links on Linux.
	cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
	cmake --build build -j"$(nproc)"
	ln -sf /automotive/SavvyCAN/build/SavvyCAN /usr/bin/SavvyCAN
}

function gallia_soft_install() { #TODO: not valid yet on RISCV64
	goodecho "[+] Installing Gallia"
	if [[ "$ARCH" == "x86_64" ]] || [[ "$ARCH" == "amd64" ]] || [[ "$ARCH" == "aarch64" ]] || [[ "$ARCH" == "arm64" ]]; then
		pip3install "gallia"
	fi
}

function v2ginjector_soft_install() {
	goodecho "[+] Installing V2G Injector"
	[ -d /automotive ] || mkdir /automotive
	cd /automotive
	installfromnet "git" "clone" "https://github.com/FlUxIuS/V2GInjector.git"
	cd V2GInjector
	chmod +x install.sh
	./install.sh
}

### TODO: more More!

function can_python_tools_soft_install() {
    goodecho "[+] Installing cantools, udsoncan and doipclient"
    install_dependencies "python3-can can-utils"
    pipx_install_tool "cantools" "cantools" "cantools"
    pip3install udsoncan doipclient || true
    return 0
}

function icsim_soft_install() {
    goodecho "[+] Installing ICSim (instrument cluster simulator on a virtual CAN bus)"
    install_dependencies "build-essential libsdl2-dev libsdl2-image-dev can-utils git"
    [ -d /automotive ] || mkdir -p /automotive
    cd /automotive
    gitinstall "https://github.com/zombieCraig/ICSim.git" "icsim_soft_install" || true
    # The repo ships lib.o prebuilt for x86-64 (its Makefile cannot rebuild it), so arm64 and
    # riscv64 could not link: build it from lib.c, the same can-utils helpers, on every arch.
    if [ -d ICSim ] && rm -f ICSim/lib.o && ${CC:-cc} -O2 -c -o ICSim/lib.o ICSim/lib.c \
        && make -C ICSim; then
        # icsim/controls load their artwork relative to the repo directory
        cat > /usr/local/bin/icsim <<'WRAP'
#!/bin/bash
cd /automotive/ICSim && exec ./icsim "$@"
WRAP
        cat > /usr/local/bin/icsim-controls <<'WRAP'
#!/bin/bash
cd /automotive/ICSim && exec ./controls "$@"
WRAP
        chmod +x /usr/local/bin/icsim /usr/local/bin/icsim-controls
        ln -sf /automotive/ICSim/setup_vcan.sh /usr/local/bin/icsim-setup-vcan
        goodecho "[+] ICSim: icsim-setup-vcan, then 'icsim vcan0' and 'icsim-controls vcan0'"
    else
        record_build_failure "build" "ICSim" "make failed"
    fi
    return 0
}

#!/bin/bash

function yatebts_blade2_soft_install() { # TODO: make few tests with new Nuand libs, if unstable: fetch 3a411c87c2416dc68030d5823d73ebf3f797a145 
	set +e # TODO: debug that function
    set +o pipefail
	goodecho "[+] Feching YateBTS from Nuand for firwmares"
	install_dependencies "qtmultimedia5-dev libqt5multimediawidgets5 libqt5multimedia5-plugins libqt5multimedia5 qttools5-dev qttools5-dev-tools"
	[ -d /telecom/2G ] || mkdir -p /telecom/2G
	cd /telecom/2G
	goodecho "[+] Fetching Yate"
	installfromnet "git" "clone" "https://github.com/PentHertz/yate_resolute.git" # TODO: maybe needs to be updated to rc3?
	cd yate_resolute
	./autogen.sh
	./configure --prefix=/usr/local
	make -j$(nproc)
	make install
	ldconfig
	cd ..
	#goodecho "[+] Feching YateBTS"
	#installfromnet "git" "clone" "https://github.com/yatevoip/yatebts.git"
	gitinstall "https://github.com/PentHertz/yatebts-rc3-nonoff.git" "yatebts_blade2_soft_install"
	cd yatebts-rc3-nonoff
	rm -R yate
	cd yatebts
	./autogen.sh
	./configure --prefix=/usr/local
	make -j$(nproc)
	make install
	ldconfig
	goodecho "[+] Creating some confs"
	touch /usr/local/etc/yate/snmp_data.conf /usr/local/etc/yate/tmsidata.conf
	# chown root:yate /usr/local/etc/yate/*.conf # TODO: next when dropping root privs
	chmod g+w /usr/local/etc/yate/*.conf
	colorecho "[+] Now it's time for you to configure ;)"
	set -e
    set -o pipefail
}

# TODO: move to QT5
function yatebts_blade2_soft_install_toreview() { # TODO: make few tests with new Nuand libs, if unstable: fetch 3a411c87c2416dc68030d5823d73ebf3f797a145 
	goodecho "[+] Feching YateBTS from Nuand"
	[ -d /root/thirdparty ] || mkdir -p /root/thirdparty
	cd /root/thirdparty
	installfromnet "wget" "https://nuand.com/downloads/yate-rc-3.tar.gz"
	goodecho "[+] Installing Yate"
	cd yate
	./autogen.sh
	./configure --prefix=/usr/local
	make -j$(nproc)
	make install
	ldconfig
	cd ..
	goodecho "[+] Installing YateBTS"
	cd yatebts
	./autogen.sh
	./configure --prefix=/usr/local
	make -j$(nproc)
	make install
	ldconfig
	goodecho "[+] Creating some confs"
	touch /usr/local/etc/yate/snmp_data.conf /usr/local/etc/yate/tmsidata.conf
	# chown root:yate /usr/local/etc/yate/*.conf # TODO: next when dropping root privs
	chmod g+w /usr/local/etc/yate/*.conf
	colorecho "[+] Now it's time for you to configure ;)"
}

function openbts_uhd_soft_install() {
	# Check architecture
    ARCH=$(uname -m)
    if [[ "$ARCH" != "x86_64" ]]; then
        criticalecho-noexit "[-] Unsupported architecture: $ARCH"
        exit 0
    fi
    install_dependencies "libzmq3-dev libsqlite3-dev cppzmq-dev"
	# OpenBTS' configure hardcodes a check for /usr/local/include/zmq.hpp. On
	# resolute libzmq3-dev no longer bundles the C++ binding; it now comes from
	# cppzmq-dev under /usr/include, so mirror the headers into /usr/local/include.
	mkdir -p /usr/local/include
	for h in zmq.hpp zmq_addon.hpp; do
		[ -f "/usr/include/$h" ] && cp -f "/usr/include/$h" /usr/local/include/
	done
	goodecho "[+] Feching OpenBTS from penthertz"
	[ -d /telecom/2G ] || mkdir -p /telecom/2G
	cd /telecom/2G
	goodecho "[+] Cloninig OpenBTS"
	installfromnet "git" "clone" "-b" "resolute" "https://github.com/PentHertz/OpenBTS.git"
	cd OpenBTS
	# Best-effort on resolute: the bundled Transceiver code predates libstdc++'s
	# unconditional forward declaration of std::complex (GCC 15 / libstdc++ 15,
	# in <bits/stl_pair.h>). Combined with the pervasive global `using namespace
	# std;` in OpenBTS headers, the unqualified `complex` typedef now collides
	# with std::complex ("reference to 'complex' is ambiguous"). The clean fix is
	# a source-level rename/qualification that belongs upstream in PentHertz/OpenBTS
	# (and must be compile-tested). Until then, don't abort the whole image build.
	set +e
	set +o pipefail
	( ./preinstall.sh && ./autogen.sh && ./configure --with-uhd && make -j$(nproc) && make install )
	if [ $? -ne 0 ]; then
		record_build_failure "make" "OpenBTS-UHD" "GCC 15 std::complex ambiguity in Transceiver code; needs upstream source rename/update"
		set -e
		set -o pipefail
		return 0
	fi
	set -e
	set -o pipefail
	ldconfig
	ln -s Transceiver52M/transceiver .
}

function openbts_umts_soft_install() {
    local ARCH=$(uname -m)

    case "$ARCH" in
        x86_64|amd64)
            openbts_umts_soft_install_call
            ;;
        i?86)
            openbts_umts_soft_install_call
            ;;
        *)
            criticalecho-noexit "[-] Unsupported architecture: $ARCH. OpenBTS UMTS installation is not supported on this architecture."
            ;;
    esac
}

function openbts_umts_soft_install_call() {
	goodecho "[+] Feching OpenBTS UMTS from penthertz"
	[ -d /telecom/3G ] || mkdir -p /telecom/3G
	cd /telecom/3G
	goodecho "[+] Cloninig OpenBTS UMTS"
	installfromnet "git" "clone" "-b" "resolute" "https://github.com/PentHertz/OpenBTS-UMTS.git"
	cd OpenBTS-UMTS
	git submodule init
	git submodule update
	# Best-effort on resolute, same as OpenBTS-UHD: this is legacy C++ that does
	# not compile cleanly under GCC 15 / libstdc++ 15 (e.g. SIP/SIPInterface.cpp).
	# The proper fix is an upstream source update in PentHertz/OpenBTS-UMTS; until
	# then, don't abort the whole telecom_2Gto3G image build.
	set +e
	set +o pipefail
	( ./install_dependences.sh && ./autogen.sh && ./configure CXXFLAGS="-O2 -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0" CFLAGS="-O2 -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0" && make && sudo make install )
	if [ $? -ne 0 ]; then
		record_build_failure "make" "OpenBTS-UMTS" "Legacy C++ fails to build under GCC 15; needs upstream source update"
	fi
	set -e
	set -o pipefail
}

function srsran4G_5GNSA_soft_install() {
	set +e # TODO: debug that function
    set +o pipefail
	goodecho "[+] Installing srsRAN_4G dependencies"
	install_dependencies "build-essential cmake libfftw3-dev libmbedtls-dev libboost-program-options-dev libconfig++-dev libsctp-dev"
	goodecho "[+] Feching srsRAN_4G"
	[ -d /telecom/4G ] || mkdir -p /telecom/4G
	cd /telecom/4G
	goodecho "[+] Cloninig and installing srsRAN 4G"
	installfromnet "git" "clone" "https://github.com/srsran/srsRAN_4G.git"
	# The clone is upstream's srsRAN_4G since 5937dde; this used to cd into the
	# PentHertz fork's directory (srsRAN_4G_resolute), so nothing was built.
	if ! cd srsRAN_4G; then
		record_build_failure "build" "srsRAN 4G" "clone missing (srsRAN_4G)"
		set -e
		set -o pipefail
		return 0
	fi
	mkdir build
	cd build
	cmake -DCMAKE_CXX_FLAGS="-Wno-error=array-bounds" ..
	make -j$(nproc)
	make install
	#make test
	set -e
    set -o pipefail
}

function ocudu_soft_install() {
	set +e # TODO: debug that function
    set +o pipefail
	goodecho "[+] Installing OCUDU dependencies"
	install_dependencies "cmake make gcc g++ pkg-config libmbedtls-dev libsctp-dev libyaml-cpp-dev libgtest-dev libfftw3-dev"
	goodecho "[+] Fetching OCUDU"
	[ -d /telecom/5G ] || mkdir -p /telecom/5G
	cd /telecom/5G
	goodecho "[+] Cloning and installing OCUDU"
	installfromnet "git" "clone" "https://gitlab.com/ocudu/ocudu.git"
	cd ocudu
	mkdir -p build
	cd build
	cmake ../
	make -j $(nproc)
	make install
	ldconfig
	#make test -j $(nproc)
	set -e
    set -o pipefail
}

# OCUDU replaced srsRAN Project as the 5G SA stack installed here
function srsran5GSA_soft_install() {
	ocudu_soft_install
}

function srsran5GSA_bladerf_soft_install() {
	set +e # TODO: debug that function
    set +o pipefail
	goodecho "[+] Installing srsran_project dependencies"
	install_dependencies "cmake make gcc g++ pkg-config libfftw3-dev libmbedtls-dev libsctp-dev libyaml-cpp-dev libgtest-dev"
	goodecho "[+] Feching srsran_project"
	[ -d /telecom/5G ] || mkdir -p /telecom/5G
	cd /telecom/5G
	goodecho "[+] Cloninig and installing srsran_project"
	installfromnet "git" "clone" "https://github.com/FlUxIuS/srsRAN_Project_bladerf.git"
	cd srsRAN_Project_bladerf
	mkdir build
	cd build
	cmake ../
	make -j $(nproc)
	make install
	#make test -j $(nproc)
	set -e
    set -o pipefail
}

install_npm_for_arch() {
    local arch=$(uname -m)
    
    if [ "$arch" = "riscv64" ]; then
        goodecho "Installing npm for RISC-V64 from Node.js binary..."
        
        # Try apt first
        if install_dependencies "npm" 2>/dev/null; then
            echo "npm installed via apt"
            return 0
        fi
        
        # If that fails, use npx from nodejs or install via alternative method
        if command -v node >/dev/null 2>&1; then
            goodecho "Node.js found, installing npm via npx..."
            # Use corepack if available
            if command -v corepack >/dev/null 2>&1; then
                corepack enable
                corepack prepare npm@latest --activate
            else
                # Download and install npm manually
                cd /tmp
                local npm_installer
                npm_installer=$(mktemp)
                installfromnet curl -fL https://www.npmjs.com/install.sh -o "$npm_installer"
                sh "$npm_installer"
                rm -f "$npm_installer"
            fi
        else
            criticalecho-noexit "WARNING: Cannot install npm on RISC-V64, skipping npm-dependent installations"
            return 1
        fi
    else
        # For other architectures, use standard apt installation
        install_dependencies "npm"
    fi
}

function Open5GS_soft_install() {
	goodecho "[+] Installing Open5GS dependencies"
	install_dependencies "ca-certificates curl gnupg"
	install_dependencies "meson libmongoc2-2 libmongoc-dev"
	install_dependencies "python3-pip python3-setuptools python3-wheel ninja-build build-essential flex bison git cmake libsctp-dev libgnutls28-dev libgcrypt-dev libssl-dev libidn11-dev libmongoc-dev libbson-dev libyaml-dev libnghttp2-dev libmicrohttpd-dev libcurl4-gnutls-dev libnghttp2-dev libtins-dev libtalloc-dev meson"
	ldconfig
	curl -fsSL https://pgp.mongodb.com/server-6.0.asc | sudo gpg -o /usr/share/keyrings/mongodb-server-6.0.gpg --dearmor
	echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-6.0.gpg] https://repo.mongodb.org/apt/ubuntu jammy/mongodb-org/6.0 multiverse" | sudo tee /etc/apt/sources.list.d/mongodb-org-6.0.list
	installfromnet "apt-fast" "-y" "update"
	install_dependencies "mongodb-org python3-pip python3-setuptools python3-wheel ninja-build build-essential flex bison git cmake libsctp-dev libgnutls28-dev libgcrypt-dev libssl-dev libidn11-dev libmongoc-dev libbson-dev libyaml-dev libnghttp2-dev libmicrohttpd-dev libcurl4-gnutls-dev libnghttp2-dev libtins-dev libtalloc-dev meson"
	goodecho "[+] Feching Open5GS"
	[ -d /telecom/5G ] || mkdir -p /telecom/5G
	cd /telecom/5G
	goodecho "[+] Cloninig and installing Open5GS"
	installfromnet "git" "clone" "https://github.com/open5gs/open5gs"
	# Open5GS requires the mongo-c-driver 1.x pkg-config (libmongoc-1.0), but
	# resolute only ships mongo-c-driver 2.x (libmongoc2-2; pkg-config "mongoc2")
	# and no 1.x apt package, so build the last 1.x release into /usr/local.
	if ! pkg-config --exists libmongoc-1.0; then
		goodecho "[+] Building mongo-c-driver 1.x for Open5GS (resolute ships 2.x only)"
		cd /telecom/5G
		installfromnet "git" "clone" "-b" "1.28.1" "--depth" "1" "https://github.com/mongodb/mongo-c-driver.git"
		cd mongo-c-driver
		cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DENABLE_TESTS=OFF -DENABLE_EXAMPLES=OFF \
			-DENABLE_STATIC=OFF -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
			|| record_build_failure "build" "mongo-c-driver-1.x" "cmake configure failed"
		cmake --build build -j"$(nproc)" && cmake --install build && ldconfig \
			|| record_build_failure "build" "mongo-c-driver-1.x" "build/install failed"
		cd /telecom/5G/open5gs
	fi
	cd /telecom/5G/open5gs
	meson setup build --prefix=`pwd`/install
	ninja -C build
	ln -s $(pwd)/build/tests/app/5gc /usr/bin/Open5Gs_deployall # Making a quick command
	mkdir -p /data/db # making directory for MongoDB
	goodecho "[+] Building Web GUI"
	mkdir -p /etc/apt/keyrings
	curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | sudo gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg
	NODE_MAJOR=20
	echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_$NODE_MAJOR.x nodistro main" | sudo tee /etc/apt/sources.list.d/nodesource.list
	installfromnet "apt-fast" "update"
	install_dependencies "nodejs"
	cd webui

	install_npm_for_arch || {
	    criticalecho-noexit "npm installation failed, skipping npm-dependent components"
	    export SKIP_NPM_INSTALLS=1
	}

	if [ "$SKIP_NPM_INSTALLS" != "1" ]; then
	    npm ci
	else
	    criticalecho-noexit "Skipping npm installation (npm not available on this architecture)"
	fi
}

function Open5GS_nohttp2_soft_install() {
	goodecho "[+] Installing Open5GS dependencies"
	# Create GPG config for root
	mkdir -p /root/.gnupg/
	echo "no-tty" >> /root/.gnupg/gpg.conf
	chmod 700 /root/.gnupg/
	
	install_dependencies "ca-certificates curl gnupg"
	install_dependencies "meson libmongoc2-2 libmongoc-dev"
	install_dependencies "python3-pip python3-setuptools python3-wheel ninja-build build-essential flex bison git cmake libsctp-dev libgnutls28-dev libgcrypt-dev libssl-dev libidn11-dev libmongoc-dev libbson-dev libyaml-dev libnghttp2-dev libmicrohttpd-dev libcurl4-gnutls-dev libnghttp2-dev libtins-dev libtalloc-dev meson"
	ldconfig
	
	# MongoDB GPG key - remove first if exists, then create
	mkdir -p /usr/share/keyrings
	rm -f /usr/share/keyrings/mongodb-server-6.0.gpg
	curl -fsSL https://pgp.mongodb.com/server-6.0.asc | gpg --batch --dearmor -o /usr/share/keyrings/mongodb-server-6.0.gpg
	echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-6.0.gpg] https://repo.mongodb.org/apt/ubuntu jammy/mongodb-org/6.0 multiverse" | tee /etc/apt/sources.list.d/mongodb-org-6.0.list
	
	installfromnet "apt-fast" "-y" "update"
	install_dependencies "mongodb-org"
	
	goodecho "[+] Fetching Open5GS"
	[ -d /telecom/5G ] || mkdir -p /telecom/5G
	cd /telecom/5G
	goodecho "[+] Cloning and installing Open5GS"
	installfromnet "git" "clone" "-b" "nohttp2" "https://github.com/FlUxIuS/open5gs.git"
	cd open5gs
	meson build --prefix=$(pwd)/install
	ninja -C build
	ln -s $(pwd)/build/tests/app/5gc /usr/bin/Open5Gs_deployall
	mkdir -p /data/db
	
	goodecho "[+] Building Web GUI"
	mkdir -p /etc/apt/keyrings
	rm -f /etc/apt/keyrings/nodesource.gpg
	curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --batch --dearmor -o /etc/apt/keyrings/nodesource.gpg
	NODE_MAJOR=20
	echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_$NODE_MAJOR.x nodistro main" | tee /etc/apt/sources.list.d/nodesource.list
	
	installfromnet "apt-fast" "update"
	install_dependencies "nodejs"
	cd webui
	npm ci
}

function Open5GS_0caps_soft_install() {
	goodecho "[+] Installing Open5GS 0caps dependencies"
	# Create GPG config for root
	#mkdir -p /root/.gnupg/
	#echo "no-tty" >> /root/.gnupg/gpg.conf
	#chmod 700 /root/.gnupg/

	install_dependencies "ca-certificates curl gnupg"
	install_dependencies "meson libmongoc2-2 libmongoc-dev"
	install_dependencies "python3-pip python3-setuptools python3-wheel ninja-build build-essential flex bison git cmake libsctp-dev libgnutls28-dev libgcrypt-dev libssl-dev libidn11-dev libmongoc-dev libbson-dev libyaml-dev libnghttp2-dev libmicrohttpd-dev libcurl4-gnutls-dev libnghttp2-dev libtins-dev libtalloc-dev meson"
	ldconfig
	#curl -fsSL https://pgp.mongodb.com/server-6.0.asc | sudo gpg -o /usr/share/keyrings/mongodb-server-6.0.gpg --dearmor
	#echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-6.0.gpg] https://repo.mongodb.org/apt/ubuntu jammy/mongodb-org/6.0 multiverse" | sudo tee /etc/apt/sources.list.d/mongodb-org-6.0.list
	#installfromnet "apt-fast" "-y" "update"
	#install_dependencies "mongodb-org python3-pip python3-setuptools python3-wheel ninja-build build-essential flex bison git cmake libsctp-dev libgnutls28-dev libgcrypt-dev libssl-dev libidn11-dev libmongoc-dev libbson-dev libyaml-dev libnghttp2-dev libmicrohttpd-dev libcurl4-gnutls-dev libnghttp2-dev libtins-dev libtalloc-dev meson"
	goodecho "[+] Feching Open5GS"
	[ -d /telecom/5G ] || mkdir -p /telecom/5G
	cd /telecom/5G
	goodecho "[+] Cloninig and installing Open5GS"
	installfromnet "git" "clone" "-b" "0caps" "https://github.com/FlUxIuS/open5gs.git" "open5gs_0caps"
	cd open5gs_0caps
	meson build --prefix=`pwd`/install
	ninja -C build
	ln -s $(pwd)/build/tests/app/5gc /usr/bin/Open5Gs_nullciph_deployall # Making a quick command
	mkdir -p /data/db # making directory for MongoDB
	goodecho "[+] Building Web GUI"
	#mkdir -p /etc/apt/keyrings
	#curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | sudo gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg
	NODE_MAJOR=20
	#echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_$NODE_MAJOR.x nodistro main" | sudo tee /etc/apt/sources.list.d/nodesource.list
	#installfromnet "apt-fast" "update"
	#install_dependencies "nodejs"
	cd webui
	npm ci
}

function pycrate_soft_install() {
    goodecho "[+] Installing pycrate"
    pip3install "pycrate"
}

function cryptomobile_soft_install() {
    goodecho "[+] Installing CryptoMobile"
    [ -d /root/thirdparty ] || mkdir -p /root/thirdparty
	cd /root/thirdparty
    pip3install pycryptodome
    gitinstall "https://github.com/mitshell/CryptoMobile.git" "cryptomobile_soft_install"
    cd CryptoMobile
    pip3install .
}

function pysctp_soft_install() {
	[ -d /telecom ] || mkdir -p /telecom
	cd /telecom
	export DISTUTILS_USE_SDK=0
	goodecho "[+] Cloninig and installing pysctp"
	installfromnet "git" "clone" "https://github.com/FlUxIuS/pysctp.git"
	cd pysctp
	install_dependencies "libsctp-dev"
	pip3install .
}

function osmobts_suite_soft_install() {
	set -e
    goodecho "[+] Installing OsmoBTS suite dependencies"
    install_dependencies "libmnl-dev libpcsclite-dev liburing-dev libtool libgnutls28-dev libtalloc-dev libsctp-dev lksctp-tools libortp-dev dahdi-source libopenr2-dev libc-ares-dev libtonezone-dev libsqlite3-dev"

    install_lib() {
        local repo_url=$1
        local repo_dir=$2
        local configure_opts=$3

        goodecho "[+] Cloning and installing $repo_dir"
        cd $osmo_src
        installfromnet "git" "clone" "$repo_url" || { echo "Failed to clone $repo_dir"; exit 1; }
        cd $repo_dir
        autoreconf -fi || { echo "autoreconf failed for $repo_dir"; exit 1; }
        ./configure $configure_opts || { echo "configure failed for $repo_dir"; exit 1; }
        make -j$(nproc) || { echo "make failed for $repo_dir"; exit 1; }
        #make check || { echo "make check failed for $repo_dir"; exit 1; }
        make install || { echo "make install failed for $repo_dir"; exit 1; }
        sudo ldconfig || { echo "ldconfig failed for $repo_dir"; exit 1; }
    }

    [ -d /telecom/2G/osmocom ] || mkdir -p /telecom/2G/osmocom
    cd /telecom/2G/osmocom
    mkdir -p tmp/osmo/src
    osmo_src=$(pwd)/tmp/osmo/src

    install_lib "https://gitea.osmocom.org/osmocom/libosmocore.git" "libosmocore"
    install_lib "https://gitea.osmocom.org/osmocom/libosmo-netif.git" "libosmo-netif"
    install_lib "https://gitea.osmocom.org/osmocom/libosmo-abis.git" "libosmo-abis"
    install_lib "https://gitea.osmocom.org/osmocom/libosmo-sccp.git" "libosmo-sccp"
    install_lib "https://gitea.osmocom.org/osmocom/libosmo-sigtran.git" "libosmo-sigtran"
    install_lib "https://gitea.osmocom.org/cellular-infrastructure/libsmpp34.git" "libsmpp34"
    install_lib "https://gitea.osmocom.org/cellular-infrastructure/osmo-mgw.git" "osmo-mgw"
    install_lib "https://gitea.osmocom.org/cellular-infrastructure/libasn1c.git" "libasn1c"
    install_lib "https://gitea.osmocom.org/cellular-infrastructure/osmo-iuh.git" "osmo-iuh"
    install_lib "https://gitea.osmocom.org/cellular-infrastructure/osmo-hlr.git" "osmo-hlr"
    install_lib "https://gitea.osmocom.org/cellular-infrastructure/osmo-msc.git" "osmo-msc" "--enable-iu"
    install_lib "https://gitea.osmocom.org/cellular-infrastructure/osmo-ggsn.git" "osmo-ggsn"
    install_lib "https://gitea.osmocom.org/cellular-infrastructure/osmo-sgsn.git" "osmo-sgsn" "--enable-iu"

    # cleaning
    cd /telecom/2G/osmocom
    rm -R tmp
    cp /root/config/osmobts/nitb/* .
}

function UERANSIM_soft_install() {
	install_dependencies "libsctp-dev lksctp-tools iproute2"
	[ -d /telecom/5G ] || mkdir -p /telecom/5G
	cd /telecom/5G
	goodecho "[+] Cloninig and installing UERANSIM"
	gitinstall "https://github.com/aligungr/UERANSIM" "UERANSIM_soft_install"
	cd UERANSIM
	make -j$(nproc)
}

function UERANSIM_nullciph_soft_install() {
	install_dependencies "libsctp-dev lksctp-tools iproute2"
	[ -d /telecom/5G ] || mkdir -p /telecom/5G
	cd /telecom/5G
	goodecho "[+] Cloninig and installing UERANSIM"
	gitinstall "https://github.com/FlUxIuS/UERANSIM.git" "UERANSIM_nullciph_soft_install" "nullciph"
	cd UERANSIM
	make
}

function bromelia_soft_install() {
	goodecho "[+] Installing bromelia"
	pip3install "bromelia"
}

function pyhss_soft_install() {
	# Used to install bromelia (copy of bromelia_soft_install), so the documented
	# PyHSS was missing. PyHSS moved to github.com/pyhss/pyhss. It is a set
	# of services talking over Redis (>= 7): pyhss_diameter, pyhss_hss and pyhss_api
	# are the minimum; they bind to 127.0.0.1 by default (config.yaml bind_ip).
	goodecho "[+] Installing PyHSS"
	install_dependencies "redis-server"
	[ -d /telecom/core ] || mkdir -p /telecom/core
	cd /telecom/core
	gitinstall "https://github.com/pyhss/pyhss.git" "pyhss_soft_install"
	cd pyhss
	if ! uv venv --clear --seed --python 3.12 .venv; then
		record_build_failure "python" "PyHSS" "uv venv (Python 3.12) failed"
		return 0
	fi
	if ! uv pip install --python .venv/bin/python -r requirements.txt . ; then
		record_build_failure "pip" "PyHSS" "requirements or package install failed"
		return 0
	fi
	for svc in api database diameter geored gsup hss log metric; do
		ln -sf "/telecom/core/pyhss/.venv/bin/pyhss_${svc}" "/usr/local/bin/pyhss_${svc}"
	done
	# PyHSS reads $PYHSS_CONFIG, then /etc/pyhss/config.yaml: start from upstream's.
	mkdir -p /etc/pyhss
	[ -f /etc/pyhss/config.yaml ] || cp config.yaml /etc/pyhss/config.yaml
}

function pysim_soft_install() {
	install_dependencies "pcscd libpcsclite-dev python3-setuptools python3-pycryptodome python3-pyscard python3-pip python3-cryptography pcsc-tools"
	[ -d /telecom/SIM ] || mkdir -p /telecom/SIM
	cd /telecom/SIM
	goodecho "[+] Cloninig and installing PySIM"
	gitinstall "https://github.com/osmocom/pysim.git" "pysim"
	cd pysim
	sed -i '/pyscard/d' requirements.txt
	sed -i '/cryptography/d' requirements.txt
	pip3install -r requirements.txt
}

function sysmoUSIM_soft_install() {
	install_dependencies "python3-pyscard pcscd pcsc-tools"
	[ -d /telecom/SIM ] || mkdir -p /telecom/SIM
	cd /telecom/SIM
	goodecho "[+] Cloninig and installing sysmo-usim-tool"
	gitinstall "https://github.com/sysmocom/sysmo-usim-tool.git" "sysmo-usim-tool"
}

function jss7_soft_install() {
    # Check if the architecture is amd64 or x86_64
    arch=$(uname -m)
    if [[ "$arch" == "amd64" || "$arch" == "x86_64" ]]; then
        install_dependencies "maven"
        [ -d /telecom/2G ] || mkdir -p /telecom/2G
        cd /telecom/2G
        goodecho "[+] Cloning and installing jSS7"
        gitinstall "https://github.com/PentHertz/jss7.git" "jss7"
        cd jss7
        mvn install -DskipTests
    else
        goodecho "[!] Unsupported architecture: $arch. jSS7 installation aborted."
    fi
}

function SCAT_soft_install() {
    [ -d /telecom ] || mkdir -p /telecom
    cd /telecom
    goodecho "[+] Installing SCAT"
    pip3install signalcat[fastcrc]@git+https://github.com/fgsect/scat
}

function py5sig_soft_install() {
    [ -d /telecom ] || mkdir -p /telecom
    cd /telecom
    goodecho "[+] Installing py5sig"
    pipx install git+https://github.com/ANSSI-FR/py5sig.git
}

function SigPloit_soft_install() {
	[ -d /telecom/2G ] || mkdir -p /telecom/2G
	cd /telecom/2G
	goodecho "[+] Cloninig and installing SigPloit"
	gitinstall "https://github.com/FlUxIuS/SigPloit.git" "SigPloit"
	cd SigPloit
	pip3install -r requirements.txt
}

function Modmobmap_soft_install() {
    [ -d /telecom ] || mkdir -p /telecom
    cd /telecom
    goodecho "[+] Installing Modmobmap"
    gitinstall "https://github.com/PentHertz/Modmobmap.git" "Modmobmap_soft_install" "rfswift"
}

function 5greplay_soft_install() {
    local install_dir="/telecom/5G"
    local repo_url="https://github.com/Montimage/5Greplay"
    local dpi_repo_url="https://github.com/Montimage/mmt-dpi.git"
    
    colorecho "[+] Installing 5Greplay and dependencies"
    
    # Install required dependencies
    local dependencies="git gcc g++ make libxml2-dev libpcap-dev libconfuse-dev libsctp-dev"
    install_dependencies "$dependencies"
    
    # Create installation directory
    if [ ! -d "$install_dir" ]; then
        sudo mkdir -p "$install_dir"
    fi
    
    cd "$install_dir" || exit
    
    # Step 1: Install mmt-dpi (required dependency)
    colorecho "[+] Installing mmt-dpi dependency..."
    
    # Remove any existing mmt-dpi directory
    if [ -d "mmt-dpi" ]; then
        colorecho "[!] Removing existing mmt-dpi directory..."
        rm -rf mmt-dpi
    fi
    
    # Clone mmt-dpi with depth 1
    installfromnet "git" "clone" "--depth" "1" "${dpi_repo_url}"
    
    if [ ! -d "mmt-dpi" ]; then
        criticalecho "[-] Failed to clone mmt-dpi repository"
    fi
    
    # Build and install mmt-dpi
    cd mmt-dpi/sdk || criticalecho "[-] mmt-dpi/sdk directory not found"
    
    colorecho "[+] Building mmt-dpi..."
    make -j$(nproc) || {
        criticalecho-noexit "[-] Failed to build mmt-dpi"
        cd "$install_dir"
        return 1
    }
    
    colorecho "[+] Installing mmt-dpi..."
    sudo make install || {
        criticalecho-noexit "[-] Failed to install mmt-dpi"
        cd "$install_dir"
        return 1
    }
    
    goodecho "[+] mmt-dpi installed successfully"
    
    # Go back to install directory and cleanup mmt-dpi source
    cd "$install_dir" || exit
    rm -rf mmt-dpi
    
    # Step 2: Install 5Greplay
    colorecho "[+] Installing 5Greplay..."
    
    # Check if 5Greplay already exists
    if [ -d "5Greplay" ]; then
        colorecho "[!] 5Greplay directory already exists. Pulling latest changes..."
        cd 5Greplay || exit
        installfromnet "git" "pull"
        if [ $? -ne 0 ]; then
            criticalecho-noexit "[-] Failed to update 5Greplay repository"
        fi
    else
        # Clone 5Greplay repository
        gitinstall "$repo_url" "make" ""
        cd 5Greplay || criticalecho "[-] Failed to enter 5Greplay directory"
    fi
    
    # Build 5Greplay. GCC 15 (resolute) defaults to C23, where an empty parameter
    # list (void conf_release();) means (void) and clashes with the real
    # void conf_release(config_t *) declaration. Force gnu17 to restore the old
    # "unspecified args" semantics. Override CC (not CFLAGS) so the Makefile's
    # own CFLAGS += -fPIC -Wall ... are preserved.
    make -j$(nproc) CC="gcc -std=gnu17" || {
        criticalecho-noexit "[-] Failed to build 5Greplay"
        cd "$install_dir"
        return 1
    }
    
    # Install 5Greplay (if there's an install target)
    if grep -q "^install:" Makefile 2>/dev/null; then
        colorecho "[+] Installing 5Greplay..."
        sudo make install || {
            criticalecho-noexit "[-] Failed to install 5Greplay"
            cd "$install_dir"
            return 1
        }
    else
        colorecho "[!] No install target found in Makefile, binaries remain in build directory"
        # Create symbolic links for common binaries if they exist
        if [ -f "5greplay" ]; then
            sudo ln -sf "${install_dir}/5Greplay/5greplay" /usr/local/bin/5greplay 2>/dev/null || true
            goodecho "[+] Created symlink: /usr/local/bin/5greplay"
        fi
    fi
    
    cd "$install_dir" || exit
    
    goodecho "[+] 5Greplay installation completed successfully!"
    goodecho "[+] Installation directory: ${install_dir}/5Greplay"
    
    # Find and display available binaries
    if [ -d "5Greplay" ]; then
        colorecho "[+] Available binaries:"
        find 5Greplay -maxdepth 2 -type f -executable | head -10
    fi
}
### TODO: more More!

function LTESniffer_soft_install() {
	# Upstream targets x86-64 (Intel, 8+ cores for real-time decoding). Its CMakeLists knows SSE/AVX
	# and 32-bit "arm" NEON only, so aarch64 and riscv64 stop at "no SIMD instructions found".
	if [ "$(uname -m)" != "x86_64" ]; then
		criticalecho-noexit "[-] LTESniffer: x86-64 only upstream, skipping on $(uname -m)"
		return 0
	fi
	set +e # best-effort, like the other RAN stacks in this file
	set +o pipefail
	goodecho "[+] Installing LTESniffer (passive LTE sniffer)"
	install_dependencies "build-essential cmake libfftw3-dev libmbedtls-dev libboost-program-options-dev libconfig++-dev libsctp-dev libuhd-dev libboost-system-dev libboost-test-dev libboost-thread-dev libqwt-qt5-dev qtbase5-dev libglib2.0-dev libssl-dev"
	[ -d /telecom/4G ] || mkdir -p /telecom/4G
	cd /telecom/4G
	installfromnet "git" "clone" "https://github.com/SysSec-KAIST/LTESniffer.git"
	# The first cmake run downloads srsRAN2 into build/srsRAN-src. Its CMakeLists appends -Werror
	# after any flags we pass, and GCC 15's new warnings then stop the build (turbodecoder.c):
	# drop that -Werror and configure again.
	# GCC 15 / libstdc++ 15: srsRAN2's C++ uses std::array, std::string and uint8_t without
	# including <array>, <string> or <cstdint> (force-included here, C++ only), and
	# falcon_dci.c declares a C99 `auto i` (implicit int, now an error: back to a warning).
	if [ -d LTESniffer ] && ( cd LTESniffer && mkdir -p build && cd build \
		&& export CFLAGS="${CFLAGS:-} -Wno-implicit-int" \
			CXXFLAGS="${CXXFLAGS:-} -include cstdint -include array -include string" \
		&& cmake ../ && sed -i 's/ -Werror")/")/' srsRAN-src/CMakeLists.txt && cmake ../ \
		&& make -j"$(nproc)" ); then
		ln -sf /telecom/4G/LTESniffer/build/src/LTESniffer /usr/local/bin/LTESniffer
		goodecho "[+] LTESniffer built: /telecom/4G/LTESniffer/build/src/LTESniffer"
	else
		record_build_failure "build" "LTESniffer" "cmake/make failed"
	fi
	set -e
	set -o pipefail
}

function QCSuper_soft_install() {
	goodecho "[+] Installing QCSuper (Qualcomm diag capture to pcap)"
	install_dependencies "android-tools-adb libusb-1.0-0"
	pipx_install_tool "qcsuper" "qcsuper" "qcsuper"
}

function openairinterface5g_soft_install() {
	# OpenAirInterface 5G RAN (gNB + nrUE, USRP). OAI's own "build_oai -I" refuses
	# Ubuntu 26.04 (its supported-distribution list stops at 24.04), so its
	# dependency step is replicated here: the apt packages, asn1c at the fork
	# commit OAI pins, and the SIMDE headers at OAI's pinned commit. build_oai
	# then runs without -I. UHD comes from the base image.
	set +e
	set +o pipefail
	local OAI_TAG="v2.4.0"
	goodecho "[+] Installing OpenAirInterface 5G (${OAI_TAG})"
	install_dependencies "automake build-essential cmake ninja-build pkg-config git libblas-dev liblapack-dev liblapacke-dev libreadline-dev libconfig-dev libsctp-dev libssl-dev libtool patch openssl zlib1g-dev xxd libyaml-cpp-dev bison flex"
	install_dependencies "libuhd-dev uhd-host libboost-all-dev libusb-1.0-0-dev"
	[ -d /telecom/5G ] || mkdir -p /telecom/5G
	if [ ! -x /opt/asn1c/bin/asn1c ]; then
		rm -rf /tmp/asn1c
		if installfromnet git clone https://github.com/mouse07410/asn1c /tmp/asn1c \
			&& ( cd /tmp/asn1c && git checkout 940dd5fa9f3917913fd487b13dfddfacd0ded06e && autoreconf -iv \
				&& CFLAGS="-O2 -fno-strict-aliasing" ./configure --prefix /opt/asn1c/ && make -j"$(nproc)" && make install ); then
			goodecho "[+] asn1c installed in /opt/asn1c"
		else
			record_build_failure "build" "asn1c (OAI)" "build failed; OAI cannot build without it"
		fi
		rm -rf /tmp/asn1c
	fi
	if [ ! -d /usr/include/simde ]; then
		rm -rf /tmp/simde
		if installfromnet git clone https://github.com/simd-everywhere/simde-no-tests.git /tmp/simde \
			&& ( cd /tmp/simde && git checkout -f c7f26b73ba8e874b95c2cec2b497826ad2188f68 ); then
			rm -rf /tmp/simde/.git
			cp -r /tmp/simde /usr/include/simde
		else
			record_build_failure "git" "simde (OAI)" "clone failed"
		fi
		rm -rf /tmp/simde
	fi
	cd /telecom/5G
	installfromnet git clone --depth 1 --branch "$OAI_TAG" https://gitlab.eurecom.fr/oai/openairinterface5g.git
	if [ -d openairinterface5g ] && ( cd openairinterface5g/cmake_targets && ./build_oai --gNB --nrUE -w USRP --ninja -c ); then
		local b
		for b in nr-softmodem nr-uesoftmodem; do
			ln -sf "/telecom/5G/openairinterface5g/cmake_targets/ran_build/build/$b" "/usr/local/bin/$b"
		done
		goodecho "[+] OAI ${OAI_TAG} built: nr-softmodem, nr-uesoftmodem (sample configs: /telecom/5G/openairinterface5g/targets/PROJECTS/GENERIC-NR-5GC/CONF)"
	else
		record_build_failure "build" "openairinterface5g ${OAI_TAG}" "build_oai failed"
	fi
	set -e
	set -o pipefail
}

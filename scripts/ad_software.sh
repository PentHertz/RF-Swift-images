#!/bin/bash
#
# Active Directory (AD) tooling for RF-Swift. Built on top of the network image.
# RF-Swift helpers (install_dependencies / pipx / go install / gitinstall) with
# best-effort build reporting so one failing tool never aborts the image.
#
# The shared AD tools that also live in the network scripts (impacket, responder,
# netexec, DonPAPI, DonPwner) are installed here too via their existing functions.

AD_DIR="/opt/ad"

function ad_apt_tools_install() {
    goodecho "[+] Installing AD apt tooling"
    # crackmapexec is the unmaintained predecessor of NetExec (installed below), so it is no longer pulled in
    install_dependencies "smbclient ldap-utils krb5-user samdump2 onesixtyone nbtscan smbmap dnsutils gcc-mingw-w64-x86-64 libpcap-dev"
}

# Small helper: pipx install with best-effort reporting + optional symlink.
function _ad_pipx() {
    local name="$1" spec="$2" bin="$3"
    pipx install "$spec" \
        || record_build_failure "pip" "$name" "pipx install failed"
    if [ -n "$bin" ] && [ -e "/root/.local/bin/$bin" ]; then
        ln -sf "/root/.local/bin/$bin" "/usr/sbin/$bin"
    fi
    # Best-effort helper: a missing binary (e.g. pipx install failed above and was
    # recorded) must not become this function's exit status and abort the build.
    return 0
}

function ldapdomaindump_soft_install() {
    goodecho "[+] Installing ldapdomaindump"
    install_dependencies "pipx git"; pipx ensurepath
    _ad_pipx "ldapdomaindump" "git+https://github.com/dirkjanm/ldapdomaindump" "ldapdomaindump"
}

function bloodhound_py_soft_install() {
    goodecho "[+] Installing BloodHound.py ingestor"
    install_dependencies "pipx git"; pipx ensurepath
    _ad_pipx "bloodhound.py" "git+https://github.com/fox-it/BloodHound.py" "bloodhound-python"
}

function certipy_soft_install() {
    goodecho "[+] Installing Certipy"
    install_dependencies "pipx git"; pipx ensurepath
    _ad_pipx "certipy" "certipy-ad" "certipy"
}

function mitm6_soft_install() {
    goodecho "[+] Installing mitm6"
    install_dependencies "pipx git"; pipx ensurepath
    _ad_pipx "mitm6" "mitm6" "mitm6"
}

function lsassy_soft_install() {
    goodecho "[+] Installing lsassy"
    install_dependencies "pipx git"; pipx ensurepath
    _ad_pipx "lsassy" "lsassy" "lsassy"
}

function bloodyad_soft_install() {
    goodecho "[+] Installing bloodyAD"
    install_dependencies "pipx git"; pipx ensurepath
    _ad_pipx "bloodyAD" "git+https://github.com/CravateRouge/bloodyAD" "bloodyAD"
}

function certsync_soft_install() {
    goodecho "[+] Installing certsync"
    install_dependencies "pipx git"; pipx ensurepath
    _ad_pipx "certsync" "git+https://github.com/zblurx/certsync" "certsync"
}

function sprayhound_soft_install() {
    goodecho "[+] Installing sprayhound"
    install_dependencies "pipx git"; pipx ensurepath
    _ad_pipx "sprayhound" "sprayhound" "sprayhound"
}

# geckodriver for roadtx's browser-based auth flows (it looks for `geckodriver` on PATH)
GECKODRIVER_VERSION="v0.37.1"  # known-good (with the SHA256s below); the build takes the newest release
GECKODRIVER_SHA256_LINUX64="e815130ea95983e162ae91843b48d3a3ce991735635fce83a647afde21e09f7e"
GECKODRIVER_SHA256_AARCH64="8fd90b951422fbad5b56539fb344dff66eb3f986d615d8d6fde9f1f62dad610c"

function roadtools_soft_install() {
    # ROADtools (dirkjanm) for Entra ID / Azure AD:
    #  - roadrecon: tenant enumeration into roadrecon.db, plus its web GUI (`roadrecon gui`,
    #    http://127.0.0.1:5000); the Angular front end ships prebuilt in the PyPI wheel.
    #  - roadtx: token exchange, device registration, PRT. Its interactive flows
    #    (interactiveauth, keepassauth, browserprtauth...) drive Firefox through geckodriver.
    goodecho "[+] Installing ROADtools (roadrecon + GUI, roadtx)"
    install_dependencies "pipx git"; pipx ensurepath
    _ad_pipx "roadrecon" "roadrecon" "roadrecon"
    _ad_pipx "roadtx" "roadtx" "roadtx"

    local asset sha tmp
    case "$(uname -m)" in
        x86_64|amd64) asset="linux64"; sha="$GECKODRIVER_SHA256_LINUX64" ;;
        aarch64|arm64) asset="linux-aarch64"; sha="$GECKODRIVER_SHA256_AARCH64" ;;
        *) criticalecho-noexit "[-] geckodriver has no $(uname -m) build: roadtx browser flows unavailable"
           return 0 ;;
    esac
    # Newest release. Mozilla publishes only .asc signatures (no checksum file), so the
    # SHA256 check applies to the known-good version; a newer release is TLS-only.
    local gver
    gver=$(latest_release_version mozilla/geckodriver "${GECKODRIVER_VERSION#v}" \
        "https://github.com/mozilla/geckodriver/releases/download/v@V@/geckodriver-v@V@-${asset}.tar.gz")
    [ "v${gver}" = "$GECKODRIVER_VERSION" ] || sha=""
    GECKODRIVER_VERSION="v${gver}"
    tmp=$(mktemp -d)
    if ! installfromnet curl -fsSL -o "$tmp/geckodriver.tar.gz" \
        "https://github.com/mozilla/geckodriver/releases/download/${GECKODRIVER_VERSION}/geckodriver-${GECKODRIVER_VERSION}-${asset}.tar.gz"; then
        record_build_failure "net" "geckodriver" "download failed (${GECKODRIVER_VERSION} ${asset})"
    elif [ -n "$sha" ] && ! echo "${sha}  $tmp/geckodriver.tar.gz" | sha256sum -c -; then
        record_build_failure "net" "geckodriver" "checksum mismatch (${GECKODRIVER_VERSION} ${asset})"
    else
        tar -xzf "$tmp/geckodriver.tar.gz" -C /usr/local/bin geckodriver
        chmod 0755 /usr/local/bin/geckodriver
    fi
    rm -rf "$tmp"
    return 0
}

function kerbrute_soft_install() {
    goodecho "[+] Installing kerbrute (Go)"
    ensure_go
    install_dependencies "git"
    if GOBIN=/usr/local/bin go install github.com/ropnop/kerbrute@latest; then
        goodecho "[+] kerbrute installed: /usr/local/bin/kerbrute"
    else
        record_build_failure "build" "kerbrute" "go install failed"
    fi
}

function sharplaps_soft_install() {
    # SharpLAPS is a C#/.NET tool (reads LAPS passwords from LDAP) meant to run
    # against Windows targets. We stage the repo (source + any prebuilt binary)
    # rather than compiling it on Linux; symlink the .exe if one ships in the repo.
    goodecho "[+] Installing SharpLAPS (LAPS-from-LDAP dumper; staged for target use)"
    [ -d "$AD_DIR" ] || mkdir -p "$AD_DIR"
    cd "$AD_DIR"
    gitinstall "https://github.com/swisskyrepo/SharpLAPS.git" "sharplaps_soft_install"
    if [ -d SharpLAPS ]; then
        local exe; exe=$(find "$AD_DIR/SharpLAPS" -iname 'SharpLAPS.exe' 2>/dev/null | head -1)
        if [ -n "$exe" ]; then
            ln -sf "$exe" /usr/local/bin/SharpLAPS.exe
        else
            goodecho "[+] SharpLAPS staged as source (no prebuilt .exe in repo; build it on/against a Windows target)"
        fi
    else
        record_build_failure "git" "SharpLAPS" "clone failed"
    fi
    # Staging the source is the goal; a missing prebuilt .exe (the normal case for
    # this C#/source-only repo) must not fail the build via the trailing test above.
    return 0
}

function skewrun_soft_install() {
    # skewrun resolves a Domain Controller's time over AD protocols and wraps a
    # target process with libfaketime (LD_PRELOAD) so tools like Impacket/NetExec
    # survive Kerberos KRB_AP_ERR_SKEW without root or touching the system clock.
    goodecho "[+] Installing skewrun (AD clock-skew wrapper)"
    install_dependencies "libfaketime"

    local arch asset
    arch=$(uname -m)
    case "$arch" in
        x86_64|amd64)  asset="skewrun-x86_64-linux-musl" ;;
        aarch64|arm64) asset="skewrun-aarch64-linux-musl" ;;
        *)             asset="" ;;
    esac

    # Prefer the upstream static musl release (no toolchain, tracks latest).
    if [ -n "$asset" ]; then
        installfromnet "wget" "-O" "/usr/local/bin/skewrun" "https://github.com/JVBotelho/skewrun/releases/latest/download/$asset"
        if [ -s /usr/local/bin/skewrun ] && head -c4 /usr/local/bin/skewrun | grep -q $'\x7fELF'; then
            chmod +x /usr/local/bin/skewrun
            goodecho "[+] skewrun installed: /usr/local/bin/skewrun"
            return 0
        fi
        rm -f /usr/local/bin/skewrun
        record_build_failure "download" "skewrun" "release binary download failed; falling back to cargo"
    fi

    # No prebuilt binary for this arch (e.g. riscv64) or the download failed:
    # build from crates.io using the cargo toolchain from corebuild's rust_tools.
    if command -v cargo >/dev/null 2>&1; then
        cargo install skewrun --root /usr/local \
            || record_build_failure "build" "skewrun" "cargo install failed"
    else
        record_build_failure "build" "skewrun" "no prebuilt binary for $arch and cargo unavailable"
    fi
}

function evil_winrm_soft_install() {
    goodecho "[+] Installing evil-winrm (Ruby gem)"
    install_dependencies "ruby ruby-dev build-essential libssl-dev"
    gem install evil-winrm || record_build_failure "build" "evil-winrm" "gem install failed"
    return 0
}

function coercer_soft_install() {
    goodecho "[+] Installing Coercer"
    pipx_install_tool "coercer" "coercer" "coercer"
}

function targetedkerberoast_soft_install() {
    goodecho "[+] Installing targetedKerberoast"
    install_dependencies "python3-venv git"
    [ -d "$AD_DIR" ] || mkdir -p "$AD_DIR"
    cd "$AD_DIR"
    gitinstall "https://github.com/ShutdownRepo/targetedKerberoast.git" "targetedkerberoast_soft_install" || true
    if [ -d targetedKerberoast ]; then
        cd targetedKerberoast
        python3 -m venv venv
        rfswift_pip ./venv/bin/python install -r requirements.txt \
            || record_build_failure "pip" "targetedKerberoast" "requirements install failed"
        cat > /usr/local/bin/targetedKerberoast <<WRAP
#!/bin/bash
exec "$AD_DIR/targetedKerberoast/venv/bin/python" "$AD_DIR/targetedKerberoast/targetedKerberoast.py" "\$@"
WRAP
        chmod +x /usr/local/bin/targetedKerberoast
    else
        record_build_failure "git" "targetedKerberoast" "clone failed"
    fi
    return 0
}

function adminer_soft_install() {
    # AD Miner: Cypher queries over a BloodHound Neo4j (4.4.x) graph -> static
    # HTML AD risk report (render_<prefix>/ in the CWD). Not on PyPI, and it needs
    # two Python 3.14 fixes, so pipx-install a patched local checkout:
    #  * pyproject pins numpy==2.1.1, which has no cp314 wheels -> relax to >=2.1.1
    #  * 3.14 made "forkserver" the default multiprocessing start method on Linux;
    #    AD Miner's Pool workers read a global (nodes_cache) that only the parent
    #    sets, so force "fork" as on <= 3.13.
    goodecho "[+] Installing AD Miner"
    install_dependencies "pipx git"
    pipx ensurepath > /dev/null 2>&1 || true
    [ -d "$AD_DIR" ] || mkdir -p "$AD_DIR"
    cd "$AD_DIR"
    # Drop our patches from a previous run so gitinstall's `git pull` can fast-forward
    if [ -d AD_Miner ]; then git -C AD_Miner checkout -- . || true; fi
    gitinstall "https://github.com/AD-Security/AD_Miner.git" "adminer_soft_install" || return 0
    cd AD_Miner
    sed -i -E 's/^([[:space:]]*numpy[[:space:]]*=[[:space:]]*)"==([^"]+)"/\1">=\2"/' pyproject.toml
    grep -q 'set_start_method("fork"' ad_miner/__main__.py \
        || sed -i '1a import multiprocessing as _rfswift_mp; _rfswift_mp.set_start_method("fork", force=True)  # RF-Swift: py3.14 defaults to forkserver' ad_miner/__main__.py

    local pipx_args=(--force)
    # No riscv64 numpy wheels on PyPI: reuse Ubuntu's python3-numpy instead of
    # compiling numpy inside the pipx venv
    if [ "$(uname -m)" = "riscv64" ]; then
        install_dependencies "python3-numpy"
        pipx_args+=(--system-site-packages)
    fi
    if pipx install "${pipx_args[@]}" "$AD_DIR/AD_Miner"; then
        [ -e /root/.local/bin/AD-miner ] && ln -sf /root/.local/bin/AD-miner /usr/local/bin/AD-miner
    else
        record_build_failure "pip" "AD_Miner" "pipx install failed"
    fi
    return 0
}

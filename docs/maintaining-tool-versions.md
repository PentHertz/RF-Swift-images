# Maintaining manually-pinned tool versions

Some tools in `scripts/*.sh` carry a version string in their script, as opposed to tools
that always pull `latest`, a distro package, or build from a tracked git branch. This page
lists those versions and how to keep them current.

## Newest release at build time

Most of these tools **take their newest release on every build**. The version in the script
is the **known-good fallback**, used when:

- the newest-release lookup fails (GitHub/vendor down, network issue), or
- the newest release no longer ships the asset the installer expects (renamed file, dropped
  architecture or Ubuntu build, missing companion patch).

Builds never install anything older than known-good. The helpers live in `scripts/common.sh`:
`latest_release_version OWNER/REPO KNOWN_GOOD [URL_TEMPLATE...]` and `pick_version`. A
URL template is the download URL with `@V@` in place of the version. GitHub's newest release
is read from the `/releases/latest` redirect, which needs no API call and so has no rate limit.

Every fallback is written to the image's build report under category **`fallback`**, with
the reason, for example `4.0.0 has no die_4.0.0_Ubuntu_26.04_amd64.deb; built known-good 3.21`.
Read it with `make report IMG=<image>` or in the CI job summary. A fallback is not an error.
It means upstream changed something and that installer (or its known-good version) needs a look.

**Seven-day wait.** `latest_release_version` only takes a GitHub release once it is at least
7 days old (`RFSWIFT_MIN_RELEASE_AGE_DAYS` in `scripts/common.sh`, `0` turns it off), because
hijacked releases are usually caught within days. The age counts from the newest of the
publication date and the files' upload dates, so replacing a file restarts the wait. Until then,
or if the date cannot be read, the build uses known-good and records a `fallback` entry. An
urgent security fix can be taken early by reviewing it and bumping known-good in the script.
The same wait applies to PyPI and npm packages and their dependencies, through `UV_EXCLUDE_NEWER`,
`PIP_UPLOADED_PRIOR_TO` and `npm_config_before`, set in `common.sh` for the installers only. Ubuntu's
pip 25.1 ignores that setting, so installers use a pinned newer pip (`RFSWIFT_PIP_VERSION`): call
`pip install`, `pip3install`, or `rfswift_pip <venv>/bin/python install ...` for a virtualenv, never
`<venv>/bin/pip` or `python -m pip`. A package that requires a version younger than the wait fails to
install and is listed in the build report. Tools installed with `uv tool` keep the wait for later
`uv tool upgrade` runs.

The wait does not cover Go, Node.js and hostapd (`pick_version` with their own lookup), installers
that download `releases/latest`, use Go's `@latest` or build a git branch, projects installed from
their own lock file (`uv sync`, `npm ci`), Rust crates, Ruby gems, or a pip that an upstream
install script runs itself.

**When the lookup actually runs.** The newest release is fetched when an install layer is
rebuilt, not when a cached layer is reused:

- **CI:** install layers re-run on every image build. The registry cache is only read
  (`--cache-to` is off), and `COPY scripts` comes before the installs. But CI only builds an
  image when its files change or on a manual `force_all` dispatch, so an upstream release on
  its own does not trigger a build.
- **Local:** buildx reuses cached layers when nothing changed. Use `make <image> NO_CACHE=1`
  to force a fresh lookup.

Integrity checks are kept where upstream publishes checksums:

| Tool | Newest release is verified with |
|------|---------------------------------|
| Node.js (v24 line) | that release's `SHASUMS256.txt` |
| Craft Anything | that release's `SHA256SUMS.txt` |
| Go | the sha256 from go.dev's release list (new: the old install had no check) |
| OWASP ZAP | the SHA-256 of `ZAP_<ver>_Linux.tar.gz` in `ZapVersions.xml` (zaproxy/zap-admin), the feed ZAP's own update check reads |
| bulk_extractor | that release's `SHA256SUMS` |
| fq | that release's `checksums.txt` (amd64 and arm64; riscv64 installs Ubuntu's `fq` package) |
| zteOnu | the Go checksum database (`go install` of the release tag's module) |
| See | the ed25519 signature in that release's `update-linux-<arch>.json` (the check See's own updater makes), against See's update public key pinned as `SEE_UPDATE_PUBKEY` in `corebuild.sh` |
| geckodriver | **TLS only**: Mozilla publishes `.asc` signatures but no checksum file. The pinned SHA256 still applies when the known-good version is installed |

**Still pinned** (the build installs exactly the version in the script): Kaleido (v1.x is a
different distribution), LLVM (toolchain major, bump deliberately),
CRC RevEng and delsum (rare releases), Binary Refinery (built from source), cpu_rec and binbloom
(pinned by the commit of their release tag), CRC Beagle, crchack and Blutter (no releases:
pinned to a commit), and the vendor downloads Burp Suite and Little Snitch.

## Tracking upstream against a reviewed version

Some tools take upstream's newest code at every build, but the installer records the last
version someone reviewed. If a build installs something newer, it adds an entry to the build
report under category **`review`**. The build still succeeds; the entry means "read the diff,
then move the marker":

| Tool | Marker | File |
|------|--------|------|
| Vulnhuntr | `VULNHUNTR_REVIEWED_COMMIT` (main) | `llm_software.sh` |
| CodeGraph | `CODEGRAPH_REVIEWED_VERSION` (npm release) | `llm_software.sh` |
| fpv_capture host tools | `FPVCAPTURE_REVIEWED_COMMIT` (master) | `sdr_hacks.sh` |

The fpv_capture installer also adds a `review` entry when a release newer than
`FPVCAPTURE_RELEASE` is out, because its boot files stay pinned by SHA-256.

## Checking versions

A helper script compares the versions in the scripts with upstream. For floating tools it
tells you when the known-good fallback has fallen behind:

```sh
# check everything (needs network; GitHub API is rate-limited — set GITHUB_TOKEN to raise it)
python3 scripts/maintenance/check_tool_versions.py

# check a subset, or emit JSON
python3 scripts/maintenance/check_tool_versions.py --only jadx uv sdrangel
python3 scripts/maintenance/check_tool_versions.py --json

# bump a *simple* tool in place (edits the .sh), to latest or to an explicit version
python3 scripts/maintenance/check_tool_versions.py --bump jadx
python3 scripts/maintenance/check_tool_versions.py --bump jadx=1.5.7

python3 scripts/maintenance/check_tool_versions.py --list   # all known pins + class
```

Each pin has a **class** that says how safe a bump is:

- **simple** — the version is a standalone string; `--bump` can edit it directly. Still
  confirm the new release ships the same asset layout before building.
- **needs-care** — a bump *also* requires changing a SHA256 constant, an asset/file name, a
  companion patch, or crosses a major version. `--bump` refuses these and prints the reason;
  edit the script by hand.
- **locked** — must stay pinned. Do not bump.
- **manual** — vendor download with no machine-readable "latest"; check the URL by hand.

> Why the care? A version bump is often **not** just a number. Examples found in this repo:
> geckodriver / Kaleido / Node / Craft Anything carry `SHA256` constants that must match the
> new artifact; DIE and sdrangel encode the version in the **asset file name** (and DIE 4.0.0
> dropped the Ubuntu build, sdrangel v8 dropped the tarball); hostapd needs a matching
> `hostapd-<ver>-wpe.patch` from aircrack-ng.

## Tracked pins

Versions below are the values in the scripts as of 2026-11-21. Every tool in the **simple**
and **needs-care** tables takes the newest release at build time, except **kaleido**,
**llvm**, **delsum**, **binary-refinery**, **reveng**, **cpu-rec** and **binbloom**, so for those tools the version shown is the known-good fallback. The classes still
describe how safe it is to bump that fallback.

### simple (auto-bumpable)

| Tool | Version | File | Upstream |
|------|---------|------|----------|
| jadx | 1.5.7 | `mobile_software.sh` | skylot/jadx |
| ipsw | 3.1.764 | `mobile_software.sh` | blacktop/ipsw |
| uv | 0.14.0 | `corebuild.sh` | astral-sh/uv |
| arduino-ide | 2.3.11 | `hardware.sh` | arduino/arduino-ide |
| imhex | 1.38.1 | `reverse_software.sh` | WerWolv/ImHex |
| whispercpp | 1.9.6 | `llm_software.sh` | ggml-org/whisper.cpp |
| cyberether | 1.20.1 | `sdr_softwares.sh` | luigifcruz/CyberEther |
| qflipper | 1.3.3 | `rf_tools.sh` | flipperdevices/qFlipper (x86_64 AppImage only) |
| see | 0.4.8 | `corebuild.sh` | wibus-wee/see (amd64, arm64) |
| bkcrack | 1.8.3 | `reverse_software.sh` | kimci86/bkcrack (source tarball of the release tag) |
| delsum | 1.0.0 | `corebuild.sh` | 8051Enthusiast/delsum (built with `cargo install --locked` from crates.io) |
| fq | 0.18.0 | `corebuild.sh` | wader/fq (amd64, arm64; riscv64 uses Ubuntu's package) |
| zteonu | 0.1.3 | `hardware.sh` | Septrum101/zteOnu (`go install` of the release tag, every arch) |
| binary-refinery | 0.11.4 | `reverse_software.sh` | PyPI `binary-refinery` (source package with Cython extensions) |

### needs-care

| Tool | Version | File | Caveat on bump |
|------|---------|------|----------------|
| geckodriver | 0.37.1 | `ad_software.sh` | update `GECKODRIVER_SHA256_LINUX64` / `_AARCH64` |
| kaleido | 0.2.1 | `reverse_software.sh` | v1.x is pip-only (no prebuilt binary) + has SHA consts |
| node-llm | 24.24.0 | `llm_software.sh` | tracks the **v24 LTS** line on purpose; update `LLM_NODE_SHA256_*` |
| craft | 0.7.0 | `llm_software.sh` | update `CRAFT_SHA256_X86_64` / `_AARCH64` / `_RISCV64` |
| ghidra | 12.2 | `reverse_software.sh` | `ghidra_date` must match the release build date |
| die | 4.0.0 | `reverse_software.sh` | since 4.0 the `.deb` is named by Ubuntu codename; uses `noble` until a `resolute` build ships. 4.0.0 regresses against 3.21 (see the script comment) |
| sdrangel | 8.4.0 | `sdr_softwares.sh` | version is in the tag **and** the `.deb` file name |
| go | 1.27.5 | `corebuild.sh` | toolchain; bump deliberately, rebuild dependents |
| llvm | 23 | `sast_software.sh` | major-only via apt.llvm.org; verify resolute packaging + dependents |
| sniffle-fw | 1.11.0 | `rf_tools.sh` | firmware; confirm the per-board `.hex` asset set is unchanged |
| hostapd | 2.11 | `rf_tools.sh` | needs a matching `hostapd-<ver>-wpe.patch` in aircrack-ng (2.12 has none yet) |
| dsview | 1.3.4 | `hardware.sh` | **PentHertz fork**; cut a fork release before bumping |
| pulseview | 0.4.4 | `hardware.sh` | **PentHertz fork**; cut a fork release before bumping |
| antsdr-uhd | 4.1.0.0 | `sdr_peripherals.sh` | PentHertz repackage of MicroPhase UHD |
| fpv-capture | 0.2 | `sdr_hacks.sh` | AntSDR boot files: asset names change between releases (v0.1 carried a build date, v0.2 the version); update the names and SHA-256 in `FPVCAPTURE_BOOTFILES`, and review the host tools (`FPVCAPTURE_REVIEWED_COMMIT`) |
| zap | 2.17.1 | `network_common.sh` | update `ZAP_SHA256` (the release notes list it); 2.18 raises the minimum to Java 21, which the image already uses |
| bulk-extractor | 2.2.0 | `reverse_software.sh` | update `BULK_EXTRACTOR_SHA256` from the release's `SHA256SUMS` |
| cpu-rec | 1.1 | `reverse_software.sh` | pinned by commit: set `CPU_REC_COMMIT` to the new tag's commit and update its `# v<ver>` comment |
| binbloom | 2.1 | `reverse_software.sh` | pinned by commit: set `BINBLOOM_COMMIT` to the new tag's commit and update its `# v<ver>` comment |
| reveng | 3.0.6 | `corebuild.sh` | SourceForge project `reveng` (the checker reads its file feed); update `REVENG_SHA256` for `reveng-<ver>.tar.xz` from the release's `SHA256SUMS` |
| cvedeck | 0.2.0 | `network_common.sh` | review the new release first (young single-maintainer project), then update `CVEDECK_SHA256` for `CVEDeck_<ver>_amd64.deb` |

### locked (do not bump)

None at the moment. scapy was locked at 2.5.0 for Mirage, whose BLE code used `HCI_Cmd_*` names
scapy renamed after 2.5.0; Mirage 1.3 (`PentHertz/mirage2`) uses the new names, so scapy floats.

### manual (vendor downloads — check the URL by hand)

| Tool | Version | File | Where to check |
|------|---------|------|----------------|
| burp | 2026.12.4 | `network_common.sh` | https://portswigger.net/burp/releases |
| little-snitch | 1.1.1 | `corebuild.sh` | https://obdev.at/products/littlesnitch/ |
| crchack | commit `0f40f3e` | `corebuild.sh` | https://github.com/resilar/crchack/commits (no releases; move `CRCHACK_COMMIT`) |
| blutter | commit `4a60ac6` | `mobile_software.sh` | https://github.com/worawit/blutter/commits/main (no releases; move `BLUTTER_COMMIT`) |
| crcbeagle | commit `86e54fb` | `corebuild.sh` | https://github.com/colinoflynn/crcbeagle/commits (no releases; move `CRCBEAGLE_COMMIT`) |

> Old Python versions are not pinned here: tools that need one (bluing needs 3.10)
> get it from `uv python install <ver>` and a `uv venv --seed --python <ver>` venv behind a
> wrapper. uv serves current patch releases for amd64, arm64 and riscv64.

## Other vendor / firmware blobs (not tracked by the checker)

These also carry hardcoded versions but are vendor SDKs, device firmware, or PentHertz
re-hosted artifacts; bumping them means re-packaging/re-hosting, not editing a number. Update
by hand when you refresh the artifact:

- Harogic SAStudio4 (`sa_devices.sh`), Harogic SGStudio / H2 API, Harogic HTRA SDK
- Harogic VNA Studio (`cal_devices.sh`, `HAROGIC_VNA_VERSION` plus the two `HAROGIC_VNA_SHA256_*`
  values, taken from the SHA-256 digests GitHub shows for the `vna_<version>` release assets)
- SignalHound SDK (`sa_devices.sh`, dated zip), FTDI D2XX (`gr_oot_modules.sh`)
- AMD GPU installer (`corebuild.sh`), nRF Sniffer for BLE (`rf_tools.sh`)
- btlejack (`rf_tools.sh`), dex2jar (`mobile_software.sh`), injectable-firmware / blerp /
  lr2021 / esp-sdr-bridge firmware, libresdr B2xx images, quictls openssl fork
- **URH** — installed via the PentHertz `urh-ng` repackage (`sdr_softwares.sh`, pinned at the
  repackage version, not upstream URH). Bump by cutting a new `urh-ng` release first.
- **rev.ng** (`reverse_software.sh`): a rolling build with no versions, checksums or signatures.
  Builds take the newest archive (its name carries the commit, kept in
  `/opt/revng/REVNG_BUILD`), check it against the `checksums.sha256` inside it and decompile a
  test program. Nothing to bump.
- **Open Suite** (`network_common.sh`): timestamped releases, several a day. Builds take the
  newest, check it against that release's `SHA256SUMS` and record the tag in
  `/opt/opensuite/RELEASE`. Nothing to bump.

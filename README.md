# ALTOVPN-WG

Official public release channel, update manifests, and one-line installers for **ALTOVPN-WG** across **Windows**, **macOS**, and **Ubuntu Linux**.

Every installer script automatically resolves the latest release manifest, verifies exact byte size and **SHA-256** checksum before execution, and configures the privileged WireGuard background helper service.

---

## Quick Install (All 3 Platforms)

### 1. Windows 10 / 11 (`x64` — Stable)

Open **PowerShell** and run:

```powershell
irm https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install.ps1 | iex
```

<details>
<summary>Windows Beta Channel / Silent Install Options</summary>

```powershell
# Install Beta preview channel
$env:ALTOVPN_CHANNEL = "beta"; irm https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install.ps1 | iex

# Unattended / quiet installation
$env:ALTOVPN_QUIET = "1"; irm https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install.ps1 | iex
```
</details>

---

### 2. macOS 13+ (`Apple Silicon arm64` & `Intel x64` — Stable)

Open **Terminal** and run:

```bash
curl -fsSL https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install-macos.sh | bash
```

- Automatically detects **Apple Silicon (`arm64`)** vs **Intel (`x64`)**.
- Verifies **SHA-256**, installs `ALTOVPN-WG.app` into `/Applications`, clears Gatekeeper quarantine attributes, installs the one-time LaunchDaemon helper (`com.altotech.altovpn-wg.helper`), and launches the app.

<details>
<summary>macOS Beta Channel Option</summary>

```bash
curl -fsSL https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install-macos.sh | ALTOVPN_CHANNEL=beta bash
```
</details>

---

### 3. Ubuntu 22.04 LTS / 24.04 LTS (`amd64` & `arm64` — Alpha Preview)

Open **Terminal** and run:

```bash
curl -fsSL https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install-ubuntu.sh | bash
```

- Automatically detects **`amd64` (`x86_64`)** vs **`arm64` (`aarch64`)**.
- Self-contained `.NET 8` runtime (no manual .NET SDK/runtime installation required).
- Verifies **SHA-256**, installs `.deb` + GTK/WebKitGTK/WireGuard dependencies via `apt`, enables `altovpn-wg-helper.service` (`systemd`), and registers the `altovpn-wg` desktop launcher.

<details>
<summary>Universal Unix One-Liner (Auto-detects macOS or Ubuntu)</summary>

```bash
curl -fsSL https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install.sh | bash
```
</details>

---

## Platform & Channel Matrix

| Operating System | Architecture | Active Channel | Current Version | Manifest | Direct Release Page |
| --- | --- | --- | --- | --- | --- |
| **Windows 10 / 11** | `win-x64` | **Stable** / Beta | `V.2026.49.1.2` | [`stable.json`](stable.json) / [`beta.json`](https://github.com/altoglobal-gif/ALTOVPN-WG-UPDATES/blob/beta/beta.json) | [`v2026.49.1.2`](https://github.com/altoglobal-gif/ALTOVPN-WG-UPDATES/releases/tag/v2026.49.1.2) |
| **macOS 13+** | `arm64` & `x64` | **Stable** / Beta | `V.2026.49.1.2` | [`macos-stable.json`](macos-stable.json) / [`macos-beta.json`](https://github.com/altoglobal-gif/ALTOVPN-WG-UPDATES/blob/beta/macos-beta.json) | [`v2026.49.1.2-macos`](https://github.com/altoglobal-gif/ALTOVPN-WG-UPDATES/releases/tag/v2026.49.1.2-macos) |
| **Ubuntu 22.04 / 24.04** | `amd64` & `arm64` | **Alpha** | `V.2026.49.1.2-alpha.1` | [`ubuntu-alpha.json`](ubuntu-alpha.json) | [`ubuntu-alpha-v.2026.49.1.2-alpha.1`](https://github.com/altoglobal-gif/ALTOVPN-WG-UPDATES/releases/tag/ubuntu-alpha-v.2026.49.1.2-alpha.1) |

---

## Security & Update Architecture

This repository is intentionally separate from the private application source tree so installed desktop clients and bootstrap scripts can verify and download signed/hashed releases without embedding a GitHub token.

1. **Bootstrap & In-App Checksum Verification**:
   - **Windows (`install.ps1` & `AltoVpnWgHelper`)**: Verifies exact byte length, `SHA-256` digest, and Windows Authenticode signature before starting Setup. Clean installs deploy the full `-win-x64-setup.exe` bundle (Desktop Client + `AltoVpnWgHelper` + WireGuard); in-app updates use the lean `-win-x64-app-update.exe` package without UAC prompts.
   - **macOS (`install-macos.sh` & `AltoVpnWgMacHelper`)**: Verifies exact byte length and `SHA-256` digest before mounting `.dmg` and verifying bundle `codesign` integrity.
   - **Ubuntu (`install-ubuntu.sh` & `AltoVpnWgLinuxHelper`)**: Verifies exact byte length and `SHA-256` digest before installing via `apt` / `dpkg`, with root-owned staging to prevent TOCTOU tampering.
2. **Legacy Safe Main Bridge (`latest.json` -> `stable.json`)**:
   - Legacy Windows clients read [`latest.json`](latest.json) and follow its HTTPS-only `nextManifestUrl` to [`stable.json`](stable.json).
3. **Manifest Channel Guard**:
   - Automated CI validation (`Manifest channel guard`) enforces version formatting, channel hierarchy (`Beta >= Stable`), GitHub Release asset presence, exact byte sizes, and matching `sha256` digests on every manifest update.
   - Historical release notes are archived in [`release-notes/`](release-notes/) and [`VERSION_HISTORY.md`](VERSION_HISTORY.md).

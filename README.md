# Electron App Reverse Engineering (Cross-Agent Skill)

Skill lintas-agent siap pakai untuk membedah aplikasi desktop berbasis Electron (`.AppImage`, `app.asar`, `.dmg`) menjadi peta API backend, alur OAuth/auth, custom headers, dan skrip replikasi headless.

Dirancang agar kompatibel penuh dengan standar **AgentSkills**, **Antigravity**, **Claude Desktop / Claude Code**, **OpenAI Codex**, **OpenCode**, **Hermes Agent**, **Cursor**, **Cline**, dan **OpenClaw**.

---

## Isi Paket

```text
.
├── electron-app-reverse-engineering/       # Full source skill (UTF-8 tanpa BOM, LF, valid lintas-agent)
│   ├── SKILL.md
│   └── references/
│       └── zcode-api-map.md
├── dist/
│   ├── electron-app-reverse-engineering.skill   # Untuk import GUI Claude Desktop / tool kompatibel .skill
│   ├── electron-app-reverse-engineering.zip     # Arsip .zip universal
│   └── electron-app-reverse-engineering.tar.gz  # Arsip .tar.gz untuk terminal Linux/macOS/WSL
├── install.ps1                             # Installer otomatis Windows PowerShell / pwsh + cek SHA-256
├── install.sh                              # Installer otomatis Linux/macOS/WSL/Git Bash + cek SHA-256
├── verify.py                               # Skrip validasi struktur, schema YAML, dan arsip dist/
├── CHECKSUMS.sha256                        # Checksum SHA-256 seluruh artefak utama
└── LICENSE                                 # MIT License
```

---

## Instalasi Cepat

### Opsi A — Windows (PowerShell / `pwsh`)

```powershell
git clone https://github.com/DauzTroublemaker/electron-app-reverse-engineering-skill.git
cd electron-app-reverse-engineering-skill

# Preview agent yang terdeteksi
.\install.ps1 -Target all -DryRun

# Pasang ke semua agent lokal yang terdeteksi (atau target spesifik)
.\install.ps1 -Target all
# Contoh target spesifik:
.\install.ps1 -Target claude,codex,opencode,hermes,cursor,antigravity

# Pasang ke folder project tertentu (.agents/skills & .claude/skills)
.\install.ps1 -ProjectDir "D:\path\to\your-project"
```

### Opsi B — Linux / macOS / WSL / Git Bash

```bash
git clone https://github.com/DauzTroublemaker/electron-app-reverse-engineering-skill.git
cd electron-app-reverse-engineering-skill
chmod +x install.sh

# Preview target
./install.sh --target all --dry-run

# Pasang ke semua agent yang terdeteksi
./install.sh --target all
# Atau target spesifik:
./install.sh --target claude,codex,opencode,hermes,cursor,agents

# Pasang ke folder project tertentu
./install.sh --project /path/to/your-project
```

### Opsi C — Import Manual / GUI (Tanpa Git)

- **Claude Desktop (GUI):** Buka menu **Skills / Customize** lalu import file `dist/electron-app-reverse-engineering.skill`.
- **Desktop / CLI Agent lainnya:** Unduh `dist/electron-app-reverse-engineering.zip` (atau `.tar.gz`), ekstrak folder `electron-app-reverse-engineering/`, lalu salin ke direktori skills agent Anda:
  - **Claude Code:** `~/.claude/skills/electron-app-reverse-engineering/`
  - **OpenAI Codex (Desktop & CLI):** `~/.codex/skills/electron-app-reverse-engineering/`
  - **OpenCode CLI:** `~/.config/opencode/skills/electron-app-reverse-engineering/`
  - **Hermes (Desktop & CLI):** `~/.hermes/skills/electron-app-reverse-engineering/`
  - **Cursor:** `~/.cursor/skills/electron-app-reverse-engineering/`
  - **Cline / Antigravity:** `~/.cline/skills/` atau `~/.agents/skills/`
  - **OpenClaw:** `~/.openclaw/skills/` (atau `~/.openclaw/skills-a/` jika memakai layout partisi)

---

## Verifikasi Integritas

```bash
python verify.py
```

Skrip `verify.py` memastikan:
1. Tidak ada symlink/junction, UTF-8 BOM, maupun CRLF (`\r\n`) pada file skill.
2. Frontmatter `SKILL.md` valid untuk standar ketat AgentSkills maupun `metadata.hermes`.
3. Seluruh file referensi (`references/zcode-api-map.md`) tersedia dan tidak terputus.
4. Isi arsip `.skill`, `.zip`, dan `.tar.gz` di `dist/` cocok byte-for-byte dengan folder sumber.

---

## Prasyarat Runtime saat Menggunakan Skill

Skill ini bersifat **self-contained** (hanya membutuhkan `SKILL.md` + `references/zcode-api-map.md`). Saat menjalankan prosedur reverse engineering di target aplikasi Electron, pastikan tools berikut tersedia di terminal:
- Node.js / `npx` (untuk `npx @electron/asar extract`)
- `curl`, `grep`, `sort`
- Environment Linux/WSL (untuk ekstraksi `.AppImage` via `--appimage-extract`)

---

## Lisensi

[MIT](./LICENSE)

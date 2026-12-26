# `papilon-id/odoo`

| | Official `odoo` | `ghcr.io/papilon-id/odoo` | Notes |
| :--- | :--- | :--- | :--- |
| **Base OS** | `ubuntu:noble` | `ubuntu:26.04` | |
| **Python** | 3.12 | 3.14 (`uv` venv) | Odoo 20 supports 3.12-3.14 |
| **Source** | Nightly `.deb` | `odoo/odoo@20.0` | |
| **PDF** | `wkhtmltopdf` | `paper-muncher` + `wkhtmltopdf` | Switchable in Odoo settings |
| **RTL / Node** | `node-less`, `nodejs`, `rtlcss` | Dropped | Not needed for LTR (`en`, `id`) |
| **Fonts** | `fonts-noto-cjk` | `fonts-noto-cjk`, `fonts-noto-core`, `fonts-dejavu-core`, `fonts-liberation` | |
| **CI** | - | Build-time import check + `postgres:18` `/web/health` | Blocks broken commits before pushing `:20` |
| **Tags** | `:20`, `:20.0` | `:20`, `:20-YYYYMMDD`, `:20-<sha>` | |
| **Arch** | `amd64`, `arm64`, `ppc64le` | `amd64` only | |
| **Runtime** | Environments, Mounts/Volumes, Ports | Same + `ADMIN_PASSWD` / `ADMIN_PASSWD_FILE` | Drop-in replacement ([docs](https://github.com/docker-library/docs/tree/master/odoo)) |

## Bundled 3rd-Party Dependencies

| Feature / Addon | Packages | Notes |
| :--- | :--- | :--- |
| **QZ Tray** | `cryptography`, `pyOpenSSL` | Request signing for silent printing |

## Usage

```bash
podman build -f Containerfile -t ghcr.io/papilon-id/odoo:20 .
```

```ini
# odoo.container
Image=ghcr.io/papilon-id/odoo:20
# Image=ghcr.io/papilon-id/odoo:20-20261224
```

### Generate `admin_passwd` Hash (`pbkdf2_sha512`)
```bash
podman exec -it odoo odoo-hash-passwd
# Or non-interactive:
printf 'your-master-password' | podman exec -i odoo odoo-hash-passwd
```

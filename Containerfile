# syntax=docker/dockerfile:1

ARG UBUNTU_TAG=26.04
ARG ODOO_BRANCH=20.0
ARG ODOO_SHA=
ARG PAPER_MUNCHER_VERSION=v0.11.0
ARG WKHTMLTOPDF_VERSION=0.12.6.1-3
ARG WKHTMLTOPDF_SHA1=967390a759707337b46d1c02452e2bb6b2dc6d59

# Stage 1: Builder
FROM docker.io/library/ubuntu:${UBUNTU_TAG} AS builder

ARG ODOO_BRANCH
ARG ODOO_SHA

ENV DEBIAN_FRONTEND=noninteractive \
    UV_LINK_MODE=copy \
    UV_COMPILE_BYTECODE=1 \
    UV_PYTHON_DOWNLOADS=never \
    UV_PYTHON=/usr/bin/python3.14

COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv

RUN --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    --mount=type=cache,target=/var/cache/apt,sharing=locked \
    <<EOT
set -eux
rm -f /etc/apt/apt.conf.d/docker-clean
apt-get update -qy
apt-get install -qy \
    -o APT::Install-Recommends=false \
    -o APT::Install-Suggests=false \
    build-essential \
    ca-certificates \
    curl \
    git \
    libffi-dev \
    libfreetype-dev \
    libjpeg-dev \
    liblcms2-dev \
    libldap2-dev \
    libpng-dev \
    libpq-dev \
    libsasl2-dev \
    libssl-dev \
    libwebp-dev \
    libxml2-dev \
    libxslt1-dev \
    pkg-config \
    python3.14 \
    python3.14-dev \
    python3.14-venv \
    zlib1g-dev
EOT

# Fetch Odoo 20.0 source (pinning to ODOO_SHA when provided by CI)
RUN <<EOT
set -eux
mkdir -p /opt/odoo
if [ -n "${ODOO_SHA}" ]; then
    git init /opt/odoo/src
    git -C /opt/odoo/src remote add origin https://github.com/odoo/odoo.git
    git -C /opt/odoo/src fetch --depth 1 origin "${ODOO_SHA}"
    git -C /opt/odoo/src checkout FETCH_HEAD
else
    git clone --depth 1 --branch "${ODOO_BRANCH}" https://github.com/odoo/odoo.git /opt/odoo/src
fi
git -C /opt/odoo/src rev-parse HEAD > /opt/odoo/ODOO_COMMIT
rm -rf /opt/odoo/src/.git
EOT

# Build Python virtualenv + 3rd-party feature/addons dependencies
RUN --mount=type=cache,target=/root/.cache/uv \
    <<EOT
set -eux
uv venv /opt/odoo/venv --python "${UV_PYTHON}"
uv pip install --python /opt/odoo/venv/bin/python \
    -r /opt/odoo/src/requirements.txt \
    cryptography \
    pyOpenSSL
echo "/opt/odoo/src" > /opt/odoo/venv/lib/python3.14/site-packages/odoo.pth
EOT

# Stage 2: Runtime
FROM docker.io/library/ubuntu:${UBUNTU_TAG} AS runtime

ARG ODOO_BRANCH
ARG ODOO_SHA
ARG PAPER_MUNCHER_VERSION
ARG WKHTMLTOPDF_VERSION
ARG WKHTMLTOPDF_SHA1

LABEL org.opencontainers.image.title="odoo" \
      org.opencontainers.image.source="https://github.com/papilon-id/odoo-image" \
      org.opencontainers.image.description="Odoo 20 Community on Ubuntu 26.04 LTS (Python 3.14, paper-muncher, and wkhtmltopdf)" \
      org.opencontainers.image.vendor="papilon-id" \
      org.opencontainers.image.version="${ODOO_BRANCH}" \
      org.opencontainers.image.revision="${ODOO_SHA}"

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    ODOO_RC=/etc/odoo/odoo.conf \
    PATH="/opt/odoo/venv/bin:/opt/paper-muncher/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

RUN --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    --mount=type=cache,target=/var/cache/apt,sharing=locked \
    <<EOT
set -eux
rm -f /etc/apt/apt.conf.d/docker-clean
apt-get update -qy
apt-get install -qy \
    -o APT::Install-Recommends=false \
    -o APT::Install-Suggests=false \
    ca-certificates \
    curl \
    fontconfig \
    fonts-dejavu-core \
    fonts-liberation \
    fonts-noto-cjk \
    fonts-noto-core \
    libfreetype6 \
    libjpeg-turbo8 \
    liblcms2-2 \
    libldap2 \
    libpng16-16t64 \
    libpq5 \
    libpython3.14 \
    libsasl2-2 \
    libssl3t64 \
    libwebp7 \
    libx11-6 \
    libxcb1 \
    libxext6 \
    libxml2-16 \
    libxrender1 \
    libxslt1.1 \
    python3.14 \
    xfonts-75dpi \
    xfonts-base

install -d -m 0755 /etc/apt/keyrings
curl -fsSL -o /etc/apt/keyrings/pgdg.asc https://www.postgresql.org/media/keys/ACCC4CF8.asc
cat > /etc/apt/sources.list.d/pgdg.sources <<'EOF'
Types: deb
URIs: https://apt.postgresql.org/pub/repos/apt
Suites: resolute-pgdg
Components: main
Signed-By: /etc/apt/keyrings/pgdg.asc
EOF
apt-get update -qy
apt-get install -qy \
    -o APT::Install-Recommends=false \
    -o APT::Install-Suggests=false \
    postgresql-client
rm -f /etc/apt/sources.list.d/pgdg.sources /etc/apt/keyrings/pgdg.asc

curl -fsSL -o /tmp/paper-muncher.deb \
    "https://github.com/odoo/paper-muncher/releases/download/${PAPER_MUNCHER_VERSION}/paper-muncher_${PAPER_MUNCHER_VERSION}_resolute_amd64.deb"
apt-get install -qy \
    -o APT::Install-Recommends=false \
    -o APT::Install-Suggests=false \
    /tmp/paper-muncher.deb

curl -fsSL -o /tmp/wkhtmltox.deb \
    "https://github.com/wkhtmltopdf/packaging/releases/download/${WKHTMLTOPDF_VERSION}/wkhtmltox_${WKHTMLTOPDF_VERSION}.jammy_amd64.deb"
echo "${WKHTMLTOPDF_SHA1}  /tmp/wkhtmltox.deb" | sha1sum -c -
apt-get install -qy \
    -o APT::Install-Recommends=false \
    -o APT::Install-Suggests=false \
    /tmp/wkhtmltox.deb

rm -f /tmp/paper-muncher.deb /tmp/wkhtmltox.deb
EOT

# Non-root system user (matching official odoo.deb postinst behavior)
RUN useradd \
    --system \
    --user-group \
    --no-log-init \
    --home-dir /var/lib/odoo \
    --shell /usr/sbin/nologin \
    odoo

COPY --from=builder --chown=odoo:odoo /opt/odoo /opt/odoo
COPY --chmod=0755 entrypoint.sh /entrypoint.sh
COPY --chmod=0755 wait-for-psql.py /usr/local/bin/wait-for-psql.py
COPY --chmod=0755 odoo-hash-passwd.py /usr/local/bin/odoo-hash-passwd
COPY --chown=odoo:odoo odoo.conf /etc/odoo/odoo.conf

RUN <<EOT
set -eux
printf '#!/bin/sh\nexec /opt/odoo/venv/bin/python3 /opt/odoo/src/odoo-bin "$@"\n' > /usr/local/bin/odoo
chmod 0755 /usr/local/bin/odoo
mkdir -p /var/lib/odoo /mnt/extra-addons
chown -R odoo:odoo /var/lib/odoo /mnt/extra-addons /etc/odoo
EOT

VOLUME ["/var/lib/odoo", "/mnt/extra-addons"]

EXPOSE 8069 8071 8072

USER odoo

# Build-time smoke test: fail fast if Python, Odoo imports, or PDF binaries are broken
RUN <<EOT
set -eux
python3 -V
python3 -Im site
python3 -Ic 'import odoo, psycopg2, OpenSSL, cryptography'
odoo --version
printf 'smoke-test' | odoo-hash-passwd | grep -q '^\$pbkdf2-sha512\$'
wkhtmltopdf --version
paper-muncher --version
EOT

ENTRYPOINT ["/entrypoint.sh"]
CMD ["odoo"]

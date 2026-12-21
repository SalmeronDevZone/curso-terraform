# syntax=docker/dockerfile:1.7
# ---------------------------------------------------------------------------
#  Imagen del laboratorio del curso de Terraform
#  Incluye: Terraform, OpenTofu, TFLint, Trivy, terraform-docs, AWS CLI,
#           Docker CLI, Graphviz y ttyd (terminal web).
# ---------------------------------------------------------------------------
FROM debian:trixie-slim

ARG TARGETARCH
ARG TERRAFORM_VERSION=1.17.3
ARG OPENTOFU_VERSION=1.13.12
ARG TFLINT_VERSION=0.66.0
ARG TRIVY_VERSION=0.77.0
ARG TERRAFORM_DOCS_VERSION=0.25.1
ARG TTYD_VERSION=1.7.7

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    TERM=xterm-256color

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl unzip git jq less vim-tiny nano tree make procps \
      bash-completion graphviz awscli docker-cli python3 tmux openssh-client \
 && rm -rf /var/lib/apt/lists/*

RUN set -eux; \
    case "${TARGETARCH:-amd64}" in \
      amd64) A=amd64; TTYD_A=x86_64;  TRIVY_A=64bit ;; \
      arm64) A=arm64; TTYD_A=aarch64; TRIVY_A=ARM64 ;; \
      *) echo "Arquitectura no soportada: ${TARGETARCH}"; exit 1 ;; \
    esac; \
    cd /tmp; \
    curl -fsSLo tf.zip "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_${A}.zip"; \
    unzip -o tf.zip terraform -d /usr/local/bin; \
    curl -fsSLo tofu.zip "https://github.com/opentofu/opentofu/releases/download/v${OPENTOFU_VERSION}/tofu_${OPENTOFU_VERSION}_linux_${A}.zip"; \
    unzip -o tofu.zip tofu -d /usr/local/bin; \
    curl -fsSLo tflint.zip "https://github.com/terraform-linters/tflint/releases/download/v${TFLINT_VERSION}/tflint_linux_${A}.zip"; \
    unzip -o tflint.zip -d /usr/local/bin; \
    curl -fsSL "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-${TRIVY_A}.tar.gz" | tar -xz -C /usr/local/bin trivy; \
    curl -fsSL "https://github.com/terraform-docs/terraform-docs/releases/download/v${TERRAFORM_DOCS_VERSION}/terraform-docs-v${TERRAFORM_DOCS_VERSION}-linux-${A}.tar.gz" | tar -xz -C /usr/local/bin terraform-docs; \
    curl -fsSLo /usr/local/bin/ttyd "https://github.com/tsl0922/ttyd/releases/download/${TTYD_VERSION}/ttyd.${TTYD_A}"; \
    chmod +x /usr/local/bin/*; \
    rm -rf /tmp/*; \
    terraform version; tofu version; tflint --version; trivy --version; terraform-docs --version; ttyd --version

COPY bashrc /root/.bashrc
COPY motd /etc/motd.curso
COPY lab.sh /usr/local/bin/lab-cli
COPY tflint.hcl /root/.tflint.hcl
COPY tmux.conf /root/.tmux.conf
RUN chmod +x /usr/local/bin/lab-cli \
 && mkdir -p /root/.terraform.d/plugin-cache /workspace/labs

WORKDIR /workspace/labs
EXPOSE 7681

HEALTHCHECK --interval=30s --timeout=3s CMD curl -fs http://127.0.0.1:7681/terminal/ >/dev/null || exit 1

# Terminal web: -W permite escribir, -b fija la ruta base que publica nginx.
# Cada conexión se une a la misma sesión de tmux ("curso"): la terminal conserva
# su estado aunque cambies de página o la abras en varias pestañas.
CMD ["ttyd", "-W", "-p", "7681", "-b", "/terminal", \
     "-t", "fontSize=14", \
     "-t", "fontFamily=JetBrains Mono, Menlo, Consolas, monospace", \
     "-t", "disableLeaveAlert=true", \
     "-t", "titleFixed=lab · curso de terraform", \
     "-t", "theme={\"background\":\"#0b0815\",\"foreground\":\"#e6e0f5\",\"cursor\":\"#a58bff\",\"selectionBackground\":\"#3a2d6b\",\"black\":\"#161127\",\"red\":\"#ff7a63\",\"green\":\"#3ccb8f\",\"yellow\":\"#e5b04a\",\"blue\":\"#7aa2ff\",\"magenta\":\"#a58bff\",\"cyan\":\"#5fd3e0\",\"white\":\"#e6e0f5\",\"brightBlack\":\"#5c5378\",\"brightRed\":\"#ff9a88\",\"brightGreen\":\"#6be0ac\",\"brightYellow\":\"#f0c76e\",\"brightBlue\":\"#a3bfff\",\"brightMagenta\":\"#c4b3ff\",\"brightCyan\":\"#8fe5ee\",\"brightWhite\":\"#ffffff\"}", \
     "tmux", "new-session", "-A", "-s", "curso"]

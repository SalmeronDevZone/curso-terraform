#!/bin/sh
# Se ejecuta DENTRO del servidor, por SSH, mediante el provisioner remote-exec.
set -e

{
  echo "mensaje:  $1"
  echo "servidor: $(hostname)"
  echo "usuario:  $(whoami)"
  echo "fecha:    $(date '+%F %T')"
} > /config/estado.txt

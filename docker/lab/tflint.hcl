# Configuración global de TFLint para el laboratorio (~/.tflint.hcl).
# Un .tflint.hcl dentro de un proyecto tiene prioridad sobre este archivo.
config {
  call_module_type = "local"
}

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

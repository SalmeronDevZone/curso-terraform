# --- Valores locales -----------------------------------------------------------
# Cálculos con nombre: evitan repetir expresiones y dan significado a los valores.

locals {
  nombre_base = "${var.proyecto}-${var.entorno}"
  es_prod     = var.entorno == "prod"

  etiquetas = merge(
    {
      curso    = "terraform"
      proyecto = var.proyecto
      entorno  = var.entorno
    },
    var.etiquetas_extra,
  )

  color_fondo = local.es_prod ? "#5c1a12" : "#161127"

  pagina = <<-HTML
    <!doctype html>
    <html lang="es">
      <body style="font-family:system-ui;display:grid;place-items:center;height:100vh;margin:0;background:${local.color_fondo};color:#e6e0f5">
        <div style="text-align:center">
          <h1>${upper(var.proyecto)}</h1>
          <p>Entorno: <strong>${var.entorno}</strong></p>
          <p>Imagen: ${var.imagen.nombre}:${var.imagen.version}</p>
          %{if var.aviso != null}<p style="color:#e5b04a">${var.aviso}</p>%{endif}
        </div>
      </body>
    </html>
  HTML
}

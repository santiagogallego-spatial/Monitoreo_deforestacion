# ==============================================================================
# MAPA DE HOTSPOTS DE PÉRDIDA FORESTAL - GUAVIARE
# KDE + OSM + LÍMITE DEPARTAMENTAL
# ==============================================================================

library(sf)
library(ggplot2)
library(dplyr)
library(ggspatial)
library(geodata)
library(viridis)
library(scales)

cat("==================================================\n")
cat("   GENERACIÓN DE MAPA DE HOTSPOTS OPTIMIZADO IN R \n")
cat("==================================================\n")

# ------------------------------------------------------------------------------
# RUTAS
# ------------------------------------------------------------------------------

gpkg_path <- "Resultados/Alertas_Validadas_Limpias.gpkg"
output_map <- "Resultados/Mapa_Hotspots_KDE_R_Final.png"

if (!file.exists(gpkg_path)) {
  stop(paste("❌ Error: No se encuentra el archivo", gpkg_path))
}

# ------------------------------------------------------------------------------
# CARGA DE DATOS
# ------------------------------------------------------------------------------

cat("⏳ Cargando y filtrando puntos del GeoPackage...\n")

gdf <- st_read(
  gpkg_path,
  layer = "alertas_unicas_validadas",
  quiet = TRUE
)

# Eliminar dimensiones Z/M si existen
gdf <- st_zm(gdf, drop = TRUE, what = "ZM")

# Filtrar únicamente alertas validadas con cambio
gdf_cambio <- gdf %>%
  filter(codigo_maestro %in% c(1, 2, 3))

if (nrow(gdf_cambio) == 0) {
  stop("❌ No se encontraron registros con codigo_maestro 1, 2 o 3.")
}

# ------------------------------------------------------------------------------
# PROYECCIÓN OFICIAL COLOMBIA
# ------------------------------------------------------------------------------

if (st_crs(gdf_cambio)$epsg != 9377) {

  cat("🔄 Reproyectando a EPSG:9377...\n")

  gdf_cambio <- st_transform(
    gdf_cambio,
    crs = 9377
  )
}

# ------------------------------------------------------------------------------
# EXTRAER COORDENADAS
# ------------------------------------------------------------------------------

coords <- st_coordinates(gdf_cambio)

gdf_cambio$Este  <- coords[, 1]
gdf_cambio$Norte <- coords[, 2]

cat(
  paste(
    "📌 Procesando",
    nrow(gdf_cambio),
    "puntos de pérdida activa...\n"
  )
)

# ------------------------------------------------------------------------------
# DESCARGA DEL DEPARTAMENTO DEL GUAVIARE
# ------------------------------------------------------------------------------

cat("⏳ Descargando límite del Guaviare...\n")

colombia_1 <- geodata::gadm(
  country = "COL",
  level = 1,
  path = tempdir()
) |>
  st_as_sf()

guaviare <- colombia_1 |>
  filter(NAME_1 == "Guaviare") |>
  st_transform(9377)

# ------------------------------------------------------------------------------
# EXTENSIÓN DEL MAPA
# ------------------------------------------------------------------------------

xmin <- min(gdf_cambio$Este) - 15000
xmax <- max(gdf_cambio$Este) + 15000

ymin <- min(gdf_cambio$Norte) - 15000
ymax <- max(gdf_cambio$Norte) + 15000

# ------------------------------------------------------------------------------
# MAPA KDE
# ------------------------------------------------------------------------------

cat("⚙️ Generando KDE y mapa final...\n")

mapa_final <- ggplot() +

  # --------------------------------------------------------------------------
  # MAPA BASE OPENSTREETMAP
  # --------------------------------------------------------------------------
  ggspatial::annotation_map_tile(
    type = "osm",
    zoom = 8,
    cachedir = tempdir()
  ) +

  # --------------------------------------------------------------------------
  # KDE CONTINUO
  # --------------------------------------------------------------------------
  stat_density_2d(
    data = gdf_cambio,
    aes(
      x = Este,
      y = Norte,
      fill = after_stat(level)
    ),
    geom = "polygon",
    contour = TRUE,
    bins = 30,
    alpha = 0.75,
    colour = NA
  ) +

  # --------------------------------------------------------------------------
  # PUNTOS ORIGINALES
  # --------------------------------------------------------------------------
  geom_point(
    data = gdf_cambio,
    aes(
      x = Este,
      y = Norte
    ),
    size = 0.10,
    colour = "black",
    alpha = 0.05
  ) +

  # --------------------------------------------------------------------------
  # CONTORNO DEL GUAVIARE
  # --------------------------------------------------------------------------
  geom_sf(
    data = guaviare,
    fill = NA,
    colour = "black",
    linewidth = 1
  ) +

  # --------------------------------------------------------------------------
  # ESCALA DE COLOR CONTINUA
  # --------------------------------------------------------------------------
  scale_fill_viridis_c(
    option = "inferno",
    direction = 1,
    name = "Intensidad KDE"
  ) +

  # --------------------------------------------------------------------------
  # SISTEMA DE COORDENADAS
  # --------------------------------------------------------------------------
  coord_sf(
    crs = st_crs(9377),
    xlim = c(xmin, xmax),
    ylim = c(ymin, ymax),
    expand = FALSE
  ) +

  # --------------------------------------------------------------------------
  # TÍTULOS
  # --------------------------------------------------------------------------
  labs(
    title = "Hotspots de Pérdida Forestal en el Guaviare",
    subtitle = "Estimación de Densidad Kernel (KDE) sobre alertas validadas",
    x = "Coordenada Este (m) - EPSG:9377",
    y = "Coordenada Norte (m)"
  ) +

  # --------------------------------------------------------------------------
  # ESCALA GRÁFICA
  # --------------------------------------------------------------------------
  annotation_scale(
    location = "bl",
    width_hint = 0.25
  ) +

  # --------------------------------------------------------------------------
  # FLECHA NORTE
  # --------------------------------------------------------------------------
  annotation_north_arrow(
    location = "tr",
    which_north = "true",
    style = north_arrow_fancy_orienteering()
  ) +

  # --------------------------------------------------------------------------
  # TEMA
  # --------------------------------------------------------------------------
  theme_bw(base_size = 11) +

  theme(
    plot.title = element_text(
      face = "bold",
      size = 14,
      hjust = 0.5
    ),

    plot.subtitle = element_text(
      size = 10,
      face = "italic",
      hjust = 0.5
    ),

    panel.grid.major = element_line(
      colour = "grey80",
      linewidth = 0.2
    ),

    panel.grid.minor = element_blank(),

    legend.position = "right",

    legend.title = element_text(
      face = "bold",
      size = 9
    ),

    legend.text = element_text(
      size = 8
    )
  ) +

  scale_x_continuous(
    labels = comma_format()
  ) +

  scale_y_continuous(
    labels = comma_format()
  )

# ------------------------------------------------------------------------------
# EXPORTACIÓN
# ------------------------------------------------------------------------------

cat("💾 Exportando mapa final...\n")

dir.create(
  dirname(output_map),
  showWarnings = FALSE,
  recursive = TRUE
)

ggsave(
  filename = output_map,
  plot = mapa_final,
  dpi = 300,
  width = 8,
  height = 7,
  units = "in",
  bg = "white"
)

cat("--------------------------------------------------\n")
cat("✅ Mapa generado correctamente\n")
cat(paste("📁 Archivo:", output_map, "\n"))
cat("==================================================\n")
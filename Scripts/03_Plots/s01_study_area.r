# =============================================================================
# PRODUCTO CARTOGRÁFICO Q1 - DEPARTAMENTO DEL GUAVIARE, COLOMBIA
# Estilo: Publicación científica (similar a mapas de cuencas hidrográficas)
# CORRECCIONES APLICADAS:
#   - Sección 10: globo circular via magick (recorte pixel a pixel real)
#   - Sección 11: líneas de conexión con coordenadas canvas calibradas
#   - ggnewscale añadido para hillshade + hipsometría simultáneos
# =============================================================================

# -----------------------------------------------------------------------------
# 1. INSTALACIÓN Y CARGA DE PAQUETES
# -----------------------------------------------------------------------------
pkgs_necesarios <- c(
  "sf", "terra", "ggplot2", "ggspatial", "ggnewscale", "tidyterra",
  "tidyverse", "elevatr", "cowplot", "rnaturalearth", "rnaturalearthdata",
  "geodata", "scales", "grid", "magick"
)
for (p in pkgs_necesarios) {
  if (!requireNamespace(p, quietly = TRUE)) install.packages(p)
}

library(sf)
library(terra)
library(ggplot2)
library(ggspatial)
library(ggnewscale)       # ← NUEVO: permite dos scale_fill en el mismo ggplot
library(tidyterra)
library(tidyverse)
library(elevatr)
library(cowplot)
library(rnaturalearth)
library(rnaturalearthdata)
library(geodata)
library(scales)
library(grid)
library(magick)           # ← NUEVO: recorte circular real del globo

# -----------------------------------------------------------------------------
# 2. LÍMITES ADMINISTRATIVOS
# -----------------------------------------------------------------------------
colombia_0 <- geodata::gadm(country = "COL", level = 0, path = tempdir()) |>
  st_as_sf() |> st_transform(crs = 4326)

colombia_1 <- geodata::gadm(country = "COL", level = 1, path = tempdir()) |>
  st_as_sf() |> st_transform(crs = 4326)

guaviare <- colombia_1 |> filter(NAME_1 == "Guaviare")

sudamerica <- rnaturalearth::ne_countries(
  continent = "South America", scale = "medium", returnclass = "sf"
) |> st_transform(crs = 4326)

# -----------------------------------------------------------------------------
# 3. DEM (SRTM)
# -----------------------------------------------------------------------------
bbox_guaviare <- st_bbox(guaviare)

guaviare_buf <- guaviare |> st_buffer(dist = 0.5)

dem_guaviare <- elevatr::get_elev_raster(
  locations = guaviare_buf, z = 7, clip = "locations"
)

dem_terra <- terra::rast(dem_guaviare)
dem_wgs84 <- terra::project(dem_terra, "EPSG:4326")

# -----------------------------------------------------------------------------
# 4. HILLSHADE
# -----------------------------------------------------------------------------
slope_rad  <- terra::terrain(dem_wgs84, v = "slope",  unit = "radians")
aspect_rad <- terra::terrain(dem_wgs84, v = "aspect", unit = "radians")

hillshade <- terra::shade(
  slope     = slope_rad,
  aspect    = aspect_rad,
  angle     = 45,
  direction = 315
)

hillshade_clip <- terra::mask(
  terra::crop(hillshade, terra::vect(guaviare)),
  terra::vect(guaviare)
)
names(hillshade_clip) <- "hillshade"

dem_clip <- terra::mask(
  terra::crop(dem_wgs84, terra::vect(guaviare)),
  terra::vect(guaviare)
)
names(dem_clip) <- "elevation"

# -----------------------------------------------------------------------------
# 5. HIDROGRAFÍA
# -----------------------------------------------------------------------------
rios_col <- rnaturalearth::ne_download(
  scale = 10, type = "rivers_lake_centerlines",
  category = "physical", returnclass = "sf"
) |> st_transform(crs = 4326)

guaviare_buf_small <- st_buffer(guaviare, dist = 0.1)
rios_guaviare      <- st_intersection(rios_col, guaviare_buf_small)

lagos_col <- rnaturalearth::ne_download(
  scale = 10, type = "lakes",
  category = "physical", returnclass = "sf"
) |> st_transform(crs = 4326)

lagos_guaviare <- tryCatch(
  st_intersection(lagos_col, guaviare_buf_small),
  error = function(e) NULL
)

# -----------------------------------------------------------------------------
# 6. MUNICIPIOS
# -----------------------------------------------------------------------------
colombia_2 <- geodata::gadm(country = "COL", level = 2, path = tempdir()) |>
  st_as_sf() |> st_transform(crs = 4326)

municipios_guaviare  <- colombia_2 |> filter(NAME_1 == "Guaviare")
municipios_centroides <- st_centroid(municipios_guaviare)

# -----------------------------------------------------------------------------
# 7. TEMA Y PALETA
# -----------------------------------------------------------------------------
colores_hipsometria <- c(
  "#1a6b3c", "#3a9c5a", "#7abf7a", "#b8d98b",
  "#e8e0a0", "#c8a868", "#a07840", "#7a5030"
)

tema_cartografico <- theme_void() +
  theme(
    panel.background  = element_rect(fill = "#cce7f0", color = NA),
    plot.background   = element_rect(fill = "white",   color = NA),
    panel.border      = element_rect(fill = NA, color = "black", linewidth = 0.8),
    plot.title        = element_text(size = 13, face = "bold", hjust = 0.5,
                                     family = "serif", margin = margin(b = 5)),
    plot.subtitle     = element_text(size = 9, hjust = 0.5, color = "grey30",
                                     family = "serif", margin = margin(b = 8)),
    axis.text         = element_text(size = 7, family = "mono", color = "grey40"),
    axis.ticks        = element_line(color = "grey40", linewidth = 0.3),
    axis.ticks.length = unit(2, "pt"),
    panel.grid.major  = element_line(color = "grey80", linewidth = 0.2,
                                     linetype = "dashed"),
    legend.position   = "right",
    legend.title      = element_text(size = 8, face = "bold", family = "serif"),
    legend.text       = element_text(size = 7, family = "serif"),
    legend.key.width  = unit(0.4, "cm"),
    legend.key.height = unit(0.8, "cm"),
    legend.background = element_rect(fill = "white", color = "grey70",
                                     linewidth = 0.3),
    legend.margin     = margin(4, 6, 4, 6),
    plot.margin       = margin(10, 10, 10, 10)
  )

# -----------------------------------------------------------------------------
# 8. MAPA PRINCIPAL — panel (b)
# -----------------------------------------------------------------------------
xlim_main <- c(bbox_guaviare["xmin"] - 0.15, bbox_guaviare["xmax"] + 0.15)
ylim_main <- c(bbox_guaviare["ymin"] - 0.15, bbox_guaviare["ymax"] + 0.15)

mapa_principal <- ggplot() +

  # Hillshade — escala fill #1
  tidyterra::geom_spatraster(data = hillshade_clip, alpha = 0.65) +
  scale_fill_gradient(
    low = "grey5", high = "grey98",
    na.value = NA, guide = "none"
  ) +

  # Hipsometría — escala fill #2 (requiere ggnewscale)
  ggnewscale::new_scale_fill() +
  tidyterra::geom_spatraster(data = dem_clip, alpha = 0.5) +
  scale_fill_gradientn(
    colours  = colores_hipsometria,
    na.value = NA,
    name     = "Elevación\n(m s.n.m.)",
    guide    = guide_colorbar(
      barwidth       = 0.5,
      barheight      = 5,
      title.position = "top",
      title.hjust    = 0.5,
      ticks.colour   = "grey30",
      frame.colour   = "grey30"
    )
  ) +

  # Departamentos vecinos de contexto
  geom_sf(data = colombia_1, fill = "#f0ebe3", color = "grey60",
          linewidth = 0.2, alpha = 0.4) +

  # Lagos
  {if (!is.null(lagos_guaviare) && nrow(lagos_guaviare) > 0)
    geom_sf(data = lagos_guaviare, fill = "#9ecae1", color = "#2166ac",
            linewidth = 0.2)
  } +

  # Ríos
  {if (!is.null(rios_guaviare) && nrow(rios_guaviare) > 0)
    geom_sf(data = rios_guaviare, color = "#2166ac",
            linewidth = 0.5, alpha = 0.85)
  } +

  # Límites municipales
  geom_sf(data = municipios_guaviare, fill = NA, color = "grey30",
          linewidth = 0.35, linetype = "dashed") +

  # Límite externo Guaviare
  geom_sf(data = guaviare, fill = NA, color = "black", linewidth = 0.9) +

  # Etiquetas municipios
  geom_sf_text(data = municipios_centroides, aes(label = NAME_2),
               size = 2.8, fontface = "italic", family = "serif",
               color = "grey15", check_overlap = TRUE) +

  # Escala gráfica
  ggspatial::annotation_scale(
    location = "bl", width_hint = 0.25,
    bar_cols = c("black", "white"),
    text_family = "mono", text_cex = 0.7, line_width = 0.5
  ) +

  # Flecha norte
  ggspatial::annotation_north_arrow(
    location    = "bl", which_north = "true",
    pad_x = unit(0.4, "in"), pad_y = unit(0.3, "in"),
    height = unit(1.0, "cm"), width = unit(1.0, "cm"),
    style = north_arrow_fancy_orienteering(
      fill = c("grey20", "white"), line_col = "grey20",
      text_col = "grey20", text_size = 7
    )
  ) +

  coord_sf(xlim = xlim_main, ylim = ylim_main, expand = FALSE, crs = 4326) +

  labs(
    title    = "Departamento del Guaviare",
    subtitle = "Colombia · Sistema de Coordenadas: WGS84 (EPSG:4326)",
    x = NULL, y = NULL,
    caption  = paste0("Fuente: GADM, Natural Earth, SRTM | Proyección: WGS84 | ",
                      format(Sys.Date(), "%Y"))
  ) +

  annotate("text", x = xlim_main[1] + 0.10, y = ylim_main[2] - 0.15,
           label = "(b)", size = 4, fontface = "bold",
           family = "serif", color = "#8B4513") +

  annotate("text", x = xlim_main[1] + 0.28, y = ylim_main[2] - 0.15,
           label = "Departamento del Guaviare", size = 3.5,
           fontface = "bold.italic", family = "serif",
           color = "#8B4513", hjust = 0) +

  tema_cartografico

# -----------------------------------------------------------------------------
# 9. MAPA DE LOCALIZACIÓN — panel (a)
# -----------------------------------------------------------------------------
mapa_localizacion <- ggplot() +

  geom_sf(data = sudamerica, fill = "#f5f5f0", color = "grey50", linewidth = 0.3) +

  geom_sf(data = colombia_1, fill = "#e8e0d5", color = "grey60", linewidth = 0.15) +

  geom_sf(data = guaviare, fill = "#52b788", color = "grey20", linewidth = 0.4) +

  annotate("rect",
    xmin = xlim_main[1], xmax = xlim_main[2],
    ymin = ylim_main[1], ymax = ylim_main[2],
    fill = NA, color = "#DAA520", linewidth = 0.75
  ) +

  annotate("text", x = -74.5, y =  4.0, label = "Colombia",
           size = 2.8, fontface = "italic", family = "serif", color = "grey30") +
  annotate("text", x = -66.0, y =  8.0, label = "Venezuela",
           size = 2.5, fontface = "italic", family = "serif", color = "grey40") +
  annotate("text", x = -64.0, y = -2.5, label = "Brasil",
           size = 2.5, fontface = "italic", family = "serif", color = "grey40") +

  ggspatial::annotation_scale(
    location = "br", width_hint = 0.20,
    bar_cols = c("black", "white"), text_cex = 0.55, line_width = 0.4
  ) +

  # IMPORTANTE: xlim/ylim exactos para la función a2canvas (sección 11)
  coord_sf(xlim = c(-80, -60), ylim = c(-5, 14), expand = FALSE, crs = 4326) +

  labs(title = NULL) +

  theme_void() +
  theme(
    panel.background = element_rect(fill = "#cce7f0", color = NA),
    panel.border     = element_rect(fill = NA, color = "black", linewidth = 0.6),
    plot.background  = element_rect(fill = "white", color = NA),
    panel.grid.major = element_line(color = "grey85", linewidth = 0.15,
                                    linetype = "dashed"),
    axis.text  = element_text(size = 5, family = "mono", color = "grey50"),
    axis.ticks = element_line(color = "grey50", linewidth = 0.2)
  ) +

  annotate("text", x = -61, y = 13, label = "(a)", size = 3.5,
           fontface = "bold", family = "serif")

# =============================================================================
# 10. GLOBO ORTOGRÁFICO CIRCULAR — técnica magick (recorte real pixel a pixel)
# =============================================================================
# PROBLEMA ANTERIOR: clipGrob() no existe en el paquete grid.
# SOLUCIÓN: renderizar el ggplot a PNG temporal con ggsave(), cargar con magick,
#   aplicar una máscara circular usando image_composite(operator="CopyOpacity"),
#   y devolver un rasterGrob listo para draw_grob() de cowplot.
# Esta técnica funciona en R >= 4.0 sin dependencias adicionales a magick.

# --- 10a. ggplot del globo con proyección ortográfica ---
mundo_sf <- rnaturalearth::ne_countries(scale = "small", returnclass = "sf")

globo_gg <- ggplot() +
  # Fondo océano (unión de todos los países = masa continental, el fondo es el mar)
  geom_sf(data = mundo_sf |> st_union() |> st_buffer(0),
          fill = "#a8d5ea", color = NA) +
  # Países
  geom_sf(data = mundo_sf, fill = "#d4d0c8", color = "grey55", linewidth = 0.12) +
  # Colombia destacada
  geom_sf(data = colombia_0, fill = "#52b788", color = "grey20", linewidth = 0.25) +
  coord_sf(
    crs    = "+proj=ortho +lat_0=5 +lon_0=-74",
    expand = FALSE
  ) +
  theme_void() +
  theme(
    panel.background = element_rect(fill = "#a8d5ea", color = NA),
    panel.border     = element_blank(),
    plot.background  = element_rect(fill = "#a8d5ea", color = NA),
    plot.margin      = margin(0, 0, 0, 0)
  )

# --- 10b. Renderizar a PNG cuadrado temporal ---
tmp_sq <- tempfile(fileext = ".png")
ggsave(tmp_sq, globo_gg, width = 4, height = 4, units = "in",
       dpi = 150, bg = "#a8d5ea")

# --- 10c. Recorte circular con magick ---

# Leer imagen renderizada
img  <- magick::image_read(tmp_sq)
info <- magick::image_info(img)
W    <- info$width
H    <- info$height
R    <- min(W, H) / 2   # radio en píxeles

# Crear máscara circular: blanco dentro del círculo, negro fuera
# image_draw() abre un device de magick que acepta comandos R base graphics
mascara <- magick::image_draw(magick::image_blank(W, H, "black"))
  symbols(W/2, H/2,          # centro
          circles = R - 2,   # radio con 2px de margen para el borde
          inches  = FALSE,
          fg      = "white",
          bg      = "white")
dev.off()

# Convertir imagen original a RGBA (con canal alpha)
img_rgba <- magick::image_convert(img, colorspace = "sRGB", matte = TRUE)

# La máscara en escala de grises: blanco = opaco, negro = transparente
mascara_grey <- magick::image_convert(mascara, type = "Grayscale")

# CopyOpacity: usa la luminosidad de mascara_grey como canal alpha de img_rgba
img_circ <- magick::image_composite(img_rgba, mascara_grey,
                                    operator = "CopyOpacity")

# --- 10d. Añadir borde circular oscuro ---
borde_img <- magick::image_draw(magick::image_blank(W, H, "transparent"))
  symbols(W/2, H/2,
          circles = R - 2,
          inches  = FALSE,
          fg      = "#2a2a2a",   # color del borde
          bg      = NA,
          lwd     = 4)
dev.off()
img_circ <- magick::image_composite(img_circ, borde_img, operator = "Over")

# --- 10e. Guardar PNG circular con transparencia ---
tmp_circ <- tempfile(fileext = ".png")
magick::image_write(img_circ, tmp_circ, format = "png")

# --- 10f. Convertir a rasterGrob para cowplot ---
globo_raster <- png::readPNG(tmp_circ)   # array RGBA [H, W, 4]
globo_grob   <- grid::rasterGrob(
  image       = globo_raster,
  width       = unit(1, "npc"),
  height      = unit(1, "npc"),
  interpolate = TRUE
)

# Nota: png::readPNG es necesario para preservar el canal alpha (transparencia).
# magick::image_read() no pasa correctamente el alpha a rasterGrob.
if (!requireNamespace("png", quietly = TRUE)) install.packages("png")

# =============================================================================
# 11. COMPOSICIÓN FINAL + LÍNEAS DE CONEXIÓN
# =============================================================================

# --- 11a. Insertar globo circular en el mapa de localización ---
mapa_loc_con_globo <- cowplot::ggdraw(mapa_localizacion) +
  cowplot::draw_grob(
    globo_grob,
    x      = 0.635,   # fracción del ancho: empieza al 63.5%
    y      = 0.50,    # fracción del alto:  empieza al 50%
    width  = 0.34,    # ocupa 34% del ancho
    height = 0.46     # ocupa 46% del alto
  )

# --- 11b. Proporciones del canvas cowplot ---
h_a     <- 1.1    # altura relativa panel (a)
h_b     <- 1.6    # altura relativa panel (b)
h_total <- h_a + h_b

# Fracción del canvas que ocupa cada panel:
#   Panel (b) ocupa la parte inferior: y ∈ [0,        frac_b]
#   Panel (a) ocupa la parte superior: y ∈ [frac_b,   1.0  ]
frac_b <- h_b / h_total   # ≈ 0.593
frac_a <- h_a / h_total   # ≈ 0.407

# --- 11c. Función: lon/lat en panel (a) → coordenadas canvas (0-1) ---
# El panel (a) tiene coord_sf: xlim=(-80,-60), ylim=(-5,14)
# ESTOS VALORES DEBEN COINCIDIR EXACTAMENTE con coord_sf de mapa_localizacion
lon_a_min <- -80;  lon_a_max <- -60
lat_a_min <-  -5;  lat_a_max <-  14

a2canvas <- function(lon, lat) {
  # Fracción dentro del panel (a)
  fx          <- (lon - lon_a_min) / (lon_a_max - lon_a_min)
  fy_in_panel <- (lat - lat_a_min) / (lat_a_max - lat_a_min)
  # Posición en el canvas total (panel a está en la franja superior)
  cx <- fx
  cy <- frac_b + fy_in_panel * frac_a
  c(cx, cy)
}

# --- 11d. Esquinas del rectángulo amarillo en coords canvas ---
rect_BL <- a2canvas(xlim_main[1], ylim_main[1])   # inferior-izquierda
rect_BR <- a2canvas(xlim_main[2], ylim_main[1])   # inferior-derecha
rect_TL <- a2canvas(xlim_main[1], ylim_main[2])   # superior-izquierda
rect_TR <- a2canvas(xlim_main[2], ylim_main[2])   # superior-derecha

# --- 11e. Esquinas superiores del panel (b) en coords canvas ---
# Panel (b) ocupa x:[0,1], y:[0, frac_b]
# Las esquinas superiores (que reciben las líneas) están en y = frac_b
mg   <- 0.008   # pequeño margen para que la línea llegue al borde visible
b_TL <- c(0 + mg, frac_b - mg)
b_TR <- c(1 - mg, frac_b - mg)

# --- 11f. Composición base ---
prod_base <- cowplot::plot_grid(
  mapa_loc_con_globo,
  mapa_principal,
  ncol        = 1,
  rel_heights = c(h_a, h_b),
  labels      = NULL
)

# --- 11g. Canvas final: título + pie + líneas de conexión ---
producto_final <- cowplot::ggdraw(prod_base) +

  # Título general
  cowplot::draw_label(
    "Localización Geográfica del Departamento del Guaviare, Colombia",
    x = 0.5, y = 0.997, vjust = 1, hjust = 0.5,
    fontface = "bold", fontfamily = "serif", size = 11, color = "grey10"
  ) +

  # Pie de figura
  cowplot::draw_label(
    paste0("Fuente: GADM v4.1 | Natural Earth | SRTM v3 | Elaborado: ",
           format(Sys.Date(), "%B %Y")),
    x = 0.5, y = 0.002, vjust = 0, hjust = 0.5,
    fontface = "plain", fontfamily = "mono", size = 6, color = "grey50"
  ) +

  # ═══════════════════════════════════════════════════════════════════════════
  # LÍNEAS DE CONEXIÓN (doradas):
  #   BL del rectángulo amarillo → esquina TL del panel (b)
  #   BR del rectángulo amarillo → esquina TR del panel (b)
  # ═══════════════════════════════════════════════════════════════════════════
  cowplot::draw_line(
    x = c(rect_BL[1], b_TL[1]),
    y = c(rect_BL[2], b_TL[2]),
    color = "#DAA520", linewidth = 0.65
  ) +
  cowplot::draw_line(
    x = c(rect_BR[1], b_TR[1]),
    y = c(rect_BR[2], b_TR[2]),
    color = "#DAA520", linewidth = 0.65
  )

# =============================================================================
# 12. EXPORTACIÓN PDF + PNG 300 DPI
# =============================================================================
ggsave("mapa_guaviare_Q1.pdf",
       producto_final, device = "pdf",
       width = 18, height = 26, units = "cm", dpi = 300, bg = "white")

ggsave("mapa_guaviare_Q1_preview.png",
       producto_final, device = "png",
       width = 18, height = 26, units = "cm", dpi = 300, bg = "white")

cat("✅ PDF  → mapa_guaviare_Q1.pdf\n")
cat("✅ PNG  → mapa_guaviare_Q1_preview.png\n")

# =============================================================================
# 13. METADATOS
# =============================================================================
cat("\n─── METADATOS ─────────────────────────────────────────\n")
cat("CRS         : WGS84 EPSG:4326\n")
cat("Extensión   :"); print(st_bbox(guaviare))
cat("Área aprox. :", round(as.numeric(st_area(guaviare)) / 1e6), "km²\n")
cat("Municipios  :", paste(municipios_guaviare$NAME_2, collapse = ", "), "\n")
cat("DEM         : SRTM vía elevatr (zoom = 7)\n")
cat("Globo       : proyección ortográfica + recorte circular magick\n")
cat("────────────────────────────────────────────────────────\n")

# =============================================================================
# FIN DEL SCRIPT
# =============================================================================
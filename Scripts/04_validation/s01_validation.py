import os
import geopandas as gpd
import pandas as pd

carpeta_entrada = "Data/puntos_adt"  # Ajusta la ruta a tu carpeta real
archivo_reporte = "reporte_guaviare.txt"

archivos_shp = [f for f in os.listdir(carpeta_entrada) if f.endswith('.shp')]

# Diccionario para mapear posibles variantes del campo departamento a buscar
COLUMNAS_DEP = ['nom_dep', 'departamen', 'depto', 'nomb_depto']

with open(archivo_reporte, "w", encoding="utf-8") as report:
    def escribir(texto):
        print(texto)
        report.write(texto + "\n")

    escribir(f"=== EXPLORACIÓN ESPECÍFICA: DEPARTAMENTO DE GUAVIARE ===")
    escribir(f"Total de archivos evaluados: {len(archivos_shp)}\n")

    for i, archivo in enumerate(archivos_shp, 1):
        ruta_completa = os.path.join(carpeta_entrada, archivo)
        escribir("-" * 70)
        escribir(f"[{i}/{len(archivos_shp)}] PROCESANDO: {archivo}")
        escribir("-" * 70)
        
        try:
            # Forzamos encoding 'latin1' para corregir las tildes rotas (ej. AmazÃ³nica -> Amazónica)
            gdf = gpd.read_file(ruta_completa, encoding='latin1')
            
            # Identificar cuál columna representa al departamento en este archivo
            col_dep_encontrada = None
            for col in gdf.columns:
                if col.lower() in COLUMNAS_DEP:
                    col_dep_encontrada = col
                    break
            
            if not col_dep_encontrada:
                escribir("⚠️ Alerta: No se identificó una columna de Departamento conocida en este archivo.")
                escribir(f"  Columnas disponibles: {list(gdf.columns)}\n")
                continue
                
            # Limpiar el texto de la columna departamento hallada para buscar con seguridad
            gdf['dep_clean'] = gdf[col_dep_encontrada].astype(str).str.upper().str.strip()
            
            # Filtrar registros de Guaviare
            gdf_guaviare = gdf[gdf['dep_clean'].str.contains('GUAVIARE', na=False)].copy()
            gdf_guaviare = gdf_guaviare.drop(columns=['dep_clean']) # Eliminar columna temporal
            
            total_filas_original = len(gdf)
            filas_guaviare = len(gdf_guaviare)
            
            escribir(f"• Registros totales del archivo: {total_filas_original}")
            escribir(f"• Registros hallados de GUAVIARE: {filas_guaviare}")
            
            if filas_guaviare == 0:
                escribir("ℹ️ Este trimestre/año no registra datos para Guaviare.\n")
                continue
                
            # --- ANÁLISIS ESPECÍFICO PARA GUAVIARE ---
            escribir(f"• Proyección (CRS): {gdf_guaviare.crs.name if gdf_guaviare.crs else 'No definido'}")
            
            # Identificar qué municipios de Guaviare aparecen
            col_mpio = [c for c in gdf_guaviare.columns if 'mpio' in c.lower() or 'municio' in c.lower() or 'municipio' in c.lower()]
            if col_mpio:
                mpios_presentes = gdf_guaviare[col_mpio[0]].dropna().unique()
                escribir(f"• Municipios detectados: {list(mpios_presentes)}")
            
            # Conteo de Nulos específicos en las filas de Guaviare
            escribir("• Estado de nulos en las columnas de Guaviare:")
            for col in gdf_guaviare.columns:
                if col != 'geometry':
                    nulos = gdf_guaviare[col].isna().sum()
                    escribir(f"  - {col:<15}: {nulos} nulos ({ (nulos/filas_guaviare)*100 :.1f}%)")
            
            # Guardar una pequeña muestra limpia
            escribir("\n• Muestra de los datos (Guaviare):")
            columnas_ver = [c for c in gdf_guaviare.columns if c != 'geometry']
            escribir(gdf_guaviare[columnas_ver].head(3).to_string(index=False))
            
        except Exception as e:
            escribir(f"❌ ERROR CRÍTICO AL PROCESAR: {e}")
            
        escribir("\n")

escribir(f"=== EXPLORACIÓN TERMINADA. Reporte guardado en '{archivo_reporte}' ===")
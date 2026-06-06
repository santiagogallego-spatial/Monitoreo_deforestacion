import os
import glob
import pandas as pd
import geopandas as gpd
from shapely.geometry import Point

# ==============================================================================
# CONFIGURACIÓN
# ==============================================================================
CARPETA_SHAPEFILES = "Data/puntos_adt"  
DEPARTAMENTO_INTERES = "GUAVIARE"
CRS_DESTINO = "EPSG:9377"  
ARCHIVO_SALIDA = "atd_unificado_guaviare.gpkg"

# Diccionario con llaves en MAYÚSCULAS para estandarización forzada
DICCIONARIO_COLUMNAS = {
    # Departamentos
    'NOM_DEP': 'departamento', 'DEPARTAMEN': 'departamento', 'DEPTO': 'departamento', 
    'NOMB_DEPTO': 'departamento', 'NOM_DEPTO': 'departamento', 'DEPARTAMENTO': 'departamento',
    # Municipios
    'NOMB_MPIO': 'municipio', 'NOMBRE_ENT': 'municipio', 'MUNICIPIO': 'municipio', 
    'MPIO': 'municipio', 'NOM_MPIO_1': 'municipio', 'NOM_MPIO': 'municipio',
    # Veredas
    'NOMBRE_VER': 'vereda', 'VEREDA': 'vereda', 'NOM_VEREDA': 'vereda'
}

# ==============================================================================
# FUNCIONES DE PROCESAMIENTO
# ==============================================================================
def limpiar_texto(texto):
    """Limpia problemas de encoding comunes en los nombres de texto."""
    if not isinstance(texto, str):
        return texto
    
    remplazos = {
        'SAN JOSÃ\x89': 'SAN JOSE', 
        'SAN JOSÃ\x83â\x80°': 'SAN JOSE', 
        'SAN JOSÃ\x83Æ\x92Ã¢â\x82¬Â°': 'SAN JOSE', 
        'SAN JOSÉ': 'SAN JOSE',
        'SAN JOSÃ©': 'SAN JOSE', 
        'SAN JOSÃ‰ DEL GUAVIARE': 'SAN JOSE DEL GUAVIARE', 
        'SAN JOSÃƑÂ€° DEL GUAVIARE': 'SAN JOSE DEL GUAVIARE', 
        'SAN JOSÃƑÂ€° DEL GUAVIARE': 'SAN JOSE DEL GUAVIARE',
        'SAN JOSE DEL GUAVIARE': 'SAN JOSE DEL GUAVIARE',
        'RegiÃ³n': 'Region', 'CAÃ\x93': 'CAÑO', 'CAÃO': 'CAÑO'
    }
    
    for roto, limpio in remplazos.items():
        texto = texto.replace(roto, limpio)
    
    return texto.strip().upper()

def limpiar_texto(texto):
    """Limpia problemas de encoding de forma agresiva y estandariza texto."""
    if not isinstance(texto, str):
        return texto
    
    # 1. Pasar a mayúsculas y quitar espacios extremos primero
    texto = texto.strip().upper()
    
    # 2. DETECCIÓN AGRESIVA: Si contiene "DEL GUAVIARE" y empieza raro, o empieza con "SAN JOS"
    if "DEL GUAVIARE" in texto:
        if texto.startswith("SAN JOS") or "JOS" in texto:
            return "SAN JOSE DEL GUAVIARE"
            
    # 3. Limpieza de otros caracteres corruptos genéricos si aplican
    remplazos_otros = {
        'REGIÓ_N': 'REGION', 'REGIÃ³N': 'REGION', 
        'CAÃ ': 'CAÑO', 'CAÃ“': 'CAÑO', 'CAÃO': 'CAÑO'
    }
    for roto, limpio in remplazos_otros.items():
        texto = texto.replace(roto, limpio)
        
    return texto

def procesar_archivo(ruta_shp):
    """Carga, identifica CRS, normaliza columnas y filtra un shapefile."""
    print(f"-> Procesando: {os.path.basename(ruta_shp)}")
    
    try:
        gdf = gpd.read_file(ruta_shp, encoding='utf-8')
    except Exception:
        gdf = gpd.read_file(ruta_shp, encoding='latin1')
        
    if gdf.empty:
        return None

    # 1. Pasar columnas a Mayúsculas para no perder variaciones de atributos
    gdf.columns = [col.upper() for col in gdf.columns]
    
    # 🔥 SOLUCIÓN AQUÍ: Re-indexar la columna de geometría activa que ahora se llama GEOMETRY
    if 'GEOMETRY' in gdf.columns:
        gdf = gdf.set_geometry('GEOMETRY')
        
    gdf = gdf.rename(columns=DICCIONARIO_COLUMNAS)
    
    if 'departamento' not in gdf.columns:
        print(f"   ⚠️ Alerta: No se encontró columna de departamento. Columnas originales: {list(gdf.columns)}")
        return None

    # 2. Limpieza de texto en la columna departamento para asegurar el filtro
    gdf['departamento'] = gdf['departamento'].apply(limpiar_texto)
    
    # 3. Filtrar inmediatamente por el departamento de interés
    gdf_filtrado = gdf[gdf['departamento'] == DEPARTAMENTO_INTERES.upper()].copy()
    
    if gdf_filtrado.empty:
        return None

    # 4. Reparar y Homologar el CRS (Grados vs Metros)
    primera_geom = gdf_filtrado.geometry.iloc[0]
    
    if primera_geom is None or (isinstance(primera_geom, Point) and primera_geom.x == 0):
        for col_x, col_y in [('X', 'Y'), ('LONGITUD', 'LATITUD')]:
            if col_x in gdf_filtrado.columns and col_y in gdf_filtrado.columns:
                gdf_filtrado['geometry'] = gpd.points_from_xy(gdf_filtrado[col_x], gdf_filtrado[col_y])
                primera_geom = gdf_filtrado.geometry.iloc[0]
                break

    val_x = primera_geom.x if hasattr(primera_geom, 'x') else primera_geom.bounds[0]
    
    if -82 <= val_x <= -66:
        gdf_filtrado.crs = "EPSG:4326"
    elif val_x > 100000:
        gdf_filtrado.crs = "EPSG:32618"
    else:
        print(f"   ❌ No se pudo determinar el CRS para {os.path.basename(ruta_shp)} (X={val_x})")
        return None

    # 5. Reproyectar al CRS único de destino
    gdf_filtrated_proyectado = gdf_filtrado.to_crs(CRS_DESTINO)
    
    # 6. Estandarizar el resto de textos de control
    if 'municipio' in gdf_filtrated_proyectado.columns:
        gdf_filtrated_proyectado['municipio'] = gdf_filtrated_proyectado['municipio'].apply(limpiar_texto)
    else:
        gdf_filtrated_proyectado['municipio'] = "NO ESPECIFICADO"
        
    if 'vereda' in gdf_filtrated_proyectado.columns:
        gdf_filtrated_proyectado['vereda'] = gdf_filtrated_proyectado['vereda'].apply(limpiar_texto)
    else:
        gdf_filtrated_proyectado['vereda'] = "NO ESPECIFICADA"
        
    gdf_filtrated_proyectado['origen_archivo'] = os.path.basename(ruta_shp)
    
    # Asegurar que la columna final vuelva a llamarse 'geometry' en minúsculas para el GeoDataFrame master
    gdf_filtrated_proyectado = gdf_filtrated_proyectado.rename_geometry('geometry')
    
    columnas_finales = ['departamento', 'municipio', 'vereda', 'origen_archivo', 'geometry']
    return gdf_filtrated_proyectado[columnas_finales]

# ==============================================================================
# FLUJO PRINCIPAL
# ==============================================================================
if __name__ == "__main__":
    archivos_shp = glob.glob(os.path.join(CARPETA_SHAPEFILES, "**/*.shp"), recursive=True)
    print(f"Se encontraron {len(archivos_shp)} archivos para evaluar.")
    
    listado_gdfs = []
    
    for archivo in archivos_shp:
        if os.path.basename(archivo) == ARCHIVO_SALIDA:
            continue
            
        try:
            gdf_rescatado = procesar_archivo(archivo)
            if gdf_rescatado is not None and not gdf_rescatado.empty:
                listado_gdfs.append(gdf_rescatado)
                print(f"   ✅ Rescatados {len(gdf_rescatado)} registros.")
        except Exception as e:
            print(f"   💥 Error crítico procesando este archivo: {e}")
            
    if listado_gdfs:
        print("\n=== UNIFICANDO CAPAS ESPACIALES ===")
        gdf_master = gpd.GeoDataFrame(pd.concat(listado_gdfs, ignore_index=True), crs=CRS_DESTINO)
        
        gdf_master['municipio'] = gdf_master['municipio'].fillna("NO ESPECIFICADO")
        gdf_master['vereda'] = gdf_master['vereda'].fillna("NO ESPECIFICADA")
        
        ruta_salida = os.path.join(CARPETA_SHAPEFILES, ARCHIVO_SALIDA)
        gdf_master.to_file(ruta_salida, driver="GPKG")
        
        print(f"\n🎉 ¡Proceso terminado exitosamente!")
        print(f"Total de registros unificados de {DEPARTAMENTO_INTERES}: {len(gdf_master)}")
        print(f"Archivo consolidado guardado en: {ruta_salida}")
    else:
        print("\n❌ No se logró rescatar información de ningún archivo.")
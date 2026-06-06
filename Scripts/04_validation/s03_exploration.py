import os
import geopandas as gpd
import pandas as pd

# Configuración
ARCHIVO_GPKG = "Data/puntos_adt/atd_unificado_guaviare.gpkg"

def explorar_geopackage(ruta_gpkg):
    if not os.path.exists(ruta_gpkg):
        print(f"❌ No se encontró el archivo en: {ruta_gpkg}")
        return

    print("==================================================")
    print("      EXPLORACIÓN COMPLETA DEL GPKG UNIFICADO     ")
    print("==================================================\n")

    # 1. Carga del archivo
    print("⏳ Cargando datos espaciales...")
    gdf = gpd.read_file(ruta_gpkg)
    print(f"✅ Capa cargada con éxito.")
    print(f"• Total de filas (puntos): {len(gdf)}")
    print(f"• Sistema de Referencia Espacial (CRS): {gdf.crs}\n")

    print("-" * 50)
    print("1. DISTRIBUCIÓN DE DATOS POR ORIGEN DE ARCHIVO")
    print("-" * 50)
    # Conteo por archivo de origen para ver cuáles aportan más información
    conteo_origen = gdf['origen_archivo'].value_counts()
    for archivo, c in conteo_origen.items():
        porcentaje = (c / len(gdf)) * 100
        print(f" 📦 {archivo:<25} : {c:>5} puntos ({porcentaje:>5.2f}%)")

    print("\n" + "-" * 50)
    print("2. CONTROL DE CALIDAD: MUNICIPIOS DETECTADOS")
    print("-" * 50)
    # Validar si quedan nombres extraños o duplicados por encoding
    if 'municipio' in gdf.columns:
        conteo_mpio = gdf['municipio'].value_counts(dropna=False)
        for mpio, c in conteo_mpio.items():
            print(f" 📍 {str(mpio):<25} : {c:>5} puntos")
    else:
        print("⚠️ La columna 'municipio' no existe en el set de datos.")

    print("\n" + "-" * 50)
    print("3. ANÁLISIS TEMPORAL / POSIBLES DUPLICADOS")
    print("-" * 50)
    # Contar cuántas geometrías exactas (mismas coordenadas) se repiten
    # Nota: WKB ayuda a agrupar geometrías idénticas rápidamente
    duplicados_espaciales = gdf.geometry.to_wkb().duplicated().sum()
    print(f"• Puntos con coordenadas idénticas repetidas: {duplicados_espaciales}")
    print(f"  (Nota: Es normal que se repitan si el fenómeno persiste en diferentes trimestres,")
    print(f"  pero si se repiten dentro del mismo año/archivo podría ser redundancia).")

    print("\n" + "-" * 50)
    print("4. INTEGRIDAD ATRIBUTIVA (ESTADO DE NULOS)")
    print("-" * 50)
    # Ver si faltan datos en las columnas normalizadas
    nulos = gdf.isnull().sum()
    for col in gdf.columns:
        if col != 'geometry':
            pct_nulos = (nulos[col] / len(gdf)) * 100
            print(f" 📋 Columna '{col:<15}' : {nulos[col]:>5} nulos ({pct_nulos:>5.2f}%)")

    print("\n" + "-" * 50)
    print("5. LÍMITES GEOGRÁFICOS DE LA CAPA (Bounding Box)")
    print("-" * 50)
    # Coordenadas extremas en Origen Nacional (Metros)
    bounds = gdf.total_bounds
    print(f"• X Mínimo (Oeste): {bounds[0]:.2f} m")
    print(f"• Y Mínimo (Sur):   {bounds[1]:.2f} m")
    print(f"• X Máximo (Este):  {bounds[2]:.2f} m")
    print(f"• Y Máximo (Norte): {bounds[3]:.2f} m")
    
    # Pequeña validación de coordenadas extremas
    if bounds[1] < 0 or bounds[0] > 0:
        print("\n💡 Consejo: Los límites numéricos concuerdan con la proyección plana EPSG:9377.")
    else:
        print("\n⚠️ Alerta: Los límites parecen extraños para la proyección destino. Monitorear en QGIS.")

if __name__ == "__main__":
    explorar_geopackage(ARCHIVO_GPKG)
import ee
import os
from dotenv import load_dotenv

# 1. Configuración de autenticación y proyecto
load_dotenv()
project_id = os.getenv('EE_PROJECT_ID')
ee.Initialize(project=project_id)

# 2. Área de interés (Guaviare)
guaviare = ee.FeatureCollection("FAO/GAUL/2015/level1") \
             .filter(ee.Filter.eq("ADM1_NAME", "Guaviare"))
roi = guaviare.geometry().bounds()

# 3. Función para aplicar factores de escala (Landsat C02 L2)
def aplicar_escala(image):
    optical_bands = image.select('SR_B.').multiply(0.0000275).add(-0.2)
    return image.addBands(optical_bands, overwrite=True)

# 4. Función de máscara de nubes PRO (Píxel a Píxel)
def mask_clouds(image):
    qa = image.select('QA_PIXEL')
    # Bitmask para nubes (3) y sombras de nubes (4)
    cloud_mask = qa.bitwiseAnd(1 << 3).eq(0)
    shadow_mask = qa.bitwiseAnd(1 << 4).eq(0)
    return image.updateMask(cloud_mask).updateMask(shadow_mask)

# 5. Función para agregar índices
def agregar_indices(imagen):
    img = aplicar_escala(imagen)
    
    ndvi = img.normalizedDifference(["SR_B5", "SR_B4"]).rename("NDVI")
    
    bsi = img.expression(
        '(( (SWIR1 + RED) - (NIR + BLUE) ) / ( (SWIR1 + RED) + (NIR + BLUE) ))', {
            'SWIR1': img.select('SR_B6'),
            'RED': img.select('SR_B4'),
            'NIR': img.select('SR_B5'),
            'BLUE': img.select('SR_B2')
        }).rename("BSI")
    
    nbr = img.normalizedDifference(["SR_B5", "SR_B7"]).rename("NBR")
    
    msavi = img.expression(
        '(2 * NIR + 1 - ((2 * NIR + 1)**2 - 8 * (NIR - RED))**0.5) / 2', {
            'NIR': img.select('SR_B5'),
            'RED': img.select('SR_B4')
        }).rename("MSAVI")
        
    return img.addBands([ndvi, bsi, nbr, msavi])

# 6. Bucle de procesamiento 2015-2024 con Quality Mosaic
for year in range(2015, 2025):
    coleccion = (ee.ImageCollection("LANDSAT/LC08/C02/T1_L2")
                 .merge(ee.ImageCollection("LANDSAT/LC09/C02/T1_L2")) 
                 .filterBounds(roi)
                 .filterDate(f"{year}-01-01", f"{year}-12-31")
                 .map(mask_clouds)  # Quitamos nubes de cada foto
                 .map(agregar_indices))
    
    # LA CLAVE: En lugar de mediana, seleccionamos el píxel con máximo NDVI
    # Esto asegura la mejor vista del bosque y resalta la deforestación
    compuesto = coleccion.qualityMosaic('NDVI').clip(guaviare)
    
    # Seleccionamos bandas y forzamos a Float32
    stack_final = compuesto.select(["NDVI", "BSI", "NBR", "MSAVI"]).toFloat()
    
    # Exportar
    task = ee.batch.Export.image.toDrive(
        image=stack_final,
        description=f"Stack_Indices_Guaviare_{year}_Clean",
        folder="SIG_Guaviare_Data_Clean",
        scale=30,
        region=roi.getInfo()['coordinates'],
        fileFormat="GeoTIFF",
        maxPixels=1e13 
    )
    task.start()
    
    print(f"Lanzada tarea optimizada para el año {year}")
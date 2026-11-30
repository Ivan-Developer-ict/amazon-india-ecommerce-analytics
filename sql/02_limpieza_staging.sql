-- ============================================================================
-- 02_limpieza_staging.sql
-- Objetivo: crear la tabla limpia para el analisis sin modificar la tabla raw.
-- Fuente: public.raw_amazon_ecommerce
-- Destino: public.clean_amazon_ecommerce
-- ============================================================================

-- Se reemplaza la tabla limpia para que el script pueda ejecutarse nuevamente
-- despues de cargar una nueva version del archivo raw.
DROP TABLE IF EXISTS public.clean_amazon_ecommerce;

-- Limpia espacios y cadenas vacias en los campos de texto. Estandariza las
-- etiquetas descriptivas para que categorias y estados se agrupen correctamente.
-- discount se renombra discount_pct porque sus valores son porcentajes (5-70),
-- no montos absolutos. Se preservan las 20 columnas y todas las filas raw:
-- la auditoria no encontro nulos, negativos ni duplicados exactos y los precios
-- altos no se eliminan, pues pueden corresponder a productos premium.
CREATE TABLE public.clean_amazon_ecommerce AS
SELECT
    NULLIF(BTRIM(user_id), '') AS user_id,
    NULLIF(BTRIM(product_id), '') AS product_id,
    INITCAP(NULLIF(BTRIM(category), '')) AS category,
    INITCAP(NULLIF(BTRIM(subcategory), '')) AS subcategory,
    NULLIF(BTRIM(brand), '') AS brand,
    price,
    discount AS discount_pct,
    final_price,
    rating,
    review_count,
    stock,
    NULLIF(BTRIM(seller_id), '') AS seller_id,
    seller_rating,
    purchase_date,
    shipping_time_days,
    INITCAP(NULLIF(BTRIM(location), '')) AS location,
    INITCAP(NULLIF(BTRIM(device), '')) AS device,
    CASE
        WHEN UPPER(BTRIM(payment_method)) = 'UPI' THEN 'UPI'
        ELSE INITCAP(NULLIF(BTRIM(payment_method), ''))
    END AS payment_method,
    is_returned,
    INITCAP(NULLIF(BTRIM(delivery_status), '')) AS delivery_status
FROM public.raw_amazon_ecommerce;

-- ============================================================================
-- RECONCILIACION: confirma que la limpieza no elimino registros.
-- La diferencia debe ser 0 porque no se filtran ni deduplican filas.
-- ============================================================================
SELECT
    (SELECT COUNT(*) FROM public.raw_amazon_ecommerce) AS filas_raw,
    (SELECT COUNT(*) FROM public.clean_amazon_ecommerce) AS filas_limpias,
    (SELECT COUNT(*) FROM public.raw_amazon_ecommerce)
        - (SELECT COUNT(*) FROM public.clean_amazon_ecommerce) AS filas_no_copiadas;

-- ============================================================================
-- CONTROL DE CALIDAD: resume valores que requieren revision antes del analisis.
-- No los elimina ni los reemplaza; permite detectar cambios en futuras cargas.
-- ============================================================================
SELECT
    COUNT(*) AS filas_limpias,
    COUNT(*) FILTER (
        WHERE user_id IS NULL
           OR product_id IS NULL
           OR category IS NULL
           OR subcategory IS NULL
           OR brand IS NULL
           OR price IS NULL
           OR discount_pct IS NULL
           OR final_price IS NULL
           OR rating IS NULL
           OR review_count IS NULL
           OR stock IS NULL
           OR seller_id IS NULL
           OR seller_rating IS NULL
           OR purchase_date IS NULL
           OR shipping_time_days IS NULL
           OR location IS NULL
           OR device IS NULL
           OR payment_method IS NULL
           OR is_returned IS NULL
           OR delivery_status IS NULL
    ) AS filas_con_campos_nulos,
    COUNT(*) FILTER (
        WHERE price IS NULL OR price <= 0
           OR final_price IS NULL OR final_price < 0
           OR discount_pct IS NULL OR discount_pct NOT BETWEEN 0 AND 100
           OR review_count < 0
           OR stock < 0
           OR shipping_time_days < 0
    ) AS valores_economicos_o_conteos_invalidos,
    COUNT(*) FILTER (
        WHERE rating IS NULL OR rating NOT BETWEEN 1 AND 5
    ) AS ratings_producto_invalidos,
    COUNT(*) FILTER (
        WHERE seller_rating IS NULL OR seller_rating NOT BETWEEN 1 AND 5
    ) AS ratings_vendedor_invalidos
FROM public.clean_amazon_ecommerce;

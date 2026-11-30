-- AUDITORÍA INICIAL: public.raw_amazon_ecommerce

-- 1. Volumen y periodo cubierto
SELECT
    COUNT(*) AS filas,
    MIN(purchase_date) AS fecha_desde,
    MAX(purchase_date) AS fecha_hasta
FROM public.raw_amazon_ecommerce;

-- Resultado anterior: 1,000,000 filas; del 2024-03-31 al 2026-03-31 (731 días consecutivos: 24 meses completos abr 2024 – mar 2026 + 1 día suelto el 2024-03-31 con 1,400 órdenes).

-- 2. Nulos y textos vacíos por columna
SELECT
    v.columna,
    COUNT(*) FILTER (
        WHERE v.valor IS NULL OR BTRIM(v.valor) = ''
    ) AS nulos_o_vacios
FROM public.raw_amazon_ecommerce AS t
CROSS JOIN LATERAL jsonb_each_text(to_jsonb(t)) AS v(columna, valor)
GROUP BY v.columna
ORDER BY v.columna;

-- El resultado previo mostró 20 columnas 
-- 0 Valores nulos o vacios en todas las columnas


-- 3. Rangos y valores que requieren revisión
SELECT
    MIN(price) AS precio_min,
    MAX(price) AS precio_max,
    COUNT(*) FILTER (WHERE price < 0) AS precios_negativos,
    MIN(discount) AS descuento_min,
    MAX(discount) AS descuento_max,
    COUNT(*) FILTER (WHERE discount < 0) AS descuentos_negativos,
    MIN(final_price) AS precio_final_min,
    MAX(final_price) AS precio_final_max,
    COUNT(*) FILTER (WHERE final_price < 0) AS precios_finales_negativos,
    MIN(rating) AS rating_min,
    MAX(rating) AS rating_max,
    COUNT(*) FILTER (WHERE rating NOT BETWEEN 1 AND 5) AS ratings_fuera_de_rango,
    COUNT(*) FILTER (WHERE stock < 0 OR review_count < 0
                     OR shipping_time_days < 0) AS otros_valores_negativos
FROM public.raw_amazon_ecommerce;

-- Resultados anteriores: precio 200.03–79,999.70; precio final 101.46–75,831.11.
-- Descuento 5–70 (porcentajes, no valores absolutos); rating de producto 1.5–5.
-- Nota: final_price presenta diferencias de hasta ±3.99 frente a price*(1-discount/100) por redondeos sintéticos del dataset.
-- Revisar precios altos como posibles atípicos; no eliminarlos: corresponden a electrónica en rupias indias (₹79,999.70 INR ≈ ~$950 USD, validado por ciudades de India, UPI y marca local Boat).


-- 4. Grupos de filas exactamente duplicadas
SELECT COUNT(*) AS grupos_duplicados
FROM (
    SELECT to_jsonb(t)
    FROM public.raw_amazon_ecommerce AS t
    GROUP BY to_jsonb(t)
    HAVING COUNT(*) > 1
) AS duplicados;

-- Resultado anterior: no se encontraron grupos duplicados exactos.
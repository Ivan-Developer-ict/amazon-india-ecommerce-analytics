-- ============================================================================
-- 03_analisis_negocio.sql
-- Objetivo: Responder preguntas de negocio + crear vista maestra para Excel
-- Fuente: SOLO consultar tablas/vistas limpias (clean_*)
-- ============================================================================

-- ----------------------------------------------------------------------------
/*¿Cómo evolucionan las ventas y los ingresos mes a mes?
Compara ingresos y órdenes; solo calcula variaciones entre meses completos.*/
-- ----------------------------------------------------------------------------
WITH ventas_mensuales AS (
    SELECT
        DATE_TRUNC('month', purchase_date)::date AS mes,
        COUNT(*) AS n_ordenes,
        SUM(final_price) AS ingreso,
        ROUND(AVG(final_price), 2) AS ticket_promedio,
        MIN(purchase_date) AS primera_fecha,
        MAX(purchase_date) AS ultima_fecha
    FROM clean_amazon_ecommerce
    GROUP BY DATE_TRUNC('month', purchase_date)
),
meses AS (
    SELECT
        *,
        primera_fecha = mes
            AND ultima_fecha = (mes + INTERVAL '1 month - 1 day')::date AS mes_completo
    FROM ventas_mensuales
),
comparacion_mom AS (
    SELECT
        *,
        LAG(mes) OVER (ORDER BY mes) AS mes_anterior,
        LAG(ingreso) OVER (ORDER BY mes) AS ingreso_anterior,
        LAG(mes_completo) OVER (ORDER BY mes) AS mes_anterior_completo
    FROM meses
),
variaciones_mom AS (
    SELECT
        *,
        CASE
            WHEN mes_anterior IS NULL THEN NULL
            WHEN mes_anterior = (mes - INTERVAL '1 month')::date
                AND mes_completo
                AND mes_anterior_completo
                THEN ingreso - ingreso_anterior
        END AS variacion_mom
    FROM comparacion_mom
)
SELECT
    mes,
    n_ordenes,
    ingreso / 1000000.0 AS ingreso_millones_inr,
    ticket_promedio,
    variacion_mom / 1000000.0 AS variacion_mom_millones_inr,
    CASE
        WHEN variacion_mom IS NULL THEN NULL
        ELSE ROUND(variacion_mom / NULLIF(ingreso_anterior, 0) * 100, 2)
    END AS variacion_mom_pct
FROM variaciones_mom
ORDER BY mes DESC;

-- ----------------------------------------------------------------------------
/*¿Qué categorías concentran la mayor parte del ingreso?
Calcula el ranking y el porcentaje acumulado para el análisis Pareto.*/
-- ----------------------------------------------------------------------------
WITH ingreso_categoria AS (
    SELECT
        category,
        SUM(final_price) AS ingreso
    FROM clean_amazon_ecommerce
    GROUP BY category
)
SELECT
    category,
    ingreso / 1000000.0 AS ingreso_millones_inr,
    RANK() OVER (ORDER BY ingreso DESC) AS ranking_categoria,
    ROUND(
        SUM(ingreso) OVER (
            ORDER BY ingreso DESC, category
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / NULLIF(SUM(ingreso) OVER (), 0) * 100,
        2
    ) AS porcentaje_acumulado_categoria
FROM ingreso_categoria
ORDER BY ingreso DESC, category;
-- ----------------------------------------------------------------------------
/*¿Hay estacionalidad que se repita entre años?
Compara ingresos y órdenes de cada trimestre con el mismo trimestre del año anterior.*/
-- ----------------------------------------------------------------------------
WITH ventas_trimestrales AS (
    SELECT
        DATE_TRUNC('quarter', purchase_date)::date AS trimestre,
        COUNT(*) AS n_ordenes,
        SUM(final_price) AS ingreso,
        ROUND(AVG(final_price), 2) AS ticket_promedio,
        MIN(purchase_date) AS primera_fecha,
        MAX(purchase_date) AS ultima_fecha
    FROM clean_amazon_ecommerce
    GROUP BY DATE_TRUNC('quarter', purchase_date)
),
trimestres AS (
    SELECT
        *,
        primera_fecha = trimestre
            AND ultima_fecha = (trimestre + INTERVAL '3 months - 1 day')::date AS trimestre_completo
    FROM ventas_trimestrales
),
comparacion_yoy AS (
    SELECT
        actual.trimestre,
        actual.n_ordenes,
        actual.ingreso,
        actual.ticket_promedio,
        anterior.ingreso AS ingreso_anterior,
        CASE
            WHEN actual.trimestre_completo AND anterior.trimestre_completo
                THEN actual.ingreso - anterior.ingreso
        END AS variacion_yoy
    FROM trimestres AS actual
    LEFT JOIN trimestres AS anterior
        ON anterior.trimestre = (actual.trimestre - INTERVAL '1 year')::date
)
SELECT
    trimestre,
    n_ordenes,
    ingreso / 1000000.0 AS ingreso_millones_inr,
    ticket_promedio,
    variacion_yoy / 1000000.0 AS variacion_yoy_millones_inr,
    CASE
        WHEN variacion_yoy IS NOT NULL
            THEN ROUND(variacion_yoy / NULLIF(ingreso_anterior, 0) * 100, 2)
    END AS variacion_yoy_pct
FROM comparacion_yoy
ORDER BY trimestre DESC;

-- ----------------------------------------------------------------------------
/*¿Cómo afectan los descuentos al ingreso y a las devoluciones?
Compara el ingreso, las unidades y la tasa de devolución por rango de descuento y por categoría.
Decisión: definir hasta qué nivel de descuento conviene y dónde un descuento solo regala margen.
El margen no se calcula porque la tabla no contiene costos.*/
-- ----------------------------------------------------------------------------

-- Los rangos no se superponen: 0-<25, 25-<50, 50-<75 y 75-100.
-- Cada fila se cuenta como una unidad; no hay una columna de cantidad.
WITH ventas_clasificadas AS (
    SELECT
        category,
        CASE
            WHEN discount_pct >= 0 AND discount_pct < 25 THEN '00-<25%'
            WHEN discount_pct >= 25 AND discount_pct < 50 THEN '25-<50%'
            WHEN discount_pct >= 50 AND discount_pct < 75 THEN '50-<75%'
            WHEN discount_pct >= 75 AND discount_pct <= 100 THEN '75-100%'
            ELSE 'Revisar descuento'
        END AS rango_descuento,
        final_price,
        is_returned
    FROM clean_amazon_ecommerce
)
SELECT
    category,
    rango_descuento,
    COUNT(*) AS unidades,
    SUM(final_price) / 1000000.0 AS ingreso_bruto_millones_inr,
    SUM(final_price) FILTER (WHERE is_returned IS FALSE) / 1000000.0 AS ingreso_sin_devoluciones_millones_inr,
    COUNT(*) FILTER (WHERE is_returned IS TRUE) AS n_devoluciones,
    ROUND(
        COUNT(*) FILTER (WHERE is_returned IS TRUE)::numeric * 100
            / NULLIF(COUNT(*) FILTER (WHERE is_returned IS NOT NULL), 0),
        2
    ) AS tasa_devolucion_pct
FROM ventas_clasificadas
GROUP BY category, rango_descuento
ORDER BY category, rango_descuento;

-- ----------------------------------------------------------------------------
/*¿Qué regiones, métodos de pago o segmentos de cliente dejan más ingreso y cuáles tienen peor desempeño?
Calcula el ingreso, el ticket promedio y el número de clientes por segmento. Si existe una columna de cliente, mide también la recompra.
Decisión: enfocar el marketing y la logística en los segmentos rentables y corregir los débiles.
La recompra cuenta clientes con más de una fila en la misma combinación de región, pago y dispositivo.*/
-- ----------------------------------------------------------------------------
-- Cada fila se toma como una compra; la tabla no tiene un identificador de orden.
WITH ventas AS (
    SELECT
        COALESCE(location, 'Sin región') AS region,
        COALESCE(payment_method, 'Sin método') AS metodo_pago,
        COALESCE(device, 'Sin dispositivo') AS dispositivo,
        user_id,
        final_price
    FROM clean_amazon_ecommerce
),
compras_por_cliente AS (
    SELECT
        region,
        metodo_pago,
        dispositivo,
        user_id,
        COUNT(*) AS n_compras,
        SUM(final_price) AS ingreso_cliente
    FROM ventas
    GROUP BY region, metodo_pago, dispositivo, user_id
)
SELECT
    region,
    metodo_pago,
    dispositivo,
    SUM(ingreso_cliente) / 1000000.0 AS ingreso_millones_inr,
    ROUND(SUM(ingreso_cliente) / NULLIF(SUM(n_compras), 0), 2) AS ticket_promedio,
    SUM(n_compras) AS n_compras,
    COUNT(user_id) AS n_clientes,
    COUNT(user_id) FILTER (WHERE n_compras > 1) AS n_clientes_recurrentes,
    ROUND(
        COUNT(user_id) FILTER (WHERE n_compras > 1)::numeric * 100
            / NULLIF(COUNT(user_id), 0),
        2
    ) AS tasa_recompra_pct
FROM compras_por_cliente
GROUP BY region, metodo_pago, dispositivo
ORDER BY ingreso_millones_inr DESC, region, metodo_pago, dispositivo;

-- ----------------------------------------------------------------------------
-- VISTA MAESTRA AGREGADA PARA EXCEL (vw_dashboard_base)
-- Reduce 1M de filas a bloques pre-agregados para Tablas Dinámicas y Slicers.
-- Los ingresos se expresan en millones de INR (₹), validado por las 5 ciudades
-- de India, pagos UPI, marca local Boat y rangos de precio por subcategoría.
-- Se conserva la precisión de origen.
-- ----------------------------------------------------------------------------
-- Renombra las columnas de la vista existente antes de reemplazarla.
DO $$
BEGIN
    IF to_regclass('public.vw_dashboard_base') IS NOT NULL THEN
        IF EXISTS (
            SELECT 1
            FROM pg_attribute
            WHERE attrelid = to_regclass('public.vw_dashboard_base')
                AND attname = 'ingreso_bruto'
                AND attisdropped IS FALSE
        ) THEN
            ALTER VIEW public.vw_dashboard_base
                RENAME COLUMN ingreso_bruto TO ingreso_bruto_millones_inr;
        ELSIF EXISTS (
            SELECT 1
            FROM pg_attribute
            WHERE attrelid = to_regclass('public.vw_dashboard_base')
                AND attname = 'ingreso_bruto_millones_usd'
                AND attisdropped IS FALSE
        ) THEN
            ALTER VIEW public.vw_dashboard_base
                RENAME COLUMN ingreso_bruto_millones_usd TO ingreso_bruto_millones_inr;
        END IF;
        IF EXISTS (
            SELECT 1
            FROM pg_attribute
            WHERE attrelid = to_regclass('public.vw_dashboard_base')
                AND attname = 'ingreso_sin_devoluciones'
                AND attisdropped IS FALSE
        ) THEN
            ALTER VIEW public.vw_dashboard_base
                RENAME COLUMN ingreso_sin_devoluciones TO ingreso_sin_devoluciones_millones_inr;
        ELSIF EXISTS (
            SELECT 1
            FROM pg_attribute
            WHERE attrelid = to_regclass('public.vw_dashboard_base')
                AND attname = 'ingreso_sin_devoluciones_millones_usd'
                AND attisdropped IS FALSE
        ) THEN
            ALTER VIEW public.vw_dashboard_base
                RENAME COLUMN ingreso_sin_devoluciones_millones_usd TO ingreso_sin_devoluciones_millones_inr;
        END IF;
    END IF;
END
$$;

CREATE OR REPLACE VIEW public.vw_dashboard_base AS
WITH base AS (
    SELECT
        DATE_TRUNC('month', purchase_date)::date AS mes,
        EXTRACT(YEAR FROM purchase_date)::int AS anio,
        EXTRACT(QUARTER FROM purchase_date)::int AS trimestre_num,
        TO_CHAR(purchase_date, 'YYYY-"Q"Q') AS anio_trimestre,
        COALESCE(category, 'Sin categoría') AS category,
        COALESCE(location, 'Sin región') AS region,
        COALESCE(payment_method, 'Sin método') AS metodo_pago,
        COALESCE(device, 'Sin dispositivo') AS dispositivo,
        CASE
            WHEN discount_pct >= 0  AND discount_pct < 25  THEN '00-<25%'
            WHEN discount_pct >= 25 AND discount_pct < 50  THEN '25-<50%'
            WHEN discount_pct >= 50 AND discount_pct < 75  THEN '50-<75%'
            WHEN discount_pct >= 75 AND discount_pct <= 100 THEN '75-100%'
            ELSE 'Revisar descuento'
        END AS rango_descuento,
        is_returned,
        final_price,
        MIN(purchase_date) OVER (PARTITION BY DATE_TRUNC('month', purchase_date)) AS primera_fecha_mes,
        MAX(purchase_date) OVER (PARTITION BY DATE_TRUNC('month', purchase_date)) AS ultima_fecha_mes
    FROM public.clean_amazon_ecommerce
)
SELECT
    mes,
    anio,
    trimestre_num,
    anio_trimestre,
    (primera_fecha_mes = mes
        AND ultima_fecha_mes = (mes + INTERVAL '1 month - 1 day')::date) AS mes_completo,
    category,
    region,
    metodo_pago,
    dispositivo,
    rango_descuento,
    is_returned,
    COUNT(*) AS n_ordenes,
    COUNT(*) FILTER (WHERE is_returned IS TRUE) AS n_devoluciones,
    SUM(final_price) / 1000000.0 AS ingreso_bruto_millones_inr,
    COALESCE(SUM(final_price) FILTER (WHERE is_returned IS FALSE), 0) / 1000000.0 AS ingreso_sin_devoluciones_millones_inr
FROM base
GROUP BY
    mes,
    anio,
    trimestre_num,
    anio_trimestre,
    mes_completo,
    category,
    region,
    metodo_pago,
    dispositivo,
    rango_descuento,
    is_returned;

SELECT COUNT(*) AS filas_vista FROM public.vw_dashboard_base; -- Resultado verificado: 32,412 filas agregadas (desde 1,000,000 raw).

--- Exportar la vista a Excel para Tablas Dinámicas y Slicers.
SELECT *
FROM public.vw_dashboard_base
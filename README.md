# Análisis de Ingresos, Concentración Comercial y Fugas por Devoluciones — Amazon India E-Commerce (1M Órdenes)

🌐 **Idioma / Language:** Español (`README.md`) | [English](README.en.md)

![Dashboard Ejecutivo — Amazon India E-Commerce](assets/dashboard_preview.png)

## Resumen Ejecutivo (TL;DR)

- **Alcance:** Auditoría, modelado en **PostgreSQL (SQL)** y dashboard ejecutivo interactivo en **Microsoft Excel** sobre **1,000,000 de transacciones** de e-commerce en India (`2024-03-31` a `2026-03-31`, **603,815 clientes únicos**).
- **Magnitud económica (global):** **₹9,938.88 M** en ingresos brutos (~USD \$118 M) y **₹8,815.02 M** en ingresos netos tras descontar **115,990 órdenes devueltas (`11.60 %`)**, equivalentes a una fuga de **₹1,123.86 M** (~USD \$13.4 M).
- **3 decisiones clave respaldadas por datos:**
  1. **Foco logístico en el sur de India:** *Hyderabad (`12.23 %`)*, *Chennai (`12.22 %`)* y *Bangalore (`12.20 %`)* superan en **+1.5 pp** la tasa de devolución de *Delhi (`10.60 %`)* y *Mumbai (`10.74 %`)* de forma transversal en **todas las categorías**, evidenciando una fricción operativa/logística regional y no de producto.
  2. **Protección del núcleo Pareto (`81.59 %`):** *Electronics* (**₹6,579.05 M**, `66.19 %`) y *Home* (**₹1,529.98 M**, `15.39 %`) concentran más de cuatro quintas partes de la facturación con el mismo volumen unitario (~200k órdenes por categoría), impulsadas por el diferencial de ticket promedio (**₹32,889** vs. **₹1,647** en *Clothing*).
  3. **Revisión de descuentos agresivos (`50 % – <75 %`):** este tramo aporta apenas el **`0.73 %` del ingreso neto** (**₹64.72 M**, ticket medio de **₹1,099**) y registra la mayor tasa de devolución (**`11.77 %`**).

---

## 1. Contexto y Problema de Negocio

- **Stakeholders objetivo:** Dirección Comercial, Finanzas y Operaciones Logísticas.
- **Objetivo:** Identificar los motores reales de facturación, separar variaciones estacionales genuinas de distorsiones de calendario/datos incompletos, cuantificar el impacto de la política de descuentos y localizar el origen operativo de las devoluciones.

### Preguntas de Negocio Respondidas
1. **Evolución mensual (MoM):** ¿Cómo evolucionan las órdenes y los ingresos mes a mes aislando meses incompletos, y a qué responden las caídas recurrentes?
2. **Concentración comercial (Pareto):** ¿Qué categorías concentran el 80 % de la facturación y qué explica la brecha entre volumen e ingreso?
3. **Estacionalidad interanual (YoY):** ¿Existe estacionalidad trimestral consistente al comparar trimestres equivalentes completos entre 2024, 2025 y 2026?
4. **Política promocional:** ¿Cómo impactan los tramos de descuento al ingreso retenido, al ticket promedio y a la tasa de devolución?
5. **Desempeño por plaza y canal:** ¿Qué regiones, métodos de pago y dispositivos presentan mejor desempeño o alertas operativas, y cuál es la recurrencia de clientes?

---

## 2. Arquitectura y Stack Técnico

- **Motor Analítico:** **PostgreSQL** — Ingesta tipada, auditoría exploratoria (`JSONB`, `CROSS JOIN LATERAL`, `FILTER`), capa limpia reproducible, análisis con `CTEs` y *Window Functions* (`LAG`, `RANK`, `SUM() OVER`), y pre-agregación en vista maestra.
- **Transformación e Integración:** **Power Query (M)** — Tipado explícito con configuración regional controlada (`en-US`) y saneamiento de valores nulos.
- **Visualización Ejecutiva:** **Microsoft Excel** — Tablas Dinámicas sobre caché compartido, Campos Calculados ponderados, Tarjetas KPI con subtítulos dinámicos, Gráfico Combinado de doble eje, Heatmap Matricial con Formato Condicional e imagen vinculada interactiva.

```text
data/raw/amazon_ecommerce_1M.csv (1,000,000 filas)
   │
   ├──▶ sql/00_Load_csv_data.sql       ──▶ Tabla base public.raw_amazon_ecommerce
   ├──▶ sql/01_auditoria_raw.sql       ──▶ Diagnóstico de nulos, rangos, duplicados y divisa
   ├──▶ sql/02_limpieza_staging.sql    ──▶ Tabla limpia public.clean_amazon_ecommerce + reconciliación
   └──▶ sql/03_analisis_negocio.sql    ──▶ 5 consultas analíticas + vista public.vw_dashboard_base (32,412 filas)
                                               │
                                               ▼
                                    excel/dashboard_amazon.xlsx (Power Query + Slicers + Dashboard)
```

### Decisiones clave de diseño analítico
- **Compresión sin pérdida aditiva (`1,000,000 → 32,412 filas`):** En lugar de saturar Excel con un millón de registros crudos, `vw_dashboard_base` pre-agrega las dimensiones de filtrado (`mes`, `anio`, `trimestre_num`, `mes_completo`, `category`, `region`, `metodo_pago`, `dispositivo`, `rango_descuento`, `is_returned`).
- **Métricas ponderadas vs. no aditivas:** `Ticket_Promedio` (`SUM(ingreso_bruto) / SUM(n_ordenes)`) y `Tasa_Devolucion` (`SUM(n_devoluciones) / SUM(n_ordenes)`) se modelaron como **Campos Calculados** en el caché dinámico para evitar promedios de promedios al filtrar. Las métricas no aditivas (`COUNT(DISTINCT user_id)` y tasa de recompra) se calcularon directamente sobre la tabla granular en SQL.

---

## 3. Calidad de Datos, Validación de Divisa y Reconciliación

### Auditoría y reglas aplicadas
- **Granularidad:** `1 fila = 1 transacción de compra de producto` (sin columna de cantidad ni `order_id` multi-ítem).
- **Integridad de origen:** `0` valores nulos o cadenas vacías en las 20 columnas, `0` duplicados exactos y `0` valores negativos en precios, descuentos, inventario, reseñas o tiempos de envío.
- **Consistencia de devoluciones:** Cruce `1:1` verificado entre `is_returned = TRUE` y `delivery_status = 'Returned'` (**115,990 registros exactos**, `0` contradicciones).
- **Control de ventana temporal:** El dataset cubre **731 días consecutivos** (`2024-03-31` a `2026-03-31`). Marzo 2024 contiene únicamente **1 día (`2024-03-31`, 1,400 órdenes)**, mientras que abril 2024 – marzo 2026 conforman **24 meses completos (998,600 órdenes)**. Se creó la bandera `mes_completo` para evitar caídas artificiales en variaciones MoM/YoY y en la vista por defecto del dashboard.

### Validación forense de moneda (`INR ₹`)
El archivo fuente no incluye columna de divisa. En lugar de asumir dólares estadounidenses (lo que implicaría un ticket medio irreal de ~\$9,939 USD en retail masivo), se validó que las cifras están expresadas en **Rupias Indias (`₹ INR`)** cruzando cuatro evidencias del propio dataset:
1. **Geografía:** 100 % de las ubicaciones corresponden a metrópolis de India (*Bangalore, Chennai, Delhi, Hyderabad, Mumbai*).
2. **Medios de pago:** presencia de **`UPI`** (*Unified Payments Interface*, red nacional de pagos instantáneos de India) con el `25.0 %` de las órdenes.
3. **Marcas locales:** presencia de **`Boat`** (*boAt Lifestyle*, marca india líder en audio y wearables).
4. **Escala de precios por subcategoría:** medianas coherentes con precios de mercado en rupias (*Beauty*: `₹2,600` ≈ \$30 USD; *Clothing*: `₹2,740` ≈ \$32 USD; *Electronics*: `₹42,500` ≈ \$505 USD, tope `₹79,999.70` ≈ \$950 USD).

### Cuadre contable verificado (`raw` vs. `clean` vs. `Excel`)

| Métrica de control | `raw_amazon_ecommerce` | `clean_amazon_ecommerce` | `dashboard_amazon.xlsx` (Global) | Vista activa (24 meses completos) |
| :--- | :---: | :---: | :---: | :---: |
| **Registros / Órdenes** | `1,000,000` | `1,000,000` *(0 excluidos)* | `1,000,000` | `998,600` *(excl. 31-mar-2024)* |
| **Ingreso Bruto** | `₹9,938.88 M` | `₹9,938.88 M` | `₹9,938.88 M` | `₹9,924.99 M` |
| **Ingreso Neto (Sin Dev.)** | `₹8,815.02 M` | `₹8,815.02 M` | `₹8,815.02 M` | `₹8,802.60 M` |
| **Órdenes Devueltas (`%`)** | `115,990` (`11.60 %`) | `115,990` (`11.60 %`) | `115,990` (`11.60 %`) | `115,827` (`11.60 %`) |

---

## 4. Hallazgos Clave y Recomendaciones de Negocio

| # | Hallazgo Cuantificado | Diagnóstico / Causa Raíz | Recomendación Accionable |
| :-: | :--- | :--- | :--- |
| **1** | **Concentración Pareto `81.59 %`:** *Electronics* (**₹6,579.05 M**, `66.19 %`) y *Home* (**₹1,529.98 M**, `15.39 %`) dominan el ingreso pese a que las 5 categorías registran ~200,000 órdenes cada una. | El motor de ingresos es el **ticket promedio** (*Electronics*: **₹32,889** vs. *Clothing*: **₹1,647**, casi 20x superior), no el volumen transaccional. | Priorizar disponibilidad de stock, acuerdos con vendedores top y control de daños pre-envío en *Electronics* y *Home*, donde cada devolución cuesta hasta 20x más ingreso perdido. |
| **2** | **Brecha logística Norte vs. Sur (`+1.5 pp` en devoluciones):** *Hyderabad (`12.23 %`)*, *Chennai (`12.22 %`)* y *Bangalore (`12.20 %`)* superan consistentemente a *Delhi (`10.60 %`)* y *Mumbai (`10.74 %`)*. | El **Heatmap Región × Categoría** demuestra que el sobrecosto ocurre en **las 5 categorías por igual** dentro del sur de India (picos en *Chennai–Clothing* `12.44 %` y *Chennai–Home* `12.42 %`), descartando fallas de un producto específico. | Auditar operadores de última milla, tiempos de tránsito y estándares de empaque en los centros de distribución del sur (*Hyderabad, Chennai, Bangalore*); igualar la tasa de *Delhi* recuperaría **~₹90 M+** anuales. |
| **3** | **Ineficiencia en descuentos `50 % – <75 %`:** generan solo **₹64.72 M netos (`0.73 %` del total)** en 66,717 órdenes, con ticket medio de **₹1,099** y devolución de **`11.77 %`**. | El grueso del ingreso neto proviene de descuentos moderados: `0 – <25 %` (**₹5,141.89 M**, `58.33 %`, ticket **₹13,454**) y `25 – <50 %` (**₹3,608.42 M**, `40.93 %`). Los descuentos >50 % se concentran en bajo ticket sin reducir devoluciones. | Limitar campañas con descuentos ≥50 % exclusivamente a liquidación de inventario obsoleto y reasignar presupuesto promocional al tramo `0 – <25 %` en categorías de ticket medio-alto. |
| **4** | **Estabilidad interanual y efecto calendario en febrero:** En meses completos el ingreso bruto oscila entre **₹378.79 M** y **₹428.14 M**; a nivel trimestral crece suavemente de `Q1` (**~₹1,226.5 M**) hacia `Q4` (**~₹1,256.8 M**, `+2.4 %`). | Las caídas de febrero en 2025 (`-10.82 %` MoM) y 2026 (`-9.55 %` MoM) responden principalmente al **efecto calendario de 28 días** frente a los 31 días de enero y marzo (`-9.68 %` días disponibles), no a deterioro comercial. | Evaluar metas mensuales de ventas mediante **ingreso diario promedio** además del acumulado mensual para evitar falsas alarmas comerciales en febrero y meses de 30 días. |
| **5** | **Omnicanalidad equilibrada y recompra del `45.39 %`:** De **603,815 clientes únicos**, **274,070 (`45.39 %`)** realizaron 2 o más compras. Pagos (*COD, Credit, Debit, UPI*) rondan `25 %` cada uno y dispositivos (*Web, App, Tablet*) `33.3 %` cada uno. | La conversión y la tasa de devolución (`11.53 % – 11.67 %`) son homogéneas entre métodos de pago y dispositivos, sin fricción técnica en un canal puntual. | Implementar campañas de retención CRM enfocadas en el `54.61 %` de compradores de única vez tras su primera entrega exitosa, apalancando el canal móvil y pagos `UPI`. |

---

## 5. Estructura del Repositorio y Reproducción

```text
├── assets/
│   └── dashboard_preview.png          # Vista previa HD del dashboard ejecutivo
├── data/
│   └── raw/                           # Colocar aquí amazon_ecommerce_1M.csv (ignorado en Git por pesar 127 MB)
├── excel/
│   ├── analisis_de_negocio_raw.csv    # Salida pre-agregada de vw_dashboard_base (32,412 filas)
│   └── dashboard_amazon.xlsx          # Libro final: 01_Dashboard, 02_Tablas_Dinamicas y 03_Data_Clean
├── sql/
│   ├── 00_Load_csv_data.sql           # DDL de la tabla raw e instrucción \copy
│   ├── 01_auditoria_raw.sql           # Diagnóstico de volumen, nulos, rangos, duplicados y divisa
│   ├── 02_limpieza_staging.sql        # Creación de clean_amazon_ecommerce y controles de reconciliación
│   └── 03_analisis_negocio.sql        # 5 queries de negocio (CTEs/Window Functions) + vista vw_dashboard_base
└── README.md                          # Reporte ejecutivo del proyecto
```

1. Ejecutar en orden `sql/00_Load_csv_data.sql` → `sql/01_auditoria_raw.sql` → `sql/02_limpieza_staging.sql` → `sql/03_analisis_negocio.sql` en PostgreSQL 14+.
2. Abrir `excel/dashboard_amazon.xlsx` para interactuar con los segmentadores (`Año`, `Mes Completo`, `Categoría`, `Región`, `Método de Pago`). Para refrescar desde un nuevo CSV exportado, actualizar la ruta en *Datos → Consultas y conexiones → `analisis_de_negocio_raw`* y pulsar *Actualizar todo*.

---

## 6. Limitaciones del Dataset y Próximos Pasos

- **Naturaleza sintética de la fuente:** Aunque la consistencia interna es del 100 %, la distribución uniforme de volúmenes entre categorías (~200k c/u), métodos de pago (~25 % c/u), estados de envío no devueltos (*Delivered, Delayed, In Transit* en tercios casi iguales incluso en 2024) y una variación de hasta `±₹3.99` en `final_price` respecto a `price * (1 - discount/100)` corresponden al diseño sintético del dataset público.
- **Ausencia de costos unitarios y logísticos:** La fuente no incluye costo de mercancía vendida (*COGS*) ni tarifas de envío/logística inversa, por lo que el análisis evalúa **ingreso bruto e ingreso neto de devoluciones**, no margen neto operativo.
- **Próximos pasos:** Integrar una tabla dimensional de costos por categoría y tarifas logísticas por ciudad para modelar margen de contribución real en **Power BI / DAX** manteniendo el conteo exacto de clientes únicos (`DISTINCTCOUNT(user_id)`).

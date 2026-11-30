# Revenue Concentration, Seasonality & Return-Leakage Analysis — Amazon India E-Commerce (1M Orders)

🌐 **Language / Idioma:** [Español](README.md) | English (`README.en.md`)

![Executive Dashboard — Amazon India E-Commerce](assets/dashboard_preview.png)

## Executive Summary (TL;DR)

- **Scope:** End-to-end data audit, **PostgreSQL (SQL)** analytical modeling, and interactive **Microsoft Excel** Executive Dashboard covering **1,000,000 e-commerce transactions** in India (`2024-03-31` to `2026-03-31`, **603,815 unique customers**).
- **Economic Scale (Global):** **₹9,938.88 M** in gross revenue (~USD \$118 M) and **₹8,815.02 M** in net revenue after deducting **115,990 returned orders (`11.60%`)**, representing **₹1,123.86 M** (~USD \$13.4 M) in return leakage.
- **3 Data-Backed Business Decisions:**
  1. **Prioritize logistics audits in Southern India:** *Hyderabad (`12.23%`)*, *Chennai (`12.22%`)*, and *Bangalore (`12.20%`)* exceed *Delhi (`10.60%`)* and *Mumbai (`10.74%`)* return rates by **+1.5 percentage points** uniformly across **all 5 product categories**, isolating a regional fulfillment/last-mile issue rather than a product defect.
  2. **Protect the Pareto core (`81.59%`):** *Electronics* (**₹6,579.05 M**, `66.19%`) and *Home* (**₹1,529.98 M**, `15.39%`) generate over four-fifths of total revenue despite identical order volume (~200k orders per category), driven by average ticket size (**₹32,889** vs. **₹1,647** in *Clothing*).
  3. **Restrict deep discounts (`50% – <75%`):** this tier contributes only **`0.73%` of net revenue** (**₹64.72 M**, average ticket **₹1,099**) while recording the highest return rate (**`11.77%`**).

---

## 1. Business Context & Objectives

- **Target Stakeholders:** Commercial Leadership, Finance, and Logistics Operations.
- **Objective:** Identify true revenue drivers, separate genuine seasonal trends from calendar/incomplete-month distortions, evaluate discount effectiveness, and pinpoint operational drivers behind product returns.

### Business Questions Answered
1. **Monthly Revenue Evolution (MoM):** How do order volume and gross/net revenue evolve month over month after isolating incomplete months, and what drives recurring dips?
2. **Category Concentration (Pareto):** Which categories drive ~80% of revenue, and why do categories with equal transaction volume generate vastly different revenue?
3. **Year-over-Year Seasonality (YoY):** Does quarterly seasonality repeat across comparable complete quarters between 2024, 2025, and 2026?
4. **Discount Impact:** How do discount tiers affect net revenue, average order value (AOV), and return rates?
5. **Regional & Channel Performance:** Which regions, payment methods, and devices underperform, and what is the customer repeat-purchase rate?

---

## 2. Architecture & Tech Stack

- **SQL Engine:** **PostgreSQL** — Typed ingestion, exploratory data audit (`JSONB`, `CROSS JOIN LATERAL`, `FILTER`), reproducible staging layer, business queries using `CTEs` and Window Functions (`LAG`, `RANK`, `SUM() OVER`), and pre-aggregated reporting view.
- **ETL Integration:** **Power Query (M)** — Locale-safe decimal parsing (`en-US`) and null handling.
- **Executive Visualization:** **Microsoft Excel** — Shared-cache PivotTables, weighted Calculated Fields, dynamically linked KPI cards & subtitles, dual-axis Combo Chart, Conditional Formatting Matrix Heatmap, and live linked picture linked to 5 Slicers.

```text
data/raw/amazon_ecommerce_1M.csv (1,000,000 rows)
   │
   ├──▶ sql/00_Load_csv_data.sql       ──▶ Raw table public.raw_amazon_ecommerce
   ├──▶ sql/01_auditoria_raw.sql       ──▶ Quality audit: nulls, ranges, duplicates & currency check
   ├──▶ sql/02_limpieza_staging.sql    ──▶ Clean table public.clean_amazon_ecommerce + reconciliation
   └──▶ sql/03_analisis_negocio.sql    ──▶ 5 business queries (CTEs/Window Functions) + public.vw_dashboard_base (32,412 rows)
                                               │
                                               ▼
                                    excel/dashboard_amazon.xlsx (Power Query + Slicers + Dashboard)
```

### Key Analytical Engineering Choices
- **Lossless Pre-Aggregation (`1,000,000 → 32,412 rows`):** Rather than loading 1M raw rows into Excel, `vw_dashboard_base` pre-aggregates additive metrics across all dashboard filter dimensions (`mes`, `anio`, `trimestre_num`, `mes_completo`, `category`, `region`, `metodo_pago`, `dispositivo`, `rango_descuento`, `is_returned`).
- **Weighted vs. Non-Additive Metrics:** `Ticket_Promedio` (`SUM(gross_revenue) / SUM(orders)`) and `Tasa_Devolucion` (`SUM(returns) / SUM(orders)`) are implemented as **PivotTable Calculated Fields** so ratios remain mathematically accurate under any slicer filter. Non-additive metrics (`COUNT(DISTINCT user_id)` and customer repeat rate) are computed directly on the granular table in SQL.

---

## 3. Data Quality, Currency Forensics & Reconciliation

### Audit & Data Rules
- **Granularity:** `1 row = 1 product purchase transaction` (no quantity or multi-item `order_id` column).
- **Source Integrity:** `0` nulls or empty strings across all 20 columns, `0` exact duplicate rows, and `0` negative values in prices, discounts, stock, review counts, or shipping days.
- **Return Consistency:** Exact `1:1` match between `is_returned = TRUE` and `delivery_status = 'Returned'` (**115,990 rows**, `0` contradictions).
- **Time Window Control:** The dataset spans **731 consecutive days** (`2024-03-31` to `2026-03-31`). March 2024 contains only **1 partial day (`2024-03-31`, 1,400 orders)**, while April 2024 – March 2026 comprise **24 complete months (998,600 orders)**. A `mes_completo` flag prevents incomplete periods from distorting MoM/YoY comparisons and the default dashboard view.

### Forensic Currency Validation (`INR ₹`)
The raw file contains no explicit currency column. Rather than assuming USD (which would imply an unrealistic ~\$9,939 USD average retail order), price figures were verified to be **Indian Rupees (`₹ INR`)** based on four independent signals in the dataset:
1. **Geography:** 100% of locations are major Indian cities (*Bangalore, Chennai, Delhi, Hyderabad, Mumbai*).
2. **Payment Methods:** Includes **`UPI`** (*Unified Payments Interface*, India's real-time payment network), accounting for `25.0%` of orders.
3. **Local Brand:** Includes **`Boat`** (*boAt Lifestyle*, India's leading consumer audio brand).
4. **Subcategory Price Ranges:** Medians match Indian retail pricing in INR (*Beauty*: `₹2,600` ≈ \$30 USD; *Clothing*: `₹2,740` ≈ \$32 USD; *Electronics*: `₹42,500` ≈ \$505 USD, max `₹79,999.70` ≈ \$950 USD).

### Verified End-to-End Reconciliation (`raw` vs. `clean` vs. `Excel`)

| Control Metric | `raw_amazon_ecommerce` | `clean_amazon_ecommerce` | `dashboard_amazon.xlsx` (Global) | Default View (24 Complete Months) |
| :--- | :---: | :---: | :---: | :---: |
| **Rows / Orders** | `1,000,000` | `1,000,000` *(0 dropped)* | `1,000,000` | `998,600` *(excl. 2024-03-31)* |
| **Gross Revenue** | `₹9,938.88 M` | `₹9,938.88 M` | `₹9,938.88 M` | `₹9,924.99 M` |
| **Net Revenue (Excl. Returns)** | `₹8,815.02 M` | `₹8,815.02 M` | `₹8,815.02 M` | `₹8,802.60 M` |
| **Returned Orders (`%`)** | `115,990` (`11.60%`) | `115,990` (`11.60%`) | `115,990` (`11.60%`) | `115,827` (`11.60%`) |

---

## 4. Key Findings & Actionable Recommendations

| # | Quantified Finding | Root-Cause Diagnosis | Actionable Recommendation |
| :-: | :--- | :--- | :--- |
| **1** | **Pareto Concentration (`81.59%`):** *Electronics* (**₹6,579.05 M**, `66.19%`) and *Home* (**₹1,529.98 M**, `15.39%`) dominate revenue even though all 5 categories share ~200,000 orders each. | Revenue is driven by **average ticket size** (*Electronics*: **₹32,889** vs. *Clothing*: **₹1,647**, nearly 20x higher), not transaction count. | Prioritize inventory availability, top-seller SLAs, and pre-dispatch QA in *Electronics* and *Home*, where each return costs up to 20x more lost revenue. |
| **2** | **North vs. South Return Gap (`+1.5 pp`):** *Hyderabad (`12.23%`)*, *Chennai (`12.22%`)*, and *Bangalore (`12.20%`)* consistently exceed *Delhi (`10.60%`)* and *Mumbai (`10.74%`)*. | The **Region × Category Heatmap** proves elevated returns occur across **all 5 categories equally** in Southern India (peaking in *Chennai–Clothing* `12.44%` and *Chennai–Home* `12.42%`), ruling out single-category product defects. | Audit last-mile carriers, transit times, and packaging standards across southern fulfillment hubs (*Hyderabad, Chennai, Bangalore*); matching *Delhi*'s rate would recover **~₹90 M+** annually. |
| **3** | **Ineffective Heavy Discounts (`50% – <75%`):** This tier generates only **₹64.72 M net (`0.73%` of total)** across 66,717 orders, with the lowest AOV (**₹1,099**) and highest return rate (**`11.77%`**). | Nearly all net revenue comes from moderate discounts: `0 – <25%` (**₹5,141.89 M**, `58.33%`, AOV **₹13,454**) and `25 – <50%` (**₹3,608.42 M**, `40.93%`). Steep discounts cluster in low-ticket items without curbing returns. | Restrict `≥50%` discounts strictly to end-of-life inventory clearance and reallocate promotional spend toward `0 – <25%` tiers on mid/high-ticket items. |
| **4** | **YoY Stability & February Calendar Effect:** Across complete months, gross revenue ranges from **₹378.79 M** to **₹428.14 M**; quarterly revenue rises modestly from `Q1` (**~₹1,226.5 M**) to `Q4` (**~₹1,256.8 M**, `+2.4%`). | February drops in 2025 (`-10.82%` MoM) and 2026 (`-9.55%` MoM) stem primarily from the **28-day calendar effect** vs. 31-day January/March (`-9.68%` selling days), not commercial deterioration. | Track monthly commercial targets using **average daily revenue** alongside monthly totals to prevent false-alarm variance flags in shorter months. |
| **5** | **Balanced Omnichannel & `45.39%` Repeat Rate:** Out of **603,815 unique customers**, **274,070 (`45.39%`)** placed 2+ orders. Payment methods (*COD, Credit, Debit, UPI*) each hold ~`25%`, and devices (*Web, App, Tablet*) ~`33.3%` each. | Conversion and return rates (`11.53% – 11.67%`) remain uniform across payment methods and devices, indicating no channel-specific checkout friction. | Launch post-delivery CRM retention campaigns targeting the `54.61%` one-time buyers after a successful first delivery, leveraging mobile app and `UPI` flows. |

---

## 5. Repository Structure & Reproduction

```text
├── assets/
│   └── dashboard_preview.png          # High-res Executive Dashboard screenshot
├── data/
│   └── raw/                           # Place amazon_ecommerce_1M.csv here (gitignored due to 127 MB size)
├── excel/
│   ├── analisis_de_negocio_raw.csv    # Pre-aggregated output from vw_dashboard_base (32,412 rows)
│   └── dashboard_amazon.xlsx          # Final workbook: 01_Dashboard, 02_Tablas_Dinamicas & 03_Data_Clean
├── sql/
│   ├── 00_Load_csv_data.sql           # Raw table DDL & \copy command
│   ├── 01_auditoria_raw.sql           # Volume, nulls, ranges, duplicates & currency audit
│   ├── 02_limpieza_staging.sql        # Clean layer creation & reconciliation checks
│   └── 03_analisis_negocio.sql        # 5 analytical queries (CTEs/Window Functions) + vw_dashboard_base
├── README.md                          # Executive Report (Spanish)
└── README.en.md                       # Executive Report (English)
```

1. Run `sql/00_Load_csv_data.sql` → `sql/01_auditoria_raw.sql` → `sql/02_limpieza_staging.sql` → `sql/03_analisis_negocio.sql` sequentially in PostgreSQL 14+.
2. Open `excel/dashboard_amazon.xlsx` to explore the interactive slicers (`Año`, `Mes Completo`, `Categoría`, `Región`, `Método de Pago`). To refresh from a newly exported CSV, update the source path under *Data → Queries & Connections → `analisis_de_negocio_raw`* and click *Refresh All*.

---

## 6. Dataset Limitations & Next Steps

- **Synthetic Data Characteristics:** While internal consistency is 100%, uniform distributions across categories (~200k each), payment methods (~25% each), non-returned delivery statuses (*Delivered, Delayed, In Transit* split roughly in thirds even in 2024), and rounding variances up to `±₹3.99` between `price * (1 - discount/100)` and `final_price` reflect the synthetic nature of the public dataset.
- **No Unit Costs or Logistics Fees:** The dataset lacks COGS and reverse-logistics cost columns; therefore, profitability is analyzed as **gross vs. net revenue after returns** rather than operating margin.
- **Next Steps:** Join category-level COGS and city-level shipping rate tables in **Power BI / DAX** to model contribution margin while retaining exact `DISTINCTCOUNT(user_id)` cohort metrics under dynamic filters.

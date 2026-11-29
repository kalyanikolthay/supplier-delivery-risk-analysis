# ============================================================
#     SUPPLIER DELIVERY RISK ANALYSIS
#     Data Duo Mentoring programme, 2026
#     Author: Kalyani Sanjay Kolthay
#
# Compares quoted supplier lead times with actual delivery times,
# identifies high-risk suppliers, tracks whether severe delays are
# improving or worsening, and recommends a P90 planning lead time
# for each supplier.
#
# How to run:
# 1. Run this script from the root of the repository
# 2. By default it uses the synthetic data in sample_data/. The
#    original company data is confidential and is not included.
# 3. Results are written to outputs/supplier_delay_summary.xlsx
# ============================================================

library(readxl)
library(dplyr)
library(tidyr)
library(flextable)
library(openxlsx)

# ---- CONFIG ----
DATA_DIR         <- "sample_data"  # folder containing the two input files
OUTPUT_DIR       <- "outputs"
MIN_ORDERS       <- 3   # minimum orders for a supplier to be included in reliability stats
SEVERE_THRESHOLD <- 20  # days late considered a "severe" delay

dir.create(OUTPUT_DIR, showWarnings = FALSE)

# ============================================================
# 1. LOAD DATA
# ============================================================

suppliers_master <- read_excel(file.path(DATA_DIR, "Lead_Time.xlsx"))
order_deliveries <- read_excel(file.path(DATA_DIR, "Supplier Order Date-Delivery Date.xlsx"))

glimpse(suppliers_master)
glimpse(order_deliveries)

# ============================================================
# 2. CLEAN
# ============================================================

order_deliveries <- order_deliveries %>%
  rename(Supplier_ID = `Supplier No`) %>%
  mutate(
    `Order Date`    = as.Date(`Order Date`, format = "%d/%m/%Y"),
    `Delivery Date` = as.Date(`Delivery Date`, format = "%d/%m/%Y")
  )

sum(is.na(order_deliveries$`Order Date`))
sum(is.na(order_deliveries$`Delivery Date`))

suppliers_master <- suppliers_master %>%
  rename(Supplier_ID = sup_no)

# Check for duplicate supplier IDs before joining
suppliers_master %>% count(Supplier_ID) %>% filter(n > 1)
suppliers_master <- suppliers_master %>%
  distinct(Supplier_ID, .keep_all = TRUE)

# Convert quoted lead time from weeks to days
suppliers_master <- suppliers_master %>%
  mutate(sup_lead_time_days = sup_lead_time * 7)

summary(order_deliveries)
summary(suppliers_master)

# ============================================================
# 3. JOIN & CALCULATE CORE METRICS
# ============================================================

data_clean <- order_deliveries %>%
  left_join(suppliers_master, by = "Supplier_ID")

EDA <- data_clean %>%
  mutate(
    actual_lead_time = as.numeric(`Delivery Date` - `Order Date`),
    delay_days       = actual_lead_time - sup_lead_time_days,
    data_flag        = if_else(actual_lead_time < 0,
                               "Excluded - negative lead time", "OK")
  )

# Confirm how many rows are being excluded
table(EDA$data_flag)

EDA <- EDA %>% filter(data_flag == "OK")

midpoint <- median(EDA$`Order Date`, na.rm = TRUE)

# ============================================================
# 4. OVERALL SUMMARY STATS
# ============================================================

# Average delay
EDA %>%
  summarize(
    avg_delay    = mean(delay_days, na.rm = TRUE),
    median_delay = median(delay_days, na.rm = TRUE),
    sd_delay     = sd(delay_days, na.rm = TRUE)
  )

# Delay frequency (order level)
EDA %>%
  summarize(
    total_orders = n(),
    n_delayed    = sum(delay_days > 0, na.rm = TRUE),
    pct_delayed  = round(mean(delay_days > 0, na.rm = TRUE) * 100, 1)
  )

# Suppliers with any delay (supplier level)
EDA %>%
  group_by(Supplier_ID) %>%
  summarize(n_delayed = sum(delay_days > 0, na.rm = TRUE), .groups = "drop") %>%
  summarize(
    total_suppliers       = n(),
    suppliers_with_delay  = sum(n_delayed > 0),
    pct_suppliers_delayed = round(mean(n_delayed > 0) * 100, 1)
  )

# ============================================================
# 5. SUPPLIER-LEVEL SUMMARY (frequency, severity, prediction)
# ============================================================

supplier_summary <- EDA %>%
  group_by(Supplier_ID, sup_name) %>%
  summarize(
    n_total                 = n(),
    n_delayed               = sum(delay_days > 0, na.rm = TRUE),
    pct_delayed             = round(mean(delay_days > 0, na.rm = TRUE) * 100, 1),
    n_severe                = sum(delay_days > SEVERE_THRESHOLD, na.rm = TRUE),
    pct_severe              = round(mean(delay_days > SEVERE_THRESHOLD, na.rm = TRUE) * 100, 1),
    avg_delay_when_late     = round(mean(delay_days[delay_days > 0], na.rm = TRUE), 1),
    median_delay_when_late  = round(median(delay_days[delay_days > 0], na.rm = TRUE), 1),
    max_delay               = round(max(delay_days, na.rm = TRUE), 1),
    quoted_lead_time        = round(first(sup_lead_time_days), 1),
    predicted_lead_time_p90 = round(quantile(actual_lead_time, 0.90, na.rm = TRUE), 1),
    .groups = "drop"
  ) %>%
  filter(n_total >= MIN_ORDERS) %>%
  mutate(
    risk_flag = case_when(
      pct_severe >= 15  ~ "High risk",
      pct_delayed >= 50 ~ "Moderate risk",
      TRUE              ~ "Low risk"
    )
  ) %>%
  arrange(desc(pct_severe), desc(n_total))

# Suppliers with at least one severe delay, used below
severe_suppliers <- supplier_summary %>%
  filter(n_severe > 0) %>%
  pull(Supplier_ID)

length(severe_suppliers)   # 22 in the original data

# ============================================================
# 6. TOP 5 HIGHEST-RISK SUPPLIERS (flextable)
# ============================================================

top_offenders <- supplier_summary %>%
  filter(n_total >= 5, n_severe > 0) %>%
  arrange(desc(pct_severe), desc(n_total)) %>%
  head(5)

top_offenders_ft <- top_offenders %>%
  select(Supplier_ID, sup_name, n_total, n_severe, pct_severe, avg_delay_when_late) %>%
  rename(
    `Supplier ID`                = Supplier_ID,
    `Supplier Name`              = sup_name,
    `Total Orders`               = n_total,
    `# Severe Delays (>20 days)` = n_severe,
    `% Severe Delay`             = pct_severe,
    `Avg Delay When Late (days)` = avg_delay_when_late
  ) %>%
  flextable() %>%
  set_caption("Top 5 Highest-Risk Suppliers") %>%
  autofit() %>%
  bold(part = "header") %>%
  bg(part = "header", bg = "#2C3E50") %>%
  color(part = "header", color = "white") %>%
  align(align = "center", part = "all") %>%
  bg(j = "% Severe Delay", bg = "#F8696B", part = "body")

top_offenders_ft

# ============================================================
# 7. RELIABLE SUPPLIERS - ZERO DELAYS (flextable)
# ============================================================

reliable_suppliers <- supplier_summary %>%
  filter(n_delayed == 0) %>%
  arrange(desc(n_total))

reliable_suppliers_ft <- reliable_suppliers %>%
  select(Supplier_ID, sup_name, n_total, n_delayed, quoted_lead_time) %>%
  rename(
    `Supplier ID`             = Supplier_ID,
    `Supplier Name`           = sup_name,
    `Total Orders`            = n_total,
    `# Delays`                = n_delayed,
    `Quoted Lead Time (days)` = quoted_lead_time
  ) %>%
  flextable() %>%
  set_caption("Reliable Suppliers - Zero Delays (3+ Orders)") %>%
  autofit() %>%
  bold(part = "header") %>%
  bg(part = "header", bg = "#2C3E50") %>%
  color(part = "header", color = "white") %>%
  align(align = "center", part = "all") %>%
  bg(part = "body", bg = "#C6EFCE")

reliable_suppliers_ft

# ============================================================
# 8. TREND: SEVERE DELAYS, FIRST HALF vs SECOND HALF
# ============================================================

severe_trend <- EDA %>%
  filter(Supplier_ID %in% severe_suppliers) %>%
  mutate(period = if_else(`Order Date` <= midpoint, "First Half", "Second Half")) %>%
  group_by(Supplier_ID, sup_name, period) %>%
  summarize(
    n_order  = n(),
    n_severe = sum(delay_days > SEVERE_THRESHOLD, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  pivot_wider(
    names_from  = period,
    values_from = c(n_order, n_severe),
    values_fill = 0
  ) %>%
  mutate(
    severe_change = `n_severe_Second Half` - `n_severe_First Half`,
    trend = case_when(
      `n_order_First Half` == 0 | `n_order_Second Half` == 0 ~ "Insufficient data",
      severe_change > 0 ~ "Getting worse",
      severe_change < 0 ~ "Improving",
      TRUE              ~ "Stable"
    )
  ) %>%
  arrange(trend, desc(severe_change))

# Original data: 9 improving / 4 getting worse / 4 stable / 5 insufficient data
severe_trend %>% count(trend)

severe_trend_ft <- severe_trend %>%
  select(Supplier_ID, sup_name, `n_severe_First Half`, `n_severe_Second Half`, severe_change, trend) %>%
  rename(
    `Supplier ID`                 = Supplier_ID,
    `Supplier Name`               = sup_name,
    `Severe Delays - First Half`  = `n_severe_First Half`,
    `Severe Delays - Second Half` = `n_severe_Second Half`,
    `Change`                      = severe_change,
    `Trend`                       = trend
  ) %>%
  flextable() %>%
  set_caption("Trend Among Suppliers with Severe Delays (>20 days)") %>%
  autofit() %>%
  bold(part = "header") %>%
  bg(part = "header", bg = "#2C3E50") %>%
  color(part = "header", color = "white") %>%
  align(align = "center", part = "all") %>%
  color(i = ~ Trend == "Getting worse", color = "red") %>%
  color(i = ~ Trend == "Improving", color = "forestgreen") %>%
  color(i = ~ Trend == "Insufficient data", color = "grey60")

severe_trend_ft

# ============================================================
# 9. FINAL EXCEL EXPORT
# ============================================================

supplier_summary_export <- supplier_summary %>%
  left_join(severe_trend %>% select(Supplier_ID, trend), by = "Supplier_ID") %>%
  rename(
    `Supplier ID`                     = Supplier_ID,
    `Supplier Name`                   = sup_name,
    `Total Orders`                    = n_total,
    `# Times Delayed`                 = n_delayed,
    `% Delayed`                       = pct_delayed,
    `# Severe Delays (>20 days)`      = n_severe,
    `% Severe Delay`                  = pct_severe,
    `Avg Delay When Late (days)`      = avg_delay_when_late,
    `Median Delay When Late (days)`   = median_delay_when_late,
    `Max Delay (days)`                = max_delay,
    `Quoted Lead Time (days)`         = quoted_lead_time,
    `Predicted Lead Time - p90 (days)` = predicted_lead_time_p90,
    `Risk Flag`                       = risk_flag,
    `Trend`                           = trend
  )

wb <- createWorkbook()
addWorksheet(wb, "Supplier Delay Summary")
writeData(wb, "Supplier Delay Summary", supplier_summary_export)
freezePane(wb, "Supplier Delay Summary", firstRow = TRUE)
setColWidths(wb, "Supplier Delay Summary", cols = 1:ncol(supplier_summary_export), widths = "auto")

headerStyle <- createStyle(textDecoration = "bold", fgFill = "#2C3E50", fontColour = "white")
addStyle(wb, "Supplier Delay Summary", headerStyle, rows = 1, cols = 1:ncol(supplier_summary_export))

# Notes sheet explaining the risk and confidence rules
data_notes <- data.frame(
  Note = c("Risk Calculation", "Low Confidence"),
  Explanation = c(
    "Risk is calculated based on the percentage of severe delays compared to total orders",
    "Rows with low confidence are those with fewer than 3 orders"
  )
)

addWorksheet(wb, "Notes")
writeData(wb, "Notes", data_notes)
setColWidths(wb, "Notes", cols = 1:2, widths = c(20, 70))
addStyle(wb, "Notes", headerStyle, rows = 1, cols = 1:2)

saveWorkbook(wb, file.path(OUTPUT_DIR, "supplier_delay_summary.xlsx"), overwrite = TRUE)

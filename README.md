# Supplier Delivery Risk Analysis

Consulting project for a wholesale business, completed through the Data Duo Mentoring programme (2026)

## Overview

A wholesale business was experiencing late deliveries while planning its orders around the lead times quoted by its suppliers. This project compares those quoted lead times with how long orders actually took to arrive, identifies the suppliers that pose the greatest delivery risk, and recommends a more reliable lead time to plan around for each supplier.

## Business Question

1. How often, and by how much, do suppliers deviate from their quoted lead times?
2. Which suppliers pose the greatest delivery risk, and is their performance improving or getting worse?
3. What lead time should the business plan around for each supplier?

## Data

The analysis used six months of order and delivery records (1 January to 30 June 2026) covering 3,097 orders, combined with the company's supplier master file.

| Source | Fields |
|---|---|
| Order deliveries | Supplier number, order number, order date, delivery date |
| Supplier master | Supplier number, supplier name, quoted lead time (weeks) |

**The original data is confidential and is not included in this repository.** The `sample_data/` folder contains a synthetic dataset with the same structure, created so the code can be run and reviewed. Results from the sample data will not match the findings below.

## Methodology

### 1. Data preparation
- Joined order records to the supplier master file on supplier number
- Converted quoted lead times from weeks to days so they could be compared with delivery dates
- Excluded 8 orders (0.3%) where the delivery date was recorded before the order date
- Checked for duplicate supplier records before joining

### 2. Delay metrics
For every order:
- **Actual lead time** = delivery date minus order date
- **Delay** = actual lead time minus quoted lead time (positive means late, negative means early)
- **Severe delay** = more than 20 days late

### 3. Supplier risk classification
Suppliers with at least three orders were classified as:
- **High risk:** 15% or more of their orders were severely delayed
- **Moderate risk:** 50% or more of their orders were late
- **Low risk:** all other suppliers

### 4. Trend analysis
For each supplier with at least one severe delay, I compared the number of severe delays in the first and second halves of the period to show whether the problem was improving, getting worse or stable. Suppliers with no orders in one half were marked as having insufficient data.

### 5. Planning lead time
I recommended a **90th percentile (P90) lead time** for each supplier: the number of days within which 90% of that supplier's past orders arrived. The average was not used because delay data is skewed. Most orders arrive close to on time, but a small number arrive very late, so an average understates the real risk.

## Key Findings

- **29.8%** of all orders arrived later than the quoted lead time
- **151 of 185** active suppliers had at least one late delivery during the period
- **22 suppliers** had at least one severe delay of more than 20 days, with some orders arriving up to 60 days late
- Among these, **4 suppliers were getting worse**, 9 were improving, 4 were stable and 5 had insufficient data
- The **average delay was -1.36 days**, meaning orders arrived slightly early on average. This figure hid the risk, because a minority of orders arrived very late

## Recommendations

1. **Renegotiate lead times** with high-risk suppliers using their P90 lead time rather than their quoted figure, starting with the 22 suppliers with severe delays
2. **Follow up immediately** with the 4 suppliers whose severe delays are increasing, as their trend suggests an escalating problem rather than a one-off
3. **Plan orders using P90 lead times**, particularly for suppliers without a strong on-time record, to reduce the risk of stockouts and missed deadlines
4. **Re-run the analysis quarterly** as more order history builds up, so predictions and risk flags become more reliable

## Deliverables

- A presentation of findings and recommendations for the business owner
- An Excel workbook listing every supplier with their delay statistics, risk flag, trend and recommended P90 lead time, with a notes sheet explaining the risk and confidence rules

## Limitations

- Six months of data is too short to detect seasonal patterns or long-term trends
- Predictions for suppliers with few orders should be treated as directional rather than definitive
- The analysis measures delays against quoted lead times only and does not account for causes such as order size or product type

## Repository Structure

```
├── R/
│   └── supplier_delivery_risk_analysis.R   Full analysis and Excel export
├── sample_data/                            Synthetic data with the same structure as the original
│   ├── Lead_Time.xlsx
│   └── Supplier Order Date-Delivery Date.xlsx
├── .gitignore
└── README.md
```

## How to Run

1. Install the R packages listed under Tools
2. Run `R/supplier_delivery_risk_analysis.R` from the root of the repository
3. The supplier summary workbook is saved to `outputs/supplier_delay_summary.xlsx`

## Tools

**R:** readxl, dplyr, tidyr, flextable, openxlsx

**Excel:** final deliverable for the business owner

## Author

**Kalyani Kolthay**
MSc Business Analytics (Distinction), Queen's University Belfast
[LinkedIn](https://www.linkedin.com/in/kalyani-sanjay-kolthay)

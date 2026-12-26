# Motor Insurance Retention — CRM Targeting (MIS 420)

Which motor-insurance policyholders should the insurer target with a retention
campaign **before** annual renewal — the riskiest **10%** or **20%**? This repo
builds a leakage-safe churn model and answers that question with gains, lift and
cost analysis.

> Part of a MIS 420 group project. This repository contains my individual
> analysis pipeline.

## Answer

**Target the riskiest 10% first; expand to 20% only if a pilot proves it pays.**

| Target | Churners captured | Capture rate | Lift | Break-even save rate |
|---|---|---|---|---|
| Riskiest **10%** | 1,399 | 19.0% | **1.90** | 13.9% |
| Riskiest **20%** | 2,477 | 33.7% | 1.68 | 15.7% |

The 10% tier is the most budget-efficient (highest lift and ROI in every cost
scenario); the 20% tier saves more churners in total but only pays off when the
campaign's real save rate is high. See
[`reports/crm_recommendation.md`](reports/crm_recommendation.md) for the full CRM
plan (who, when, offer, constraints, control group).

## Repository structure

```
.
├── README.md
├── R/                      # analysis scripts (run in order)
│   ├── 01_veri_temizligi.R
│   ├── 02_segment.R
│   ├── 03_model.R
│   └── 04_hedefleme.R
├── data/
│   ├── raw/                # source data, never modified
│   │   ├── Motor vehicle insurance data.csv
│   │   └── Descriptive of the variables.xlsx
│   └── processed/          # generated: clean.csv, scores.csv
├── outputs/
│   ├── figures/            # generated: *.png charts
│   └── tables/             # generated: *.csv summary tables
└── reports/
    └── crm_recommendation.md
```

## Method

A four-step R pipeline, time-based and leakage-safe:

1. **`01_veri_temizligi.R`** — clean the raw CSV, define `churn = Lapse > 0`,
   restrict to renewals due by 2018-12-31, validate against the source paper →
   `clean.csv`.
2. **`02_segment.R`** — descriptive tables and churn rates by channel, area,
   vehicle type and payment.
3. **`03_model.R`** — logistic regression vs decision tree, trained on 2016–2017
   renewals and tested on 2018 (forward-looking split) → `scores.csv`.
4. **`04_hedefleme.R`** — gains, lift and cost scenarios on the test set.

### Key modelling choices

- **No data leakage:** `Lapse`, `Date_lapse`, `Value_vehicle`, `N_claims_year`
  and `Cost_claims_year` are excluded. `N_claims_history` / `R_Claims_history`
  were also dropped — they are constant across each policy's years, i.e. a single
  snapshot that contaminates earlier rows with future information.
- **Time-based split:** train on 2016–2017 renewals, test on 2018. No random
  shuffling, so the test set is a genuine forward prediction.
- **Metric:** models are judged on **AUC, gains and lift**, not accuracy.
  Logistic regression (test AUC **0.651**) beats the decision tree (0.552).

## Data

- `Motor vehicle insurance data.csv` — 105,555 rows × 30 columns; each row is one
  policy-year.
- Source: Segura-Gisbert, Lledó & Pavía (2025), *European Actuarial Journal*
  **15**, 241–253. Data: [doi.org/10.17632/5cxyb5fp4f.2](https://doi.org/10.17632/5cxyb5fp4f.2)
  (CC BY 4.0).
- Code map: `Distribution_channel` 0=agent 1=broker · `Payment` 0=annual
  1=half-yearly · `Area` 0=rural 1=urban · `Type_risk` 1=motorbike 2=van
  3=passenger car 4=agricultural.

## Reproduce

Requires R (tested on 4.6.1); the only package is `rpart`, which ships with R.

Run from the repository root (all paths are relative to it):

```r
setwd("path/to/this/repo")        # working directory = repo root
source("R/01_veri_temizligi.R")   # -> data/processed/clean.csv
source("R/02_segment.R")          # -> outputs/ tables + churn_by_segment.png
source("R/03_model.R")            # -> data/processed/scores.csv + ROC/tree figures
source("R/04_hedefleme.R")        # -> gains_lift.png + cost_scenarios.csv
```

## Outputs

| File | What it is |
|---|---|
| `data/processed/clean.csv` | Cleaned modelling sample (69,740 rows) |
| `data/processed/scores.csv` | 2018 test-set churn probabilities |
| `outputs/figures/churn_by_segment.png` | Churn rate by channel / payment / area / vehicle type |
| `outputs/figures/roc_curves.png` | ROC: logistic vs decision tree |
| `outputs/figures/gains_lift.png` | Cumulative gains + lift by decile |
| `outputs/tables/cost_scenarios.csv` | Net benefit / ROI under stated assumptions |

> **Note on cost figures:** campaign cost (€20/contact) and save rate are stated
> **assumptions**, not data. The retained value (€341.7 = churners' average annual
> premium) comes from the data. A control group is proposed to replace the assumed
> save rate with a measured one.

---

*Course project for MIS 420. The raw dataset is redistributed under CC BY 4.0.*

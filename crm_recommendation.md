# CRM Retention Recommendation — Motor Insurance Portfolio

*MIS 420 — based on the logistic regression model scored on the 2018 test set (AUC 0.651). All figures come from the R scripts; cost figures rely on clearly stated assumptions.*

## Decision: target the riskiest 10% first, then expand to 20% only if a pilot proves it pays

The question was whether to run the pre-renewal retention campaign on the riskiest **10%** or **20%** of motor policyholders.

- **Riskiest 10%** captures **19.0%** of all churners at a **lift of 1.90** — the most efficient use of budget (highest ROI in every cost scenario).
- **Riskiest 20%** captures **33.7%** of churners but lift drops to **1.68** and cost doubles.
- **Break-even save rate** is only **13.9%** for the 10% tier and **15.7%** for the 20% tier (campaign cost €20/contact, retained value €341.7 = churners' average annual premium).

**Recommendation:** Launch on the **riskiest 10%** as the primary target. Expand to the next decile (10–20%) only after a measured save rate confirms it clears the 15.7% break-even. The 20% tier is worthwhile for *total* churners saved, but only when campaign effectiveness is proven, not assumed.

## 1. Who to target

Rank all policies due for renewal by the model's predicted lapse probability and select the **top 10% (highest risk)**. This group is not a single segment but the model's blend of risk factors. The highest-risk profile, consistent across both the descriptive analysis and the model coefficients, is:

- **Half-yearly payers** (churn 28.7% vs 20.5% for annual) — strongest single signal
- **Broker channel** (26.1% vs 20.6% agent)
- **Urban** policyholders (25.3% vs 22.2% rural)
- **More policies in force** (strongest model coefficient, +0.52)
- **Older vehicles** and **higher premiums**
- **Lower seniority** (newer customers churn more)

Lower-risk and therefore de-prioritised: long-tenured customers and policies with a **second driver**.

## 2. When to contact

Trigger the campaign **30–60 days before `Date_next_renewal`** *(assumption: standard pre-renewal window; adjust to the insurer's notice period)*. This is early enough for the customer to reconsider before the lapse decision, but late enough that renewal is top-of-mind. Run it as a rolling weekly batch keyed on upcoming renewal dates, not a single annual blast.

## 3. What to offer

Tier the offer to the risk driver, keeping cost below the €341.7 retained value:

- **Payment flexibility** — offer a small discount for switching half-yearly → annual (directly targets the top churn driver).
- **Loyalty / multi-policy recognition** — for high `policies_in_force` customers, a bundled or loyalty discount.
- **Proactive service touch** — a renewal reminder call or coverage review for high-premium / older-vehicle holders, where price sensitivity is highest.
- Keep the average incentive well under one year's premium so the economics hold.

## 4. Constraints

- **Model is moderate (AUC 0.651):** roughly 4 in 5 contacted customers in the top decile would *not* have churned — expect false positives and keep per-contact cost low.
- **Value floor:** skip very low-premium policies where even a successful save does not cover the contact cost.
- **Budget:** the 10% tier is ~3,300 contacts per renewal cohort at ~€66k; size the campaign to this, not to the full book.
- **Assumptions, not facts:** save rate and €20 cost are assumptions — the pilot exists to replace them with measured values.
- **No data leakage:** the model deliberately excludes lapse, claim-year, vehicle value and the (future-contaminated) claims-history fields, so scores are available *before* renewal.

## 5. Control group — measure real impact

The save rate is currently an assumption; a control group turns it into a measured number.

- From the targeted top-10% group, randomly **hold out 15–20% as a control** that receives no offer.
- Compare lapse rates: *control lapse rate − treated lapse rate = incremental save rate*.
- This isolates the campaign's true causal effect (incremental lift), not just who was going to stay anyway.
- Go/no-go rule for scaling to 20%: expand only if the measured save rate clears **~16%** (the 20% tier break-even).

## 6. Suggested rollout

1. **Pilot** on one renewal cohort: top 10% with a randomised control group.
2. **Measure** incremental save rate and realised cost per contact.
3. **Decide** using the break-even thresholds above (13.9% for 10%, 15.7% for 20%).
4. **Scale** to the second decile only if the economics clear; otherwise hold at 10% and refine the offer.

# Risk Analysis and Modelling — Cyber Insurance Line

We have the previous year's dataset for a new cyber insurance line, with limited claims data
from the first year of selling 270 policies. Basis this data, this project models the interplay
between the **frequency** and **severity** of claims to determine the underwriting risk, price
the policies, and estimate the capital an insurer must hold against the line.

The approach is standard in general insurance: model how many claims occur (frequency) and how
big each claim is (severity) as two separate distributions, then club them together using a
Monte Carlo simulation to look at the behaviour of the total loss. From the simulated losses we
read off the metrics an insurer actually uses — Probable Maximum Loss (PML), Value at Risk (VaR),
and the Solvency Capital Requirement (SCR).

The full walkthrough, with every formula and the VBA behind it, is in
[`docs/methodology.md`](docs/methodology.md). This README is the high-level tour.

---

## Step 1 — Frequency of claims (Poisson)

The Poisson distribution is the standard choice for claim counts — a discrete distribution with
a single parameter, the average event rate. The average frequency came out at **0.77 claims per
policy**. A Chi-Squared goodness-of-fit test (p-value **0.78**, well above 0.05) confirmed the
Poisson distribution fits the frequency data well.

---

## Step 2 — Severity of losses (Pareto vs Gamma)

Claim sizes are continuous, so a continuous distribution is needed. Two candidates were tested:
**Pareto**, the most widely used severity distribution in actuarial science, suited to losses
that are mostly small but with the scope for very large ones (heavy tails); and **Gamma**, suited
to high-frequency, low-severity attritional losses with no extreme tail.

Comparing both against the empirical data — visually and via **log-likelihood** — Pareto was the
clear better fit. Its estimated shape was **1.25**; a shape below 1.5 signals genuine catastrophe
potential (for context, Swiss Re uses ~1.3 for European windstorms, ~0.8 for earthquakes).

![Empirical vs Pareto vs Gamma CDF](images/cdf_fit.png)

The worst-case single losses (PMLs) the fitted Pareto implies:

| Confidence | PML |
|---|---|
| 95% | £7,664 |
| 99% | £27,725 |
| 99.99% | £1,098,119 |

The 99.99% figure is beyond anything that occurred historically — which is the point of fitting a
distribution rather than trusting history alone.

---

## Step 3 — Combining them (Monte Carlo simulation)

There is no clean formula for a random number of random-sized claims added together, so it is
simulated. A Monte Carlo simulation "turns the distribution into a dice": each simulated year
draws a claim count from the Poisson, draws that many severities from the Pareto, and sums them.
Run 10,000 times (six times over), the results form the distribution of total annual losses.

---

## Step 4 — Risk, pricing and mitigation (PML, VaR, SCR)

Reading the risk numbers off the simulation, at the original £2,500 price:

| | |
|---|---|
| Probability of profit | 70.08% |
| Average profit | −£275,383.78 (a loss) |
| 0.5% VaR | −£23,649,195.99 |
| Underwriting SCR | £23,649,195.99 |

![Simulated underwriting profit and loss distribution](images/profit_loss.png)

This is the signature of a heavy-tailed book: profitable most years, loss-making on average, with
a 1-in-200-year loss roughly three times the entire premium income.

**Pricing.** The pure premium (break-even cost per policy) came out at £2,668 on historical data
and £2,592 on simulated data — both above the £2,500 charged, so the line is **underpriced**.

**Mitigation.** Adding a per-claim limit is the classic defence against a heavy tail. A £1m limit
turns the book profitable and cuts the required capital by ~90%. Re-priced with a limit-consistent
premium, a £1m limit is close to optimal on profitability, VaR and SCR together.

---

## Step 5 — Portfolio capital and diversification

Aggregating the new line's SCR with existing Motor (£21.3m) and Property (£17.6m) lines, using the
correlation matrix and the Solvency II formula, adding Cyber required only **£7.78m** of new
capital — far less than its £23.6m standalone SCR. Because cyber losses are uncorrelated with the
other lines, a bad cyber year rarely coincides with a bad motor or property year, so the lines
cushion each other. This **diversification benefit** makes an uncorrelated new line more attractive
than its standalone number suggests.

---

## Step 6 — Why the Normal approximation fails

As a check, the capital was recalculated assuming aggregate losses are Normally distributed. The
Normal gave an SCR of £1.53m — about **15× too small** — because its thin tails cannot represent
Pareto-driven extremes. This is the core justification for using simulation: for heavy-tailed
risk, the closed-form shortcut badly under-reserves.

---

## What's in here

```
├── README.md               ← this
├── docs/methodology.md     ← full walkthrough with formulas
├── vba/functions.bas       ← the custom functions (Pareto/Gamma/Poisson, aggregation)
├── spreadsheet/            ← the full Excel model
└── images/                 ← charts
```

The custom VBA functions — ParetoCDF, ParetoICDF, ParetoPDF, GammaPDF, PoissonICDF and the
aggregation functions — are the analytical core, in `vba/functions.bas`.

---

**Kritumay Hasija** — MSc Insurance & Risk Management.
[LinkedIn]([https://www.linkedin.com/](https://www.linkedin.com/in/kritumay-hasija/)) *(add your link)*

*The claims data is synthetic coursework data.*

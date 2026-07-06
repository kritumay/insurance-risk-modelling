# Methodology

A step-by-step walkthrough of the model, the reasoning behind each choice, and the
formulas used. Structured to mirror the build order.

---

## 1. Frequency modelling — Poisson

**Goal:** model how many claims occur.

The Poisson distribution models counts of independent random events in a fixed period and
has a single parameter, λ (the mean event rate). It is the standard choice for insurance
claim frequency.

**Steps**
1. Convert observed claim counts into observed proportions (counts ÷ total policies).
2. Estimate λ as the weighted-average claim frequency → **λ = 0.77**.
3. Use the Poisson PMF to predict the proportion of policies with each claim count
   (`=POISSON(x, λ, FALSE)`).
4. Validate with a **chi-square goodness-of-fit test**:

   χ² = Σ (Oᵢ − Eᵢ)² / Eᵢ

   with degrees of freedom = (buckets − 1). The resulting **p-value of 0.78** (≫ 0.05)
   means the observed data is entirely consistent with a Poisson process — the fit is
   accepted.

**Key property used later:** the sum of independent Poisson variables is itself Poisson, so
the whole portfolio's claim count is Poisson with λ = (per-policy λ) × (number of policies).

---

## 2. Severity modelling — Pareto vs Gamma

**Goal:** model how large each claim is, and choose the better of two candidate
distributions.

Claim sizes are continuous, so a continuous distribution is required. Two candidates:

- **Pareto** — heavy-tailed; most losses small, but large losses materially likely. The
  standard actuarial severity model for catastrophe-exposed lines. Two parameters: minimum
  (M) and shape (α).
- **Gamma** — thin-tailed; suited to frequent, small (attritional) losses. Cannot represent
  extreme events.

**Shape estimation (Pareto).** When only the mean (μ) and minimum (M) are known:

α = μ / (μ − M)

With μ = £3,480.64 and M = £700 → **α = 1.25**. Because α < 1.5, the data is heavy-tailed and
catastrophe-prone.

**Pareto CDF:**  CDF(X) = 1 − (M / X)^α  for X ≥ M

**Fit comparison — two methods, same verdict**
1. **Empirical CDF vs model CDF.** Sort the 207 losses; the empirical quantile at position
   *k* is *k*/207. Plot the Pareto and Gamma CDFs against this empirical curve. Pareto
   tracks it closely; Gamma drifts.
2. **Log-likelihood** (the `Maximization` sheet). For each observed loss, evaluate each
   model's PDF (its "plausibility" for that loss), take the natural log, and sum across all
   losses. Higher (less negative) total = better fit. Pareto's total exceeds Gamma's,
   confirming the visual result formally.

> **Why logs?** Multiplying 207 tiny density values underflows to zero. Since
> log(a×b) = log(a)+log(b), taking logs turns the product into a sum that preserves the
> ranking — this is the standard maximum-likelihood approach to model selection.

**Conclusion:** severity ~ Pareto(M = 700, α = 1.25).

---

## 3. Probable Maximum Loss (single claim)

PML = the worst single loss expected at a given confidence level. Obtained by inverting the
Pareto CDF (the inverse-CDF / ICDF):

X = M / (1 − Q)^(1/α)

| Q | PML |
|---|---|
| 0.95 | £7,664 |
| 0.99 | £27,725 |
| 0.9999 | £1,098,119 |

The 99.99% value exceeds any historically observed loss — the heavy tail made explicit.

---

## 4. Aggregate losses — Monte Carlo simulation

**Goal:** combine frequency and severity into a distribution of *total annual losses* —
something with no clean closed form.

**Inverse-transform sampling** is the engine: a uniform random number `RAND()` fed into a
distribution's inverse-CDF returns a random draw from that distribution.

**Each simulated year:**
1. Draw a claim count *N* from the portfolio Poisson (λ ≈ 2,300):
   `=PoissonICDF(RAND(), 2300)`
2. Draw *N* claim sizes from Pareto and sum them:
   `=AggregateParetoClaim(Average, Minimum, N)`

Repeated 10,000 times × 6 samples. The sorted results form the **empirical CDF of aggregate
losses**, from which all risk measures are read.

---

## 5. Risk measures & pricing

**Standard error and confidence bounds.** Because Monte Carlo results are estimates,
the standard error (σ / √N) quantifies their noise, and — via the Central Limit Theorem —
4-standard-error bounds place a near-certain confidence band around each estimate.

**Value at Risk (VaR).** The 0.5% VaR is the loss exceeded only 1 year in 200. Read directly
off the sorted profit/loss column at the 0.5% quantile: **−£23.65m**.

**Solvency Capital Requirement (SCR).** Under Solvency II, an insurer must hold capital equal
to the 99.5% one-year VaR. So SCR = |0.5% VaR| = **£23.65m**.

**Pure premium.** Expected claim cost per policy = frequency × severity. Computed four ways
(historical, simulated average, simulated lower bound, simulated upper bound) — **all exceed
the charged premium**, confirming the line is underpriced.

**Policy limits.** Capping each claim (£1m / £1.5m / £2m) removes tail exposure. At a £1m cap
the book turns profitable and required capital falls ~90%. Re-pricing with a
limit-consistent premium yields a book profitable even at the 0.5% worst case (SCR ≈ 0).

---

## 6. Portfolio aggregation & diversification

Combining the new line's SCR with existing Motor and Property lines uses the Solvency II
aggregation formula with a correlation matrix P:

SCR_aggregate = √( SCRVᵀ · P · SCRV )

Implemented in one array formula:

```
=SQRT(MMULT(MMULT(TRANSPOSE(SCR_vector), CorrelationMatrix), SCR_vector))
```

Because cyber is **uncorrelated** with Motor and Property, its 1-in-200 bad year rarely
coincides with theirs — so the lines cushion each other. Adding cyber therefore required
only **£7.78m** of new capital versus its £23.65m standalone SCR. This gap is the
**diversification benefit**, and it makes uncorrelated new lines attractive in capital terms.

---

## 7. The Normal approximation — and why it fails

A common shortcut assumes aggregate losses are Normal, giving closed-form mean and variance
for a compound-Poisson total:

E(S) = λ · μ_C        Var(S) = λ·σ_C² + λ·μ_C²

Reading percentiles from the Normal (`=NORM.INV`) produced an SCR ~15× smaller than the
simulation's. The reason: the Normal's thin tails cannot represent Pareto-driven extremes.

**Conclusion:** for heavy-tailed insurance risk, the Normal approximation drastically
under-reserves. Monte Carlo simulation of the fitted heavy-tailed distribution is necessary
— which is the central justification for the whole approach.

# PhishGuard-Stack — Complete A-to-Z Technical Seminar & Viva Guide

**Project Title:** *PhishGuard-Stack: Deception-Aware Multi-View URL Feature Engineering and Calibrated Dual-Modal Stacking for Fetch-Free Phishing Detection*  
**Team (Pimpri Chinchwad University, Pune — Dept. of CSE, School of Engineering & Technology):**  
**Saksham Sharma** (`saksham.sharma24@pcu.edu.in`) · **Kedar Kapse** (`kedar.kapse24@pcu.edu.in`) · **Ritesh Kumar** (`ritesh.kumar24@pcu.edu.in`) · **Saurabh Singh** (`saurabh.singh24@pcu.edu.in`)  
**Faculty Guide (acknowledged in paper):** Prof. Dr. Avinash Golande  
**GitHub Repository:** `https://github.com/saksham-sammy/PhishGuard`

---

## 1. 30-Second Elevator Pitch & What It Does

> *"Sir/Ma'am, **PhishGuard-Stack** is a strictly **fetch-free** phishing URL detection platform. Instead of downloading a suspect webpage—which leaks the user's IP, triggers attacker cloaking, and adds 100+ ms latency—or relying on reactive blacklists that miss zero-day links for hours, our system inspects **only the raw URL string** locally in **12.7 milliseconds**. It extracts **48 engineered lexical, public-suffix, homoglyph brand-spoofing, and KL-divergence features** together with **22,000 character $n$-grams**, fuses **four diverse ML models** through a **domain-disjoint calibrated stacking ensemble**, and explains **why** a link is flagged across a **FastAPI API, React Analyst Console, CLI scanner, and Chrome Manifest V3 extension**."*

### What It Does at Runtime
1. Takes any candidate URL ($\le 2048$ chars) from the **React Web UI**, **CLI (`main.py`)**, **REST API (`POST /api/scan`)**, or **Chromium MV3 Extension** (`onBeforeNavigate`).
2. **Never sends a single packet** (no DNS lookup, no TLS handshake, no HTTP GET) to the target URL (**zero-remote-touch invariant**).
3. Runs an **Authority Gate ($\mathcal{T}$)** that fast-passes verified non-tenant roots (`google.com`, `github.com`, `python.org`) while **blocking shared cloud hosts** (`pages.dev`, `vercel.app`, `blogspot.com`, `web.app`, `trycloudflare.com`) from getting allow-listed.
4. Extracts **Modal A** (48 tabular features across 4 views) and **Modal B** (sublinear character $3$–$5$-gram TF-IDF vector).
5. Runs **4 base learners** ($L_2$ Logistic Regression, Balanced Random Forest, Histogram Gradient Boosting, and Character $n$-Gram Linear Margin) and combines them via an **out-of-fold sigmoid meta-stacker** into a calibrated probability $\hat{p} \in [0, 1]$.
6. Maps $\hat{p}$ into **3 risk bands**—**Low ($<0.45$)**, **Medium ($[0.45, 0.75)$)**, **High ($\ge 0.75$)**—computes **signed feature attributions $\psi_j$** (which features pushed toward phishing vs benign), emits plain-English security warnings, and logs a **privacy-redacted** record (stripping `?query` and `#fragment` OAuth/session tokens, truncating to 80 chars) into **SQLite**.

---

## 2. Complete Tech Stack & Codebase Map

| Layer | Technologies Used | Key Files in Repo |
|---|---|---|
| **Frontend Web Console** | React 18.3, TypeScript 5.7, Vite 6.0, Tailwind CSS 3.4, Lucide React | `frontend/src/App.tsx`, `pages/` (`ScannerPage`, `DashboardPage`, `HistoryPage`, `AboutPage`), `services/api.ts` |
| **Backend REST API** | Python (3.14), FastAPI 0.115.5, Pydantic 2.10, Uvicorn 0.32 | `backend/app/main.py`, `backend/app/api/routes.py`, `backend/app/schemas/schemas.py` |
| **Feature & ML Engine** | scikit-learn, NumPy, pandas, joblib | `backend/app/ml/feature_extractor.py`, `backend/app/ml/ensemble.py`, `backend/app/ml/model_service.py` |
| **Training & Benchmarking** | `StratifiedGroupKFold`, McNemar's test, 1,000-bootstrap CIs, Brier/ECE | `backend/training/train_model.py`, `dataset_loader.py`, `evaluate_model.py` |
| **Database (Audit Store)** | SQLite3 with parameterized queries (`?` placeholders) | `backend/app/database/db.py` (`scan_history` table) |
| **Browser Extension** | Chromium Manifest V3 (`webNavigation`, Service Worker, Content Script) | `extension/manifest.json`, `background.js`, `content.js`, `blocked.html`, `popup.html` |
| **CLI Tool** | Python `argparse` (`text`, `json`, `compact`, `--verbose`) | `main.py` |
| **Automated Tests** | `pytest` 8.3.4 + FastAPI `TestClient` (`httpx`) — **63 tests** | `backend/tests/` |
| **Research & Report** | LaTeX (`IEEEtran`, TikZ, PGFPlots), PCU Seminar Report | `paper/paper.pdf` (`paper.tex`, `Research_paper_submitted.tex`), `report/main.pdf` (`main.tex`) |

### API Endpoints (`backend/app/api/routes.py`)
- `GET /api/health` — Returns `{ status: "ok", model_ready: true, version }`.
- `POST /api/scan` — Scans a URL ($\le 2048$ chars), returns `predicted_class`, `probability`, `risk_category`, `base_model_scores`, `feature_attributions`, `warnings`, `explanation`, and saves redacted entry to SQLite.
- `GET /api/model/metrics` — Serves `backend/models/evaluation_metrics.json` (used by React Dashboard & About comparison tables).
- `GET /api/history` / `DELETE /api/history` — Fetches up to 200 sanitized scan logs or clears them.

---

## 3. How It Runs End-to-End (5-Stage Pipeline)

1. **Stage 1 — Client Entry Layer:**
   - **Chrome MV3 Extension (`extension/background.js`):** Listens on `chrome.webNavigation.onBeforeNavigate`. Because MV3 cannot pause the network stack synchronously while waiting on `fetch()`, it uses a **two-stage guard**:
     - *Fast-path (<0.2 ms inline JS):* Immediately redirects obvious raw-IP logins, `userinfo@` tricks, or multi-lure deceptive links to `blocked.html` before any connection completes.
     - *Async escalation (~14 ms local round-trip):* Sends remaining URLs to `POST http://localhost:8000/api/scan`; if `probability >= 0.75`, redirects the active tab to `blocked.html` (with a per-domain session override option).
   - **React Console / CLI / API:** Submits URLs directly to the FastAPI backend (or `model_service.py` locally in CLI mode).

2. **Stage 2 — Zero-Fetch Canonicalizer & Authority Gate ($\mathcal{T}$):**
   - Validates length $\le 2048$ and parses scheme, host (lowercased, port-stripped), path, query, fragment via RFC 3986 (`urllib.parse.urlparse`).
   - Splits host with the **multi-label Public Suffix (`eTLD+1`) parser** so `.co.in`, `.ac.in`, `.co.uk`, etc., are not miscounted as deep subdomains.
   - **Authority Gate ($\mathcal{T}$):** Rejects allow-listing if the host ends with any **shared cloud / free-hosting / dynamic-DNS suffix** ($\mathcal{H}_{\text{shared}}$, e.g. `pages.dev`, `web.app`, `vercel.app`, `blogspot.com`, `trycloudflare.com`), or contains raw IP / `@`. Only verified non-tenant corporate/academic roots ($\mathcal{T}_{\text{root}}$, e.g. `google.com`, `github.com`, `ieee.org`) receive $p \leftarrow 0$.

3. **Stage 3 — Dual-Modal Feature Extraction ($\Phi$ + $\mathcal{G}_{\text{char}}$):**
   - **Modal A ($\Phi(u) \in \mathbb{R}^{48}$):** Deterministic 48 features across Views I–IV (`extract_features()`).
   - **Modal B ($\boldsymbol{\xi}(u) \in \mathbb{R}^{22,000}$):** Sublinear TF-IDF over lowercased URL character $n$-grams ($n \in \{3, 4, 5\}$, `min_df=3`).

4. **Stage 4 — PhishGuard-Stack Inference ($\mathcal{M} \to \mathcal{C}$):**
   - Tabular learners ($L_2$ Logistic Regression, Balanced Random Forest with 200 trees max depth 24, Histogram Gradient Boosting) run on Modal A; Linear Margin classifier runs on Modal B.
   - Their 4 predicted probabilities + 4 clipped log-odds + epistemic disagreement $\sigma_{\text{dis}}$ form a 9-D meta-vector fed into the **domain-disjoint OOF sigmoid meta-stacker**.

5. **Stage 5 — Explainable Triage & Redacted Audit ($\Psi$ + SQLite):**
   - **3-Band Operational Triage:**
     - **Low Risk ($p < 0.45$):** Allow normally.
     - **Medium Risk ($0.45 \le p < 0.75$):** Advisory warning / candidate for future isolated sandbox inspection.
     - **High Risk ($p \ge 0.75$):** Hard interstitial block (`blocked.html`).
   - **Attribution Engine ($\Psi$):** Computes $\psi_j(\mathbf{x})$ for each of the 48 features to show *why* the URL was flagged in plain English.
   - **Privacy-Preserving Audit:** Strips `?query` and `#fragment` before saving to `scan_history` via parameterized SQL (`INSERT ... VALUES (?, ?, ?, ?, ?)`).

---

## 4. All Mathematical Formulas (Paper Section IV — Explained Simply)

### (1) Formal 7-Tuple Machine
$$\mathcal{S} = \langle \mathcal{U},\, \mathcal{T},\, \Phi,\, \mathcal{G}_{\text{char}},\, \mathcal{M},\, \mathcal{C},\, \Psi \rangle$$
- $\mathcal{U} \subseteq \Sigma^{\le 2048}$: bounded candidate URI string space.
- $\mathcal{T}: \mathcal{U} \to \{0,1\}$: shared-host-aware authority predicate.
- $\Phi: \mathcal{U} \to \mathbb{R}^{48}$: 4-view deterministic tabular feature extractor ($[\Phi_{\text{I}} \| \Phi_{\text{II}} \| \Phi_{\text{III}} \| \Phi_{\text{IV}}]^\top$).
- $\mathcal{G}_{\text{char}}: \mathcal{U} \to \mathbb{R}^{V}$: sublinear character $n$-gram TF-IDF extractor ($V \le 22{,}000$).
- $\mathcal{M} = \{f_{\text{LR}}, f_{\text{RF}}, f_{\text{HGB}}, f_{\text{char}}\}$: 4 heterogeneous base learners.
- $\mathcal{C}: [0,1]^4 \to [0,1]$: domain-disjoint out-of-fold sigmoid meta-stacker.
- $\Psi: \mathbb{R}^{48} \to \mathbb{R}^{48}$: benign-centroid signed attribution explainer.

### (2) Public-Suffix-Aware `eTLD+1` Decomposition (View II)
Given dot-separated host labels $(l_1, l_2, \dots, l_k)$ and 52 two-level public suffixes $\mathcal{E}_2$ (e.g., `co.in`, `ac.in`, `gov.in`, `co.uk`):
$$(h_{\text{sub}}, h_{\text{sld}}, h_{\text{tld}}) = \begin{cases} (l_{1..k-3},\, l_{k-2},\, l_{k-1}.l_k), & k \ge 3,\; l_{k-1}.l_k \in \mathcal{E}_2 \\ (l_{1..k-2},\, l_{k-1},\, l_k), & k \ge 2,\; l_{k-1}.l_k \notin \mathcal{E}_2 \end{cases}$$
- **Why it matters:** For `www.sbi.co.in`, naive dot splitting thinks `co` is the domain and `sbi` is a suspicious extra subdomain. With $\mathcal{E}_2$, `h_tld = co.in`, `h_sld = sbi`, `h_sub = www`!
- **Canonical Registrable Domain:** $g(u) = h_{\text{sld}}.h_{\text{tld}}$ (or tenant-qualified $l_{k_{\text{sub}}}.h_{\text{sld}}.h_{\text{tld}}$ on shared hosting $\mathcal{H}_{\text{shared}}$).

### (3) Homoglyph Visual Similarity $\kappa(t, b)$ (View III)
Let $\Gamma(t)$ be the homoglyph-canonicalized projections of token $t$ (`0` $\to$ `o`, `1` $\to$ `l`/`i`, `3` $\to$ `e`, `4` $\to$ `a`, `5` $\to$ `s`, `rn` $\to$ `m`, `vv` $\to$ `w`) and $\mathcal{B}$ be 48 target brands:
$$\kappa(t, b) = \max_{v \in \Gamma(t)} \begin{cases} 1.00, & t = b \\ 0.96, & t \neq b \land v = b \\ 1 - \dfrac{d_{\text{lev}}(v, b)}{\max(|v|, |b|)}, & d_{\text{lev}}(v, b) \le \delta(|v|, |b|) \\ 0, & \text{otherwise} \end{cases}$$
where Levenshtein gate $\delta(\ell_1,\ell_2) = 2$ if $\min(\ell_1,\ell_2) \ge 8$, $1$ if $5 \le \min(\ell_1,\ell_2) < 8$, and $0$ otherwise (prevents short false positives like `apply` $\leftrightarrow$ `apple`).

### (4) Brand-Domain Spoofing Divergence $\Delta_{\text{brand}}(u)$ & Typosquatting $\tau_{\text{typo}}$ (View III)
Define effective owner $\tilde{o}(u) = \varnothing$ if $h \in \mathcal{H}_{\text{shared}}$ else $h_{\text{sld}}$, and authorized sibling set $\Omega(b)$ (e.g., $\Omega(\text{google}) = \{\text{google}, \text{googleapis}, \text{gstatic}, \text{youtube}, \text{gmail}\}$):
$$\Delta_{\text{brand}}(u) = \max_{\substack{b \in \mathcal{B} \\ \tilde{o}(u) \notin \Omega(b)}} \max\!\left(\max_{t \in \mathcal{W}_{\text{host}}} \kappa(t,b),\; \gamma \max_{t \in \mathcal{W}_{\text{path}}} \mathbb{I}[\kappa(t,b) \ge 0.96]\kappa(t,b)\right), \quad \gamma = 0.90$$
$$\tau_{\text{typo}}(h_{\text{sld}}) = \max_{\substack{b \in \mathcal{B},\; \tilde{o}(u) \notin \Omega(b) \\ c \in \{h_{\text{sld}},\, h_{\text{sld}}^-\} \,:\, c \neq b \lor \text{`-'}\in h_{\text{sld}}}} \kappa(c, b)$$
- **Example:** `accounts.google.com` $\implies h_{\text{sld}}=\text{google} \in \Omega(\text{google}) \implies \Delta_{\text{brand}} = 0$.  
  `accounts.google.com.verify-session.top` $\implies h_{\text{sld}}=\text{verify-session} \notin \Omega(\text{google}) \implies \Delta_{\text{brand}} = 1.00$!

### (5) Dirichlet-Smoothed KL-Divergence & Morphology (View IV)
To detect random/DGA hostnames without penalizing short 3-letter domains (like `sbi` or `ibm`), we apply a Dirichlet prior ($\alpha = 5.0$) centered on benign character prior $Q$ over $\mathcal{A}_{36}$ (`a-z`, `0-9`):
$$\tilde{P}_h(a) = \frac{c_a + \alpha Q(a)}{n + \alpha}, \qquad D_{\text{KL}}\!\left(\tilde{P}_h \,\middle\|\, Q\right) = \sum_{a \in \mathcal{A}_{36}} \tilde{P}_h(a) \log_2 \frac{\tilde{P}_h(a)}{Q(a)}$$
Plus **Path Shannon Entropy** $H(p) = -\sum_c \hat{p}(c)\log_2 \hat{p}(c)$ and **Character-Class Transition Rate**:
$$\rho_{\text{switch}}(h) = \frac{1}{\max(|h|-1, 1)} \sum_{i=1}^{|h|-1} \mathbb{I}[\pi(h_i) \neq \pi(h_{i+1})], \quad \pi: \Sigma \to \{\text{alpha}, \text{digit}, \text{symbol}\}$$

### (6) Sublinear Character $n$-Gram TF-IDF (Modal B)
For character $n$-grams ($n \in \{3,4,5\}$, $V \le 22{,}000$):
$$\xi_t(u) = \left(1 + \ln \text{tf}(t, u)\right) \cdot \ln\!\left(\frac{1 + N_{\text{tr}}}{1 + \text{df}(t)} + 1\right), \quad \|\boldsymbol{\xi}(u)\|_2 = 1$$

### (7) Domain-Disjoint OOF Sigmoid Meta-Stacking
Base learners emit $\mathbf{p} = [p_{\text{LR}}, p_{\text{RF}}, p_{\text{HGB}}, p_{\text{char}}]^\top$ strictly **out-of-fold** across $K=5$ domain-disjoint folds. Convert to clipped log-odds $\ell(p) = \ln(\tilde{p}/(1-\tilde{p}))$ and compute epistemic dispersion $\sigma_{\text{dis}}(u) = \sqrt{\frac{1}{4}\sum_{m=1}^4 (p_m - \bar{p})^2}$. The 9-D meta-vector $\mathbf{z}(u) = [\mathbf{p}^\top, \ell(\mathbf{p})^\top, \sigma_{\text{dis}}]^\top$ feeds an $L_2$ logistic meta-learner:
$$\hat{p}(y=1 \mid u) = \sigma\!\left(\boldsymbol{\beta}^\top \mathbf{z}(u) + \beta_0\right) = \frac{1}{1 + e^{-(\boldsymbol{\beta}^\top \mathbf{z}(u) + \beta_0)}}$$

### (8) Fast Benign-Centroid Signed Feature Attribution ($\Psi$)
$$\psi_j(\mathbf{x}) = \left(0.45\,\tilde{w}_j^{\text{LR}} + 0.55\,\tilde{g}_j^{\text{RF}} s_j\right) \cdot \text{clip}\!\left(\frac{x_j - \mu_j^{(0)}}{\sigma_j}, -6, 6\right)$$
where $\psi_j > 0$ pushes toward phishing and $\psi_j < 0$ pushes toward legitimate, running in $\mathcal{O}(1)$ without slow Shapley sampling.

### (9) Calibration & Paired Statistical Significance Metrics
- **Brier Score:** $\text{BS} = \frac{1}{N}\sum_{i=1}^N (\hat{p}_i - y_i)^2$ (lower is better; ours = **0.0494**).
- **Expected Calibration Error (ECE):** 10-bin weighted gap between predicted confidence and actual phishing fraction (ours = **0.0188**).
- **Continuity-Corrected McNemar's Test:** $\chi^2_{\text{cc}} = \frac{(|n_{10} - n_{01}| - 1)^2}{n_{10} + n_{01}}$ on identical test instances.
- **Complexity:** Worst-case $\mathcal{O}(1)$ per URL with respect to corpus size $N$ (string bounded $|u| \le 2048$, 48 fixed brands with banded DP width $\le 5$, 460 bounded trees). Median latency = **12.72 ms** (p95 = **18.31 ms**).

---

## 5. Reference Papers Used & Exact Changes / Updates We Made

### Previous Literature Surveyed (Paper Table I & Section II)
1. **Sheng et al. (2009)** — Showed blacklists (Google Safe Browsing, PhishTank) miss zero-day campaigns during initial hours.
2. **Garera et al. (2007)** — 8 lexical cues + Logistic Regression (**70.38%** on our domain-disjoint split); misses HTTPS & compound spoofs.
3. **Ma et al. (2009)** — Sparse bag-of-tokens + WHOIS/ASN lookups; not fetch-free and uncalibrated.
4. **Xiang et al. (CANTINA+, 2011) / Prasad & Chandra (PhiUSIIL, 2024)** — High accuracy via DOM/HTML/WHOIS fetching, but leaks defender IP, vulnerable to cloaking, high latency.
5. **Marchal et al. (Off-the-Hook, 2017) & Abdelnabi et al. (VisualPhishNet, 2020)** — Client-side / visual logo matching; requires page rendering/screenshots.
6. **Feroz & Mengel (2015)** — 15 structural counts + RF (**84.95%** on our split); penalizes long legitimate doc URLs.
7. **Verma & Dyer (2015)** — Character-distribution Kolmogorov–Smirnov divergence; we advance this using **Dirichlet-smoothed KL-divergence** so short domains aren't penalized.
8. **Bahnsen et al. (2017) & Le et al. (URLNet, 2018)** — Deep RNN/CNN over URL characters; black-box, uncalibrated, lacks brand-ownership rules.
9. **Sahingoz et al. (2019, Ebbu2017)** — NLP tokens + RF; 2017 dataset had severe HTTP/HTTPS skew and naive dot splitting (**87.18%** on our split).
10. **Hannousse & Yahiouche (2021)** — Peer-reviewed balanced benchmark (**11,429 unique URLs across 7,188 domains**, realistic HTTPS in both classes: 44.5% legit vs 33.3% phish) — used as our primary domain-disjoint benchmark.

### Exact Upgrades: PhishGuard-v1 (24f) $\to$ PhishGuard-Stack
- **Removed synthetic URL generators** and enforced **strict `StratifiedGroupKFold` by registrable domain** ($|\mathcal{G}_{\text{train}} \cap \mathcal{G}_{\text{test}}| = 0$).
- **Expanded 24 features $\to$ 48 features (4 views) + 22,000 character $n$-grams** (`A0` 76.25% $\to$ `A1` 86.79% $\to$ `A4` 86.00%/0.9542 AUC $\to$ `A5` Tabular Stack 89.50% $\to$ `A6` Dual-Modal Stack **93.00%**).
- **Results Gain (Held-out $N=2{,}286$):**
  - Accuracy: **87.18% $\to$ 93.00%** (**+5.82 pts**; 5-fold CV mean **$92.69\% \pm 0.40\%$**)
  - Recall: **88.01% $\to$ 94.14%** | F1: **0.8729 $\to$ 0.9308** | ROC-AUC: **0.9359 $\to$ 0.9833**
  - False Positives cut by **40.4%** (**156 $\to$ 93**, FPR **13.65% $\to$ 8.14%**)
  - Calibration: Brier **0.1026 $\to$ 0.0494**, ECE **0.0811 $\to$ 0.0188**
  - Statistical Significance: McNemar $\chi^2_{\text{cc}} = 64.77, p < 10^{-15}$ vs v1; $p < 10^{-7}$ vs HistGradientBoosting.
  - Zero-shot Ebbu2017 ($10{,}000$ unseen URLs): **84.57% $\to$ 92.25%** (**+7.68 pts**, FPR halved 22.42% $\to$ 10.60%).
  - Live 2026 OpenPhish (300 active URLs, 53.3% HTTPS): **90.33%** zero-day recall.

---

## 6. Limitations & How We Overcame Them

### A. Limitations in Earlier Systems That We Overcame
| Earlier Limitation | How PhishGuard-Stack Overcame It |
|---|---|
| **Domain-memorization leakage** (99%+ fake accuracy on random splits) | Strict `StratifiedGroupKFold` grouped by `eTLD+1` registrable domain (0 domain overlap). |
| **Naive dot-splitting on `.co.in`, `.ac.in`** | 52-suffix multi-label eTLD+1 splitter (`www.sbi.co.in`: v1 flagged at `0.5194`, Stack passes at `0.2211`). |
| **HTTPS bias** (treating HTTPS = safe) | `https` dropped to feature rank 31 (`0.0104` weight); catches 90.33% of live 2026 OpenPhish (53.3% HTTPS). |
| **Blindness to subdomain brand cloaking** | Brand-domain spoofing divergence $\Delta_{\text{brand}}$ catches `accounts.google.com.verify-session.top` (`0.9998`) while passing `accounts.google.com` (`0`). |
| **Shared-cloud allowlisting loopholes** | Authority Gate $\mathcal{T}$ blocks $\mathcal{H}_{\text{shared}}$ (`pages.dev`, `vercel.app`, `web.app`) from trust bypass (`microsoft-office365-auth.pages.dev` caught at `0.9910`). |
| **Uncalibrated Random Forest S-curve** | OOF sigmoid meta-stacking drops ECE from `0.0811` to `0.0188`, making `[0.45, 0.75)` & `>=0.75` thresholds reliable. |
| **MV3 `onBeforeNavigate` async limit** | 2-stage guard: `<0.2 ms` inline JS fast-path + `~14 ms` async FastAPI escalation. |
| **Sensitive OAuth/session tokens in logs** | Strips `?query` and `#fragment`, truncates display URL to 80 chars before SQLite storage. |

### B. Remaining Honest Limitations (Why Accuracy Plateaus at ~93–94%) & Future Scope
1. **Compromised Legitimate Hosts & Clean SaaS Form Builders:** E.g., `123formbuilder.com/form-4850478/` (`p=0.3952`) or hacked small-business site `pracadarepublicaembeja.net/men` (`p=0.2534`) have zero lexical anomalies in the URL string. *Mitigation:* Future work connects our calibrated **Medium-Risk Band ($0.45 \le p < 0.75$)** to an **isolated, opt-in headless Tier-2 DOM/logo verifier**.
2. **Opaque URL Shorteners (`bit.ly`, `tinyurl.com`):** Flagged via `is_shortener=1`, but resolving the final redirect requires a network `HEAD` request intentionally omitted in zero-contact mode.
3. **Static Brand & Suffix Registries:** $\mathcal{B}$ (48 brands), $\mathcal{E}_2$ (52 suffixes), and $\mathcal{H}_{\text{shared}}$ (43/45 shared hosts) require periodic sync with the automated **Mozilla Public Suffix List (PSL)**.

---

## 7. Report (`report/main.pdf`) & Paper (`paper/paper.pdf`) Structure

- **IEEE Conference Paper (`paper/paper.pdf`):**
  - Sec I: Introduction & 3 Methodological Flaws · Sec II: Related Work & Table I Comparison · Sec III: 5-Stage System Architecture (Fig. 1) & Threat Model · Sec IV: Formal 7-Tuple Mathematical Model & 48 Features (Table II) · Sec V: Experimental Setup (Hannousse, Ebbu2017, OpenPhish) · Sec VI: Results (Table III 9-Model Benchmark, Table IV Baselines + McNemar, Fig. 2 ROC & Calibration, Table V 7-Stage Ablation, Table VI 5-Fold CV + Bootstrap CI, Table VII Zero-Shot OOD, Table VIII Edge-Case Probes & Error Forensics) · Sec VII–VIII: Limitations & Conclusion.
- **PCU Technical Seminar Report (`report/main.pdf`):**
  - Ch. 1 Introduction · Ch. 2 Literature Survey · Ch. 3 Threat Model & Tech Stack · Ch. 4 Proposed Architecture · Ch. 5 Formal Math Model · Ch. 6 System Implementation & All Benchmark Results · Ch. 7 Limitations & Future Scope · Ch. 8 Conclusion · Appendices: Reproducing Execution & Sample API Payload.

---

## 8. How to Download, Run & Present on Another PC Tomorrow

### Step 1: Clone & One-Click Launch (Windows Lab PC)
```powershell
git clone https://github.com/saksham-sammy/PhishGuard.git
cd PhishGuard
powershell -ExecutionPolicy Bypass -File .\run_demo.ps1
```
*(Because `backend/models/phishguard_model.joblib` is now tracked in the repo, the lab PC **does NOT need to download datasets or retrain**—it boots directly into the trained PhishGuard-Stack model!)*

### Step 2: Manual Fallback (If Needed)
- **Terminal 1 (Backend):**
  ```powershell
  cd PhishGuard\backend
  python -m venv .venv
  .\.venv\Scripts\Activate.ps1
  pip install -r requirements.txt
  pytest -q
  uvicorn app.main:app --host 127.0.0.1 --port 8000
  ```
- **Terminal 2 (Frontend):**
  ```powershell
  cd PhishGuard\frontend
  npm install
  npm run dev
  ```
- **Open:** Web Console `http://localhost:5173` · Swagger Docs `http://127.0.0.1:8000/docs`
- **Load Chrome Extension:** `chrome://extensions` $\to$ **Developer mode** $\to$ **Load unpacked** $\to$ select `PhishGuard\extension\`.

### Step 3: Live Invigilator Demo URLs (Show 10-Probe Contrast!)
Test these directly in the **React Scanner UI**, **CLI (`python main.py "<url>" --verbose`)**, or **Chrome Extension**:
1. **Legitimate Indian Bank (solves naive dot-splitting):** `https://www.sbi.co.in/web/personal-banking` $\to$ Low risk (`~0.22`)
2. **Legitimate Indian University:** `https://www.iitb.ac.in/en/education/academic-divisions` $\to$ Low risk (`~0.005`)
3. **Legitimate Deep Dev URL:** `https://docs.python.org/3/library/urllib.parse.html` $\to$ Low risk (`~0.04`)
4. **Legitimate Search Query:** `https://google.com/search?q=machine+learning` $\to$ Low risk (`~0.039`)
5. **Embedded-TLD Brand Cloaking (shows $\Delta_{\text{brand}}=1.00$):** `http://accounts.google.com.verify-session.top/login` $\to$ High risk (`0.9998`)
6. **Homoglyph Typosquatting (`paypa1`):** `http://paypa1-secure.verify-account.tk/signin` $\to$ High risk (`1.0000`)
7. **Cloud-Hosted Phishing (shows Authority Gate $\mathcal{H}_{\text{shared}}$):** `https://microsoft-office365-auth.pages.dev/login` $\to$ High risk (`0.9910`)
8. **Raw IP Login Attack:** `http://192.168.1.100/paypal/login/verify.php` $\to$ High risk (`1.0000`)
9. **Show History Privacy Redaction:** Scan `https://example.com/auth?token=SECRET_OAUTH_123#frag`, then open **History** tab to prove `?token=...` was stripped!
10. **Show `pytest` Passing:** Run `.\backend\.venv\Scripts\python.exe -m pytest -q` $\to$ `63 passed`.

---

## 9. 4-Person Group Presentation Script (~8 Minutes Total)

| Speaker | Slides / Section (2 mins each) | Exact Talking Points |
|---|---|---|
| **1. Kedar Kapse** *(Problem & Literature Gap)* | Problem Statement, Threat Model & Literature Survey | Explain why blacklists lag by hours on PhaaS campaigns, why fetching HTML leaks defender IP + adds 100+ ms latency, and the 3 flaws in old papers (random split domain leakage, HTTPS bias, naive dot splitting). |
| **2. Ritesh Kumar** *(System Architecture & Tech Stack)* | 5-Stage Architecture & Deployment | Walk through Fig. 1: Client Entry (React, CLI, MV3 Extension 2-stage guard) $\to$ Authority Gate (excludes 43 shared cloud hosts) $\to$ FastAPI `/api/scan` $\to$ 3-band risk triage + query-redacted SQLite audit store. |
| **3. Saurabh Singh** *(Dataset, Benchmarks & Results)* | Corpora, Ablation & Evaluation | Highlight zero-overlap `StratifiedGroupKFold` on Hannousse (11,429 URLs / 7,188 domains): **93.00%** accuracy, **0.9833** ROC-AUC, **92.25%** zero-shot on 10,000 Ebbu2017 URLs, **90.33%** on live 2026 OpenPhish, **12.7 ms** latency. |
| **4. Saksham Sharma** *(Core Math, Stacking, Live Demo & Hard Q&A)* | Feature Engineering, Meta-Stacking, Attribution & Live Demo | Present $\Phi$ (48 features: eTLD+1, $\Delta_{\text{brand}}$, $\tau_{\text{typo}}$, Dirichlet $D_{\text{KL}}$) + $n$-grams, OOF sigmoid stacking, $\psi_j$ attributions, limitations (compromised hosts), and run the live React + CLI + Extension + `pytest` demo. |

---

## 10. 25 Tough Invigilator Cross-Questions & Answers

1. **Q: Why didn't you claim 99% accuracy like many online phishing papers?**  
   **A:** Papers reporting 99%+ almost always use random 80/20 splits or synthetic URLs, leaking paths from the same domain into both train and test sets. Under strict **registrable-domain-disjoint** evaluation (`StratifiedGroupKFold`, 0 domain overlap) on real URLs, **93.00%** (0.9833 ROC-AUC) reflects true generalization to unseen domains.
2. **Q: What happens when a legitimate site like `www.sbi.co.in` has two dots in its suffix?**  
   **A:** Naive dot-splitters treat `co` as the SLD and flag `sbi.co.in` (v1 gave `0.5194`). Our public-suffix splitter checks 52 multi-label suffixes $\mathcal{E}_2$, cleanly isolating `h_tld = co.in` and `h_sld = sbi` (PhishGuard-Stack scores `0.2211`).
3. **Q: Why is `https` a bad primary feature today?**  
   **A:** Over 53% of active 2026 OpenPhish attacks use valid ACME/DV TLS certificates. Relying on `https` creates false confidence. In our model, `https` drops to rank 31 (`0.0104` attribution weight).
4. **Q: How do you separate `accounts.google.com` from `accounts.google.com.verify-session.top`?**  
   **A:** Using **Brand-Domain Spoofing Divergence ($\Delta_{\text{brand}}$)**. For `accounts.google.com`, $h_{\text{sld}}=\text{google} \in \Omega(\text{google})$, so $\Delta_{\text{brand}} = 0$. For the spoof, $h_{\text{sld}}=\text{verify-session} \notin \Omega(\text{google})$, triggering $\Delta_{\text{brand}} = 1.00$ (`p = 0.9998`).
5. **Q: How do you catch homoglyphs like `paypa1` or `rnicrosoft`?**  
   **A:** Our canonicalizer $\Gamma(t)$ maps confusables (`1`$\to$`l/i`, `0`$\to$`o`, `rn`$\to$`m`, `vv`$\to$`w`), and $\kappa(t,b)$ applies length-gated Levenshtein edit distance $\delta$ so short words like `apply` don't collide with `apple`.
6. **Q: Why use Dirichlet smoothing ($\alpha=5.0$) in KL-divergence instead of raw character probabilities?**  
   **A:** Short 3–4 letter legitimate domains (`sbi`, `ibm`) have tiny sample sizes $n$, which blows up unsmoothed $D_{\text{KL}}$. Pulling $\tilde{P}_h$ toward empirical benign prior $Q$ forces $D_{\text{KL}} \to 0$ on short domains while catching long randomized phishing strings.
7. **Q: If `pages.dev` or `vercel.app` is a popular cloud platform, why not whitelist it?**  
   **A:** Because attackers host free phishing kits on multi-tenant subdomains like `microsoft-office365-auth.pages.dev`. Our Authority Gate $\mathcal{T}$ explicitly excludes 43 shared hosting suffixes ($\mathcal{H}_{\text{shared}}$) from trust bypass and sets `free_hosting_host=1`.
8. **Q: Why combine 48 tabular features with 22,000 character $n$-grams?**  
   **A:** Tabular features capture domain invariants ($\Delta_{\text{brand}}$, eTLD+1), while character 3–5 grams capture subword attack affixes (`wp-admin/`, `webscr?cmd=`). Our ablation shows fusing them (`A5` $\to$ `A6`) lifts accuracy from **89.50%** to **93.00%** and ROC-AUC to **0.9833**.
9. **Q: Why use out-of-fold (OOF) predictions to train the meta-stacker?**  
   **A:** If you train the meta-learner on in-sample predictions, high-capacity tree models (`RF`, `HGB`) look artificially near-perfect and steal all meta-weight. Domain-disjoint 5-fold OOF predictions force honest calibration on unseen domains.
10. **Q: Why include clipped log-odds $\ell(p)$ and epistemic disagreement $\sigma_{\text{dis}}$ in the meta-stacker?**  
    **A:** Probabilities near 0 and 1 saturate; log-odds $\ln(p/(1-p))$ linearizes extreme confidence for the sigmoid meta-learner, while $\sigma_{\text{dis}}$ tells the meta-learner when tabular vs character models disagree.
11. **Q: Why did Random Forest alone have bad calibration ($\text{ECE}=0.0811$) and how did you fix it?**  
    **A:** Averaging bootstrap tree votes compresses probabilities away from 0 and 1 (classic S-curve distortion). OOF sigmoid meta-stacking aligns predictions with true empirical risk ($\text{ECE} = 0.0188$, Brier $= 0.0494$), making `0.45` and `0.75` thresholds trustworthy.
12. **Q: Why did you choose Logistic Regression, Random Forest, HistGradientBoosting, and Char Linear instead of a deep Transformer/BERT?**  
    **A:** Transformers require GPUs or ~100+ ms CPU latency per URL and lack crisp feature-level auditability. Our dual-modal stack achieves **0.9833 ROC-AUC** in **12.72 ms** on a single CPU thread with exact feature attributions.
13. **Q: How does your fast feature attribution $\psi_j(\mathbf{x})$ work without SHAP?**  
    **A:** KernelSHAP is combinatorial and too slow for real-time pre-navigation. We compute each feature's clipped z-score from the benign centroid $(\frac{x_j - \mu_j^{(0)}}{\sigma_j})$ weighted by $0.45\tilde{w}_j^{\text{LR}} + 0.55\tilde{g}_j^{\text{RF}} s_j$ in $\mathcal{O}(1)$ time.
14. **Q: Does the Chrome Manifest V3 extension block the network synchronously on `POST /api/scan`?**  
    **A:** No—we explicitly acknowledge MV3 `onBeforeNavigate` does not pause the network stack for async HTTP. So Stage 1 runs a **<0.2 ms inline JS fast-path** before connection setup, and Stage 2 asynchronously runs FastAPI (~14 ms) and redirects to `blocked.html` if $p \ge 0.75$.
15. **Q: What happens if the user scans a URL containing an OAuth token or password reset link?**  
    **A:** `db.py` strips everything after `?` and `#` and truncates the display URL to 80 characters before parameterized SQLite insertion, so private tokens are never stored.
16. **Q: How do you prevent SQL injection in SQLite?**  
    **A:** `backend/app/database/db.py` uses `sqlite3` parameterized queries (`VALUES (?, ?, ?, ?, ?)`) everywhere—never string formatting.
17. **Q: What is your worst-case inference time complexity?**  
    **A:** $\mathcal{O}(1)$ with respect to corpus size $N$, because input length is capped at $|u| \le 2048$, brand Levenshtein uses banded DP across fixed $|\mathcal{B}|=48$ brands, and tree inference traverses $460$ fixed-depth trees (`RF` 200 + `HGB` 260). Median = **12.72 ms**, p99 = **19.35 ms**.
18. **Q: How do you prove the improvement over the 24-feature baseline isn't random luck?**  
    **A:** Two ways: (1) 5-fold domain-disjoint CV gives **$92.69\% \pm 0.40\%$**; (2) paired McNemar's test on the exact same 2,286 URLs shows PhishGuard-Stack fixes $n_{10}=201$ baseline errors vs only $n_{01}=68$ regressions ($\chi^2_{\text{cc}} = 64.77, p < 10^{-15}$).
19. **Q: How did it perform on completely unseen external datasets without retraining?**  
    **A:** Zero-shot on **10,000 unseen Ebbu2017 URLs**: **92.25%** accuracy (0.9813 AUC, +7.68 pts over 24f RF). Zero-shot on **300 live 2026 OpenPhish URLs**: **90.33%** recall.
20. **Q: What URLs CANNOT be detected by PhishGuard-Stack?**  
    **A:** Compromised authentic domains with clean URLs (e.g., `pracadarepublicaembeja.net/men`, $p=0.2534$) and phishing forms hosted inside clean SaaS builders (`123formbuilder.com/form-4850478/`, $p=0.3952$), because no lexical anomaly exists in the URL string itself.
21. **Q: How would you solve that limitation in future work?**  
    **A:** Route Medium-Risk URLs ($0.45 \le p < 0.75$) and unknown SaaS form builders to an **isolated, opt-in headless Tier-2 DOM & visual-logo verifier**, keeping default browsing 100% fetch-free.
22. **Q: What happens with `bit.ly` or `tinyurl.com` shortened links?**  
    **A:** `is_shortener=1` triggers a cautionary warning, but expanding the target requires an HTTP `HEAD` redirect check which violates our strict zero-network-fetch constraint.
23. **Q: Why did `http://animaldiversity.org/accounts/Mus_musculus/` trigger a false positive ($p=0.6759$)?**  
    **A:** It uses plaintext HTTP (`https=0`) and the path token `/accounts/` (which refers to biological species accounts, not login!). Crucially, `0.6759` falls in the **Medium** advisory band (`0.45–0.75`), NOT the hard block band (`>=0.75`).
24. **Q: Can this work completely offline on a lab PC with no internet?**  
    **A:** Yes! Once Python/Node dependencies and `phishguard_model.joblib` are on disk, **100% of inference, UI, CLI, and extension screening runs locally offline**—because PhishGuard never contacts external servers!
25. **Q: What tests verify that your implementation actually works?**  
    **A:** We have **63 automated `pytest` unit and integration tests** (`backend/tests/`) covering feature extraction invariants, eTLD+1 parsing, homoglyph brand spoofing, FastAPI `/health`, `/scan`, `/model/metrics`, `/history` endpoints, and privacy redaction.

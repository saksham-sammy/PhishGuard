# PhishGuard-Stack — Easy-to-Understand A-to-Z Guide (For You & Your Team)

**Project Name:** PhishGuard-Stack (Fetch-Free Phishing URL Detector)  
**Team (PCU Pune, B.Tech CSE):** **Saksham Sharma**, **Kedar Kapse**, **Ritesh Kumar**, **Saurabh Singh**  
**Guide:** Prof. Dr. Avinash Golande  
**GitHub Link:** `https://github.com/saksham-sammy/PhishGuard`

> **How to use this guide:** Share this directly with your friends on WhatsApp. Every technical word, formula, and result is explained in **plain, everyday English** with word-for-word scripts so anyone in the group can explain it clearly in front of the invigilators tomorrow.

---

## 1. The Whole Project in 30 Seconds (Read This First!)

Imagine someone sends you a shady link like `http://accounts.google.com.verify-session.top/login`.

* **Old way 1 (Blacklists like Google Safe Browsing):** Waits hours for someone to report the bad link first. New scams slip through.
* **Old way 2 (Page Scrapers):** Actually *opens* the website in the background to check its HTML or take a screenshot. **Danger:** opening a hacker's site leaks your IP address, can trigger drive-by downloads, and adds 100+ ms delay.

**What PhishGuard-Stack does instead:**
It **NEVER opens or visits the link**. Not even a DNS lookup or HTTP request!  
Instead, it reads **only the URL text itself** locally on your machine in **12.7 milliseconds**, checks **48 security clues + 3–5 letter word chunks**, runs **4 AI models + 1 Head Judge**, and gives:
1. A **0% to 100% danger score ($\hat{p}$)** split into **Green / Yellow / Red**.
2. **Plain-English reasons** explaining *why* the link looks safe or dangerous.
3. Works in **4 places**: Web Dashboard (React), Chrome Extension, Terminal CLI, and REST API.

---

## 2. How It Works Step-by-Step (5 Simple Stages)

Think of a URL going through **5 checkpoints**:

### Checkpoint 1: Where the URL Comes From
* **React Web Dashboard:** User pastes a URL and sees the score, chart, and explanation.
* **Chrome Extension (Manifest V3):** Watches before a tab opens:
  * *Step A (<0.2 ms instant JS check):* Instantly blocks obvious traps (like raw IP addresses `http://192.168.1.100/login` or `@` redirect tricks) *before* the browser even connects.
  * *Step B (~14 ms local AI check):* Sends other URLs to our FastAPI server; if danger $\ge 75\%$, redirects the tab to our warning page (`blocked.html`).
* **Terminal CLI (`main.py`):** Scans URLs directly from PowerShell.

### Checkpoint 2: Smart VIP Gate ($\mathcal{T}$)
* Checks if the website is a verified official site (like `google.com`, `github.com`, `python.org`) — if yes, gives it a fast pass (`0%` danger) so long search links aren't falsely flagged.
* **Smart Catch:** Free cloud sites like `pages.dev`, `vercel.app`, `web.app`, `blogspot.com` are **blocked from getting a VIP pass**, because scammers host free fake login pages on them (example: `microsoft-office365-auth.pages.dev`).

### Checkpoint 3: Two Pairs of Eyes Look at the URL
* **Eye 1 — 48 Hand-Crafted Clues ($\Phi$, "Modal A"):** Checks 48 specific things (length, dots, real domain vs fake subdomain, look-alike brand names, random gibberish letters).
* **Eye 2 — Character $n$-Gram Scanner ($\mathcal{G}_{\text{char}}$, "Modal B"):** Chops the URL into tiny **3-, 4-, and 5-letter chunks** (e.g., `"login"` $\to$ `"log"`, `"ogi"`, `"gin"`) and scores up to **22,000 chunks** using TF-IDF (giving extra points to scam patterns like `wp-`, `.tk`, `verif`, `scr?`).
* *Why use two eyes?* Eye 1 catches smart brand tricks; Eye 2 catches sneaky scam text fragments automatically.

### Checkpoint 4: 4 AI Judges + 1 Head Judge
Four different AI models look at those clues and vote:
1. **$L_2$ Logistic Regression:** Simple weighted math judge on the 48 clues (*$L_2$* is just a "don't overreact to any single clue" safety brake).
2. **Balanced Random Forest:** 200 decision trees voting on the 48 clues.
3. **Histogram Gradient Boosting (HGB):** 260 smart trees where each tree fixes the previous tree's mistakes on the 48 clues.
4. **Character $n$-Gram Linear Model:** Votes purely on the 22,000 letter chunks.

Then **1 Head Judge (Out-of-Fold Sigmoid Meta-Stacker, $\mathcal{C}$)** takes all 4 votes (plus how much the 4 judges disagree) and turns them into **one honest final score $\hat{p}$** between `0.0` and `1.0`.

### Checkpoint 5: Traffic-Light Decision, Explanation & Safe History
* **Green — Low Risk ($\hat{p} < 0.45$, under 45%):** Safe, allow normally.
* **Yellow — Medium Risk ($0.45 \le \hat{p} < 0.75$, 45%–75%):** Show caution banner (avoids blocking weird-looking real websites).
* **Red — High Risk ($\hat{p} \ge 0.75$, 75%+):** Hard block (`blocked.html` in Chrome).
* **Why Flagged ($\Psi$):** Compares this URL's 48 clues against an "average safe website" and lists which clues pushed the score up or down.
* **Privacy-Safe SQLite Log (`db.py`):** Before saving to history, strips everything after `?` and `#` (so secret OAuth tokens/passwords in links are never saved) and cuts display URLs to 80 characters.

---

## 3. Complete Tech Stack (What Every Tool Does in 1 Line)

| Part | Tool / Library | What It Does (Plain English) | File Location |
|---|---|---|---|
| **Web UI** | **React 18 + TypeScript + Vite + Tailwind CSS** | Builds the dark-theme scanner dashboard, metrics charts, and history table | `frontend/src/` |
| **Backend API** | **Python 3.14 + FastAPI + Pydantic + Uvicorn** | Runs the local web server on port `8000`, validates URLs ($\le 2048$ chars), returns JSON | `backend/app/main.py`, `api/routes.py` |
| **AI / ML** | **scikit-learn, NumPy, pandas, joblib** | `pandas` reads CSVs, `NumPy` does fast math, `scikit-learn` trains/runs the 4 models, `joblib` saves the trained brain (`phishguard_model.joblib`) | `backend/app/ml/` |
| **Database** | **SQLite3 (`?` placeholders)** | Lightweight local database file storing scan history; `?` placeholders block SQL-injection attacks | `backend/app/database/db.py` |
| **Browser Shield** | **Chrome Manifest V3 Extension** | Watches tabs before they load and blocks dangerous links automatically | `extension/` |
| **CLI Tool** | **Python `main.py`** | Lets you scan URLs fast from PowerShell (`text`, `json`, `compact`) | `main.py` |
| **Testing** | **pytest + TestClient (`httpx`)** | **63 automated tests** checking features, API routes, and privacy redaction | `backend/tests/` |
| **Benchmark Proofs** | **`StratifiedGroupKFold`, McNemar's test, Bootstrap CI, Brier/ECE** | Anti-cheating dataset split + statistical proof that our score isn't luck (explained in Sec. 5) | `backend/training/train_model.py` |
| **Docs & Paper** | **LaTeX (`IEEEtran`)** | Research paper (`paper/paper.pdf`) and PCU seminar report (`report/main.pdf`) | `paper/`, `report/` |

### API Endpoints (If Invigilators Ask)
* `GET /api/health` — Checks if server & AI model are loaded (`model_ready: true`).
* `POST /api/scan` — Scans a URL and returns probability, risk band, warnings, and feature attributions.
* `GET /api/model/metrics` — Returns saved accuracy, F1, ROC-AUC, and confusion matrix for the dashboard.
* `GET /api/history` & `DELETE /api/history` — Shows or clears the redacted scan history.

---

## 4. Every Math Formula Explained Simply (No Scary Jargon!)

### Formula 1: The Whole System in 1 Line
$$\mathcal{S} = \langle \mathcal{U},\, \mathcal{T},\, \Phi,\, \mathcal{G}_{\text{char}},\, \mathcal{M},\, \mathcal{C},\, \Psi \rangle$$
* **In simple words:** Input URL ($\mathcal{U}$) $\to$ VIP Gate ($\mathcal{T}$) $\to$ 48 Clues ($\Phi$) + 22,000 Letter Chunks ($\mathcal{G}_{\text{char}}$) $\to$ 4 AI Judges ($\mathcal{M}$) $\to$ 1 Head Judge ($\mathcal{C}$) $\to$ Plain-English Reason ($\Psi$).

### Formula 2: Smart Domain Splitter (`eTLD+1`)
$$(h_{\text{sub}}, h_{\text{sld}}, h_{\text{tld}}) = \begin{cases} (l_{1..k-3},\, l_{k-2},\, l_{k-1}.l_k), & \text{if ending is in 52 known 2-part endings like } \texttt{.co.in} \\ (l_{1..k-2},\, l_{k-1},\, l_k), & \text{otherwise (normal ending like } \texttt{.com}\text{)} \end{cases}$$
* **In simple words:** Old tools split on every dot, so they thought `www.sbi.co.in` had a weird extra domain `co`! Our splitter knows 52 country endings like `.co.in`, `.ac.in`, `.co.uk`, so it cleanly sees `sbi` is the real owner and `co.in` is the ending.

### Formula 3: Look-Alike Letter Catcher ($\kappa$) & Brand Spoof Score ($\Delta_{\text{brand}}$)
$$\kappa(t, b) = \max_{v \in \Gamma(t)} \begin{cases} 1.00, & \text{exact match } (t = b) \\ 0.96, & \text{homoglyph match after fixing } \texttt{0}\to\texttt{o}, \texttt{1}\to\texttt{l/i}, \texttt{rn}\to\texttt{m} \\ 1 - \dfrac{d_{\text{lev}}(v, b)}{\max(|v|, |b|)}, & \text{typo within length-gated distance } \delta \\ 0, & \text{otherwise} \end{cases}$$
$$\Delta_{\text{brand}}(u) = \max_{\substack{b \in \mathcal{B} \\ \text{real owner } \tilde{o}(u) \notin \Omega(b)}} \max\!\left(\max_{t \in \text{host}} \kappa(t,b),\; 0.90 \max_{t \in \text{path, }\kappa\ge 0.96} \kappa(t,b)\right)$$
* **In simple words:** Checks if a big brand name (from our list of 48 brands $\mathcal{B}$, like `google`, `paypal`, `sbi`, `microsoft`) appears in the URL **when that brand does NOT actually own the domain** (and isn't one of its official sibling domains $\Omega(b)$ like `youtube`/`gmail` for Google). Also fixes fake look-alike letters (`paypa1` $\to$ `paypal`) and small typos (`d_lev` = number of letter edits), with a length rule $\delta$ so ordinary short words like `apply` don't trigger `apple`.
* **Real example:**
  * `accounts.google.com`: Real owner is `google` $\implies \Delta_{\text{brand}} = 0$ (Safe!).
  * `accounts.google.com.verify-session.top`: Real owner is `verify-session` (NOT Google!) $\implies \Delta_{\text{brand}} = 1.00$ (Caught at `99.98%`!).

### Formula 4: SLD Typosquatting Proximity ($\tau_{\text{typo}}$)
$$\tau_{\text{typo}}(h_{\text{sld}}) = \max_{\substack{b \in \mathcal{B},\; \tilde{o}(u) \notin \Omega(b) \\ c \in \{h_{\text{sld}},\, h_{\text{sld}}^-\}}} \kappa(c, b)$$
* **In simple words:** Specifically checks the *main domain name itself* (even after removing hyphens like `pay-pal.com` $\to$ `paypal`) for typosquatting against 48 major brands.

### Formula 5: Gibberish / Random Name Detector ($D_{\text{KL}}$ & $\rho_{\text{switch}}$)
$$\tilde{P}_h(a) = \frac{c_a + 5.0 \cdot Q(a)}{n + 5.0}, \qquad D_{\text{KL}}(\tilde{P}_h \,\|\, Q) = \sum_{a \in \mathcal{A}_{36}} \tilde{P}_h(a) \log_2 \frac{\tilde{P}_h(a)}{Q(a)}$$
$$\rho_{\text{switch}}(h) = \frac{\text{number of letter}\leftrightarrow\text{digit}\leftrightarrow\text{symbol switches}}{\max(|h|-1, 1)}, \qquad H(p) = -\sum_c \hat{p}(c)\log_2 \hat{p}(c)$$
* **In simple words:** $D_{\text{KL}}$ measures how much a domain's letter pattern differs from normal English websites ($Q$). Adding `5.0` (*Dirichlet smoothing*) prevents short real domains like `sbi` or `ibm` from getting falsely penalized, while long gibberish scam domains like `x8k2q9z-auth` get a huge score. $\rho_{\text{switch}}$ counts how often characters flip between letters, numbers, and symbols; $H(p)$ is Shannon entropy (randomness of the URL path).

### Formula 6: Character Chunk Scoring (Sublinear TF-IDF)
$$\xi_t(u) = \left(1 + \ln \text{tf}(t, u)\right) \cdot \ln\!\left(\frac{1 + N_{\text{tr}}}{1 + \text{df}(t)} + 1\right), \quad \|\boldsymbol{\xi}(u)\|_2 = 1$$
* **In simple words:** Scores each 3–5 letter chunk by how often it appears in this URL ($\text{tf}$), boosted if that chunk is rare across normal URLs (low $\text{df}$).

### Formula 7: Head Judge Formula (Meta-Stacker $\mathcal{C}$)
$$\hat{p}(y=1 \mid u) = \frac{1}{1 + e^{-(\boldsymbol{\beta}^\top \mathbf{z}(u) + \beta_0)}}, \quad \mathbf{z}(u) = [\mathbf{p}^\top,\, \ell(\mathbf{p})^\top,\, \sigma_{\text{dis}}]^\top$$
* **In simple words:** Takes the 4 judges' scores ($\mathbf{p}$), stretches extreme scores near 0% or 100% using log-odds ($\ell(p) = \ln(\frac{p}{1-p})$), checks how much the 4 judges disagree ($\sigma_{\text{dis}}$), takes a weighted sum, and squashes it into an honest final probability between `0` and `1` using the sigmoid function.

### Formula 8: Why-Flagged Explainer ($\Psi$)
$$\psi_j(\mathbf{x}) = \left(0.45\,\tilde{w}_j^{\text{LR}} + 0.55\,\tilde{g}_j^{\text{RF}} s_j\right) \cdot \text{clip}\!\left(\frac{x_j - \mu_j^{(0)}}{\sigma_j}, -6, 6\right)$$
* **In simple words:** Checks how far each clue $x_j$ is from an average safe website ($\mu_j^{(0)}$), multiplies by how important that clue is to Logistic Regression and Random Forest, and tells you whether that clue pushed the link toward **phishing ($+$)** or **safe ($-$)**—in less than 1 ms (no slow SHAP needed).

### Formula 9: Proof Metrics (How We Prove Our Results Are Real)
* **Brier Score** $= \frac{1}{N}\sum(\hat{p}_i - y_i)^2$ & **ECE**: Measures if `80%` predicted risk actually means ~80% of those URLs are phishing (**lower is better**; ours = `0.0494` Brier, `0.0188` ECE).
* **McNemar's Test** $\chi^2_{\text{cc}} = \frac{(|n_{10} - n_{01}| - 1)^2}{n_{10} + n_{01}}$: Counts only the URLs where our model was right and the old model was wrong ($n_{10}$) vs vice versa ($n_{01}$), proving our win is statistically real ($p < 10^{-15}$).

---

## 5. Reference Papers & What We Changed / Upgraded

### Previous Papers We Compared Against
1. **Sheng et al. (2009):** Proved reactive blacklists miss phishing links for hours at launch.
2. **Garera et al. (2007):** Only 8 simple URL clues + Logistic Regression (**70.38%** on our test). Misses modern HTTPS scams.
3. **Ma et al. (2009):** Needed live WHOIS/DNS lookups (not truly fetch-free).
4. **CANTINA+ (Xiang 2011) & PhiUSIIL (Prasad & Chandra 2024):** High accuracy, **but** they download the target webpage's HTML/WHOIS (leaks your IP, triggers cloaking, slow).
5. **VisualPhishNet (Abdelnabi 2020):** Compares page screenshots (requires opening the site).
6. **Feroz & Mengel (2015):** 15 count/length clues + Random Forest (**84.95%** on our test); falsely flags long benign tech/docs links.
7. **Verma & Dyer (2015):** Used character-distribution KS-divergence; we improved this with **Dirichlet-smoothed KL-divergence** so short domain names aren't penalized.
8. **URLNet (Le et al. 2018):** Deep CNN on URL text—black-box (no explanation), uncalibrated, no brand-ownership rules.
9. **Sahingoz et al. (2019, Ebbu2017):** 24-feature style Random Forest (**87.18%** on our test); old 2017 data had huge HTTP vs HTTPS bias and naive dot-splitting.
10. **Hannousse & Yahiouche (2021):** Clean, balanced real-world dataset (**11,429 unique URLs across 7,188 websites**, with realistic HTTPS in both classes: 44.5% safe, 33.3% phish)—used as our main benchmark.

### Exact Upgrades From PhishGuard-v1 (24 Features) $\to$ PhishGuard-Stack
1. **Anti-Cheating Domain Split (`StratifiedGroupKFold`):** Zero domain overlap between train and test (`1,436` totally unseen websites in test). Many papers claiming "99%" accidentally put the same domain in both train and test!
2. **Doubled Clues (24 $\to$ 48) + Added 22,000 Letter Chunks:** Added public-suffix splitting, homoglyph brand spoofing, shared-cloud blocking, and KL-divergence, plus character $n$-grams.
3. **4-Model Stack + Calibration:** Upgraded single Random Forest to 4 diverse models + OOF sigmoid head judge.

| Model / Version | Accuracy | Recall | ROC-AUC | False Positives | Brier Error ($\downarrow$) |
|---|---|---|---|---|---|
| Garera et al. (8 clues) | 70.38% | 54.42% | 0.7385 | 156 | 0.1967 |
| Feroz & Mengel (15 clues) | 84.95% | 86.61% | 0.9184 | 191 | 0.1120 |
| **PhishGuard-v1 / Sahingoz (24f RF)** | **87.18%** | **88.01%** | **0.9359** | **156** | **0.1026** |
| **PhishGuard-Stack (Ours, 48f + $n$-grams)** | **93.00%** | **94.14%** | **0.9833** | **93 (-40.4%)** | **0.0494** |

* **5-Fold Consistency:** **$92.69\% \pm 0.40\%$** across 5 unseen website groups (proves it wasn't one lucky split).
* **Zero-Shot on Unseen Ebbu2017 ($10{,}000$ URLs, no retraining):** **92.25%** (+7.68% better than v1, cut false alarms in half).
* **Zero-Shot on Live 2026 OpenPhish ($300$ real active attacks, 53.3% HTTPS):** Caught **90.33%** ($271/300$) at **12.72 ms** speed.

---

## 6. Limitations & How We Overcame Them

### Problems We Fixed
* **Fake 99% accuracy / domain memorization** $\to$ Fixed with `StratifiedGroupKFold` (0 shared domains between train & test).
* **False alarms on `.co.in` / `.ac.in` sites** $\to$ Fixed with 52-suffix `eTLD+1` splitter (`www.sbi.co.in` dropped from `51.9%` false alarm to `22.1%` safe).
* **HTTPS trap (thinking padlock = safe)** $\to$ Model ignores `https` (dropped to rank 31 out of 48) and catches 90.33% of live HTTPS phishing links.
* **Subdomain spoofing & look-alikes** $\to$ Fixed with $\Delta_{\text{brand}}$ and homoglyph normalizer (`accounts.google.com.verify-session.top` $\to$ `99.98%`).
* **Scammers hiding on free cloud sites (`pages.dev`, `vercel.app`)** $\to$ Authority Gate blocks shared cloud hosts from VIP allowlist.
* **Uncalibrated AI percentages & slow SHAP** $\to$ Fixed with OOF sigmoid meta-stacking ($\text{ECE} = 0.0188$) and instant centroid attribution $\psi_j$.
* **Leaking user OAuth tokens in logs** $\to$ Fixed by stripping `?query` and `#fragment` before saving to SQLite.

### Honest Remaining Limitations (And How to Answer If Asked)
1. **Hacked normal websites & free form builders:** Example: `123formbuilder.com/form-4850478/` (`39.5%`) or a hacked small shop site (`pracadarepublicaembeja.net/men`, `25.3%`). Because the URL text itself looks 100% normal, *no URL-only tool on Earth* can spot it without opening the page.
   * *Future Solution:* Use our Yellow Band (`45%–75%`) to optionally open only those grey-area pages inside an **isolated sandboxed browser** to inspect HTML forms and logos.
2. **Shortened Links (`bit.ly`, `tinyurl.com`):** Flagged with a warning (`is_shortener=1`), but revealing the hidden destination requires an HTTP request we intentionally forbid in zero-contact mode.
3. **Static Brand / Suffix Lists:** Our 48 brands and 52 suffixes need periodic updates (easy to automate with Mozilla's Public Suffix List).

---

## 7. Paper & Report Quick Map

* **IEEE Research Paper (`paper/paper.pdf`):** Sec I Intro $\to$ Sec II Related Work (Table I) $\to$ Sec III 5-Stage Architecture (Fig. 1) $\to$ Sec IV Math Model & 48 Features (Table II) $\to$ Sec V Datasets $\to$ Sec VI Results (Tables III–VIII, ROC & Calibration Fig. 2) $\to$ Sec VII Limitations $\to$ Sec VIII Conclusion.
* **PCU Seminar Report (`report/main.pdf`):** Ch. 1 Intro $\to$ Ch. 2 Literature Survey $\to$ Ch. 3 Threat Model & Tech Stack $\to$ Ch. 4 Architecture $\to$ Ch. 5 Math Model $\to$ Ch. 6 Implementation & Benchmarks $\to$ Ch. 7 Limitations & Future Scope $\to$ Ch. 8 Conclusion $\to$ Appendices.

---

## 8. How to Download & Run on Another PC Tomorrow (3 Steps)

### Fastest Way (One Command!)
```powershell
git clone https://github.com/saksham-sammy/PhishGuard.git
cd PhishGuard
powershell -ExecutionPolicy Bypass -File .\run_demo.ps1
```
*(The trained model `phishguard_model.joblib` is already inside GitHub—**no dataset download or retraining needed!** Runs 100% offline once Python/Node packages are installed.)*

### Manual Backup (If `run_demo.ps1` Has Issues on Lab PC)
* **Terminal 1 (Backend):**
  ```powershell
  cd PhishGuard\backend
  python -m venv .venv
  .\.venv\Scripts\Activate.ps1
  pip install -r requirements.txt
  pytest -q
  uvicorn app.main:app --host 127.0.0.1 --port 8000
  ```
* **Terminal 2 (Frontend):**
  ```powershell
  cd PhishGuard\frontend
  npm install
  npm run dev
  ```
* **Open Web UI:** `http://localhost:5173` (API Docs: `http://127.0.0.1:8000/docs`)
* **Load Chrome Extension:** Open `chrome://extensions` $\to$ turn ON **Developer mode** $\to$ **Load unpacked** $\to$ pick `PhishGuard\extension\`.

### 6 Best URLs to Show Invigilators Live
1. `https://www.sbi.co.in/web/personal-banking` $\to$ **Safe (~22%)** *(proves `.co.in` works)*
2. `https://docs.python.org/3/library/urllib.parse.html` $\to$ **Safe (~4%)** *(proves long dev URLs aren't falsely flagged)*
3. `http://accounts.google.com.verify-session.top/login` $\to$ **Phishing (99.98%)** *(proves brand spoofing)*
4. `http://paypa1-secure.verify-account.tk/signin` $\to$ **Phishing (100%)** *(proves homoglyph `paypa1`)*
5. `https://microsoft-office365-auth.pages.dev/login` $\to$ **Phishing (99.1%)** *(proves free-cloud protection)*
6. `https://example.com/auth?token=SECRET123#abc` $\to$ Scan it, then open **History** tab to show `?token=SECRET123` was stripped!

---

## 9. Copy-Paste WhatsApp Scripts for Your Groupmates (~2 Min Each)

Send each friend their exact paragraph so nobody freezes on stage:

### 1. Kedar Kapse (Intro & Problem)
> *"Good morning Sir/Ma'am. Today phishing links are created and destroyed within hours using cheap domains and free HTTPS certificates, so traditional blacklists like Google Safe Browsing are too slow to catch them. Some tools download the webpage HTML to check it, but opening a hacker's link leaks the user's IP address, risks malware, and slows down browsing. On the other hand, many academic URL papers claim 99% accuracy only because they leak the same website domains into both training and test sets. Our project, **PhishGuard-Stack**, solves this by checking **only the URL text locally in 12.7 milliseconds** without ever touching the remote website."*

### 2. Ritesh Kumar (System Architecture & Tech Stack)
> *"Our system runs in 5 stages. Users can scan links from our **React + TypeScript dashboard**, a **CLI scanner**, or our **Chrome Manifest V3 extension** which checks links before the tab loads. Next, the **FastAPI backend** parses the URL and passes it through our **Authority Gate**—which fast-passes verified official domains like `google.com` while blocking free cloud hosting like `pages.dev` or `vercel.app` from getting whitelisted. Then it extracts features and sends the score back as **Green (Safe <45%), Yellow (Caution 45–75%), or Red (Block ≥75%)**, while saving a privacy-cleaned log in **SQLite** that strips out secret `?query` tokens."*

### 3. Saurabh Singh (Datasets, Testing & Results)
> *"To prove our model doesn't cheat by memorizing website names, we used `StratifiedGroupKFold` on **11,429 real URLs** across **7,188 unique domains** from Hannousse & Yahiouche so **zero domains overlap** between training and testing. On this strict test, our old 24-feature baseline got **87.18%** accuracy, while **PhishGuard-Stack jumps to 93.00% accuracy and 0.9833 ROC-AUC**, cutting false alarms by **40.4%**. Across 5 folds it stays steady at **92.69%**, gets **92.25%** zero-shot on 10,000 unseen Ebbu2017 URLs, and catches **90.33%** of 300 live 2026 OpenPhish attacks—all verified by **63 automated pytest tests**."*

### 4. Saksham Sharma (Core AI, Formulas, Limitations & Live Demo)
> *"Under the hood, we combine two views of every URL: **48 engineered features** (public-suffix `.co.in` splitting, homoglyph brand-spoofing detection $\Delta_{\text{brand}}$, and Dirichlet KL-divergence $D_{\text{KL}}$ for gibberish domains) plus **22,000 character 3–5 gram TF-IDF chunks**. Four diverse models—Logistic Regression, Random Forest, HistGradientBoosting, and a character linear model—are fused by an out-of-fold sigmoid meta-stacker that calibrates probabilities (`ECE = 0.0188`) and explains each prediction using benign-centroid attributions. Our honest boundary is that hacked clean websites or SaaS form links like `123formbuilder.com` have no lexical clues in the URL string, so in future work our Yellow risk band can trigger an optional sandboxed DOM check. Now I'll show the live dashboard, CLI, Chrome extension, and 63 pytest tests."*

---

## 10. 25 Likely Invigilator Cross-Questions (Short Spoken Answers)

1. **Why is your accuracy 93% instead of 99%?**  
   Because 99% papers leak the same domain names into both train and test sets. With **zero domain overlap** on real data, 93.00% (0.9833 ROC-AUC) is honest real-world accuracy.
2. **Why not just check if the URL uses `https`?**  
   Over 53% of live 2026 OpenPhish attacks use valid HTTPS! Relying on `https` is a trap, so in our model `https` dropped to rank 31.
3. **What does "fetch-free" mean?**  
   Zero DNS, TLS, or HTTP packets are ever sent to the suspect URL. Everything runs locally on the URL text string in 12.7 ms.
4. **How do you handle Indian sites like `www.sbi.co.in`?**  
   Our public-suffix splitter knows 52 two-part endings like `.co.in` and `.ac.in`, so it identifies `sbi` as the real domain instead of flagging `co.in` as an extra subdomain.
5. **How do you catch `accounts.google.com.verify-session.top`?**  
   Our Brand-Spoofing Divergence ($\Delta_{\text{brand}}$) sees `google` in the subdomain while the actual domain owner is `verify-session` (not Google), scoring it `99.98%` phishing.
6. **How do you catch `paypa1` (`1` instead of `l`)?**  
   We normalize look-alike characters (`1`$\to$`l/i`, `0`$\to$`o`, `rn`$\to$`m`, `vv`$\to$`w`) and run a length-checked Levenshtein edit distance against 48 major brands.
7. **Why do you block `pages.dev` or `vercel.app` from the VIP allowlist?**  
   Because anyone can upload a fake Microsoft or bank login page on free cloud subdomains (`microsoft-office365-auth.pages.dev`).
8. **What are character $n$-grams and why use them?**  
   3–5 letter sliding chunks of the URL. They automatically catch scam fragments like `wp-`, `.tk`, or `verif` that hand-made rules might miss, lifting accuracy from 89.5% to 93.0%.
9. **Why use 4 different AI models instead of 1?**  
   Linear models, Random Forests, Boosted Trees, and Character $n$-gram models catch different patterns. Combining them beats every single model alone.
10. **What does "out-of-fold meta-stacking" mean in simple words?**  
    Instead of letting the Head Judge train on practice-exam scores where tree models memorized answers, it learns weights strictly on *unseen website folds*, preventing overconfidence.
11. **What is $L_2$ regularization?**  
    A penalty that keeps weights balanced so the model doesn't over-rely on any single keyword or clue.
12. **What are Brier Score (`0.0494`) and ECE (`0.0188`)?**  
    They measure whether the predicted percentage is trustworthy. An ECE of `1.88%` means when our system says 80% risk, roughly 80% of those links are truly phishing.
13. **What is McNemar's test?**  
    A paired statistical test comparing two models on the exact same test URLs. Our $p < 10^{-15}$ proves PhishGuard-Stack's gain over v1 is real, not luck.
14. **Why not use SHAP for explanations?**  
    SHAP is too slow for real-time pre-navigation blocking. Our benign-centroid formula $\psi_j$ gives signed feature reasons in <1 ms.
15. **Why not use BERT / a Transformer?**  
    Transformers are heavy and slow on CPU without a GPU. Our stack runs in **12.72 ms** on a single CPU thread with full explainability.
16. **How does the Chrome extension actually block pages before load?**  
    Stage 1 runs an inline JavaScript check in `<0.2 ms` on `onBeforeNavigate` for obvious traps; Stage 2 checks FastAPI asynchronously (`~14 ms`) and redirects to `blocked.html` if risk $\ge 75\%$.
17. **How do you protect user privacy in scan history?**  
    We strip `?query` and `#fragment` (which hold OAuth tokens/session IDs) and truncate to 80 chars before inserting into SQLite.
18. **How do you stop SQL injection?**  
    All database calls in `db.py` use parameterized `?` placeholders—user strings are never pasted into SQL commands.
19. **What is Dirichlet smoothing in $D_{\text{KL}}$?**  
    Adding a small prior ($\alpha = 5.0$) so short real domains like `sbi` or `ibm` don't look "mathematically weird", while long gibberish scam domains still stand out.
20. **What does `StratifiedGroupKFold` do?**  
    Keeps all URLs from the same website in the same fold and keeps 50/50 phishing/safe balance, guaranteeing zero domain leakage.
21. **How well does it work on completely new datasets?**  
    Without retraining: **92.25%** on 10,000 unseen Ebbu2017 URLs, and **90.33%** recall on 300 live 2026 OpenPhish URLs.
22. **What is the biggest weakness/limitation?**  
    Compromised legitimate websites or Google/123FormBuilder-style SaaS forms (`123formbuilder.com/form-4850478/`), because the URL text itself looks completely normal.
23. **What happens with `bit.ly` short links?**  
    They trigger a caution warning (`is_shortener=1`), because expanding them requires an outbound HTTP request that breaks zero-contact safety.
24. **Does this need internet to run during our demo?**  
    **No!** Once dependencies and `phishguard_model.joblib` are present, 100% of scanning, UI, CLI, and extension protection works offline.
25. **How many automated tests prove the code works?**  
    **63 pytest tests** (`pytest -q`) covering feature math, edge cases, API endpoints, and database redaction—all passing.

# PhishGuard-Stack — Fetch-Free ML Phishing URL Screening Platform

[![Python](https://img.shields.io/badge/Python-3.14-blue.svg)](https://python.org)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.115.5-009688.svg)](https://fastapi.tiangolo.com)
[![React](https://img.shields.io/badge/React-18.3.1-61DAFB.svg)](https://react.dev)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.7.2-3178C6.svg)](https://www.typescriptlang.org)
[![TailwindCSS](https://img.shields.io/badge/TailwindCSS-3.4.17-38B2AC.svg)](https://tailwindcss.com)

A full-stack, **strictly fetch-free** machine learning screening system for detecting phishing URLs from multi-view lexical, structural, brand-deception, and character $n$-gram signals — with **zero outbound DNS/HTTP requests** to the suspect target.

---

## 1. Project Overview

**PhishGuard-Stack** inspects a candidate URL string locally and maps it into two complementary views without touching the suspect server:
1. **48-Dimensional Multi-View Vector** ($\Phi_{\text{I}}$–$\Phi_{\text{IV}}$): classical lexical counts (24), public-suffix-aware `eTLD+1` domain topology (8), homoglyph-normalized brand-spoofing divergence & typosquatting (8), and Dirichlet-smoothed hostname KL-divergence & character morphology (8).
2. **Sublinear Character $n$-Gram TF-IDF** ($3 \le n \le 5$, up to $22{,}000$ features).

Four heterogeneous base learners ($L_2$ Logistic Regression, Balanced Random Forest, Histogram Gradient Boosting, and a Character $n$-Gram linear margin classifier) are combined via **5-fold registrable-domain-disjoint out-of-fold sigmoid meta-stacking** with epistemic disagreement gating and benign-centroid feature attribution.

### Benchmark Highlights (Zero Domain Overlap)
- **Hannousse & Yahiouche 2021 ($11{,}429$ URLs, $7{,}188$ unique domains):** **93.00%** test accuracy ($92.69\% \pm 0.40\%$ across 5 domain-disjoint folds), **0.9308** F1, **0.9833** ROC-AUC, **0.0494** Brier score, **0.0188** ECE.
- **Sahingoz Ebbu2017 Zero-Shot ($10{,}000$ unseen URLs):** **92.25%** accuracy ($+7.68$ percentage points over 24-feature RF).
- **Live 2026 OpenPhish Zero-Day Feed ($300$ active URLs, $53.3\%$ HTTPS):** **90.33%** zero-day recall at **12.72 ms** median single-URL CPU latency.

> [!IMPORTANT]
> **Safety Notice:** PhishGuard never makes network requests to, renders, or executes content from user-submitted URLs. It is an ML screening aid, **not a security guarantee**.

---

## 2. Technology Stack

- **Frontend Web Console:** React 18, TypeScript, Vite, Tailwind CSS, Lucide React
- **Backend & Inference API:** Python, FastAPI, Pydantic, Uvicorn, SQLite (parameterized + query-redacted)
- **Machine Learning:** scikit-learn, NumPy, pandas, joblib (`backend/models/phishguard_model.joblib` included for instant demo)
- **Browser Protection:** Chromium Manifest V3 Extension (`extension/`) using `chrome.webNavigation.onBeforeNavigate`
- **CLI Scanner:** Standalone terminal tool (`main.py`) with `text`, `json`, and `compact` outputs
- **Testing:** `pytest` + FastAPI `TestClient` (`httpx`) — **63 tests**
- **Research & Documentation:** IEEEtran conference paper (`paper/paper.pdf`) & PCU Technical Seminar Report (`report/main.pdf`)

---

## 3. Project Structure

```text
phishguard/
├── run_demo.ps1                   # One-click Windows PowerShell lab launcher
├── main.py                        # Standalone CLI URL scanner
├── extension/                     # Chromium Manifest V3 pre-navigation shield
├── frontend/                      # React + TypeScript + Tailwind triage console
├── backend/
│   ├── app/
│   │   ├── main.py                # FastAPI entry point
│   │   ├── api/routes.py          # /health, /scan, /model/metrics, /history
│   │   ├── ml/
│   │   │   ├── feature_extractor.py  # 48 deterministic fetch-free features
│   │   │   ├── ensemble.py           # PhishGuardStackClassifier (dual-modal OOF stack)
│   │   │   └── model_service.py      # Model loader, calibration & centroid attribution
│   │   └── database/db.py         # Query-redacted SQLite audit store
│   ├── models/
│   │   ├── phishguard_model.joblib   # Pre-trained PhishGuard-Stack artifact
│   │   └── evaluation_metrics.json   # Saved domain-disjoint benchmarks
│   ├── training/                  # Benchmark loader, train_model.py, evaluate_model.py
│   └── tests/                     # 63 unit & integration tests
├── docs/
│   ├── SEMINAR_A_TO_Z_GUIDE.md    # Complete A-to-Z explanation, formulas & viva Q&A
│   ├── ARCHITECTURE.md            # System architecture & Mermaid diagrams
│   ├── API.md                     # REST API documentation
│   └── VIVA_PREPARATION.md        # Viva Q&A notes
├── paper/                         # IEEE conference paper (paper.tex, Research_paper_submitted.tex, paper.pdf)
└── report/                        # PCU Technical Seminar Report (main.tex, main.pdf)
```

---

## 4. Quick Start on Any Windows PC (Lab / Demo Ready)

### Option A: One-Click Launcher (Recommended)
```powershell
git clone https://github.com/saksham-sammy/PhishGuard.git
cd PhishGuard
.\run_demo.ps1
```
*(If PowerShell blocks script execution on a lab PC, run `powershell -ExecutionPolicy Bypass -File .\run_demo.ps1`.)*

### Option B: Manual 2-Terminal Setup

**Terminal 1 — Backend (FastAPI on port 8000):**
```powershell
git clone https://github.com/saksham-sammy/PhishGuard.git
cd PhishGuard\backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
pytest -v                                        # Optional: runs all 63 tests
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

**Terminal 2 — Frontend (React Vite on port 5173):**
```powershell
cd PhishGuard\frontend
npm install
npm run dev
```
Open **http://localhost:5173** in your browser (Swagger API docs at **http://127.0.0.1:8000/docs**).

### Option C: Load the Chromium Manifest V3 Extension
1. Ensure the FastAPI backend is running on `http://127.0.0.1:8000`.
2. Open `chrome://extensions` (or `edge://extensions`) and enable **Developer mode**.
3. Click **Load unpacked** and select the `extension/` folder inside `PhishGuard`.

### Option D: Standalone CLI Scanner
```powershell
cd PhishGuard
.\backend\.venv\Scripts\python.exe main.py "http://accounts.google.com.verify-session.top/login" --verbose
.\backend\.venv\Scripts\python.exe main.py "https://www.sbi.co.in/web/personal-banking" --format compact
```

*(Note: Re-training from scratch with `python training\train_model.py` is optional because the trained `phishguard_model.joblib` is already included.)*

---

## 5. Research Paper, Report & Seminar Guide

- **IEEE Conference Paper:** `paper/paper.pdf` (`paper/paper.tex`, `paper/Research_paper_submitted.tex`) — Authors: *Kedar Kapse, Ritesh Kumar, Saksham Sharma, Saurabh Singh* (Dept. of CSE, Pimpri Chinchwad University, Pune).
- **Technical Seminar Report:** `report/main.pdf` (`report/main.tex`).
- **Complete A-to-Z Viva & Demo Guide:** [`docs/SEMINAR_A_TO_Z_GUIDE.md`](docs/SEMINAR_A_TO_Z_GUIDE.md).

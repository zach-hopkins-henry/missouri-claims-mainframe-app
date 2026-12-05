# Missouri Unemployment Claims Mainframe Portal

An end-to-end **IBM z/OS Mainframe + Modern Web Integration** application built with **COBOL, JCL, VSAM KSDS, Zowe CLI, TypeScript, and Express**. It ingests live monthly unemployment claims data from `data.mo.gov`, processes and indexes records in a mainframe VSAM Key-Sequenced Data Set (KSDS), and serves real-time demographic reports through an API gateway.

**Live Web Portal:** [https://missouri-claims-mainframe-app.onrender.com](https://missouri-claims-mainframe-app.onrender.com)

---

## Architecture & Mainframe Pipeline

```text
[Browser Frontend (Pug + JS)]
             │
             ▼  (HTTPS + x-api-key)
[apigee-style-gateway (/v1/claims/:recid)]
             │
             ▼  (GET /api/claims)
┌──────────────────────────────────────────────────────────┐
│            Node.js / Express + Zowe CLI Bridge           │
│                                                          │
│  1. Syncs live monthly claims JSON from data.mo.gov      │
│  2. Uploads sequential records & submits batch JCL jobs  │
│  3. Executes COBOL VSAM KSDS load & query programs       │
│  4. Parses mainframe spool SYSOUT into structured JSON   │
└──────────────────────────────────────────────────────────┘
             │
             ▼  (z/OSMF REST API)
[IBM Z Mainframe (COBOL • JCL • VSAM KSDS • JES Spool)]
```

## Key Technical Features
* **COBOL & VSAM KSDS Storage:** Custom COBOL batch programs (`IDCAMS` cluster definition, sequential-to-KSDS loader, and keyed `MMDDYYYY` / `ALL` report generator) storing multi-dimensional demographic breakdowns (Age, Ethnicity, Industry, Race, Sex).
* **Automated z/OS Job Orchestration:** Uses **Zowe CLI** and **z/OSMF** to submit JCL jobs, poll JES completion codes (`CC 0000`), and retrieve spool output programmatically.
* **Gateway-Integrated Hybrid SPA:** Frontend queries route dynamically through `apigee-style-gateway` with `X-Correlation-ID` tracing, plus built-in Express rate limiting (`20 req/min`) and smart daily sync caching.

## Local Development
```bash
npm install
npm run build
npm start        # Starts web portal on http://localhost:3000
```

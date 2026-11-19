process.env.NODE_TLS_REJECT_UNAUTHORIZED = "0";

export interface ClaimItem {
    label: string;
    count: string;
}

export interface ClaimRecord {
    recordId: string;
    claimDate: string;
    age: ClaimItem[];
    ethnicity: ClaimItem[];
    industry: ClaimItem[];
    race: ClaimItem[];
    sex: ClaimItem[];
}

export interface ReportResult {
    mode: string;
    records: ClaimRecord[];
    rawText: string;
    syncedNow: boolean;
    lastSyncedAt: string | null;
}

const CSV_URLS = [
    "https://data.mo.gov/api/v3/views/5tqh-2x4m/export.csv?accessType=DOWNLOAD",
    "https://data.mo.gov/api/v3/views/xm42-6a8n/export.csv?accessType=DOWNLOAD",
    "https://data.mo.gov/api/v3/views/cj66-t7xq/export.csv?accessType=DOWNLOAD",
    "https://data.mo.gov/api/v3/views/cq57-7qrb/export.csv?accessType=DOWNLOAD",
    "https://data.mo.gov/api/v3/views/4v5t-4kqk/export.csv?accessType=DOWNLOAD",
];

const TWENTY_FOUR_HOURS_MS = 24 * 60 * 60 * 1000;

export class ClaimsService {
    private baseUrl: string;
    private auth: string;
    private account: string;
    private user: string;
    private isSyncing = false;
    private lastSyncTime = 0;

    constructor(host: string, port: number, user: string, password: string, account= "ACCT") {
        this.baseUrl = `https://${host}:${port}/zosmf`;
        this.auth = "Basic " + Buffer.from(`${user}:${password}`).toString("base64");
        this.user = user.toUpperCase();
        this.account = account;
    }

    private get headers() {
        return {
            Authorization: this.auth,
            "X-CSRF-ZOSMF-HEADER": "true",
        };
    }

    private async submitJclAndWait(jcl: string): Promise<string> {
        const submitRes = await fetch(`${this.baseUrl}/restjobs/jobs`, {
            method: "PUT",
            headers: {
                ...this.headers,
                "Content-Type": "text/plain",
            },
            body: jcl,
        });

        if (!submitRes.ok) {
            throw new Error(`JCL submit failed: HTTP ${submitRes.status}`);
        }

        const job = (await submitRes.json()) as { jobname: string; jobid: string };
        const statusUrl = `${this.baseUrl}/restjobs/jobs/${job.jobname}/${job.jobid}`;

        for (let attempt = 0; attempt < 40; attempt++) {
            await new Promise((r) => setTimeout(r, 750));
            const pollRes = await fetch(statusUrl, { headers: this.headers });
            const current = (await pollRes.json()) as { status: string; retcode: string };

            if (current.status === "OUTPUT") {
                if (current.retcode !== "CC 0000") {
                    throw new Error(`Mainframe job ${job.jobid} ended with ${current.retcode}`);
                }
                return job.jobid;
            }
        }

        throw new Error(`Timed out waiting for job ${job.jobid}`);
    }

    private async getLastSyncFromZos(): Promise<number> {
        try {
            const res = await fetch(`${this.baseUrl}/restfiles/fs/tmp/mosync_last.txt`, {
                headers: { ...this.headers, "X-IBM-Data-Type": "text" },
            });
            if (!res.ok) return 0;
            const text = (await res.text()).trim();
            return Number(text) || 0;
        } catch {
            return 0;
        }
    }

    private async saveLastSyncToZos(timestamp: number): Promise<void> {
        await fetch(`${this.baseUrl}/restfiles/fs/tmp/mosync_last.txt`, {
            method: "PUT",
            headers: {
                ...this.headers,
                "Content-Type": "text/plain; charset=UTF-8",
                "X-IBM-Data-Type": "text",
            },
            body: String(timestamp),
        });
    }

    async syncLiveData(force = false): Promise<{ synced: boolean; jobId?: string }> {
        while (this.isSyncing) {
            await new Promise((r) => setTimeout(r, 500));
        }

        if (!this.lastSyncTime) {
            this.lastSyncTime = await this.getLastSyncFromZos();
        }

        const isStale = Date.now() - this.lastSyncTime >= TWENTY_FOUR_HOURS_MS;
        if (!force && !isStale) {
            return { synced: false };
        }

        this.isSyncing = true;
        try {
            for (let i = 0; i < CSV_URLS.length; i++) {
                const csvRes = await fetch(CSV_URLS[i]!);
                if (!csvRes.ok) {
                    throw new Error(`Failed to fetch dataset #${i +1} from data.mo.gov`);
                }
                const cleanCsv = (await csvRes.text()).replace(/\r/g, "");

                const uploadRes = await fetch(`${this.baseUrl}/restfiles/fs/tmp/mo${i + 1}.csv`, {
                    method: "PUT",
                    headers: {
                        ...this.headers,
                        "Content-Type": "text/plain; charset=UTF-8",
                        "X-IBM-Data-Type": "text",
                    },
                    body: cleanCsv,
                });

                if (!uploadRes.ok) {
                    throw new Error(`Failed to upload /tmp/mo${i +1}.csv to z/OS: HTTP ${uploadRes.status}`);
                }
            }

            const apiPullJcl = [
                `//APISYNC  JOB (${this.account}),'SYNC MO DATA',CLASS=A,MSGCLASS=X,`,
                `//             MSGLEVEL=(1,1),NOTIFY=&SYSUID`,
                `//STEP01   EXEC PGM=APIPULL`,
                `//STEPLIB  DD DSN=${this.user}.LOAD,DISP=SHR`,
                `//CSVIN1   DD PATH='/tmp/mo1.csv',PATHOPTS=(ORDONLY),`,
                `//            FILEDATA=TEXT,RECFM=VB,LRECL=1004,BLKSIZE=0`,
                `//CSVIN2   DD PATH='/tmp/mo2.csv',PATHOPTS=(ORDONLY),`,
                `//            FILEDATA=TEXT,RECFM=VB,LRECL=1004,BLKSIZE=0`,
                `//CSVIN3   DD PATH='/tmp/mo3.csv',PATHOPTS=(ORDONLY),`,
                `//            FILEDATA=TEXT,RECFM=VB,LRECL=1004,BLKSIZE=0`,
                `//CSVIN4   DD PATH='/tmp/mo4.csv',PATHOPTS=(ORDONLY),`,
                `//            FILEDATA=TEXT,RECFM=VB,LRECL=1004,BLKSIZE=0`,
                `//CSVIN5   DD PATH='/tmp/mo5.csv',PATHOPTS=(ORDONLY),`,
                `//            FILEDATA=TEXT,RECFM=VB,LRECL=1004,BLKSIZE=0`,
                `//MOCLAIMS DD DSN=${this.user}.MOCLAIMS.KSDS,DISP=SHR`,
                `//SYSOUT   DD SYSOUT=*`,
            ].join("\n");

            const jobId = await this.submitJclAndWait(apiPullJcl);
            const now = Date.now();
            this.lastSyncTime = now;
            await this.saveLastSyncToZos(now);
            return { synced: true, jobId };
        }   finally {
            this.isSyncing = false;
        }
    }

    async getClaimsReport(recId = "ALL"): Promise<ReportResult> {
        const cleanId = recId.trim().toUpperCase() || "ALL";
        if (cleanId !== "ALL" && !/^\d{8}$/.test(cleanId)) {
            throw new Error("Record ID must be 'ALL' or an 8-digit date (MMDDYYYY).");
        }

        const syncOutcome = await this.syncLiveData(false);

        const uniqueFile = `/tmp/morpt_${Date.now()}_${Math.floor(Math.random() * 10000)}.txt`;

        const reportJcl = [
            `//MORPTWEB JOB (${this.account}),'WEB MO REPORT',CLASS=A,MSGCLASS=X,`,
            `//             MSGLEVEL=(1,1),NOTIFY=&SYSUID`,
            `//STEP01   EXEC PGM=MOCLRPT,PARM='${cleanId}'`,
            `//STEPLIB  DD DSN=${this.user}.LOAD,DISP=SHR`,
            `//MOCLAIMS DD DSN=${this.user}.MOCLAIMS.KSDS,DISP=SHR`,
            `//SYSOUT   DD PATH='${uniqueFile}',`,
            `//            PATHOPTS=(OWRONLY,OCREAT,OTRUNC),`,
            `//            PATHMODE=(SIRUSR,SIWUSR,SIRGRP,SIROTH),`,
            `//            FILEDATA=TEXT,RECFM=FB,LRECL=132,BLKSIZE=0`,
        ].join("\n");

        await this.submitJclAndWait(reportJcl);

        const fileUrl = `${this.baseUrl}/restfiles/fs${uniqueFile}`;
        const dlRes = await fetch(fileUrl, {
            headers: {
                ...this.headers,
                "X-IBM-Data-Type": "text",
            },
        });

        if (!dlRes.ok) {
            throw new Error(`Failed to read mainframe report output: HTTP ${dlRes.status}`);
        }

        const rawText = await dlRes.text();
        fetch(fileUrl, { method: "DELETE", headers: this.headers }).catch(() => {});

        return {
            mode: cleanId,
            records: this.parseReport(rawText),
            rawText,
            syncedNow: syncOutcome.synced,
            lastSyncedAt: this.lastSyncTime ? new Date(this.lastSyncTime).toLocaleString() : null,
        };
    }

    private parseReport(rawText: string): ClaimRecord[] {
        const lines = rawText.split(/\r?\n/);
        const records: ClaimRecord[] = [];
        let current: ClaimRecord | null = null;
        let section: "age" | "ethnicity" | "industry" | "race" | "sex" | null = null;

        for (const line of lines) {
            const recMatch = line.match(/RECORD ID\s*:\s*(\d{8})\s*\|\s*CLAIM DATE\s*:\s*(\d{2}\/\d{2}\/\d{4})/);
            if (recMatch && recMatch[1] && recMatch[2]) {
                if (current) records.push(current);
                current = {
                    recordId: recMatch[1],
                    claimDate: recMatch[2],
                    age: [],
                    ethnicity: [],
                    industry: [],
                    race: [],
                    sex: [],
                };
                section = null;
                continue;
            }

            if (!current) continue;

            if (line.includes("[ BY AGE ]")) { section = "age"; continue; }
            if (line.includes("[ BY ETHNICITY ]")) { section = "ethnicity"; continue; }
            if (line.includes("[ BY INDUSTRY ]")) { section = "industry"; continue; }
            if (line.includes("[ BY RACE ]")) { section = "race"; continue; }
            if (line.includes("[ BY SEX ]")) { section = "sex"; continue; }
            if (line.includes("END OF REPORT")) { break; }

            if (section && line.includes(":")) {
                const colonIdx = line.indexOf(":");
                const label = line.slice(0, colonIdx).trim();
                const count = line.slice(colonIdx + 1).trim();
                if (label && count) {
                    current[section].push({ label, count });
                }
            }
        }

        if (current) records.push(current);
        return records;
    }
}
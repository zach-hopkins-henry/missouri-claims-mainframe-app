const fs = require("fs");
const os = require("os");
const path = require("path");
const readLine = require("readline");
const { execSync } = require("child_process");

const rl = readLine.createInterface({
    input: process.stdin,
    output: process.stdout,
});

const DATA_SET = "Z82797.JCL(RUNRPTJ)";

const CSV_URLS = [
    "https://data.mo.gov/api/v3/views/5tqh-2x4m/export.csv?accessType=DOWNLOAD",
    "https://data.mo.gov/api/v3/views/xm42-6a8n/export.csv?accessType=DOWNLOAD",
    "https://data.mo.gov/api/v3/views/cj66-t7xq/export.csv?accessType=DOWNLOAD",
    "https://data.mo.gov/api/v3/views/cq57-7qrb/export.csv?accessType=DOWNLOAD",
    "https://data.mo.gov/api/v3/views/4v5t-4kqk/export.csv?accessType=DOWNLOAD",
];

async function syncLiveCsvsToMainframe() {
    console.log("Fetching 5 live CSV datasets from data.mo.gov...");
    for (let i = 0; i < CSV_URLS.length; i++) {
        const res = await fetch(CSV_URLS[i]);
        if (!res.ok) {
            throw new Error(`Failed to fetch CSV #${i + 1}: HTTP ${res.status}`);
        }
        const cleanText = (await res.text()).replace(/\r/g, "");
        const localTmp = path.join(os.tmpdir(), `mo${i + 1}.csv`);
        fs.writeFileSync(localTmp, cleanText, "utf8");

        execSync(`zowe files upload ftu "${localTmp}" "/tmp/mo${i + 1}.csv"`, {
            stdio: "pipe",
        });
    }
    console.log("Uploaded all 5 live CSVs to z/OS USS (/tmp/mo1.csv - mo5.csv).");
}

console.log("\n=== Missouri Unemployment Claims Report ===");
console.log("1) View ALL records");
console.log("2) Search by 8-digit Record ID (e.g., 08012011)");

rl.question("\nChoose an option (1 or 2): ", (choice) => {
    if (choice.trim() === "1") {
        submitJob("ALL");
        rl.close();
    } else if (choice.trim() === "2") {
        console.log("\nFormat: MMDDYYYY. Note: Day is always 01.");
        rl.question("Enter 8-digit Record ID: ", (recID) => {
            const cleanId = recID.trim();
            if (!/^\d{8}$/.test(cleanId)) {
                console.error("Invalid Record ID. Must be 8 digits (MMDDYYYY).");
            } else {
                submitJob(cleanId);
            }
            rl.close();
        });
    } else {
        console.error("Invalid choice. Enter 1 or 2.");
        rl.close();
    }
});

async function submitJob(recIdValue) {
    try {
        await syncLiveCsvsToMainframe();

        console.log(`\nSubmitting ${DATA_SET} with RECID=${recIdValue}...\n`);

        const jclText = execSync(`zowe files view ds "${DATA_SET}"`, {
            encoding: "utf-8",
        }).replace(/PARM='ALL'/, `PARM='${recIdValue}'`);
        
        const jobId = execSync(`zowe jobs submit stdin --wfo --rff jobid --rft string`,
            { input: jclText, encoding: "utf-8" }
        ).trim();
    
        const spoolJson = execSync(`zowe jobs ls sfbj ${jobId} --rfj`, {
            encoding: "utf-8",
        });
        const spools = JSON.parse(spoolJson).data;

        const apiSpool = spools.find(
            (s) => s.stepname === "STEP01" && s.ddname === "SYSOUT"
        );
        if (apiSpool) {
            const apiOut = execSync(`zowe jobs view sfbi ${jobId} ${apiSpool.id}`, {
                encoding: "utf-8",
            });
            console.log(apiOut);
        }

        if (fs.existsSync("report-output.txt")) {
            fs.unlinkSync("report-output.txt");
        }

        execSync(`zowe files download uss-file "/tmp/moreport.txt" -f "report-output.txt"`, {
            stdio: "pipe",
        });

        const sysout = fs.readFileSync("report-output.txt", "utf8");
        console.log(sysout);
        console.log("Full report saved to report-output.txt");
        console.log(`Completed Job ID: ${jobId}`);
    } catch (err) {
        console.error("Job submission failed:", err.message);
    }
}
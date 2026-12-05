import type { Request, Response } from "express";
import { ClaimsService } from "../services/claimsService.js";

const claimsService = new ClaimsService(
    process.env.ZOS_HOST!,
    Number(process.env.ZOS_PORT || 10443),
    process.env.ZOS_USER!,
    process.env.ZOS_PASS!,
    process.env.ZOS_ACCOUNT || "ACCT"
);

export async function renderClaimsPage(req: Request, res: Response): Promise<void> {
    const recId = typeof req.query.recid === "string" && req.query.recid.trim() ? req.query.recid.trim() : "";
    if (!recId) {
        res.render("index", {
            title: "Missouri Unemployment Claims - IBM Z Mainframe",
            report: null,
            selectedRecId: "",
            error: null,
        });
        return;
    }

    try {
        const report = await claimsService.getClaimsReport(recId);
        res.render("index", {
            title: "Missouri Unemployment Claims - IBM Z Mainframe",
            report,
            selectedRecId: recId === "ALL" ? "" : recId,
            error: null,
        });
    } catch (err) {
        const message = err instanceof Error ? err.message : "Unknown mainframe error";
        res.render("index", {
            title: "Missouri Unemployment Claims - IBM Z Mainframe",
            report: null,
            selectedRecId: recId === "ALL" ? "" : recId,
            error: message,
        });
    }
}

export async function getClaimsJson(req: Request, res: Response): Promise<void> {
    const recId = typeof req.query.recid === "string" && req.query.recid.trim() ? req.query.recid.trim() : "ALL";
    try {
        const report = await claimsService.getClaimsReport(recId);
        res.json({ report });
    } catch (err) {
        const message = err instanceof Error ? err.message : "Unknown mainframe error";
        res.status(500).json({ error: message });
    }
}

export async function forceSyncClaims(req: Request, res: Response): Promise<void> {
    try {
        await claimsService.syncLiveData(true);
        res.redirect("/");
    }   catch (err) {
        const message = err instanceof Error ? err.message : "Sync failed";
        res.render("index", {
            title: "Missouri Unemployment Claims - IBM Z Mainframe",
            report: null,
            selectedRecId: "",
            error: message,
        });
    }
}
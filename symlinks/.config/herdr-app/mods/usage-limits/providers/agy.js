// Local: Antigravity (agy) quota from Omarchy's usage record (helpers/agy-usage.sh).
import { makeWindow, okReport, errorReport, unavailableReport, toEpoch } from "../lib/report.js";

const SOURCE = "Omarchy · agy";

function windowInfo(label) {
  if (/5-hour/i.test(label)) return { id: "5h", short: "5h", long: "5-hour", durationSec: 5 * 3600 };
  if (/7-day|weekly/i.test(label)) return { id: "7d", short: "wk", long: "Weekly", durationSec: 7 * 86400 };
  return { id: label, short: label, long: label, durationSec: null };
}

export function parse(text, now) {
  let data;
  try {
    data = JSON.parse(String(text ?? ""));
  } catch {
    return errorReport(SOURCE, "No usage record for agy", now);
  }
  if (!data?.ready) return unavailableReport(SOURCE, data?.authHelpText || data?.usageStatusText || "agy usage not ready", now);
  const windows = (data.limits ?? [])
    .filter((l) => typeof l.percent === "number")
    .map((l) => makeWindow({ ...windowInfo(String(l.label ?? "")), percent: l.percent * 100, resetsAt: toEpoch(l.resetsAt) }));
  if (!windows.length) return unavailableReport(SOURCE, "No quota limits", now);
  const at = data.limitsFetchedAt ? Math.floor(data.limitsFetchedAt / 1000) : now;
  return okReport(SOURCE, now, windows, data.tierLabel || null, at);
}

export default {
  id: "agy",
  name: "Antigravity",
  icon: "icons/antigravity.svg",
  helper: "helpers/agy-usage.sh",
  parse,
};

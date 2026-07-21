import {onSchedule} from "firebase-functions/v2/scheduler";
import {logger} from "firebase-functions/v2";
import * as admin from "firebase-admin";

import {resolveStockRecipients, resolveReportRecipients} from "./recipients";
import {sendPush, tokensForUids, writeInAppRecords} from "./messaging";

admin.initializeApp();

const TZ = "Asia/Kathmandu";
// Nepal is UTC+5:45.
const NPT_OFFSET_MIN = 5 * 60 + 45;

// Re-alert cooldowns (ms) so the 1-/2-min scans don't spam the same shop.
const OUT_OF_STOCK_COOLDOWN_MS = 30 * 60 * 1000; // 30 min
const LOW_STOCK_COOLDOWN_MS = 2 * 60 * 60 * 1000; // 2 hrs

interface ShopGroup {
  businessId: string;
  names: string[];
}

/** Groups matching products by shop, carrying business id + product names. */
function groupByShop(
  docs: admin.firestore.QueryDocumentSnapshot[]
): Map<string, ShopGroup> {
  const groups = new Map<string, ShopGroup>();
  for (const doc of docs) {
    const shopId = doc.get("shop_id") as string | undefined;
    const businessId = doc.get("business_id") as string | undefined;
    const name = (doc.get("name") as string | undefined) ?? "A product";
    if (!shopId || !businessId) continue;
    const g = groups.get(shopId) ?? {businessId, names: []};
    g.names.push(name);
    groups.set(shopId, g);
  }
  return groups;
}

function digestBody(names: string[], kind: string): string {
  const shown = names.slice(0, 3).join(", ");
  const extra = names.length > 3 ? ` and ${names.length - 3} more` : "";
  return `${names.length} product${names.length === 1 ? "" : "s"} ${kind}: ${shown}${extra}.`;
}

async function runStockScan(params: {
  field: "is_out_of_stock" | "is_low_stock";
  cooldownMs: number;
  stateKey: "last_out_of_stock_at" | "last_low_stock_at";
  type: string;
  title: string;
  kind: string;
}): Promise<void> {
  const db = admin.firestore();
  const snap = await db
    .collection("products")
    .where("archived", "==", false)
    .where(params.field, "==", true)
    .get();
  if (snap.empty) return;

  const groups = groupByShop(snap.docs);
  const now = Date.now();

  for (const [shopId, group] of groups) {
    const stateRef = db.collection("alert_states").doc(shopId);
    const stateSnap = await stateRef.get();
    const last = stateSnap.get(params.stateKey) as
      | admin.firestore.Timestamp
      | undefined;
    if (last && now - last.toMillis() < params.cooldownMs) continue;

    const recipients = await resolveStockRecipients(group.businessId);
    if (recipients.length === 0) continue;

    const body = digestBody(group.names, params.kind);
    const data = {type: params.type, shop_id: shopId};

    const tokens = await tokensForUids(recipients);
    await sendPush(tokens, {title: params.title, body, data});
    await writeInAppRecords(recipients, {
      type: params.type,
      title: params.title,
      body,
      data,
    });
    await stateRef.set(
      {[params.stateKey]: admin.firestore.FieldValue.serverTimestamp()},
      {merge: true}
    );
    logger.info(`Sent ${params.type} alert for shop ${shopId}`, {
      recipients: recipients.length,
      tokens: tokens.length,
    });
  }
}

export const checkOutOfStock = onSchedule(
  {schedule: "every 1 minutes", timeZone: TZ},
  async () => {
    await runStockScan({
      field: "is_out_of_stock",
      cooldownMs: OUT_OF_STOCK_COOLDOWN_MS,
      stateKey: "last_out_of_stock_at",
      type: "out_of_stock",
      title: "Out of stock",
      kind: "out of stock",
    });
  }
);

export const checkLowStock = onSchedule(
  {schedule: "every 2 minutes", timeZone: TZ},
  async () => {
    await runStockScan({
      field: "is_low_stock",
      cooldownMs: LOW_STOCK_COOLDOWN_MS,
      stateKey: "last_low_stock_at",
      type: "low_stock",
      title: "Low stock",
      kind: "running low",
    });
  }
);

/** Start of the current NPT day, expressed as a UTC Date for Firestore. */
function nptDayStartUtc(now: Date): Date {
  const nptNow = new Date(now.getTime() + NPT_OFFSET_MIN * 60 * 1000);
  const nptMidnight = Date.UTC(
    nptNow.getUTCFullYear(),
    nptNow.getUTCMonth(),
    nptNow.getUTCDate()
  );
  return new Date(nptMidnight - NPT_OFFSET_MIN * 60 * 1000);
}

function money(value: number): string {
  return `Rs. ${value.toFixed(2)}`;
}

export const dailyReport = onSchedule(
  {schedule: "0 21 * * *", timeZone: TZ},
  async () => {
    const db = admin.firestore();
    const now = new Date();
    const start = nptDayStartUtc(now);
    const startTs = admin.firestore.Timestamp.fromDate(start);

    const shopsSnap = await db
      .collection("shops")
      .where("status", "in", ["approved", "active"])
      .get();

    for (const shopDoc of shopsSnap.docs) {
      const shopId = shopDoc.id;
      const businessId = shopDoc.get("business_id") as string | undefined;
      const shopName = (shopDoc.get("name") as string | undefined) ?? "Your shop";
      if (!businessId) continue;

      const salesSnap = await db
        .collection("sales")
        .where("shop_id", "==", shopId)
        .where("created_at", ">=", startTs)
        .get();

      let orders = 0;
      let netSales = 0;
      let grossProfit = 0;
      for (const sale of salesSnap.docs) {
        if (sale.get("status") !== "completed") continue;
        orders += 1;
        netSales += (sale.get("net_sales") as number | undefined) ?? 0;
        grossProfit += (sale.get("gross_profit") as number | undefined) ?? 0;
      }

      const recipients = await resolveReportRecipients(businessId);
      if (recipients.length === 0) continue;

      const title = `${shopName} — today's report`;
      const body =
        orders === 0
          ? "No sales recorded today."
          : `${orders} sale${orders === 1 ? "" : "s"} • Net ${money(netSales)} • Profit ${money(grossProfit)}.`;
      const data = {type: "daily_report", shop_id: shopId};

      const tokens = await tokensForUids(recipients);
      await sendPush(tokens, {title, body, data});
      await writeInAppRecords(recipients, {
        type: "daily_report",
        title,
        body,
        data,
      });
      logger.info(`Sent daily report for shop ${shopId}`, {orders});
    }
  }
);

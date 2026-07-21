import * as admin from "firebase-admin";

// Staff permissions that should receive stock alerts.
const INVENTORY_PERMISSIONS = [
  "manageProducts",
  "stockIn",
  "stockOut",
  "adjustStock",
];

const PRIVILEGED_ROLES = ["owner", "admin"];

async function ownerUid(businessId: string): Promise<string | null> {
  const doc = await admin.firestore().collection("businesses").doc(businessId).get();
  return (doc.get("owner_id") as string | undefined) ?? null;
}

async function activeMembers(businessId: string) {
  const snap = await admin
    .firestore()
    .collection("businesses")
    .doc(businessId)
    .collection("members")
    .where("active", "==", true)
    .get();
  return snap.docs.map((d) => ({
    uid: (d.get("uid") as string | undefined) ?? d.id,
    role: (d.get("role") as string | undefined) ?? "staff",
    permissions: (d.get("permissions") as string[] | undefined) ?? [],
  }));
}

/**
 * Owner + admins always, plus staff holding any inventory permission.
 */
export async function resolveStockRecipients(
  businessId: string
): Promise<string[]> {
  const uids = new Set<string>();
  const owner = await ownerUid(businessId);
  if (owner) uids.add(owner);

  for (const m of await activeMembers(businessId)) {
    if (PRIVILEGED_ROLES.includes(m.role)) {
      uids.add(m.uid);
    } else if (m.permissions.some((p) => INVENTORY_PERMISSIONS.includes(p))) {
      uids.add(m.uid);
    }
  }
  return [...uids];
}

/**
 * Owner + admins only (used for daily reports).
 */
export async function resolveReportRecipients(
  businessId: string
): Promise<string[]> {
  const uids = new Set<string>();
  const owner = await ownerUid(businessId);
  if (owner) uids.add(owner);

  for (const m of await activeMembers(businessId)) {
    if (PRIVILEGED_ROLES.includes(m.role)) uids.add(m.uid);
  }
  return [...uids];
}

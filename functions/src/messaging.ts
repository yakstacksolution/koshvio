import * as admin from "firebase-admin";

export interface PushPayload {
  title: string;
  body: string;
  data?: Record<string, string>;
}

interface TokenRef {
  token: string;
  uid: string;
  deviceId: string;
}

/**
 * Collects every active FCM token for the given user ids.
 */
export async function tokensForUids(uids: string[]): Promise<TokenRef[]> {
  const db = admin.firestore();
  const refs: TokenRef[] = [];
  await Promise.all(
    uids.map(async (uid) => {
      const snap = await db
        .collection("users")
        .doc(uid)
        .collection("fcm_tokens")
        .where("active", "==", true)
        .get();
      snap.forEach((doc) => {
        const token = doc.get("token") as string | undefined;
        if (token) refs.push({token, uid, deviceId: doc.id});
      });
    })
  );
  return refs;
}

/**
 * Sends a push to the given tokens and prunes any that Firebase reports as
 * unregistered (uninstalled apps / rotated tokens).
 */
export async function sendPush(
  tokens: TokenRef[],
  payload: PushPayload
): Promise<void> {
  if (tokens.length === 0) return;
  const db = admin.firestore();
  const messaging = admin.messaging();

  // sendEachForMulticast caps at 500 tokens per call.
  for (let i = 0; i < tokens.length; i += 500) {
    const batch = tokens.slice(i, i + 500);
    const res = await messaging.sendEachForMulticast({
      tokens: batch.map((t) => t.token),
      notification: {title: payload.title, body: payload.body},
      data: payload.data ?? {},
      android: {priority: "high", notification: {channelId: "koshvio_alerts"}},
      apns: {payload: {aps: {sound: "default"}}},
    });

    const stale: Promise<unknown>[] = [];
    res.responses.forEach((r, idx) => {
      const code = r.error?.code;
      if (
        code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token"
      ) {
        const ref = batch[idx];
        stale.push(
          db
            .collection("users")
            .doc(ref.uid)
            .collection("fcm_tokens")
            .doc(ref.deviceId)
            .delete()
        );
      }
    });
    await Promise.all(stale);
  }
}

/**
 * Writes an in-app notification record under each recipient user.
 */
export async function writeInAppRecords(
  uids: string[],
  record: {type: string; title: string; body: string; data?: Record<string, string>}
): Promise<void> {
  if (uids.length === 0) return;
  const db = admin.firestore();
  const batch = db.batch();
  for (const uid of uids) {
    const ref = db.collection("users").doc(uid).collection("notifications").doc();
    batch.set(ref, {
      type: record.type,
      title: record.title,
      body: record.body,
      data: record.data ?? {},
      read: false,
      created_at: admin.firestore.FieldValue.serverTimestamp(),
    });
  }
  await batch.commit();
}

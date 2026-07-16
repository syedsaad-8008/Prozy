const { setGlobalOptions } = require("firebase-functions");
const { onDocumentCreated, onDocumentUpdated } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();
setGlobalOptions({ maxInstances: 10, region: "asia-south1" });

const db = getFirestore();
const fcm = getMessaging();

// ─── HELPERS ───────────────────────────────────────────────────────────────

async function getToken(uid) {
  if (!uid) return null;
  const doc = await db.collection("users").doc(uid).get();
  if (!doc.exists) return null;
  return doc.data().fcmToken || null;
}

async function sendNotification(token, title, body, data = {}) {
  if (!token) return;
  try {
    await fcm.send({
      token,
      notification: { title, body },
      data: { ...data },
      android: {
        priority: "high",
        notification: {
          channelId: "prozy_high_importance",
          priority: "high",
          sound: "default",
        },
      },
    });
  } catch (err) {
    console.error("FCM send error:", err.message);
  }
}

async function sendToMultiple(tokens, title, body, data = {}) {
  const valid = tokens.filter(Boolean);
  if (valid.length === 0) return;
  const promises = valid.map((token) => sendNotification(token, title, body, data));
  await Promise.all(promises);
}

// ─── TRIGGER 1: NEW JOB CREATED → Notify Admin + Nearby Professionals ──────

exports.onJobCreated = onDocumentCreated("jobs/{jobId}", async (event) => {
  const job = event.data.data();
  const jobId = event.params.jobId;

  if (!job) return;

  // 1a. Notify all admins
  const adminSnap = await db.collection("users")
    .where("role", "==", "admin")
    .get();

  const adminTokens = adminSnap.docs.map((d) => d.data().fcmToken).filter(Boolean);
  await sendToMultiple(
    adminTokens,
    "New Job Created",
    `${job.category || "Service"} job in ${job.address || "your area"}`,
    { type: "new_job_created", jobId, role: "admin" }
  );

  // 1b. Notify approved professionals of the same trade within broadcast radius
  const trade = job.category || "";
  if (!trade) return;

  const proSnap = await db.collection("users")
    .where("role", "==", "professional")
    .where("trade", "==", trade)
    .where("approvalStatus", "==", "approved")
    .where("isOnline", "==", true)
    .get();

  const proTokens = proSnap.docs.map((d) => d.data().fcmToken).filter(Boolean);
  await sendToMultiple(
    proTokens,
    "New Job Nearby! 🔔",
    `New ${trade} job available. Tap to view.`,
    { type: "new_job_broadcast", jobId, role: "professional" }
  );
});

// ─── TRIGGER 2: JOB UPDATED → Route notifications based on status change ───

exports.onJobUpdated = onDocumentUpdated("jobs/{jobId}", async (event) => {
  const before = event.data.before.data();
  const after = event.data.after.data();
  const jobId = event.params.jobId;

  if (!before || !after) return;

  const statusChanged = before.status !== after.status;
  const receiptChanged = before.receiptUrl !== after.receiptUrl;
  const receiptApprovedChanged = before.receiptApproved !== after.receiptApproved;
  const quoteChanged = before.quote !== after.quote;
  const complaintChanged = before.hasComplaint !== after.hasComplaint;
  const broadcastRadiusChanged = before.broadcastRadius !== after.broadcastRadius;

  const customerToken = await getToken(after.customerId);
  const professionalToken = after.professionalId
    ? await getToken(after.professionalId)
    : null;

  // ── 2a. Job accepted by professional → notify customer
  if (statusChanged && after.status === "accepted" && before.status === "broadcasting") {
    await sendNotification(
      customerToken,
      "Professional Found! 🎉",
      "A professional has accepted your job. Proceed to pay the booking fee.",
      { type: "job_accepted", jobId, role: "customer" }
    );
  }

  // ── 2b. Receipt uploaded by customer → notify admin
  if (receiptChanged && after.receiptUrl && !before.receiptUrl) {
    const adminSnap = await db.collection("users")
      .where("role", "==", "admin")
      .get();
    const adminTokens = adminSnap.docs.map((d) => d.data().fcmToken).filter(Boolean);
    await sendToMultiple(
      adminTokens,
      "Receipt Uploaded 🧾",
      "A customer has uploaded a payment receipt. Please verify.",
      { type: "receipt_uploaded", jobId, role: "admin" }
    );
  }

  // ── 2c. Receipt approved (fee verified) → notify customer + professional
  if (receiptApprovedChanged && after.receiptApproved === true) {
    await sendNotification(
      customerToken,
      "Payment Verified ✅",
      "Your booking fee has been verified. The professional will be in touch soon.",
      { type: "fee_verified", jobId, role: "customer" }
    );
    await sendNotification(
      professionalToken,
      "Payment Received 💰",
      "The customer's booking fee has been verified. Proceed to the job.",
      { type: "payment_received", jobId, role: "professional" }
    );
  }

  // ── 2d. Quote submitted by professional → notify customer
  if (quoteChanged && after.quote && !before.quote) {
    await sendNotification(
      customerToken,
      "Quote Received 📋",
      `Your professional has submitted a quote. Tap to review.`,
      { type: "quote_received", jobId, role: "customer" }
    );
  }

  // ── 2e. Work started (in_progress) → notify customer
  if (statusChanged && after.status === "in_progress" && before.status === "accepted") {
    await sendNotification(
      customerToken,
      "Work Started 🔧",
      "Your professional has started working on the job.",
      { type: "work_started", jobId, role: "customer" }
    );
  }

  // ── 2f. Work completed by professional → notify customer
  if (statusChanged && after.status === "completed" && before.status === "in_progress") {
    await sendNotification(
      customerToken,
      "Job Completed ✅",
      "Your professional has marked the job as complete. Please rate your experience.",
      { type: "work_completed", jobId, role: "customer" }
    );
  }

  // ── 2g. Job cancelled (by admin or system) → notify customer + professional
  if (statusChanged && after.status === "cancelled") {
    await sendNotification(
      customerToken,
      "Job Cancelled",
      `Your job has been cancelled. Reason: ${after.cancelReason || "Not specified"}`,
      { type: "job_cancelled", jobId, role: "customer" }
    );
    if (professionalToken) {
      await sendNotification(
        professionalToken,
        "Job Cancelled",
        `A job assigned to you has been cancelled by admin.`,
        { type: "job_cancelled", jobId, role: "professional" }
      );
    }
  }

  // ── 2h. Job reassigned → notify new professional
  if (before.professionalId !== after.professionalId && after.professionalId) {
    await sendNotification(
      professionalToken,
      "Job Assigned to You 📌",
      "A job has been reassigned to you by admin. Tap to view details.",
      { type: "job_reassigned", jobId, role: "professional" }
    );
  }

  // ── 2i. Broadcast radius expanded → notify more professionals
  if (broadcastRadiusChanged && after.broadcastRadius > before.broadcastRadius) {
    const trade = after.category || "";
    if (!trade) return;

    const proSnap = await db.collection("users")
      .where("role", "==", "professional")
      .where("trade", "==", trade)
      .where("approvalStatus", "==", "approved")
      .where("isOnline", "==", true)
      .get();

    const proTokens = proSnap.docs.map((d) => d.data().fcmToken).filter(Boolean);
    await sendToMultiple(
      proTokens,
      "New Job Nearby! 🔔",
      `A ${trade} job has expanded its search radius. Tap to view.`,
      { type: "new_job_broadcast", jobId, role: "professional" }
    );
  }

  // ── 2j. Complaint filed → notify admin
  if (complaintChanged && after.hasComplaint === true && !before.hasComplaint) {
    const adminSnap = await db.collection("users")
      .where("role", "==", "admin")
      .get();
    const adminTokens = adminSnap.docs.map((d) => d.data().fcmToken).filter(Boolean);
    await sendToMultiple(
      adminTokens,
      "Complaint Filed ⚠️",
      "A customer has filed a complaint on a job. Please review.",
      { type: "complaint_filed", jobId, role: "admin" }
    );
  }
});

// ─── TRIGGER 3: PROFESSIONAL APPROVED → Notify the professional ────────────

exports.onProfessionalApproved = onDocumentUpdated("users/{uid}", async (event) => {
  const before = event.data.before.data();
  const after = event.data.after.data();

  if (!before || !after) return;
  if (after.role !== "professional") return;

  const approvalChanged = before.approvalStatus !== after.approvalStatus;

  // Approved
  if (approvalChanged && after.approvalStatus === "approved") {
    const token = after.fcmToken;
    await sendNotification(
      token,
      "You're Approved! 🎉",
      "Your Prozy professional account has been approved. Start accepting jobs now.",
      { type: "account_approved", jobId: "", role: "professional" }
    );
  }

  // Revoked
  if (approvalChanged && after.approvalStatus === "revoked") {
    const token = after.fcmToken;
    await sendNotification(
      token,
      "Account Suspended",
      "Your Prozy professional account has been suspended. Contact support for help.",
      { type: "account_revoked", jobId: "", role: "professional" }
    );
  }
});
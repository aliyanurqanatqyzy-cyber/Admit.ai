const admin = require("firebase-admin");
const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const logger = require("firebase-functions/logger");

admin.initializeApp();

const db = admin.firestore();
const messaging = admin.messaging();
const REGION = "europe-west1";
const NOTIFICATIONS_COLLECTION = "notifications";
const USERS_COLLECTION = "users";

exports.syncUpcomingDeadlineNotifications = onSchedule(
  {schedule: "every 60 minutes", timeZone: "Asia/Almaty", region: REGION},
  async () => {
    const now = new Date();
    const horizon = new Date(now.getTime() + 1000 * 60 * 60 * 24 * 3);

    const snapshot = await db
      .collection("deadlines")
      .where("date", ">=", admin.firestore.Timestamp.fromDate(now))
      .where("date", "<=", admin.firestore.Timestamp.fromDate(horizon))
      .get();

    const writes = [];
    snapshot.forEach((doc) => {
      const deadline = doc.data();
      if (!deadline.userId || deadline.completed === true || deadline.isCompleted === true) {
        return;
      }

      const dueDate = timestampToDate(deadline.date);
      const dedupeKey = `deadline_${doc.id}_${dateBucket(dueDate)}`;
      writes.push(createNotificationIfMissing({
        documentId: dedupeKey,
        userId: deadline.userId,
        title: "Upcoming deadline",
        message: `${deadline.title || "Admission task"} is due on ${humanDate(dueDate)}.`,
        type: "deadline",
        targetRoute: "/deadlines",
        payload: {
          deadlineId: doc.id,
          targetRoute: "/deadlines",
        },
      }));
    });

    await Promise.all(writes);
  },
);

exports.syncMissingDocumentNotifications = onSchedule(
  {schedule: "every day 09:00", timeZone: "Asia/Almaty", region: REGION},
  async () => {
    const snapshot = await db.collection("documents").get();
    const grouped = new Map();

    snapshot.forEach((doc) => {
      const data = doc.data();
      const userId = data.userId;
      if (!userId) {
        return;
      }

      const status = String(data.status || "notStarted");
      if (status === "uploaded" || status === "approved") {
        return;
      }

      if (!grouped.has(userId)) {
        grouped.set(userId, []);
      }
      grouped.get(userId).push(data.name || data.documentType || "Document");
    });

    const writes = [];
    grouped.forEach((documents, userId) => {
      if (!documents.length) {
        return;
      }

      const preview = documents.slice(0, 3).join(", ");
      writes.push(createNotificationIfMissing({
        documentId: `documents_${safeId(userId)}_${dateBucket(new Date())}`,
        userId,
        title: "Missing document reminder",
        message: `You still need to prepare ${preview}${documents.length > 3 ? ", and more" : ""}.`,
        type: "document",
        targetRoute: "/tracker",
        payload: {
          targetRoute: "/tracker",
        },
      }));
    });

    await Promise.all(writes);
  },
);

exports.syncRoadmapDueNotifications = onSchedule(
  {schedule: "every 60 minutes", timeZone: "Asia/Almaty", region: REGION},
  async () => {
    const now = new Date();
    const horizon = new Date(now.getTime() + 1000 * 60 * 60 * 24 * 5);

    const snapshot = await db
      .collection("roadmap_steps")
      .where("dueDate", ">=", admin.firestore.Timestamp.fromDate(now))
      .where("dueDate", "<=", admin.firestore.Timestamp.fromDate(horizon))
      .get();

    const writes = [];
    snapshot.forEach((doc) => {
      const step = doc.data();
      if (!step.userId || String(step.status || "notStarted") === "done") {
        return;
      }

      const dueDate = timestampToDate(step.dueDate);
      const dedupeKey = `roadmap_${doc.id}_${dateBucket(dueDate)}`;
      writes.push(createNotificationIfMissing({
        documentId: dedupeKey,
        userId: step.userId,
        title: "Roadmap step is due soon",
        message: `${step.title || "Admission step"} should be completed by ${humanDate(dueDate)}.`,
        type: "roadmap",
        targetRoute: "/roadmap",
        payload: {
          targetRoute: "/roadmap",
          universityId: step.universityId || "",
        },
      }));
    });

    await Promise.all(writes);
  },
);

exports.sendPushForNotification = onDocumentCreated(
  {document: `${NOTIFICATIONS_COLLECTION}/{notificationId}`, region: REGION},
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) {
      return;
    }

    const notification = snapshot.data();
    const notificationId = event.params.notificationId;
    const userId = notification.userId;

    if (!userId) {
      logger.warn("Notification missing userId", {notificationId});
      return;
    }

    const devicesSnapshot = await db
      .collection(USERS_COLLECTION)
      .doc(userId)
      .collection("devices")
      .where("isActive", "==", true)
      .get();

    const deviceDocs = devicesSnapshot.docs.filter((doc) => Boolean(doc.data().token));
    const tokens = deviceDocs.map((doc) => doc.data().token);

    if (!tokens.length) {
      await snapshot.ref.set(
        {
          deliveryState: "no_active_tokens",
          deliveredAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        {merge: true},
      );
      return;
    }

    let successCount = 0;
    let failureCount = 0;
    const invalidDeviceIds = [];

    for (const tokenGroup of chunk(tokens, 500)) {
      const response = await messaging.sendEachForMulticast({
        tokens: tokenGroup,
        notification: {
          title: notification.title || "AdmitPath update",
          body: notification.message || "You have a new admission update.",
        },
        data: buildStringMap({
          notificationId,
          targetRoute: notification.targetRoute || "/notifications",
          ...notification.payload,
        }),
        android: {
          priority: "high",
          notification: {
            channelId: "admitpath_high_priority",
          },
        },
        apns: {
          headers: {
            "apns-priority": "10",
          },
          payload: {
            aps: {
              sound: "default",
            },
          },
        },
      });

      successCount += response.successCount;
      failureCount += response.failureCount;

      response.responses.forEach((item, index) => {
        if (!item.success && shouldDeactivateToken(item.error)) {
          const failedToken = tokenGroup[index];
          const deviceDoc = deviceDocs.find((doc) => doc.data().token === failedToken);
          if (deviceDoc) {
            invalidDeviceIds.push(deviceDoc.id);
          }
        }
      });
    }

    await Promise.all(invalidDeviceIds.map((deviceId) =>
      db
        .collection(USERS_COLLECTION)
        .doc(userId)
        .collection("devices")
        .doc(deviceId)
        .set(
          {
            isActive: false,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          },
          {merge: true},
        )));

    await snapshot.ref.set(
      {
        deliveryState: failureCount === 0 ? "sent" : successCount > 0 ? "partial" : "failed",
        deliveredAt: admin.firestore.FieldValue.serverTimestamp(),
        successCount,
        failureCount,
      },
      {merge: true},
    );
  },
);

async function createNotificationIfMissing({
  documentId,
  userId,
  title,
  message,
  type,
  targetRoute,
  payload,
}) {
  const ref = db.collection(NOTIFICATIONS_COLLECTION).doc(documentId);
  const existing = await ref.get();
  if (existing.exists) {
    return;
  }

  await ref.set({
    userId,
    title,
    message,
    type,
    isRead: false,
    targetRoute,
    payload,
    dedupeKey: documentId,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    deliveryState: "pending",
  });
}

function buildStringMap(input) {
  return Object.entries(input || {}).reduce((result, [key, value]) => {
    if (value === undefined || value === null) {
      return result;
    }
    result[key] = String(value);
    return result;
  }, {});
}

function shouldDeactivateToken(error) {
  const code = error && error.code ? String(error.code) : "";
  return code === "messaging/registration-token-not-registered" ||
    code === "messaging/invalid-registration-token";
}

function timestampToDate(value) {
  if (!value) {
    return new Date();
  }
  if (value.toDate) {
    return value.toDate();
  }
  return new Date(value);
}

function humanDate(value) {
  return value.toLocaleDateString("en-US", {
    month: "short",
    day: "numeric",
    year: "numeric",
  });
}

function dateBucket(value) {
  const date = timestampToDate(value);
  return `${date.getFullYear()}_${date.getMonth() + 1}_${date.getDate()}`;
}

function safeId(value) {
  return String(value || "").replace(/[^a-zA-Z0-9_-]/g, "_");
}

function chunk(items, size) {
  const chunks = [];
  for (let index = 0; index < items.length; index += size) {
    chunks.push(items.slice(index, index + size));
  }
  return chunks;
}

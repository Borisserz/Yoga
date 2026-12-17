const { onCall, onRequest, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const { initializeApp } = require("firebase-admin/app");
const { getAppCheck } = require("firebase-admin/app-check");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore } = require("firebase-admin/firestore");

const { deleteYogaDataForUid } = require("./deleteYogaData");
const { EXPECTED_APP_ID, createYogaAiProxyHandler } = require("./yogaAiProxy");

const yogaOpenRouterApiKey = defineSecret("YOGA_OPENROUTER_API_KEY");

initializeApp();

exports.yogaDeleteUserData = onCall(
  {
    region: "us-central1",
    enforceAppCheck: process.env.ENFORCE_APP_CHECK !== "false",
    maxInstances: 10,
    timeoutSeconds: 30,
  },
  async (request) => {
    const enforceAppCheck = process.env.ENFORCE_APP_CHECK !== "false";
    if (enforceAppCheck) {
      if (request.app?.appId !== EXPECTED_APP_ID) {
        throw new HttpsError("permission-denied", "Invalid application identity.");
      }
    } else if (request.app?.appId && request.app.appId !== EXPECTED_APP_ID) {
      throw new HttpsError("permission-denied", "Invalid application identity.");
    }

    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError(
        "unauthenticated",
        "You must be signed in to delete Yoga data."
      );
    }

    await deleteYogaDataForUid(getFirestore(), uid);
    if (request.auth?.token?.firebase?.sign_in_provider === "anonymous") {
      try {
        await getAuth().deleteUser(uid);
      } catch (err) {
        if (err?.code !== "auth/user-not-found") {
          throw err;
        }
      }
    }
    return { ok: true };
  }
);

exports.yogaAiProxy = onRequest(
  {
    region: "us-central1",
    secrets: [yogaOpenRouterApiKey],
    maxInstances: 20,
    timeoutSeconds: 35,
  },
  createYogaAiProxyHandler({
    db: getFirestore(),
    verifyIdToken: (token) => getAuth().verifyIdToken(token, true),
    verifyAppCheckToken: (token) => getAppCheck().verifyToken(token),
    fetchImpl: fetch,
    apiKeyProvider: () => process.env.YOGA_OPENROUTER_API_KEY,
  })
);

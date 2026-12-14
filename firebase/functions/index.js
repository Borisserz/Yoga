const { onCall, onRequest, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore } = require("firebase-admin/firestore");

const { deleteYogaDataForUid } = require("./deleteYogaData");
const { createYogaAiProxyHandler } = require("./yogaAiProxy");

const deepseekApiKey = defineSecret("DEEPSEEK_API_KEY");

initializeApp();

exports.yogaDeleteUserData = onCall(
  { region: "us-central1" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError(
        "unauthenticated",
        "You must be signed in to delete Yoga data."
      );
    }

    await deleteYogaDataForUid(getFirestore(), uid);
    return { ok: true };
  }
);

exports.yogaAiProxy = onRequest(
  { region: "us-central1", secrets: [deepseekApiKey] },
  createYogaAiProxyHandler({
    db: getFirestore(),
    verifyIdToken: (token) => getAuth().verifyIdToken(token),
    fetchImpl: fetch,
    apiKeyProvider: () => process.env.DEEPSEEK_API_KEY,
  })
);

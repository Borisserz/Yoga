const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");

const { deleteYogaDataForUid } = require("./deleteYogaData");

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

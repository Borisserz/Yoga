async function deleteYogaDataForUid(db, uid) {
  await db.recursiveDelete(db.collection("yoga_users").doc(uid));

  const batch = db.batch();
  batch.delete(db.collection("yoga_leaderboard").doc(uid));
  batch.delete(db.collection("yoga_ai_quota").doc(uid));
  await batch.commit();
}

module.exports = { deleteYogaDataForUid };

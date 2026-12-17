const assert = require("node:assert/strict");
const test = require("node:test");

const { deleteYogaDataForUid } = require("../deleteYogaData");

test("deletes caller's Yoga user, leaderboard, and UID quota documents while leaving device quota intact", async () => {
  const recursiveDeletes = [];
  const directDeletes = [];
  const db = {
    collection(name) {
      return {
        doc(id) {
          return { path: `${name}/${id}` };
        },
      };
    },
    async recursiveDelete(ref) {
      recursiveDeletes.push(ref.path);
    },
    batch() {
      return {
        delete(ref) {
          directDeletes.push(ref.path);
        },
        async commit() {},
      };
    },
  };

  await deleteYogaDataForUid(db, "caller-uid");

  assert.deepEqual(recursiveDeletes, ["yoga_users/caller-uid"]);
  assert.deepEqual(directDeletes, [
    "yoga_leaderboard/caller-uid",
    "yoga_ai_quota/caller-uid",
  ]);
});

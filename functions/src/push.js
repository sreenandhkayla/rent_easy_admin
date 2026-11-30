'use strict';

const { FieldValue } = require('firebase-admin/firestore');
const {
  MULTICAST_LIMIT,
  buildMessage,
  chunk,
  deadTokensByOwner,
  summarize,
} = require('./rules');

const USERS = 'users';
const WRITE_BATCH_LIMIT = 450;
const EMPTY_RESULT = Object.freeze({
  delivered: 0,
  failed: 0,
  failureReasons: {},
  deadTokens: [],
});

async function sendToTokens(messaging, payload, tokens) {
  if (tokens.length === 0) return { ...EMPTY_RESULT, failureReasons: {} };
  const batches = [];
  for (const tokenBatch of chunk(tokens, MULTICAST_LIMIT)) {
    const response = await messaging.sendEachForMulticast(
      buildMessage(payload, tokenBatch),
    );
    batches.push({ tokens: tokenBatch, responses: response.responses });
  }
  return summarize(batches);
}

async function removeDeadTokens(db, deadTokens, tokenOwner) {
  const byOwner = [...deadTokensByOwner(deadTokens, tokenOwner)];
  for (const entries of chunk(byOwner, WRITE_BATCH_LIMIT)) {
    const batch = db.batch();
    for (const [ownerId, tokens] of entries) {
      batch.update(db.collection(USERS).doc(ownerId), {
        fcmTokens: FieldValue.arrayRemove(...tokens),
      });
    }
    await batch.commit();
  }
}

module.exports = { USERS, removeDeadTokens, sendToTokens };

/**
 * End-to-end check against the local emulators. Run from backend/:
 *   npx firebase emulators:exec --only auth,firestore,functions \
 *     "node functions/scripts/emulator-smoke.js"
 */
const assert = require('node:assert/strict');

const PROJECT = 'reefy-app';
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const FUNCTIONS = `http://127.0.0.1:5001/${PROJECT}/europe-west1`;
const FIRESTORE = `http://127.0.0.1:8080/v1/projects/${PROJECT}/databases/(default)/documents`;

async function anonymousUser() {
  const res = await fetch(`${AUTH}/accounts:signUp?key=fake`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ returnSecureToken: true }),
  });
  const body = await res.json();
  return { token: body.idToken, uid: body.localId };
}

async function call(user, name, data) {
  const res = await fetch(`${FUNCTIONS}/${name}`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      authorization: `Bearer ${user.token}`,
    },
    body: JSON.stringify({ data }),
  });
  const body = await res.json();
  if (body.error) return { error: body.error.status };
  return body.result;
}

async function read(user, path) {
  const res = await fetch(`${FIRESTORE}/${path}`, {
    headers: { authorization: `Bearer ${user.token}` },
  });
  return { status: res.status, body: await res.json() };
}

async function write(user, path, fields) {
  const res = await fetch(`${FIRESTORE}/${path}`, {
    method: 'PATCH',
    headers: {
      'content-type': 'application/json',
      authorization: `Bearer ${user.token}`,
    },
    body: JSON.stringify({ fields }),
  });
  return res.status;
}

const report = (score, extra = {}) => ({
  mode: 'endless',
  score,
  durationSeconds: 2,
  objectsSorted: 12,
  perfectSorts: 3,
  bombsDodged: 0,
  bestCombo: 8,
  mistakes: 1,
  ...extra,
});

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function playRound(user, score, extra) {
  const { runId } = await call(user, 'startRun', { mode: extra?.mode ?? 'endless' });
  assert.ok(runId, 'startRun gives a token');
  const result = await call(user, 'submitRun', { runId, report: report(score, extra) });
  await sleep(2100);
  return { runId, result };
}

(async () => {
  const ana = await anonymousUser();
  const bob = await anonymousUser();

  assert.deepEqual(await call({ token: 'nope' }, 'startRun', { mode: 'endless' }), {
    error: 'UNAUTHENTICATED',
  });

  const first = await playRound(ana, 300);
  assert.equal(first.result.accepted, true);
  assert.equal(first.result.best, 300);
  assert.equal(first.result.league.points, 300);
  assert.deepEqual(await call(ana, 'submitRun', { runId: first.runId, report: report(300) }), {
    error: 'ALREADY_EXISTS',
  });

  const fast = await call(ana, 'startRun', { mode: 'endless' });
  assert.deepEqual(await call(ana, 'startRun', { mode: 'endless' }), {
    error: 'RESOURCE_EXHAUSTED',
  });
  const cheat = await call(ana, 'submitRun', {
    runId: fast.runId,
    report: report(999999),
  });
  assert.deepEqual(cheat, { accepted: false, reason: 'score_ceiling' });
  await sleep(2100);

  const second = await playRound(ana, 200);
  assert.equal(second.result.best, 300, 'best keeps the higher score');
  assert.equal(second.result.league.points, 500, 'league sums the week');

  const bobRound = await playRound(bob, 900, { mode: 'daily', dayKey: new Date().toISOString().slice(0, 10) });
  assert.equal(bobRound.result.accepted, true);
  assert.equal(bobRound.result.league.groupId, first.result.league.groupId, 'same group');

  assert.equal((await call(ana, 'setName', { name: 'mierda' })).error, 'INVALID_ARGUMENT');
  assert.deepEqual(await call(ana, 'setName', { name: '  Ana  Pro ' }), { name: 'Ana Pro' });

  // Push address: stored on the player, cleared with null, junk refused.
  const fid = 'cKx9-AbCdEfGhIjKlMnOpQ';
  assert.deepEqual(await call(bob, 'setPushToken', { token: fid, language: 'es' }), { stored: true });
  const bobPush = (await read(bob, `players/${bob.uid}`)).body.fields.push.mapValue.fields;
  assert.equal(bobPush.address.stringValue, fid);
  assert.equal(bobPush.language.stringValue, 'es');
  assert.equal((await call(bob, 'setPushToken', { token: 'x y' })).error, 'INVALID_ARGUMENT');
  assert.deepEqual(await call(ana, 'setPushToken', { token: fid, language: 'en' }), { stored: true });
  assert.deepEqual(await call(ana, 'setPushToken', { token: null }), { stored: false });
  assert.equal((await read(ana, `players/${ana.uid}`)).body.fields.push, undefined);

  // Rules: boards are readable, nothing is writable, players are private.
  const board = await read(ana, 'leaderboards/alltime/entries');
  assert.equal(board.status, 200);
  const names = board.body.documents.map((d) => d.fields.name.stringValue).sort();
  assert.ok(names.includes('Ana Pro'));
  assert.equal(await write(ana, `leaderboards/alltime/entries/${ana.uid}`, { score: { integerValue: '1' } }), 403);
  assert.equal((await read(ana, `players/${bob.uid}`)).status, 403);
  assert.equal((await read(ana, `players/${ana.uid}`)).status, 200);
  assert.equal((await read(ana, 'runs')).status, 403);

  // Cloud save: owner only, and only the expected fields.
  const savePath = `saves/${ana.uid}`;
  const okSave = {
    data: { stringValue: '{"saveVersion":4}' },
    saveVersion: { integerValue: '4' },
    xp: { integerValue: '10' },
    coins: { integerValue: '5' },
    device: { stringValue: 'ios' },
  };
  // REST cannot send serverTimestamp in a PATCH, so updatedAt is refused here;
  // the app writes it with FieldValue.serverTimestamp().
  assert.equal(await write(ana, savePath, okSave), 403);
  assert.equal(await write(bob, savePath, okSave), 403);

  // Carl plays and then leaves the leagues: he gets his result but no seat
  // next week.
  const carl = await anonymousUser();
  assert.equal((await playRound(carl, 100)).result.accepted, true);
  assert.deepEqual(await call(carl, 'leaveLeagues', {}), { left: true, freed: false });

  // Close this week as the Monday job closes the last one, so the check runs
  // on any day.
  process.env.GCLOUD_PROJECT = PROJECT;
  require('../lib/src/index.js');
  const { getFirestore } = require('firebase-admin/firestore');
  const { closeLeagueWeek } = require('../lib/src/week_close.js');
  const { weekKey, weekEnd } = require('../lib/src/rules/calendar.js');
  const now = new Date();
  const nextWeek = weekKey(weekEnd(now));
  const closed = await closeLeagueWeek(getFirestore(), weekKey(now), nextWeek);
  assert.equal(closed.seated, 2, 'Ana and Bob carried over, Carl not');
  assert.deepEqual(await closeLeagueWeek(getFirestore(), weekKey(now), nextWeek), {
    groups: 0,
    seated: 0,
  }, 'a second run changes nothing');

  const week = weekKey(now);
  const bobResult = await read(bob, `players/${bob.uid}/leagueResults/${week}`);
  assert.equal(bobResult.status, 200);
  assert.equal(bobResult.body.fields.rank.integerValue, '1');
  assert.equal(bobResult.body.fields.outcome.stringValue, 'up');
  const claim = await call(bob, 'claimLeagueResult', { week });
  assert.equal(claim.coins, 550);
  assert.deepEqual(await call(bob, 'claimLeagueResult', { week }), { coins: 0 });
  const bobPlayer = await read(bob, `players/${bob.uid}`);
  assert.equal(bobPlayer.body.fields.division.integerValue, '1');
  const bobSeat = bobPlayer.body.fields.league.mapValue.fields;
  assert.equal(bobSeat.week.stringValue, nextWeek, 'Bob starts next week already in');
  assert.equal(bobSeat.division.integerValue, '1', 'in the division he earned');
  const bobMember = await read(
    bob,
    `leagues/${nextWeek}/groups/${bobSeat.groupId.stringValue}/members/${bob.uid}`,
  );
  assert.equal(bobMember.status, 200);
  assert.equal(bobMember.body.fields.points.integerValue, '0');
  const anaSeat = (await read(ana, `players/${ana.uid}`)).body.fields.league.mapValue.fields;
  assert.equal(anaSeat.week.stringValue, nextWeek);
  assert.equal(anaSeat.division.integerValue, '0');
  const carlPlayer = (await read(carl, `players/${carl.uid}`)).body.fields;
  assert.equal(carlPlayer.league.mapValue.fields.week.stringValue, week, 'Carl keeps only last week');
  assert.equal(carlPlayer.leagueAuto.booleanValue, false);

  assert.deepEqual(await call(ana, 'deleteAccount', {}), { deleted: true });
  const after = await read(bob, 'leaderboards/alltime/entries');
  assert.ok(after.body.documents.every((d) => d.fields.uid.stringValue !== ana.uid));

  console.log('emulator smoke test passed');
})().catch((error) => {
  console.error(error);
  process.exit(1);
});

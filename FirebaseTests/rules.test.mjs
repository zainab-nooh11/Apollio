import { test, before, after, beforeEach } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import 'firebase/compat/firestore';
import { getCountFromServer } from 'firebase/firestore';

const FV = firebase.firestore.FieldValue;
const TS = firebase.firestore.Timestamp;
let env;
const db = (uid) => (uid ? env.authenticatedContext(uid, { email: `${uid}@test.com`, firebase: { sign_in_provider: 'password' } }) : env.unauthenticatedContext()).firestore();

const questions = [{ id: 'q1', type: 'multipleChoice', text: 'Capital of Bahrain?', options: ['Manama', 'Riffa'] }];
const quiz = (owner, visibility, status) => ({ ownerId: owner, ownerName: owner, title: 'Quiz', description: '', categoryId: 'general',
  difficulty: 'easy', secondsPerQuestion: 10, visibility, status, shuffleQuestions: true, shuffleAnswers: true, language: 'en',
  questions, playCount: 0, reportCount: 0 });
const challenge = (extra = {}) => ({ name: 'Ch', hostId: 'alice', hostName: 'Alice', quizId: 'pubQuiz', quizTitle: 'Quiz',
  categoryId: 'general', categoryName: 'General', questionCount: 1, secondsPerQuestion: 10, visibility: 'public',
  maxPlayers: 2, playerCount: 0, status: 'waiting', currentQuestionIndex: -1, answersOpen: false, reportCount: 0, ...extra });
const player = (name) => ({ name, isReady: false, hasLeft: false, joinedAt: FV.serverTimestamp() });

before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-apollio', firestore: { rules: readFileSync('../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 } });
});
after(async () => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    for (const u of ['alice', 'bob', 'carol', 'dave']) await d.doc(`users/${u}`).set({ role: 'player', status: 'active', fullName: u, username: u, reportCount: 0 });
    await d.doc('users/admin').set({ role: 'admin', status: 'active' });
    await d.doc('quizzes/pubQuiz').set(quiz('alice', 'public', 'published'));
    await d.doc('quizzes/pubQuiz/private/answers').set({ answers: { q1: 0 } });
    await d.doc('quizzes/privQuiz').set(quiz('alice', 'private', 'published'));
    await d.doc('quizzes/privQuiz/private/answers').set({ answers: { q1: 0 } });
    await d.doc('quizzes/draftQuiz').set(quiz('alice', 'public', 'draft'));
    await d.doc('quizzes/draftQuiz/private/answers').set({ answers: { q1: 0 } });
    await d.doc('challenges/ch1').set(challenge());
    await d.doc('challenges/chPrivate').set(challenge({ visibility: 'private' }));
    // A live challenge with bob and carol, question 0 open now.
    await d.doc('challenges/live').set(challenge({ status: 'live', playerCount: 2, currentQuestionIndex: 0, answersOpen: true,
      currentQuestion: { text: 'Capital of Bahrain?', options: ['Manama', 'Riffa'], type: 'multipleChoice' }, questionStartedAt: TS.now() }));
    await d.doc('challenges/live/players/bob').set({ name: 'bob', isReady: true, hasLeft: false });
    await d.doc('challenges/live/players/carol').set({ name: 'carol', isReady: true, hasLeft: false });
    await d.doc('challenges/live/answers/0_carol').set({ playerId: 'carol', questionIndex: 0, selectedIndex: 1, answeredAt: TS.now() });
    // Same, but the question started 60 s ago with a 10 s limit.
    await d.doc('challenges/late').set(challenge({ status: 'live', playerCount: 1, currentQuestionIndex: 0, answersOpen: true,
      questionStartedAt: TS.fromMillis(Date.now() - 60000) }));
    await d.doc('challenges/late/players/bob').set({ name: 'bob', isReady: true, hasLeft: false });
  });
});

const join = (uid, id = 'ch1', delta = 1) => {
  const d = db(uid); const b = d.batch();
  b.set(d.doc(`challenges/${id}/players/${uid}`), player(uid));
  if (delta) b.update(d.doc(`challenges/${id}`), { playerCount: FV.increment(delta) });
  return b.commit();
};
const answer = (uid, id = 'live', q = 0, selectedIndex = 0) =>
  db(uid).doc(`challenges/${id}/answers/${q}_${uid}`).set({ playerId: uid, questionIndex: q, selectedIndex, answeredAt: FV.serverTimestamp() });

// ── Quizzes and answer protection
test('quiz: signed-out users cannot read a quiz', () => assertFails(db(null).doc('quizzes/pubQuiz').get()));
test('quiz: a player reads a published quiz, which has no correctIndex', async () => {
  const s = await assertSucceeds(db('bob').doc('quizzes/pubQuiz').get());
  if ('correctIndex' in s.data().questions[0]) throw new Error('correctIndex leaked');
});
test('answers: owner reads own answer key', () => assertSucceeds(db('alice').doc('quizzes/privQuiz/private/answers').get()));
test('answers: admin reads any answer key', () => assertSucceeds(db('admin').doc('quizzes/privQuiz/private/answers').get()));
test('answers: player cannot read a private quiz answer key', () => assertFails(db('bob').doc('quizzes/privQuiz/private/answers').get()));
test('answers: player cannot read a draft quiz answer key', () => assertFails(db('bob').doc('quizzes/draftQuiz/private/answers').get()));
test('answers: player CAN read a public published key (needed to host it — known limit)', () => assertSucceeds(db('bob').doc('quizzes/pubQuiz/private/answers').get()));
test('answers: player cannot change someone else\'s answer key', () => assertFails(db('bob').doc('quizzes/pubQuiz/private/answers').set({ answers: { q1: 1 } })));
test('answers: owner creates quiz and answer key in one batch', () => {
  const d = db('alice'); const b = d.batch();
  b.set(d.doc('quizzes/newQuiz'), { ...quiz('alice', 'public', 'draft'), createdAt: FV.serverTimestamp() });
  b.set(d.doc('quizzes/newQuiz/private/answers'), { answers: { q1: 1 } });
  return assertSucceeds(b.commit());
});
test('answers: owner deletes quiz and answer key together', () => {
  const d = db('alice'); const b = d.batch();
  b.delete(d.doc('quizzes/pubQuiz')); b.delete(d.doc('quizzes/pubQuiz/private/answers'));
  return assertSucceeds(b.commit());
});

// ── Users
test('users: player cannot read another profile', () => assertFails(db('bob').doc('users/alice').get()));
test('users: admin reads any profile', () => assertSucceeds(db('admin').doc('users/alice').get()));
test('users: player cannot make themselves admin', () => assertFails(db('bob').doc('users/bob').update({ role: 'admin' })));

// ── Profile (Feature 10)
const count = (uid, collection, field, owner) =>
  getCountFromServer(db(uid).collection(collection).where(field, '==', owner)._delegate);
test('profile: player counts their own quizzes, drafts included', async () => {
  const s = await assertSucceeds(count('alice', 'quizzes', 'ownerId', 'alice'));
  if (s.data().count !== 3) throw new Error(`expected 3, got ${s.data().count}`);
});
test('profile: player counts the challenges they host', async () => {
  const s = await assertSucceeds(count('alice', 'challenges', 'hostId', 'alice'));
  if (s.data().count !== 4) throw new Error(`expected 4, got ${s.data().count}`);
});
test('profile: player cannot count someone else\'s quizzes', () => assertFails(count('bob', 'quizzes', 'ownerId', 'alice')));
// The same writes as FirestoreUserService.updateProfile: reserve the new username, save, release the old one.
const rename = async (uid, to, { from = uid, release = true, reserve = true } = {}) => {
  await seed(`usernames/${from}`, { uid });
  const d = db(uid); const b = d.batch();
  if (reserve) b.set(d.doc(`usernames/${to}`), { uid });
  b.set(d.doc(`users/${uid}`), { fullName: 'New Name', username: to }, { merge: true });
  if (release) b.delete(d.doc(`usernames/${from}`));
  return b.commit();
};
test('profile: player changes name and username, and the old username is free again', async () => {
  await assertSucceeds(rename('bob', 'bob.new_1'));
  await assertSucceeds(db('carol').doc('usernames/bob').set({ uid: 'carol' }));
});
test('profile: player changes only the name', async () => {
  await seed('usernames/bob', { uid: 'bob' });
  await assertSucceeds(db('bob').doc('users/bob').update({ fullName: 'Bob B' }));
});
test('profile: a taken username is rejected', async () => {
  await seed('usernames/carol', { uid: 'carol' });
  await assertFails(rename('bob', 'carol'));
});
test('profile: a username must be reserved', () => assertFails(rename('bob', 'bobby', { reserve: false })));
test('profile: usernames with capitals, spaces or under 3 characters are rejected', async () => {
  for (const name of ['Bobby', 'bob by', 'bo']) await assertFails(rename('bob', name));
});
test('profile: player cannot release someone else\'s username', async () => {
  await seed('usernames/carol', { uid: 'carol' });
  await assertFails(db('bob').doc('usernames/carol').delete());
});
test('profile: player cannot change another profile, or their own XP, level or streak', async () => {
  await seed('usernames/bob', { uid: 'bob' });
test('profile: a name over 50 characters or empty is rejected', async () => {
  await seed('usernames/bob', { uid: 'bob' });
  for (const fullName of ['', 'x'.repeat(51)]) await assertFails(db('bob').doc('users/bob').update({ fullName }));
});
// The same writes as after a rename: the name copied into the player's quizzes and challenges.
test('rename: owner updates the name copied into their quizzes and challenges, in any status', async () => {
  await seed('challenges/done', challenge({ status: 'completed', playerCount: 2, results: {} }));
  const d = db('alice'); const b = d.batch();
  for (const q of ['pubQuiz', 'privQuiz', 'draftQuiz']) b.update(d.doc(`quizzes/${q}`), { ownerName: 'New Name' });
  for (const c of ['ch1', 'chPrivate', 'live', 'late', 'done']) b.update(d.doc(`challenges/${c}`), { hostName: 'New Name' });
  await assertSucceeds(b.commit());
});
test('rename: nobody else can change those names', async () => {
  await assertFails(db('bob').doc('quizzes/pubQuiz').update({ ownerName: 'x' }));
  await assertFails(db('bob').doc('challenges/ch1').update({ hostName: 'x' }));
});

// ── Profile picture
const bytes = (size) => firebase.firestore.Blob.fromUint8Array(new Uint8Array(size));
test('photo: owner saves, replaces and removes a small picture', async () => {
  const me = db('bob').doc('users/bob');
  await assertSucceeds(me.update({ photo: bytes(20000) }));
  await assertSucceeds(me.update({ photo: bytes(60000) }));
  await assertSucceeds(me.update({ photo: FV.delete() }));
});
test('photo: a large picture or text is rejected', async () => {
  await assertFails(db('bob').doc('users/bob').update({ photo: bytes(60001) }));
  await assertFails(db('bob').doc('users/bob').update({ photo: 'https://example.com/a.jpg' }));
});
test('photo: another player\'s picture cannot be changed', () => assertFails(db('bob').doc('users/carol').update({ photo: bytes(10) })));
test('photo: cannot be combined with an XP change', () => assertFails(db('bob').doc('users/bob').update({ photo: bytes(10), xp: 5 })));

// ── Progress: XP, level, streak and history (users/{uid}/plays)
const DAY = 86400000;
const bahrainDay = (ms) => Math.floor((ms + 3 * 3600000) / DAY);
const at = (iso) => TS.fromMillis(Date.parse(iso));
const result = (extra = {}) => ({ name: 'bob', score: 900, correctCount: 1, totalSeconds: 5, rank: 1, xpEarned: 35, ...extra });
const finish = async (id, { endedAt = at('2026-12-20T12:00:00Z'), bob = {}, status = 'completed' } = {}) => {
  await seed(`challenges/${id}`, challenge({ status, playerCount: 2, endedAt, playerIds: ['bob', 'carol'],
    results: { bob: result(bob), carol: result({ name: 'carol', score: 0, correctCount: 0, rank: 2, xpEarned: 10 }) } }));
  for (const u of ['bob', 'carol']) await seed(`challenges/${id}/players/${u}`, { name: u, isReady: true, hasLeft: false });
};
const starting = { xp: 0, level: 1, streak: 0, stats: { challengesWon: 0, challengesCreated: 0, quizzesCreated: 0 } };
const newPlayer = (uid = 'bob', extra = {}) => seed(`users/${uid}`, { role: 'player', status: 'active', fullName: uid, username: uid, reportCount: 0, ...starting, ...extra });
// The same writes as FirestoreProgressService: the history entry and the new totals together.
const claim = async (uid, id, { play = {}, user = {} } = {}) => {
  let me; let c;
  await env.withSecurityRulesDisabled(async (ctx) => {
    me = (await ctx.firestore().doc(`users/${uid}`).get()).data();
    c = (await ctx.firestore().doc(`challenges/${id}`).get()).data();
  });
  const r = c.results?.[uid] ?? result({ rank: 2 });
  const day = bahrainDay(c.endedAt.toMillis()); const last = me.lastPlayedDay ?? 0;
  const streak = day <= last ? me.streak : day === last + 1 ? me.streak + 1 : 1;
  const xp = me.xp + r.xpEarned;
  const d = db(uid); const b = d.batch();
  b.set(d.doc(`users/${uid}/plays/${id}`), { name: c.name, categoryName: c.categoryName, score: r.score, correctCount: r.correctCount,
    questionCount: c.questionCount, rank: r.rank, playerCount: 2, xpEarned: r.xpEarned, playedAt: c.endedAt, ...play });
  b.update(d.doc(`users/${uid}`), { xp, level: Math.floor(xp / 100) + 1, streak, longestStreak: Math.max(me.longestStreak ?? 0, streak),
    lastPlayedDay: Math.max(last, day), lastPlayId: id, challengesPlayed: (me.challengesPlayed ?? 0) + 1,
    'stats.challengesWon': me.stats.challengesWon + (r.rank === 1 && r.score > 0 ? 1 : 0), ...user });
  return b.commit();
};
const me = async (uid = 'bob') => { let d; await env.withSecurityRulesDisabled(async (ctx) => { d = (await ctx.firestore().doc(`users/${uid}`).get()).data(); }); return d; };
const expectMe = async (expected) => { const d = await me(); for (const [k, v] of Object.entries(expected)) if (d[k] !== v) throw new Error(`${k}: expected ${v}, got ${d[k]}`); };

test('progress: winner claims XP, a win, a streak and a history entry', async () => {
  await newPlayer(); await finish('g1');
  await assertSucceeds(claim('bob', 'g1'));
  await expectMe({ xp: 35, level: 1, streak: 1, longestStreak: 1, challengesPlayed: 1 });
  if ((await me()).stats.challengesWon !== 1) throw new Error('win not counted');
});
test('progress: reaching 100 XP gives level 2', async () => {
  await newPlayer('bob', { xp: 65 }); await finish('g1');
  await assertSucceeds(claim('bob', 'g1'));
  await expectMe({ xp: 100, level: 2 });
});
test('progress: a claim corrects a saved level that is behind the XP', async () => {
  await newPlayer('bob', { xp: 200, level: 1 }); await finish('g1');
  await assertSucceeds(claim('bob', 'g1'));
  await expectMe({ xp: 235, level: 3 });
});
test('progress: the same challenge cannot be claimed twice', async () => {
  await newPlayer(); await finish('g1');
  await assertSucceeds(claim('bob', 'g1'));
  await assertFails(claim('bob', 'g1'));
});
test('progress: streak grows daily in Bahrain time, stays on the same day and restarts after a gap', async () => {
  await newPlayer();
  await finish('g1', { endedAt: at('2026-12-20T20:30:00Z') });   // 20 Dec, 23:30 in Bahrain
  await finish('g2', { endedAt: at('2026-12-20T21:30:00Z') });   // 21 Dec, 00:30 in Bahrain
  await finish('g3', { endedAt: at('2026-12-21T15:00:00Z') });
  await finish('g4', { endedAt: at('2026-12-24T15:00:00Z') });
  for (const [id, streak] of [['g1', 1], ['g2', 2], ['g3', 2], ['g4', 1]]) {
    await assertSucceeds(claim('bob', id));
    await expectMe({ streak });
  }
  await expectMe({ longestStreak: 2, challengesPlayed: 4 });
});
test('progress: an older result claimed late keeps the streak', async () => {
  await newPlayer();
  await finish('new'); await finish('old', { endedAt: at('2026-12-10T12:00:00Z') });
  await assertSucceeds(claim('bob', 'new'));
  await assertSucceeds(claim('bob', 'old'));
  await expectMe({ streak: 1, challengesPlayed: 2, lastPlayedDay: bahrainDay(Date.parse('2026-12-20T12:00:00Z')) });
});
test('progress: invented totals are rejected', async () => {
  await newPlayer(); await finish('g1');
  for (const user of [{ xp: 500, level: 6 }, { level: 9 }, { streak: 7 }, { longestStreak: 7 }, { challengesPlayed: 5 },
    { 'stats.challengesWon': 5 }, { 'stats.quizzesCreated': 3 }, { role: 'admin' }, { lastPlayedDay: 1 }]) {
    await assertFails(claim('bob', 'g1', { user }));
  }
});
test('progress: a history entry that differs from the results is rejected', async () => {
  await newPlayer(); await finish('g1');
  for (const play of [{ score: 9999 }, { rank: 2 }, { xpEarned: 80 }, { name: 'Other' }, { playedAt: TS.now() }, { extra: 1 }]) {
    await assertFails(claim('bob', 'g1', { play }));
  }
});
test('progress: last place or a score of 0 is not a win', async () => {
  await newPlayer(); await finish('g1', { bob: { score: 0, correctCount: 0, xpEarned: 10 } });
  await assertFails(claim('bob', 'g1', { user: { 'stats.challengesWon': 1 } }));
  await assertSucceeds(claim('bob', 'g1'));
});
test('progress: nothing to claim before the challenge is completed, or from one you did not play', async () => {
  await newPlayer(); await newPlayer('dave');
  await finish('live1', { status: 'live' }); await finish('g1');
  await assertFails(claim('bob', 'live1'));
  await assertFails(claim('dave', 'g1'));
});
test('progress: a result above the maximum XP is rejected, even if the host wrote it', async () => {
  await newPlayer(); await finish('g1', { bob: { xpEarned: 81 } });
  await assertFails(claim('bob', 'g1'));
});
test('progress: XP needs a history entry, and a history entry needs the XP update', async () => {
  await newPlayer(); await finish('g1');
  await assertFails(db('bob').doc('users/bob').update({ xp: 35, lastPlayId: 'g1' }));
  await assertFails(db('bob').doc('users/bob/plays/g1').set({ name: 'Ch', categoryName: 'General', score: 900, correctCount: 1,
    questionCount: 1, rank: 1, playerCount: 2, xpEarned: 35, playedAt: at('2026-12-20T12:00:00Z') }));
});
test('progress: history is private and cannot be edited or deleted, except with the account', async () => {
  await newPlayer(); await seed('usernames/bob', { uid: 'bob' }); await finish('g1');
  await assertSucceeds(claim('bob', 'g1'));
  await assertSucceeds(db('bob').collection('users/bob/plays').orderBy('playedAt', 'desc').limit(50).get());
  await assertFails(db('carol').collection('users/bob/plays').get());
  await assertFails(db('bob').doc('users/bob/plays/g1').update({ score: 1 }));
  await assertFails(db('bob').doc('users/bob/plays/g1').delete());
  const d = db('bob'); const b = d.batch();
  b.delete(d.doc('users/bob')); b.delete(d.doc('usernames/bob')); b.delete(d.doc('users/bob/plays/g1'));
  await assertSucceeds(b.commit());
});
test('progress: a player lists the finished challenges they played, including private ones', async () => {
  await finish('g1'); await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('challenges/g1').update({ visibility: 'private' }));
  const mine = (uid, who) => db(uid).collection('challenges').where('playerIds', 'array-contains', who).get();
  const s = await assertSucceeds(mine('bob', 'bob'));
  if (s.size !== 1) throw new Error(`expected 1, got ${s.size}`);
  await assertFails(mine('dave', 'bob'));
});
test('progress: a new challenge cannot start with results or players filled in', async () => {
  for (const extra of [{ results: { bob: result() } }, { playerIds: ['bob'] }, { standings: {} }, { readyAtStart: ['bob', 'carol'] }]) {
    await assertFails(db('alice').doc('challenges/new').set(challenge({ status: 'draft', ...extra })));
  }
  await assertSucceeds(db('alice').doc('challenges/new').set(challenge({ status: 'draft' })));
});
test('progress: the host saves who played only while completing the challenge', async () => {
  await assertSucceeds(db('alice').doc('challenges/live').update({ status: 'completed', answersOpen: false, endedAt: FV.serverTimestamp(),
    results: { bob: result() }, playerIds: ['bob'] }));
  await assertFails(db('alice').doc('challenges/live').update({ playerIds: ['bob', 'dave'] }));
});
  await assertFails(db('bob').doc('users/carol').update({ fullName: 'x' }));
  for (const field of ['xp', 'level', 'streak']) await assertFails(db('bob').doc('users/bob').update({ [field]: 99 }));
});

// ── Creating challenges
test('create: player hosts a public published quiz', () => assertSucceeds(db('bob').doc('challenges/new').set(challenge({ hostId: 'bob', status: 'draft' }))));
test('create: cannot host someone else\'s private quiz', () => assertFails(db('bob').doc('challenges/new').set(challenge({ hostId: 'bob', quizId: 'privQuiz' }))));
test('create: cannot host a draft quiz', () => assertFails(db('alice').doc('challenges/new').set(challenge({ quizId: 'draftQuiz' }))));
test('create: 50 players allowed', () => assertSucceeds(db('alice').doc('challenges/new').set(challenge({ maxPlayers: 50 }))));
test('create: 51 players rejected', () => assertFails(db('alice').doc('challenges/new').set(challenge({ maxPlayers: 51 }))));
test('create: 1 player rejected', () => assertFails(db('alice').doc('challenges/new').set(challenge({ maxPlayers: 1 }))));
test('create: cannot copy the question list into a challenge', () => assertFails(db('alice').doc('challenges/new').set(challenge({ questions }))));
test('create: cannot host for someone else', () => assertFails(db('bob').doc('challenges/new').set(challenge())));

// ── Discover and privacy
test('list: public challenges query works', () => assertSucceeds(db('bob').collection('challenges').where('visibility', '==', 'public').where('status', 'in', ['waiting', 'live']).get()));
test('list: unfiltered query (would include private) rejected', () => assertFails(db('bob').collection('challenges').get()));
test('get: a private challenge opens by ID (after the join code)', () => assertSucceeds(db('bob').doc('challenges/chPrivate').get()));

// ── Joining and player limit
test('join: player joins with playerCount + 1', () => assertSucceeds(join('bob')));
test('join: playerCount + 1 without a player document rejected', () => assertFails(db('bob').doc('challenges/ch1').update({ playerCount: FV.increment(1) })));
test('join: player document without playerCount + 1 rejected', () => assertFails(join('bob', 'ch1', 0)));
test('join: the host cannot join their own challenge', () => assertFails(join('alice')));
test('join: a full challenge rejects the next player', async () => {
  await assertSucceeds(join('bob')); await assertSucceeds(join('carol'));
  await assertFails(join('dave'));
});
test('join: cannot join a live challenge', () => assertFails(join('dave', 'live')));
test('leave: delete player document with playerCount - 1', async () => {
  await assertSucceeds(join('bob'));
  const d = db('bob'); const b = d.batch();
  b.delete(d.doc('challenges/ch1/players/bob')); b.update(d.doc('challenges/ch1'), { playerCount: FV.increment(-1) });
  await assertSucceeds(b.commit());
});
test('ready: player marks themselves ready', async () => {
  await assertSucceeds(join('bob'));
  await assertSucceeds(db('bob').doc('challenges/ch1/players/bob').update({ isReady: true }));
});
test('ready: cannot mark another player ready', async () => {
  await assertSucceeds(join('bob'));
  await assertFails(db('carol').doc('challenges/ch1/players/bob').update({ isReady: true }));
});

// ── Live questions and answers
test('host: cannot put correctIndex in the current question', () => assertFails(db('alice').doc('challenges/live').update({ currentQuestion: { text: 'x', options: ['a', 'b'], type: 'multipleChoice', correctIndex: 0 } })));
test('host: cannot reveal the answer while answers are open', () => assertFails(db('alice').doc('challenges/live').update({ revealedAnswerIndex: 0 })));
test('host: closes the question and reveals the answer', () => assertSucceeds(db('alice').doc('challenges/live').update({ answersOpen: false, revealedAnswerIndex: 0 })));
test('host: opens the next question', () => assertSucceeds(db('alice').doc('challenges/live').update({ currentQuestionIndex: 1, answersOpen: true, revealedAnswerIndex: null,
  currentQuestion: { text: 'Next?', options: ['True', 'False'], type: 'trueFalse' }, questionStartedAt: FV.serverTimestamp() })));
test('host: writes final results once', () => assertSucceeds(db('alice').doc('challenges/live').update({ status: 'completed', answersOpen: false,
  results: { bob: { name: 'bob', score: 900, correctCount: 1, totalSeconds: 3, rank: 1, xpEarned: 50 } } })));
test('player: cannot write results or scores', () => assertFails(db('bob').doc('challenges/live').update({ results: { bob: { score: 9999 } } })));
test('player: cannot change challenge status', () => assertFails(db('bob').doc('challenges/live').update({ status: 'completed' })));
test('answer: player answers the open question', () => assertSucceeds(answer('bob')));
test('answer: time ran out (selectedIndex null) accepted', () => assertSucceeds(answer('bob', 'live', 0, null)));
test('answer: cannot answer twice / change an answer', async () => {
  await assertSucceeds(answer('bob'));
  await assertFails(answer('bob', 'live', 0, 1));
});
test('answer: cannot answer another question', () => assertFails(answer('bob', 'live', 1)));
test('answer: out-of-range option rejected', () => assertFails(answer('bob', 'live', 0, 5)));
test('answer: non-player cannot answer', () => assertFails(answer('dave')));
test('answer: cannot answer for someone else', () => assertFails(db('bob').doc('challenges/live/answers/0_dave').set({ playerId: 'dave', questionIndex: 0, selectedIndex: 0, answeredAt: FV.serverTimestamp() })));
test('answer: rejected after the countdown ends', () => assertFails(answer('bob', 'late')));
test('answer: rejected after the host closes the question', async () => {
  await assertSucceeds(db('alice').doc('challenges/live').update({ answersOpen: false, revealedAnswerIndex: 0 }));
  await assertFails(answer('bob'));
});
test('answer: player cannot read another player\'s answer', () => assertFails(db('bob').doc('challenges/live/answers/0_carol').get()));
test('answer: host lists all answers for a question', () => assertSucceeds(db('alice').collection('challenges/live/answers').where('questionIndex', '==', 0).get()));
test('leave live: player sets hasLeft', () => assertSucceeds(db('bob').doc('challenges/live/players/bob').update({ hasLeft: true })));

// ── Live game (Feature 4): standings after each question, ending, leaving
const standings = { bob: { name: 'bob', score: 900, correctCount: 1, answeredCount: 1, totalSeconds: 2, rank: 1, lastPoints: 900, lastOutcome: 'correct', hasLeft: false } };
const reveal = (uid, extra = {}) => db(uid).doc('challenges/live').update({ answersOpen: false, revealedAnswerIndex: 0, standings, lastScoredQuestionIndex: 0, ...extra });
test('live: host closes, reveals and saves the standings after a question', () => assertSucceeds(reveal('alice')));
test('live: player cannot write standings', () => assertFails(db('bob').doc('challenges/live').update({ standings })));
test('live: host cannot reveal while answers are still open', () => assertFails(db('alice').doc('challenges/live').update({ revealedAnswerIndex: 0, standings, lastScoredQuestionIndex: 0 })));
test('live: lastScoredQuestionIndex cannot go backwards', async () => {
  await assertSucceeds(reveal('alice'));
  await assertFails(db('alice').doc('challenges/live').update({ lastScoredQuestionIndex: -1 }));
});
test('live: standings cannot be written before the challenge is live', () => assertFails(db('alice').doc('challenges/ch1').update({ standings })));
test('live: final results cannot be changed after completion', async () => {
  await assertSucceeds(db('alice').doc('challenges/live').update({ status: 'completed', answersOpen: false,
    results: { bob: { name: 'bob', score: 900, correctCount: 1, totalSeconds: 3, rank: 1, xpEarned: 50 } } }));
  await assertFails(db('alice').doc('challenges/live').update({ results: { bob: { name: 'bob', score: 9999, correctCount: 1, totalSeconds: 3, rank: 1, xpEarned: 50 } } }));
});
test('live: completed challenge cannot go back to live', async () => {
  await assertSucceeds(db('alice').doc('challenges/live').update({ status: 'completed', answersOpen: false }));
  await assertFails(db('alice').doc('challenges/live').update({ status: 'live' }));
});
test('live: a player who left cannot answer', async () => {
  await assertSucceeds(db('bob').doc('challenges/live/players/bob').update({ hasLeft: true }));
  await assertFails(answer('bob'));
});
test('live: player cannot mark another player as left', () => assertFails(db('carol').doc('challenges/live/players/bob').update({ hasLeft: true })));
test('live: player cannot undo leaving', async () => {
  await assertSucceeds(db('bob').doc('challenges/live/players/bob').update({ hasLeft: true }));
  await assertFails(db('bob').doc('challenges/live/players/bob').update({ hasLeft: false }));
});
test('live: players read the standings in the challenge', () => assertSucceeds(db('bob').doc('challenges/live').get()));

// ── Challenge setup (Feature 2): drafts, settings, opening the lobby
const seed = (path, data) => env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc(path).set(data));
const draft = (extra = {}) => seed('challenges/draft1', challenge({ status: 'draft', ...extra }));
// ── Rankings
const rankedBob = (extra = {}) => seed('users/bob', { role: 'player', status: 'active', fullName: 'bob', username: 'bob', level: 1, ...extra });
const entry = (uid, data) => db(uid).doc('rankings/bob').set(data);
test('rankings: a player publishes and updates their own name and XP', async () => {
  await rankedBob({ xp: 60 });
  await assertSucceeds(entry('bob', { name: 'bob', xp: 60 }));
  await rankedBob({ xp: 120, level: 2 });
  await assertSucceeds(entry('bob', { name: 'bob', xp: 120 }));
});
test('rankings: XP or a name that differs from the profile is rejected', async () => {
  await rankedBob({ xp: 60 });
  await assertFails(entry('bob', { name: 'bob', xp: 9999 }));
  await assertFails(entry('bob', { name: 'Someone', xp: 60 }));
  await assertFails(entry('bob', { name: 'bob', xp: 60, email: 'bob@test.com' }));
  await assertFails(entry('bob', { name: 'bob' }));
});
test('rankings: players without XP and admins are not listed', async () => {
  await rankedBob({ xp: 0 });
  await assertFails(entry('bob', { name: 'bob', xp: 0 }));
  await rankedBob({ xp: 60, role: 'admin' });
  await assertFails(entry('bob', { name: 'bob', xp: 60 }));
});
test('rankings: nobody can write or delete another player\'s entry', async () => {
  await rankedBob({ xp: 60 });
  await seed('rankings/bob', { name: 'bob', xp: 60 });
  await assertFails(entry('carol', { name: 'bob', xp: 60 }));
  await assertFails(db('carol').doc('rankings/bob').delete());
});
test('rankings: signed-in players list the top 50 and count who is ahead, signed-out users cannot', async () => {
  await seed('rankings/bob', { name: 'bob', xp: 60 });
  await seed('rankings/carol', { name: 'carol', xp: 90 });
  const top = (uid) => db(uid).collection('rankings').orderBy('xp', 'desc').limit(50).get();
  const s = await assertSucceeds(top('dave'));
  if (s.docs.map((d) => d.id).join() !== 'carol,bob') throw new Error('wrong order');
  const c = await assertSucceeds(getCountFromServer(db('dave').collection('rankings').where('xp', '>', 60)._delegate));
  if (c.data().count !== 1) throw new Error(`expected 1, got ${c.data().count}`);
  await assertFails(top(null));
});
test('rankings: the entry is deleted with the account, even when there is none', async () => {
  for (const listed of [true, false]) {
    await rankedBob({ xp: 60 });
    if (listed) await seed('rankings/bob', { name: 'bob', xp: 60 });
    const d = db('bob'); const b = d.batch();
    b.delete(d.doc('users/bob')); b.delete(d.doc('rankings/bob'));
    await assertSucceeds(b.commit());
  }
});
test('rankings: a suspended player cannot publish, and an admin can delete the entry', async () => {
  await rankedBob({ xp: 60, status: 'suspended' });
  await seed('rankings/bob', { name: 'bob', xp: 50 });
  await assertFails(entry('bob', { name: 'bob', xp: 60 }));
  await assertSucceeds(db('admin').doc('rankings/bob').delete());
});
test('rankings: a profile cannot be deleted while its entry remains', async () => {
  await rankedBob({ xp: 60 });
  await seed('rankings/bob', { name: 'bob', xp: 60 });
  await assertFails(db('bob').doc('users/bob').delete());
});
// The same query as FirestoreProgressService.syncRankingsWithAccountStatus.
const blockedPlayers = (uid) => db(uid).collection('users').where('status', 'in', ['suspended', 'removed']);
test('rankings: a blocked player is taken off, and put back by the admin app when reactivated', async () => {
  for (const status of ['suspended', 'removed']) {
    await rankedBob({ xp: 60 });
    await assertSucceeds(entry('bob', { name: 'bob', xp: 60 }));
    const admin = db('admin'); let stop; let removed; let restored; let failed;
    const takenOff = new Promise((resolve, reject) => { removed = resolve; failed = reject; });
    const putBack = new Promise((resolve, reject) => { restored = resolve; const f = failed; failed = (e) => { f(e); reject(e); }; });
    putBack.catch(() => {});
    stop = blockedPlayers('admin').onSnapshot((s) => s.docChanges().forEach(async (c) => {
      const ranking = admin.doc(`rankings/${c.doc.id}`);
      try {
        if (c.type === 'added') { await ranking.delete(); removed(); }
        if (c.type === 'removed') {
          const profile = (await admin.doc(`users/${c.doc.id}`).get({ source: 'server' })).data();
          await ranking.set({ name: profile.fullName, xp: profile.xp }); restored();
        }
      } catch (e) { failed(e); }
    }), (e) => failed(e));
    await assertSucceeds(admin.doc('users/bob').update({ status, statusReason: 'Spam' }));
    await takenOff;
    if ((await db('carol').doc('rankings/bob').get()).exists) throw new Error('still listed');
    await assertFails(entry('bob', { name: 'bob', xp: 60 }));
    await assertSucceeds(admin.doc('users/bob').update({ status: 'active', statusReason: FV.delete() }));
    await putBack; stop();
    const back = (await db('carol').doc('rankings/bob').get()).data();
    if (back?.xp !== 60 || back?.name !== 'bob') throw new Error('not put back with the same XP');
  }
});
test('rankings: an admin cannot change XP or names, or list a blocked player or an admin', async () => {
  await rankedBob({ xp: 60 });
  await assertFails(entry('admin', { name: 'bob', xp: 9999 }));
  await assertFails(entry('admin', { name: 'Someone', xp: 60 }));
  for (const status of ['suspended', 'removed']) {
    await rankedBob({ xp: 60, status });
    await assertFails(entry('admin', { name: 'bob', xp: 60 }));
  }
  await seed('users/admin', { role: 'admin', status: 'active', fullName: 'admin', xp: 60 });
  await assertFails(db('admin').doc('rankings/admin').set({ name: 'admin', xp: 60 }));
});
test('rankings: players cannot list blocked accounts', () => assertFails(blockedPlayers('bob').get()));

// Opens the lobby like the app: reserve joinCodes/{code} and update the challenge in one transaction.
const openLobby = (uid, id, code, extra = {}) => {
  const d = db(uid);
  return d.runTransaction(async (t) => {
    await t.get(d.doc(`joinCodes/${code}`));
    t.set(d.doc(`joinCodes/${code}`), { challengeId: id, hostId: uid });
    t.set(d.doc(`challenges/${id}`), { status: 'waiting', joinCode: code, ...extra }, { merge: true });
  });
};

test('setup: host saves a new draft', () => assertSucceeds(db('alice').doc('challenges/new').set(challenge({ status: 'draft', createdAt: FV.serverTimestamp() }))));
test('setup: empty challenge name rejected', () => assertFails(db('alice').doc('challenges/new').set(challenge({ status: 'draft', name: '' }))));
test('setup: challenge name over 50 characters rejected', () => assertFails(db('alice').doc('challenges/new').set(challenge({ status: 'draft', name: 'x'.repeat(51) }))));
test('setup: cannot create a challenge that is already live', () => assertFails(db('alice').doc('challenges/new').set(challenge({ status: 'live' }))));
test('setup: host edits a draft\'s settings', async () => {
  await draft();
  await assertSucceeds(db('alice').doc('challenges/draft1').update({ name: 'Friday Night', visibility: 'private', maxPlayers: 50 }));
});
test('setup: editing a draft to 51 players rejected', async () => {
  await draft();
  await assertFails(db('alice').doc('challenges/draft1').update({ maxPlayers: 51 }));
});
test('setup: another player cannot edit or read someone\'s draft', async () => {
  await draft();
  await assertFails(db('bob').doc('challenges/draft1').update({ name: 'Mine now' }));
  await assertFails(db('bob').doc('challenges/draft1').get());
});
test('setup: host lists their own challenges (drafts included)', async () => {
  await draft();
  await assertSucceeds(db('alice').collection('challenges').where('hostId', '==', 'alice').get());
});
test('setup: listing another host\'s challenges rejected', () => assertFails(db('bob').collection('challenges').where('hostId', '==', 'alice').get()));
test('setup: a draft switches to another quiz the host may use', async () => {
  await draft();
  await assertSucceeds(db('alice').doc('challenges/draft1').update({ quizId: 'privQuiz' }));
});
test('setup: a draft cannot switch to someone else\'s private quiz', async () => {
  await draft({ hostId: 'bob' });
  await assertFails(db('bob').doc('challenges/draft1').update({ quizId: 'privQuiz' }));
});
test('setup: the quiz cannot change once the lobby is open', () => assertFails(db('alice').doc('challenges/ch1').update({ quizId: 'privQuiz' })));
test('lobby: host opens the lobby with a reserved join code', async () => {
  await draft();
  await assertSucceeds(openLobby('alice', 'draft1', '123456'));
});
test('lobby: a new challenge opens straight into the lobby with its code', () => {
  const d = db('alice');
  return assertSucceeds(d.runTransaction(async (t) => {
    await t.get(d.doc('joinCodes/654321'));
    t.set(d.doc('joinCodes/654321'), { challengeId: 'fresh', hostId: 'alice' });
    t.set(d.doc('challenges/fresh'), challenge({ joinCode: '654321' }));
  }));
});
test('lobby: a join code not reserved for the challenge rejected', async () => {
  await draft();
  await seed('joinCodes/111111', { challengeId: 'ch1', hostId: 'alice' });
  await assertFails(db('alice').doc('challenges/draft1').update({ status: 'waiting', joinCode: '111111' }));
});
test('lobby: a code already used by another challenge cannot be taken', async () => {
  await draft();
  await seed('joinCodes/222222', { challengeId: 'ch1', hostId: 'alice' });
  await assertFails(openLobby('alice', 'draft1', '222222'));
});
test('lobby: cannot open the lobby once the quiz is no longer published', async () => {
  await draft({ hostId: 'bob' });
  await seed('quizzes/pubQuiz', quiz('alice', 'public', 'draft'));
  await assertFails(openLobby('bob', 'draft1', '333333'));
});
test('status: a draft cannot skip the lobby and go live', async () => {
  await draft();
  await assertFails(db('alice').doc('challenges/draft1').update({ status: 'live' }));
});
test('status: a completed challenge cannot be reopened', async () => {
  await seed('challenges/done', challenge({ status: 'completed' }));
  await assertFails(db('alice').doc('challenges/done').update({ status: 'waiting' }));
});
test('status: a waiting challenge cannot go back to draft', () => assertFails(db('alice').doc('challenges/ch1').update({ status: 'draft' })));
test('players: host cannot raise playerCount', () => assertFails(db('alice').doc('challenges/ch1').update({ playerCount: 1 })));
test('delete: host deletes an empty draft', async () => {
  await draft();
  await assertSucceeds(db('alice').doc('challenges/draft1').delete());
});
test('delete: host deletes an empty waiting challenge and frees its code', async () => {
  await seed('joinCodes/444444', { challengeId: 'ch1', hostId: 'alice' });
  const d = db('alice'); const b = d.batch();
  b.delete(d.doc('challenges/ch1')); b.delete(d.doc('joinCodes/444444'));
  await assertSucceeds(b.commit());
});
/// Like the app: the challenge with its players, answers and join code in one transaction.
const deleteAll = async (uid, id, related) => {
  const d = db(uid);
  return d.runTransaction(async (t) => {
    await t.get(d.doc(`challenges/${id}`));
    related.forEach((path) => t.delete(d.doc(path)));
    t.delete(d.doc(`challenges/${id}`));
  });
};
const liveDocs = ['challenges/live/players/bob', 'challenges/live/players/carol', 'challenges/live/answers/0_carol', 'joinCodes/555555'];
const isGone = (path) => env.withSecurityRulesDisabled(async (ctx) => {
  if ((await ctx.firestore().doc(path).get()).exists) throw new Error(`${path} was left behind`);
});
test('delete: host deletes a waiting challenge with a joined player and its code', async () => {
  await seed('joinCodes/444444', { challengeId: 'ch1', hostId: 'alice' });
  await join('bob');
  await assertSucceeds(deleteAll('alice', 'ch1', ['challenges/ch1/players/bob', 'joinCodes/444444']));
  for (const path of ['challenges/ch1', 'challenges/ch1/players/bob', 'joinCodes/444444']) await isGone(path);
});
test('delete: host deletes a live challenge with players, answers and code', async () => {
  await seed('joinCodes/555555', { challengeId: 'live', hostId: 'alice' });
  await assertSucceeds(deleteAll('alice', 'live', liveDocs));
  for (const path of ['challenges/live', ...liveDocs]) await isGone(path);
});
test('delete: a full 50-player challenge with 20 answered questions', async () => {
  const paths = [];
  for (let p = 0; p < 50; p++) {
    paths.push(`challenges/live/players/p${p}`);
    for (let q = 0; q < 20; q++) paths.push(`challenges/live/answers/${q}_p${p}`);
  }
  await env.withSecurityRulesDisabled(async (ctx) => {
    for (const path of paths) ctx.firestore().doc(path).set({ name: 'p' });
    await ctx.firestore().waitForPendingWrites();
  });
  await assertSucceeds(deleteAll('alice', 'live', paths));
});
test('delete: host cannot delete players or answers of a live challenge on their own', async () => {
  await assertFails(db('alice').doc('challenges/live/players/bob').delete());
  await assertFails(db('alice').doc('challenges/live/answers/0_carol').delete());
});
test('delete: a player cannot delete the challenge, other players or answers', async () => {
  await assertFails(deleteAll('bob', 'live', []));
  await assertFails(deleteAll('bob', 'live', liveDocs.slice(0, 3)));
  await assertFails(db('carol').doc('challenges/live/answers/0_carol').delete());
});
test('delete: host cannot delete a completed or admin-removed challenge', async () => {
  for (const status of ['completed', 'removed']) {
    await seed(`challenges/${status}`, challenge({ status }));
    await assertFails(db('alice').doc(`challenges/${status}`).delete());
  }
});
for (const id of ['ch1', 'live']) {
  test(`delete: a player following the ${id === 'live' ? 'live' : 'waiting'} challenge is told it's gone, not denied`, async () => {
    if (id === 'ch1') await join('bob');
    let stop;
    const gone = new Promise((resolve, reject) => {
      stop = db('bob').doc(`challenges/${id}`).onSnapshot((s) => { if (!s.exists) resolve(); else ready(); }, reject);
    });
    let ready; const first = new Promise((r) => { ready = r; });
    await first;
    await deleteAll('alice', id, id === 'ch1' ? ['challenges/ch1/players/bob'] : liveDocs.slice(0, 3));
    await gone; stop();
    // Reopening the app later also finds it missing.
    const s = await assertSucceeds(db('bob').doc(`challenges/${id}`).get());
    if (s.exists) throw new Error('still there');
  });
}
test('delete: another player cannot delete a challenge', () => assertFails(db('bob').doc('challenges/ch1').delete()));

// ── Admin and reports
test('admin: removes a challenge', () => assertSucceeds(db('admin').doc('challenges/live').update({ status: 'removed' })));
test('admin: player cannot remove a challenge', () => assertFails(db('bob').doc('challenges/ch1').update({ status: 'removed' })));
// ───────────── Challenge lobby (Feature 3) ─────────────

const start = (uid, ready = ['bob', 'carol'], id = 'ch1') =>
  db(uid).doc(`challenges/${id}`).update({ status: 'live', startedAt: FV.serverTimestamp(), readyAtStart: ready });
// A lobby with these players; `ready` lists who is ready.
const lobbyWith = async (joined, ready = joined) => {
  await seed('challenges/ch1', challenge({ maxPlayers: 4, playerCount: joined.length }));
  for (const uid of joined) await seed(`challenges/ch1/players/${uid}`, { name: uid, isReady: ready.includes(uid), hasLeft: false });
};

test('start: host starts with 2 ready players', async () => { await lobbyWith(['bob', 'carol']); await assertSucceeds(start('alice')); });
test('start: 2 ready and 1 waiting can start', async () => {
  await lobbyWith(['bob', 'carol', 'dave'], ['bob', 'carol']);
  await assertSucceeds(start('alice'));
});
test('start: 3 joined but only 1 ready rejected', async () => {
  await lobbyWith(['bob', 'carol', 'dave'], ['bob']);
  await assertFails(start('alice', ['bob', 'carol']));
});
test('start: naming a player who is not ready rejected', async () => {
  await lobbyWith(['bob', 'carol'], ['bob']);
  await assertFails(start('alice', ['bob', 'carol']));
});
test('start: the same ready player twice rejected', async () => { await lobbyWith(['bob', 'carol']); await assertFails(start('alice', ['bob', 'bob'])); });
test('start: a player who left (no document) rejected', async () => { await lobbyWith(['bob']); await assertFails(start('alice', ['bob', 'carol'])); });
test('start: without readyAtStart rejected', async () => {
  await lobbyWith(['bob', 'carol']);
  await assertFails(db('alice').doc('challenges/ch1').update({ status: 'live', startedAt: FV.serverTimestamp() }));
});
test('start: host cannot start an empty lobby', async () => { await lobbyWith([]); await assertFails(start('alice')); });
test('start: a player cannot start the challenge', async () => { await lobbyWith(['bob', 'carol']); await assertFails(start('bob')); });
test('start: a draft cannot skip the lobby', async () => {
  await seed('challenges/ch1', challenge({ status: 'draft', playerCount: 2 }));
  await assertFails(start('alice'));
});
test('start: readyAtStart cannot be changed once live', () => assertFails(db('alice').doc('challenges/live').update({ readyAtStart: ['x', 'y'] })));
test('lobby: host sees the joined players', async () => { await lobbyWith(['bob', 'carol']); await assertSucceeds(db('alice').collection('challenges/ch1/players').get()); });
test('lobby: host listens to the waiting challenge', async () => { await lobbyWith(['bob', 'carol']); await assertSucceeds(db('alice').doc('challenges/ch1').get()); });
test('lobby: player cannot mark ready after the start', () => assertFails(db('bob').doc('challenges/live/players/bob').update({ isReady: false })));

test('report: valid report raises reportCount', () => {
  const d = db('bob'); const b = d.batch();
  b.set(d.collection('reports').doc(), { targetType: 'quiz', targetId: 'pubQuiz', targetTitle: 'Quiz', reason: 'Wrong', source: 'player', reporterId: 'bob', status: 'open', createdAt: FV.serverTimestamp() });
  b.update(d.doc('quizzes/pubQuiz'), { reportCount: FV.increment(1) });
  return assertSucceeds(b.commit());
});
test('report: extra fields (fake resolvedBy) rejected', () => assertFails(db('bob').collection('reports').add({ targetType: 'quiz', targetId: 'pubQuiz', targetTitle: 'Quiz', reason: 'x', source: 'player', reporterId: 'bob', status: 'open', resolvedBy: 'admin', createdAt: FV.serverTimestamp() })));
test('report: players cannot read reports', () => assertFails(db('bob').collection('reports').get()));

// ───────────── Admin support: status reason, warnings, banned words, AI reports ─────────────

const suspend = (by, extra = {}) => db(by).doc('users/bob').update({ status: 'suspended', statusReason: 'Offensive quiz titles', ...extra });

test('admin: suspend a user with a reason', () => assertSucceeds(suspend('admin')));
test('admin: remove a user with a reason, then reactivate and clear it', async () => {
  await assertSucceeds(db('admin').doc('users/bob').update({ status: 'removed', statusReason: 'Spam' }));
  await assertSucceeds(db('admin').doc('users/bob').update({ status: 'active', statusReason: FV.delete() }));
});
test('admin: a reason over 200 characters is rejected', () => assertFails(suspend('admin', { statusReason: 'x'.repeat(201) })));
test('admin: the reason must be text', () => assertFails(suspend('admin', { statusReason: 42 })));
test('a player cannot set their own status or reason', async () => {
  await assertFails(db('bob').doc('users/bob').update({ statusReason: 'I am fine' }));
  await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('users/bob').update({ status: 'suspended', statusReason: 'Spam' }));
  await assertFails(db('bob').doc('users/bob').update({ status: 'active', statusReason: FV.delete() }));
  await assertFails(db('bob').doc('users/bob').update({ statusReason: FV.delete() }));
});
test('a player cannot set the reason on someone else', () => assertFails(suspend('carol')));
test('a suspended player can still read their own reason (login)', async () => {
  await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('users/bob').update({ status: 'suspended', statusReason: 'Spam' }));
  const s = await assertSucceeds(db('bob').doc('users/bob').get());
  if (s.data().statusReason !== 'Spam') throw new Error('reason not returned');
});
test('other players cannot read a suspended player\'s reason', async () => {
  await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('users/bob').update({ status: 'suspended', statusReason: 'Spam' }));
  await assertFails(db('carol').doc('users/bob').get());
});

const warning = (extra = {}) => ({ message: 'Please keep titles respectful', adminId: 'admin', isRead: false, createdAt: FV.serverTimestamp(), ...extra });
test('warning: admin sends one with kind and title', () =>
  assertSucceeds(db('admin').collection('users/bob/warnings').add(warning({ kind: 'moderation', title: 'Quiz removed' }))));
test('warning: old format without kind or title still works', () => assertSucceeds(db('admin').collection('users/bob/warnings').add(warning())));
test('warning: unknown kind rejected', () => assertFails(db('admin').collection('users/bob/warnings').add(warning({ kind: 'ban' }))));
test('warning: title over 100 characters rejected', () => assertFails(db('admin').collection('users/bob/warnings').add(warning({ title: 'x'.repeat(101) }))));
test('warning: extra fields or an empty message rejected', async () => {
  await assertFails(db('admin').collection('users/bob/warnings').add(warning({ severity: 3 })));
  await assertFails(db('admin').collection('users/bob/warnings').add(warning({ message: '' })));
});
test('warning: players cannot send one, and the user only marks it read', async () => {
  await assertFails(db('carol').collection('users/bob/warnings').add(warning({ adminId: 'carol' })));
  await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('users/bob/warnings/w1').set(warning({ kind: 'warning', title: 'Hi' })));
  await assertSucceeds(db('bob').doc('users/bob/warnings/w1').update({ isRead: true }));
  await assertFails(db('bob').doc('users/bob/warnings/w1').update({ title: 'Changed' }));
});

test('badWords: admin saves the list, everyone signed in reads it', async () => {
  await assertSucceeds(db('admin').doc('config/badWords').set({ words: ['spam', 'scam'] }));
  await assertSucceeds(db('bob').doc('config/badWords').get());
  await assertFails(db(null).doc('config/badWords').get());
});
test('badWords: players cannot change it', async () => {
  await assertFails(db('bob').doc('config/badWords').set({ words: [] }));
  await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('config/badWords').set({ words: ['spam'] }));
  await assertFails(db('bob').doc('config/badWords').update({ words: [] }));
  await assertFails(db('bob').doc('config/badWords').delete());
});
test('badWords: wrong shape, too many words or other config documents rejected', async () => {
  await assertFails(db('admin').doc('config/badWords').set({ words: 'spam' }));
  await assertFails(db('admin').doc('config/badWords').set({ words: ['a'], extra: true }));
  await assertFails(db('admin').doc('config/badWords').set({ words: Array.from({ length: 501 }, (_, i) => `w${i}`) }));
  await assertFails(db('admin').doc('config/other').set({ words: [] }));
  await assertFails(db('bob').doc('config/other').get());
});

const aiReport = (uid, extra = {}) => ({ targetType: 'quiz', targetId: 'pubQuiz', targetTitle: 'Quiz', reason: 'Banned word: spam',
  source: 'ai', reporterId: uid, status: 'open', createdAt: FV.serverTimestamp(), ...extra });
const sendReport = (uid, data) => {
  const d = db(uid); const b = d.batch();
  b.set(d.collection('reports').doc(), data);
  b.update(d.doc(`quizzes/${data.quizId ?? data.targetId}`), { reportCount: FV.increment(1) });
  return b.commit();
};
test('AI report: the creator reports their own quiz, with the reportCount batch', () => assertSucceeds(sendReport('alice', aiReport('alice'))));
test('AI report: about a question in the creator\'s own quiz', () =>
  assertSucceeds(sendReport('alice', aiReport('alice', { targetType: 'question', targetId: 'q1', quizId: 'pubQuiz' }))));
test('AI report: someone else\'s quiz rejected', () => assertFails(sendReport('bob', aiReport('bob'))));
test('AI report: under another user\'s UID rejected', () => assertFails(sendReport('bob', aiReport('alice'))));
test('AI report: about a user or challenge rejected', async () => {
  await assertFails(db('alice').collection('reports').add(aiReport('alice', { targetType: 'user', targetId: 'bob' })));
  await assertFails(db('alice').collection('reports').add(aiReport('alice', { targetType: 'challenge', targetId: 'ch1' })));
});
test('AI report: in the same batch as the new quiz it checks', async () => {
  const d = db('bob'); const b = d.batch();
  b.set(d.doc('quizzes/bobNew'), quiz('bob', 'public', 'published'));
  b.set(d.collection('reports').doc(), aiReport('bob', { targetId: 'bobNew' }));
  await assertSucceeds(b.commit());
});
test('player reports still work as before', () =>
  assertSucceeds(sendReport('bob', aiReport('bob', { source: 'player', reason: 'Wrong answer' }))));
test('admin resolves all open reports about one item together', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    for (const id of ['r1', 'r2', 'r3']) await d.doc(`reports/${id}`).set(aiReport('alice', { source: id === 'r1' ? 'ai' : 'player', reporterId: id === 'r1' ? 'alice' : 'bob' }));
  });
  const d = db('admin');
  const open = await assertSucceeds(d.collection('reports').where('targetId', '==', 'pubQuiz').where('status', '==', 'open').get());
  const b = d.batch();
  open.docs.forEach((doc) => b.update(doc.ref, { status: 'resolved', resolution: 'kept', resolvedBy: 'admin', resolvedAt: FV.serverTimestamp() }));
  await assertSucceeds(b.commit());
  await assertFails(db('bob').doc('reports/r2').update({ status: 'resolved' }));
});

// ── Report a problem (Settings): message and up to three pictures, in one batch
const picture = (bytes) => ({ data: firebase.firestore.Blob.fromUint8Array(new Uint8Array(bytes)) });
const sendProblem = (uid, { pictures = [], ...extra } = {}) => {
  const d = db(uid); const b = d.batch();
  b.set(d.doc('problemReports/p1'), { fromEmail: `${uid}@test.com`, message: 'The app froze', userId: uid ?? 'bob',
    attachmentCount: pictures.length, createdAt: FV.serverTimestamp(), ...extra });
  pictures.forEach((bytes, i) => b.set(d.doc(`problemReports/p1/attachments/${i}`), picture(bytes)));
  return b.commit();
};
test('problem report: a player sends a message without pictures', () => assertSucceeds(sendProblem('bob')));
test('problem report: a player sends three pictures of the largest size', () => assertSucceeds(sendProblem('bob', { pictures: [700000, 700000, 700000] })));
test('problem report: an admin sends one too', () => assertSucceeds(sendProblem('admin', { pictures: [1000] })));
test('problem report: signed-out users cannot send', () => assertFails(sendProblem(null)));
test('problem report: a suspended player cannot send', async () => {
  await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('users/bob').update({ status: 'suspended' }));
  await assertFails(sendProblem('bob'));
});
test('problem report: cannot be sent as another player', () => assertFails(sendProblem('bob', { userId: 'alice' })));
test('problem report: the message is required, up to 5,000 characters', async () => {
  await assertFails(sendProblem('bob', { message: '' }));
  await assertFails(sendProblem('bob', { message: 'a'.repeat(5001) }));
  await assertSucceeds(sendProblem('bob', { message: 'a'.repeat(5000) }));
});
test('problem report: extra or missing fields and a made-up time are denied', async () => {
  await assertFails(sendProblem('bob', { status: 'resolved' }));
  await assertFails(sendProblem('bob', { createdAt: TS.fromMillis(0) }));
  await assertFails(db('bob').doc('problemReports/p1').set({ message: 'Hi', userId: 'bob', createdAt: FV.serverTimestamp() }));
});
test('problem report: a fourth picture is denied, in the batch or added later', async () => {
  await assertFails(sendProblem('bob', { pictures: [10, 10, 10, 10] }));
  await assertFails(sendProblem('bob', { pictures: [10, 10, 10, 10], attachmentCount: 3 }));
  await assertSucceeds(sendProblem('bob', { pictures: [10, 10, 10] }));
  for (const n of ['3', '00', 'extra']) await assertFails(db('bob').doc(`problemReports/p1/attachments/${n}`).set(picture(10)));
});
test('problem report: a picture that is too large or not a picture is denied', async () => {
  await assertFails(sendProblem('bob', { pictures: [700001] }));
  await assertSucceeds(sendProblem('bob'));
  await assertFails(db('bob').doc('problemReports/p1/attachments/0').set({ data: 'text' }));
});
test('problem report: pictures need a report, and only its sender can add them', async () => {
  await assertFails(db('bob').doc('problemReports/none/attachments/0').set(picture(10)));
  await sendProblem('alice');
  await assertFails(db('bob').doc('problemReports/p1/attachments/0').set(picture(10)));
});
test('problem report: players cannot read, change or delete reports and pictures, even their own', async () => {
  await sendProblem('bob', { pictures: [10] });
  const report = db('bob').doc('problemReports/p1'); const first = report.collection('attachments').doc('0');
  await assertFails(report.get()); await assertFails(first.get());
  await assertFails(db('bob').collection('problemReports').get());
  await assertFails(report.update({ message: 'Changed' })); await assertFails(first.set(picture(20)));
  await assertFails(report.delete()); await assertFails(first.delete());
});
test('problem report: admins read and delete reports and pictures', async () => {
  await sendProblem('bob', { pictures: [10] });
  const report = db('admin').doc('problemReports/p1'); const first = report.collection('attachments').doc('0');
  await assertSucceeds(db('admin').collection('problemReports').get()); await assertSucceeds(first.get());
  await assertSucceeds(first.delete()); await assertSucceeds(report.delete());
});

// ───────────── Suspended and removed accounts are blocked ─────────────

const block = (uid, status = 'suspended') => env.withSecurityRulesDisabled((ctx) =>
  ctx.firestore().doc(`users/${uid}`).update({ status, statusReason: 'Spam' }));

test('blocked: can still read their own status and reason', async () => {
  for (const status of ['suspended', 'removed']) {
    await block('bob', status);
    await assertSucceeds(db('bob').doc('users/bob').get());
  }
});
test('blocked: cannot edit their profile, picture or username', async () => {
  await block('bob');
  await assertFails(db('bob').doc('users/bob').update({ fullName: 'Bobby' }));
  await assertFails(db('bob').doc('users/bob').update({ photo: firebase.firestore.Blob.fromUint8Array(new Uint8Array(10)) }));
  await assertFails(db('bob').doc('usernames/bobby').set({ uid: 'bob' }));
});
test('blocked: cannot delete the account to sign up again', async () => {
  await block('bob', 'removed');
  await assertFails(db('bob').doc('users/bob').delete());
});
test('blocked: cannot create, edit or delete quizzes', async () => {
  await block('alice');
  await assertFails(db('alice').doc('quizzes/newQuiz').set(quiz('alice', 'public', 'published')));
  await assertFails(db('alice').doc('quizzes/pubQuiz').update({ title: 'Changed' }));
  await assertFails(db('alice').doc('quizzes/pubQuiz').delete());
  await assertFails(db('alice').doc('quizzes/pubQuiz/private/answers').get());
});
test('blocked: cannot report, host, join or play', async () => {
  await block('bob');
  await assertFails(sendReport('bob', aiReport('bob', { source: 'player' })));
  await assertFails(db('bob').doc('challenges/bobs').set(challenge({ hostId: 'bob' })));
  await assertFails(join('bob'));
  await assertFails(answer('bob'));
  await assertFails(db('bob').doc('challenges/live/players/bob').update({ hasLeft: true }));
});
test('blocked: a suspended host cannot run their challenge', async () => {
  await block('alice');
  await assertFails(db('alice').doc('challenges/ch1').update({ name: 'Renamed' }));
  await assertFails(db('alice').doc('challenges/ch1').delete());
});
test('blocked: a suspended admin loses admin access', async () => {
  await block('admin');
  await assertFails(suspend('admin'));
  await assertFails(db('admin').collection('reports').get());
  await assertFails(db('admin').doc('config/badWords').set({ words: ['spam'] }));
});
test('blocked: a login without a profile can only sign up', async () => {
  await assertFails(db('nobody').doc('quizzes/x').set(quiz('nobody', 'public', 'published')));
  await assertFails(db('nobody').collection('reports').add(aiReport('nobody', { source: 'player' })));
});
test('blocked: reactivated accounts work again', async () => {
  await block('bob');
  await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('users/bob').update({ status: 'active', statusReason: FV.delete() }));
  await assertSucceeds(join('bob'));
});
test('active users are unaffected while another account is suspended', async () => {
  await block('carol');
  await assertSucceeds(join('bob'));
  await assertSucceeds(answer('bob'));
  await assertSucceeds(suspend('admin'));
});

const signUp = (uid, username = uid) => {
  const d = db(uid); const b = d.batch();
  b.set(d.doc(`usernames/${username}`), { uid });
  b.set(d.doc(`users/${uid}`), { fullName: 'Erin', username, email: `${uid}@test.com`, role: 'player', status: 'active', isGuest: false,
    xp: 0, level: 1, streak: 0, stats: { challengesWon: 0, challengesCreated: 0, quizzesCreated: 0 }, reportCount: 0, createdAt: FV.serverTimestamp() });
  return b.commit();
};
test('sign up still works (profile and username together, no profile yet)', () => assertSucceeds(signUp('erin')));
test('a new player can play straight after signing up', async () => {
  await signUp('erin');
  await assertSucceeds(join('erin'));
});
test('a removed account cannot sign up again over its profile', async () => {
  await block('bob', 'removed');
  await assertFails(signUp('bob', 'bobnew'));
});

// ── Tournaments: 2–3 of the host's public, waiting challenges, each with a different quiz
// (ch1 uses pubQuiz)
const tournament = (extra = {}) => ({ name: 'Cup', hostId: 'alice', hostName: 'Alice', categoryName: 'General',
  visibility: 'public', challengeIds: ['ch1', 'ch2'], createdAt: FV.serverTimestamp(), ...extra });
const seedRounds = async () => {
  await seed('challenges/ch2', challenge({ quizId: 'quiz2' }));
  await seed('challenges/ch3', challenge({ quizId: 'quiz3' }));
  await seed('challenges/ch4', challenge({ quizId: 'quiz4' }));
};
const createTournament = (uid, extra = {}, id = 'cup') => db(uid).doc(`tournaments/${id}`).set(tournament(extra));
const seedTournament = (extra = {}, id = 'cup') => seed(`tournaments/${id}`, tournament({ createdAt: TS.now(), ...extra }));

test('tournament: host creates one with 2 or 3 challenges', async () => {
  await seedRounds();
  await assertSucceeds(createTournament('alice'));
  await assertSucceeds(createTournament('alice', { challengeIds: ['ch3', 'ch1', 'ch2'] }, 'cup3'));
});
test('tournament: host creates a hidden one', async () => {
  await seedRounds();
  await assertSucceeds(createTournament('alice', { visibility: 'private' }));
});
test('tournament: the play order is kept as saved', async () => {
  await seedRounds();
  await createTournament('alice', { challengeIds: ['ch3', 'ch1', 'ch2'] });
  const s = await assertSucceeds(db('bob').doc('tournaments/cup').get());
  if (s.data().challengeIds.join() !== 'ch3,ch1,ch2') throw new Error('order changed');
});
test('tournament: rejects 0, 1 or 4 challenges', async () => {
  await seedRounds();
  for (const challengeIds of [[], ['ch1'], ['ch1', 'ch2', 'ch3', 'ch4']]) await assertFails(createTournament('alice', { challengeIds }));
});
test('tournament: rejects the same challenge twice', async () => {
  await seedRounds();
  await assertFails(createTournament('alice', { challengeIds: ['ch1', 'ch1'] }));
  await assertFails(createTournament('alice', { challengeIds: ['ch1', 'ch2', 'ch1'] }));
});
test('tournament: rejects a missing challenge or a wrong type', async () => {
  await seedRounds();
  await assertFails(createTournament('alice', { challengeIds: ['ch1', 'nope'] }));
  await assertFails(createTournament('alice', { challengeIds: 'ch1,ch2' }));
});
test('tournament: rejects someone else\'s challenge in any position', async () => {
  await seedRounds();
  await seed('challenges/bobs', challenge({ hostId: 'bob', quizId: 'quiz5' }));
  for (const challengeIds of [['bobs', 'ch1'], ['ch1', 'bobs'], ['ch1', 'ch2', 'bobs']]) await assertFails(createTournament('alice', { challengeIds }));
});
test('tournament: rejects private challenges', async () => {
  await seedRounds();
  await assertFails(createTournament('alice', { challengeIds: ['ch2', 'chPrivate'] }));
});
test('tournament: rejects draft, live, completed and removed challenges', async () => {
  await seedRounds();
  for (const status of ['draft', 'live', 'completed', 'removed']) {
    await seed('challenges/other', challenge({ status, quizId: 'quiz5' }));
    await assertFails(createTournament('alice', { challengeIds: ['ch1', 'other'] }));
  }
});
test('tournament: cannot be created in another host\'s name', async () => {
  await seedRounds();
  await assertFails(createTournament('bob'));
  await assertFails(createTournament('bob', { hostId: 'bob' }));
});
test('tournament: rejects bad names, visibility, dates and extra fields', async () => {
  await seedRounds();
  for (const extra of [{ name: '' }, { name: 'x'.repeat(51) }, { name: 5 }, { visibility: 'hidden' }, { categoryName: 1 }, { hostName: 1 },
    { createdAt: TS.fromMillis(0) }, { winner: 'alice' }, { standings: {} }]) await assertFails(createTournament('alice', extra));
  await assertSucceeds(createTournament('alice', { name: 'x'.repeat(50) }));
});
test('tournament: signed-out, guest and suspended users cannot create one', async () => {
  await seedRounds();
  await assertFails(createTournament(null));
  await seed('users/guest', { role: 'player', status: 'active' });
  const guest = env.authenticatedContext('guest', { firebase: { sign_in_provider: 'anonymous' } }).firestore();
  for (const id of ['g1', 'g2']) await seed(`challenges/${id}`, challenge({ hostId: 'guest', quizId: id }));
  await assertFails(guest.doc('tournaments/cup').set(tournament({ hostId: 'guest', challengeIds: ['g1', 'g2'] })));
  await block('alice');
  await assertFails(createTournament('alice'));
});

test('tournament: Discover lists public ones only (Layal\'s query)', async () => {
  await seedTournament();
  await seedTournament({ visibility: 'private' }, 'hidden');
  const s = await assertSucceeds(db('bob').collection('tournaments').where('visibility', '==', 'public').get());
  if (s.docs.map((d) => d.id).join() !== 'cup') throw new Error('expected only the public tournament');
});
test('tournament: a player opens a public one and its challenges, also after they finish', async () => {
  await seedTournament();
  await seed('challenges/ch2', challenge({ status: 'completed', results: { bob: { name: 'bob', score: 900 } } }));
  await assertSucceeds(db('bob').doc('tournaments/cup').get());
  await assertSucceeds(db('bob').doc('challenges/ch1').get());
  await assertSucceeds(db('bob').doc('challenges/ch2').get());
});
test('tournament: a hidden one is only for its host and admins', async () => {
  await seedTournament({ visibility: 'private' });
  await assertFails(db('bob').doc('tournaments/cup').get());
  await assertFails(db('bob').collection('tournaments').where('hostId', '==', 'alice').get());
  await assertSucceeds(db('alice').doc('tournaments/cup').get());
  await assertSucceeds(db('admin').doc('tournaments/cup').get());
});
test('tournament: the host lists their own, hidden included', async () => {
  await seedTournament();
  await seedTournament({ visibility: 'private' }, 'hidden');
  const s = await assertSucceeds(db('alice').collection('tournaments').where('hostId', '==', 'alice').get());
  if (s.size !== 2) throw new Error(`expected 2, got ${s.size}`);
});
test('tournament: unfiltered lists are for admins; signed-out users read nothing', async () => {
  await seedTournament();
  await assertFails(db('bob').collection('tournaments').get());
  await assertSucceeds(db('admin').collection('tournaments').get());
  await assertFails(db(null).doc('tournaments/cup').get());
  await assertFails(db(null).collection('tournaments').where('visibility', '==', 'public').get());
});
test('tournament: a deleted one reads as missing, not as an error', async () => {
  const s = await assertSucceeds(db('bob').doc('tournaments/gone').get());
  if (s.exists) throw new Error('should not exist');
});

test('tournament: host renames, hides and shows it, also once challenges are finished', async () => {
  await seedTournament();
  await seed('challenges/ch1', challenge({ status: 'completed' }));
  const cup = db('alice').doc('tournaments/cup');
  await assertSucceeds(cup.update({ name: 'New Cup' }));
  await assertSucceeds(cup.update({ visibility: 'private' }));
  await assertSucceeds(cup.update({ visibility: 'public' }));
  await assertSucceeds(cup.update({ hostName: 'Alice N.' }));
  await assertFails(cup.update({ name: '' }));
  await assertFails(cup.update({ visibility: 'hidden' }));
});
test('tournament: challenges, order, host and date cannot change', async () => {
  await seedRounds();
  await seedTournament();
  const cup = db('alice').doc('tournaments/cup');
  for (const change of [{ challengeIds: ['ch2', 'ch1'] }, { challengeIds: ['ch1', 'ch3'] }, { hostId: 'bob' }, { categoryName: 'Other' },
    { createdAt: FV.serverTimestamp() }, { winner: 'alice' }]) await assertFails(cup.update(change));
});
test('tournament: other players and suspended hosts cannot edit or delete it', async () => {
  await seedTournament();
  await assertFails(db('bob').doc('tournaments/cup').update({ name: 'Mine' }));
  await assertFails(db('bob').doc('tournaments/cup').delete());
  await block('alice');
  await assertFails(db('alice').doc('tournaments/cup').update({ name: 'Mine' }));
  await assertFails(db('alice').doc('tournaments/cup').delete());
});
test('tournament: the host deletes it and the challenges stay', async () => {
  await seedTournament();
  await assertSucceeds(db('alice').doc('tournaments/cup').delete());
  const s = await db('alice').doc('challenges/ch1').get();
  if (!s.exists) throw new Error('the challenge was deleted');
});
test('tournament: an admin can delete one but not edit it', async () => {
  await seedTournament();
  await assertFails(db('admin').doc('tournaments/cup').update({ name: 'Edited' }));
  await assertSucceeds(db('admin').doc('tournaments/cup').delete());
});
test('tournament: players still join and start its challenges normally', async () => {
  await seedTournament();
  await assertSucceeds(join('bob'));
  await assertSucceeds(join('carol'));
  for (const uid of ['bob', 'carol']) await assertSucceeds(db(uid).doc(`challenges/ch1/players/${uid}`).update({ isReady: true }));
  await assertSucceeds(db('alice').doc('challenges/ch1').update({ status: 'live', readyAtStart: ['bob', 'carol'], startedAt: FV.serverTimestamp() }));
});
test('tournament: an admin removes or deletes a linked challenge; the tournament is untouched', async () => {
  await seedRounds();
  await seedTournament({ challengeIds: ['ch1', 'ch2', 'ch3'] });
  await assertSucceeds(db('admin').doc('challenges/ch1').update({ status: 'removed' }));
  await assertSucceeds(db('admin').doc('challenges/ch2').delete());
  const s = await assertSucceeds(db('bob').doc('tournaments/cup').get());
  if (s.data().challengeIds.length !== 3) throw new Error('challengeIds changed');
});
test('tournament: players and the host read removed and deleted challenges without an error', async () => {
  await seed('challenges/gone', challenge({ status: 'removed' }));
  for (const uid of ['bob', 'alice']) {
    const removed = await assertSucceeds(db(uid).doc('challenges/gone').get());
    const missing = await assertSucceeds(db(uid).doc('challenges/never').get());
    if (removed.data().status !== 'removed' || missing.exists) throw new Error('unexpected challenge');
  }
});
test('tournament: with one challenge left, that one is still joined, started and deleted normally', async () => {
  await seedRounds();
  await seedTournament();
  await db('admin').doc('challenges/ch2').update({ status: 'removed' });
  await assertSucceeds(join('bob'));
  await assertSucceeds(join('carol'));
  for (const uid of ['bob', 'carol']) await assertSucceeds(db(uid).doc(`challenges/ch1/players/${uid}`).update({ isReady: true }));
  await assertSucceeds(db('alice').doc('challenges/ch1').update({ status: 'live', readyAtStart: ['bob', 'carol'], startedAt: FV.serverTimestamp() }));
  await assertSucceeds(deleteAll('alice', 'ch1', ['challenges/ch1/players/bob', 'challenges/ch1/players/carol']));
  await assertSucceeds(db('alice').doc('tournaments/cup').delete());
});
test('tournament: a removed challenge cannot be brought back or added to a new one', async () => {
  await seedRounds();
  await db('admin').doc('challenges/ch2').update({ status: 'removed' });
  await assertFails(db('alice').doc('challenges/ch2').update({ status: 'waiting' }));
  await assertFails(createTournament('alice'));
});
test('tournament: players and other hosts cannot remove a linked challenge', async () => {
  await seedTournament();
  await assertFails(db('bob').doc('challenges/ch1').update({ status: 'removed' }));
  await assertFails(db('bob').doc('challenges/ch1').delete());
});
test('tournament: same quiz rejected for every pair of challenges', async () => {
  await seedRounds();
  await seed('challenges/again', challenge());   // pubQuiz, as ch1
  for (const challengeIds of [['ch1', 'again'], ['ch1', 'again', 'ch2'], ['ch1', 'ch2', 'again'], ['ch2', 'ch1', 'again']]) {
    await assertFails(createTournament('alice', { challengeIds }));
  }
});
test('tournament: the same quiz can be used in different tournaments', async () => {
  await seedRounds();
  await seed('challenges/again', challenge());
  await assertSucceeds(createTournament('alice', { challengeIds: ['ch1', 'ch2'] }));
  await assertSucceeds(createTournament('alice', { challengeIds: ['again', 'ch3'] }, 'cup2'));
});

// ── Challenge difficulty (copied from the quiz, optional)
test('difficulty: host creates a challenge with each difficulty, or null', async () => {
  for (const difficulty of ['easy', 'medium', 'hard', null]) await assertSucceeds(db('alice').doc(`challenges/new-${difficulty}`).set(challenge({ status: 'draft', difficulty })));
});
test('difficulty: other values rejected when creating and editing', async () => {
  await seed('challenges/draft1', challenge({ status: 'draft' }));
  for (const difficulty of ['Easy', 'impossible', '', 3, ['easy']]) {
    await assertFails(db('alice').doc('challenges/new').set(challenge({ status: 'draft', difficulty })));
    await assertFails(db('alice').doc('challenges/draft1').update({ difficulty }));
  }
});
test('difficulty: a draft changes it with its quiz', async () => {
  await seed('challenges/draft1', challenge({ status: 'draft', difficulty: 'easy' }));
  await assertSucceeds(db('alice').doc('challenges/draft1').update({ quizId: 'privQuiz', difficulty: 'hard' }));
});
test('difficulty: challenges without it still work: create, join, ready, start, question, finish', async () => {
  await assertSucceeds(db('alice').doc('challenges/new').set(challenge()));
  await assertSucceeds(join('bob'));
  await assertSucceeds(join('carol'));
  for (const uid of ['bob', 'carol']) await assertSucceeds(db(uid).doc(`challenges/ch1/players/${uid}`).update({ isReady: true }));
  const ch1 = db('alice').doc('challenges/ch1');
  await assertSucceeds(ch1.update({ status: 'live', readyAtStart: ['bob', 'carol'], startedAt: FV.serverTimestamp() }));
  await assertSucceeds(ch1.update({ currentQuestionIndex: 0, answersOpen: true, questionStartedAt: FV.serverTimestamp(),
    currentQuestion: { text: 'Capital of Bahrain?', options: ['Manama', 'Riffa'], type: 'multipleChoice' } }));
  await assertSucceeds(answer('bob', 'ch1'));
  await assertSucceeds(ch1.update({ status: 'completed', answersOpen: false, results: {}, playerIds: [] }));
});
test('difficulty: players cannot change it', () => assertFails(db('bob').doc('challenges/ch1').update({ difficulty: 'hard' })));

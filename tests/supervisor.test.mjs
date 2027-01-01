// Tests of the agent factory supervisor's decisions (core/bin/supervisor.mjs) and of the usage-limit
// reset parser and the deletion list in core/bin/lib.sh. Offline: no GitHub, no Claude.
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import {
  aiRequestLines, applyGlobalLimit, blockersInBody, classify, classifyProbe, decide, FACTORY_MARKER, formatQueue, freeSlots, gateByPriority, HOLD_LABEL,
  inFactoryIssues, launchCandidates, launchComment, launchIssue, launchQueue, parseRanking, planQueue, priorityOf, queueRules, rankPrompt,
  requestFocus, unblocked, blockersOf, limitRows, jobMinutes, parseTimeLimit, waitLines, waitsForPerson, relaunchText,
  descendantsDone, releaseOf, closingComment, closingMarker, closePlan,
  installedVersion, parseVersion, planUpdateRetries,
  holdReason, ownerWaits, ownerWaitLines,
} from '../core/bin/supervisor.mjs';

const NOW = '2026-11-22T12:00:00Z';
const ago = (minutes) => new Date(Date.parse(NOW) - minutes * 60_000).toISOString();
const stop = (minutes, marker) => ({ author: 'owner', createdAt: ago(minutes),
  body: `${FACTORY_MARKER}\n<!-- factory-stop ${JSON.stringify(marker)} -->\nStopped.` });
const owner = (minutes, body = 'continue') => ({ author: 'owner', createdAt: ago(minutes), body });
const sup = (minutes, meta) => ({ author: 'owner', createdAt: ago(minutes), body: `<!-- factory-supervisor ${JSON.stringify(meta)} -->\nRelaunching.` });
const run = (minutes, conclusion = 'success', status = 'completed') => ({ createdAt: ago(minutes), updatedAt: ago(minutes - 1), conclusion, status });
const relaunched = (minutes, progress, attempt) => sup(minutes, { action: 'relaunch', reason: 'error', progress, counted: true, attempt });
const snapshot = (over = {}) => ({ now: NOW, labels: [], comments: [], runs: [], runsSince: null, trusted: ['owner'], blockers: {}, ...over });
const error = { reason: 'error', stage: 'implement', round: 1 };

test('markers count only in comments of trusted authors', () => {
  const forged = { ...stop(5, error), author: 'stranger' };
  assert.equal(classify(forged, ['owner']).kind, 'other');
  assert.equal(classify(stop(5, error), ['owner']).kind, 'stop');
  assert.equal(classify(owner(5), ['owner']).kind, 'owner');
  assert.equal(classify({ ...owner(5), body: `${FACTORY_MARKER}\nquestions` }, ['owner']).kind, 'factory');
});

test('an issue on hold or with a run in progress is left alone', () => {
  const s = { comments: [stop(60, error)], runs: [run(70, 'failure')] };
  assert.equal(decide(snapshot({ ...s, labels: [HOLD_LABEL] })).action, 'none');
  assert.match(decide(snapshot({ ...s, runs: [run(70, 'failure'), run(1, null, 'in_progress')] })).why, /in progress/);
});

test('a usage limit is relaunched after its reset, without counting as a retry', () => {
  const limit = (resetsAt) => snapshot({ runs: [run(30, 'failure')], comments: [stop(20, { reason: 'usage-limit', stage: 'tests', round: 0, resets_at: resetsAt })] });
  const waiting = decide(limit('2026-11-22T13:10:00Z'));
  assert.equal(waiting.action, 'none');
  assert.equal(waiting.limitUntil, Date.parse('2026-11-22T13:15:00Z'));
  assert.equal(decide(limit('2026-11-22T11:57:00Z')).action, 'none', 'within the 5-minute margin');
  const after = decide(limit('2026-11-22T11:40:00Z'));
  assert.deepEqual([after.action, after.reason, after.counted], ['relaunch', 'usage-limit', false]);
  assert.equal(decide(limit(undefined)).action, 'relaunch', 'unknown reset: the probe decides');
});

test('an error is retried with a growing delay, then repaired', () => {
  const base = { runs: [run(30, 'failure')], comments: [stop(10, error)] };
  assert.match(decide(snapshot(base)).why, /retry 1 of 3 after/);
  const first = decide(snapshot({ ...base, comments: [stop(16, error)] }));
  assert.deepEqual([first.action, first.attempt, first.progress, first.counted], ['relaunch', 1, 'implement/1', true]);

  const retried = (n, stopAgo) => ({ runs: [run(stopAgo + 5, 'failure')],
    comments: [...Array.from({ length: n }, (_, i) => relaunched(300 - i * 10, 'implement/1', i + 1)), stop(stopAgo, error)] });
  assert.match(decide(snapshot(retried(2, 40))).why, /retry 3 of 3 after/, 'the third retry waits 45 minutes');
  assert.equal(decide(snapshot(retried(2, 46))).attempt, 3);
  const spent = decide(snapshot(retried(3, 200)));
  assert.deepEqual([spent.action, spent.attempt, spent.progress, spent.busy], ['repair', 1, 'implement/1', true]);
});

const repairing = (minutes, progress, attempt = 1) => sup(minutes, { action: 'repair', reason: 'gate', progress, attempt });
const gate = { reason: 'gate', stage: 'testcases', round: 0 };

test('a failed gate or a blocked environment is repaired at once', () => {
  for (const reason of ['gate', 'blocked-env']) {
    const d = decide(snapshot({ runs: [run(30)], comments: [stop(20, { ...gate, reason })] }));
    assert.deepEqual([d.action, d.reason, d.progress, d.attempt, d.busy], ['repair', reason, 'testcases/0', 1, true], reason);
  }
});

test('a running repair is waited for, and taken as failed once it is too old', () => {
  const s = (repairAgo) => snapshot({ runs: [run(repairAgo + 20)], comments: [stop(repairAgo + 10, gate), repairing(repairAgo, 'testcases/0')] });
  const running = decide(s(30));
  assert.deepEqual([running.action, running.busy], ['none', true]);
  assert.match(running.why, /repair is running/);
  assert.match(decide(s(179)).why, /repair is running/);
  const stale = decide(s(181));
  assert.deepEqual([stale.action, stale.attempt], ['repair', 2]);
});
test('after a repair the issue is relaunched; two repairs at the same stage, then the supervisor gives up', () => {
  const repaired = sup(100, { action: 'relaunch', reason: 'repaired', progress: 'testcases/0', counted: false, attempt: 0 });
  assert.match(decide(snapshot({ runs: [run(300)], comments: [stop(290, gate), repairing(200, 'testcases/0'), { ...repaired, createdAt: ago(5) }] })).why,
    /waiting for the run to start/);
  const again = [stop(290, gate), repairing(200, 'testcases/0'), repaired, stop(60, gate)];
  assert.equal(decide(snapshot({ runs: [run(90)], comments: again })).attempt, 2);
  const twice = [...again, repairing(50, 'testcases/0', 2), { ...repaired, createdAt: ago(40) }, stop(10, gate)];
  const d = decide(snapshot({ runs: [run(35)], comments: twice }));
  assert.equal(d.action, 'give-up');
  assert.match(d.why, /2 repairs did not help/);
  assert.equal(decide(snapshot({ runs: [run(35)], comments: [...twice.slice(0, -1), stop(10, { ...gate, stage: 'techspec' })] })).action, 'repair',
    'another stage starts the count again');
});

test('a repair failure is a give-up: only the owner brings the supervisor back', () => {
  const failed = sup(30, { action: 'give-up', reason: 'repair-failed', progress: 'testcases/0' });
  assert.match(decide(snapshot({ runs: [run(300)], comments: [stop(290, gate), repairing(200, 'testcases/0'), failed] })).why, /gave up/);
});

test('no repair while the usage limit holds', () => {
  const ds = applyGlobalLimit([{ action: 'repair', why: 'x' }, { action: 'none', limitUntil: Date.parse(NOW) + 60_000 }], NOW);
  assert.equal(ds[0].action, 'none');
});

test('progress to another stage or round, or an owner comment, starts the retry count again', () => {
  const comments = [relaunched(300, 'implement/0', 1), relaunched(290, 'implement/0', 2), relaunched(280, 'implement/0', 3)];
  assert.equal(decide(snapshot({ runs: [run(70, 'failure')], comments: [...comments, stop(60, error)] })).attempt, 1);
  const answered = [...comments.map((c) => ({ ...c, body: c.body.replace('implement/0', 'implement/1') })), owner(100), stop(60, error)];
  assert.equal(decide(snapshot({ runs: [run(70, 'failure')], comments: answered })).attempt, 1);
});

test('after giving up, only an owner comment brings the supervisor back', () => {
  const gaveUp = sup(50, { action: 'give-up', reason: 'error', progress: 'implement/1' });
  assert.match(decide(snapshot({ runs: [run(70, 'failure')], comments: [stop(60, error), gaveUp] })).why, /gave up/);
  const resumed = [stop(60, error), gaveUp, owner(40), stop(20, error)];
  assert.equal(decide(snapshot({ runs: [run(39, 'failure')], comments: resumed })).attempt, 1);
});

test('a run that failed without reporting a stop is a crash; a success or a cancellation is not', () => {
  const s = (conclusion) => snapshot({ labels: ['ai-dev', 'factory:review'], runs: [run(30, conclusion)], comments: [stop(500, error)] });
  const crash = decide(s('failure'));
  assert.deepEqual([crash.action, crash.reason, crash.progress], ['relaunch', 'crash', 'review/']);
  assert.equal(decide(s('success')).action, 'none');
  assert.equal(decide(s('cancelled')).action, 'none');
});

test('a base-bug stop waits until the blocking issue is closed', () => {
  const s = (state) => snapshot({ runs: [run(30)], comments: [stop(20, { reason: 'base-bug', stage: 'implement', round: 0, waiting_on: 99 })], blockers: { 99: state } });
  assert.match(decide(s('OPEN')).why, /waiting for #99/);
  const resumed = decide(s('CLOSED'));
  assert.deepEqual([resumed.action, resumed.reason, resumed.counted], ['relaunch', 'base-bug', true]);
});

test('a waiting-issue stop waits until the issue it needs is closed, then resumes its stage', () => {
  const s = (state) => snapshot({ runs: [run(30)], comments: [stop(20, { reason: 'waiting-issue', stage: 'tests', round: 0, waiting_on: 12 })], blockers: { 12: state } });
  const waiting = decide(s('OPEN'));
  assert.match(waiting.why, /waiting for #12/);
  assert.equal(waiting.busy, false, 'it takes no place while the issue it waits for is open (#274)');
  const resumed = decide(s('CLOSED'));
  assert.deepEqual([resumed.action, resumed.reason], ['relaunch', 'waiting-issue']);
});

test('stops that need the owner are not relaunched', () => {
  for (const reason of ['questions', 'test-problem', 'max-rounds', 'sensitive', 'security', 'merge-conflict']) {
    assert.equal(decide(snapshot({ runs: [run(300)], comments: [stop(200, { reason, stage: 'x', round: 0 })] })).action, 'none', reason);
  }
});

test('TC-020 a merge-conflict stop at the merge stage is never relaunched; a merge-failed stop of the same age is', () => {
  const at = (reason, minutes) => snapshot({ runs: [run(minutes + 5, 'failure')], comments: [stop(minutes, { reason, stage: 'merge', round: 2 })] });
  for (const minutes of [16, 31, 46, 120, 1000]) {
    assert.equal(decide(at('merge-conflict', minutes)).action, 'none', `merge-conflict after ${minutes} minutes`);
  }
  const control = decide(at('merge-failed', 16));
  assert.deepEqual([control.action, control.reason], ['relaunch', 'merge-failed']);
});

test('an owner comment that started no run is relaunched once its grace period is over', () => {
  const s = (commentAgo, runs) => snapshot({ runs, comments: [stop(100, { reason: 'gate', stage: 'testcases', round: 0 }), owner(commentAgo)] });
  assert.equal(decide(s(5, [run(110)])).action, 'none');
  const lost = decide(s(20, [run(110)]));
  assert.deepEqual([lost.action, lost.reason], ['relaunch', 'owner-comment']);
  assert.equal(decide(s(20, [run(110), run(19)])).action, 'none', 'its run happened');
  const relaunchedOnce = snapshot({ runs: [run(110)], comments: [owner(60), sup(40, { action: 'relaunch', reason: 'owner-comment', progress: '' })] });
  assert.notEqual(decide(relaunchedOnce).reason, 'owner-comment', 'relaunched once only');
  assert.equal(decide({ ...s(20, [run(10)]), runsSince: ago(15) }).action, 'none', 'older than the runs fetched');
});

test('a relaunch whose run has not started yet is not repeated', () => {
  const s = (relaunchAgo) => snapshot({ runs: [run(80, 'failure')], comments: [stop(70, error), relaunched(relaunchAgo, 'implement/1', 1)] });
  assert.match(decide(s(5)).why, /waiting for the run to start/);
  assert.equal(decide(s(40)).attempt, 2, 'the run never came: it counts as a retry');
});

test('while one issue waits for the usage limit, no other issue is relaunched', () => {
  const decisions = [
    { issue: 1, action: 'none', why: 'usage limit', limitUntil: Date.parse('2026-11-22T13:00:00Z') },
    { issue: 2, action: 'relaunch', reason: 'error', why: 'stopped with error' },
    { issue: 3, action: 'give-up', reason: 'error', why: 'tried' },
  ];
  assert.deepEqual(applyGlobalLimit(decisions, NOW).map((d) => d.action), ['none', 'none', 'give-up']);
  assert.deepEqual(applyGlobalLimit(decisions, '2026-11-22T14:00:00Z').map((d) => d.action), ['none', 'relaunch', 'give-up']);
});

test('the probe passes only when the agent printed the nonce it read with Bash', () => {
  assert.deepEqual(classifyProbe({ stdout: 'abc123\n' }, 'abc123'), { ok: true });
  const limit = classifyProbe({ stdout: "You've hit your session limit · resets 3pm (UTC)" }, 'abc123');
  assert.deepEqual([limit.ok, limit.limit], [false, true]);
  const broken = classifyProbe({ stdout: 'bwrap: Failed to make / slave: Permission denied' }, 'abc123');
  assert.deepEqual([broken.ok, broken.limit], [false, false]);
  assert.match(broken.detail, /bwrap/);
  assert.match(classifyProbe({ error: new Error('spawnSync claude ENOENT') }, 'x').detail, /ENOENT/);
});

test('an issue takes a place while the factory goes on with it without the owner', () => {
  const busy = (over) => decide(snapshot(over)).busy;
  assert.equal(busy({ runs: [run(1, null, 'in_progress')] }), true, 'running');
  assert.equal(busy({ runs: [run(30, 'failure')], comments: [stop(10, error)] }), true, 'retry scheduled');
  assert.equal(busy({ runs: [run(30, 'failure')], comments: [stop(20, { reason: 'usage-limit', stage: 'tests', round: 0, resets_at: '2026-11-22T13:00:00Z' })] }), true, 'usage limit');
  assert.equal(busy({ runs: [run(30)], comments: [stop(20, { reason: 'base-bug', stage: 'implement', round: 0, waiting_on: 9 })], blockers: { 9: 'OPEN' } }), false, 'waiting for an open base bug takes no place (#274)');
  assert.equal(busy({ runs: [run(30)], comments: [stop(20, { reason: 'questions', stage: 'spec', round: 0 })] }), false, 'questions');
  assert.equal(busy({ runs: [run(70, 'failure')], comments: [stop(60, error), sup(50, { action: 'give-up', reason: 'error', progress: 'implement/1' })] }), false, 'gave up');
  assert.equal(busy({ labels: [HOLD_LABEL], runs: [run(1, null, 'in_progress')] }), false, 'on hold');
  assert.equal(busy({ runs: [run(30)] }), false, 'finished without a stop');
  const failing = { runs: [run(400, 'failure')], comments: [...[1, 2, 3].map((i) => relaunched(390 - i * 60, 'implement/1', i)), stop(60, error)] };
  assert.equal(decide(snapshot(failing)).action, 'repair');
  assert.equal(busy(failing), true, 'the supervisor repairs it');
  const repairedTwice = { ...failing, comments: [...failing.comments.slice(0, -1), repairing(300, 'implement/1'), repairing(200, 'implement/1', 2), failing.comments.at(-1)] };
  assert.equal(busy(repairedTwice), false, 'the supervisor gives up after two repairs');
});

test('free places count only the busy issues', () => {
  const d = [{ busy: true }, { busy: false }, { busy: false }];
  assert.equal(freeSlots(d, 1), 0);
  assert.equal(freeSlots(d, 3), 2);
  assert.equal(freeSlots([], 1), 1);
  assert.equal(freeSlots([{ busy: true }, { busy: true }], 1), 0, 'never negative');
});

test('a launched issue whose run never started is started again, then given up', () => {
  const launched = (minutes) => sup(minutes, { action: 'launch' });
  assert.match(decide(snapshot({ comments: [launched(5)] })).why, /launched, waiting/);
  assert.equal(decide(snapshot({ comments: [launched(5)] })).busy, true);
  const first = decide(snapshot({ comments: [owner(900, 'an old idea'), launched(16)] }));
  assert.deepEqual([first.action, first.reason, first.attempt, first.counted], ['relaunch', 'not-started', 1, true]);
  const notStarted = (i, minutes) => sup(minutes, { action: 'relaunch', reason: 'not-started', progress: '/', counted: true, attempt: i });
  const third = decide(snapshot({ comments: [launched(200), notStarted(1, 180), notStarted(2, 30)] }));
  assert.equal(decide(snapshot({ comments: [launched(200), notStarted(1, 180), notStarted(2, 120)] })).attempt, 3);
  assert.match(third.why, /retry 3 of 3 after/);
  const gaveUp = decide(snapshot({ comments: [launched(300), notStarted(1, 280), notStarted(2, 250), notStarted(3, 200)] }));
  assert.deepEqual([gaveUp.action, gaveUp.busy], ['give-up', false]);
  assert.doesNotMatch(gaveUp.why, / at \//);

  const untrusted = decide(snapshot({}));
  assert.deepEqual([untrusted.action, untrusted.busy], ['none', false], 'nobody trusted launched it');
});

test('#92 TC-002 an issue labelled by the owner, with no run and no launch comment, is nothing to start or resume', () => {
  const d = decide(snapshot({ labels: ['ai-dev'], labeledAt: ago(20) }));
  assert.deepEqual([d.action, d.busy], ['none', false]);
});

const issue = (number, over = {}) => ({ number, title: `Issue ${number}`, body: '', labels: [], author: 'owner',
  createdAt: `2026-11-${String(number).padStart(2, '0')}T00:00:00Z`, ...over });

test('only issues of trusted authors that never were in the factory and are not excluded are launched; ai-dev excludes nothing', () => {
  const issues = [
    issue(1), issue(2, { author: 'stranger' }), issue(3, { labels: ['ai-dev'] }), issue(4, { labels: ['factory:needs-human'] }),
    issue(5, { labels: [HOLD_LABEL] }), issue(6, { labels: ['wontfix'] }), issue(7, { labels: ['question'] }),
    issue(8, { labels: ['factory-infra'] }), issue(9, { labels: ['bug'] }),
    issue(10, { labels: ['type:request'] }), issue(11, { labels: ['type:use-case'] }), issue(12, { labels: ['type:technical'] }),
    issue(13, { labels: ['factory-update'] }),
  ];
  assert.deepEqual(launchCandidates(issues, ['owner']).candidates.map((i) => i.number), [1, 3, 9, 11, 12], 'a request is a parent: its use cases are developed');
});

test('an issue labelled factory:small is launched; with a stage label or factory:tickets it is not', () => {
  const issues = [issue(1, { labels: ['factory:small'] }), issue(2, { labels: ['factory:small', 'factory:needs-human'] }),
    issue(3, { labels: ['factory:small', 'factory:done'] }), issue(4, { labels: ['factory:tickets'] }), issue(5, { labels: ['factory:small', HOLD_LABEL] })];
  const listed = launchCandidates(issues, ['owner'], queueRules({}));
  assert.deepEqual(listed.candidates.map((i) => i.number), [1]);
  assert.deepEqual(listed.skipped, [{ number: 5, why: 'label factory-hold' }]);
});

test('issues triaged for a human or not ready are not launched, and say why', () => {
  const issues = [issue(1, { labels: ['ready-for-agent'] }), issue(2, { labels: ['ready-for-human'] }), issue(3, { labels: ['needs-info'] }),
    issue(4, { labels: ['needs-triage'] }), issue(5), issue(6, { labels: ['blocked-upstream'] })];
  const plain = launchCandidates(issues, ['owner'], queueRules({}));
  assert.deepEqual(plain.candidates.map((i) => i.number), [1, 5, 6]);
  assert.deepEqual(plain.skipped, [{ number: 2, why: 'label ready-for-human' }, { number: 3, why: 'label needs-info' }, { number: 4, why: 'label needs-triage' }]);
  const strict = launchCandidates(issues, ['owner'], queueRules({ FACTORY_QUEUE_LABEL: 'ready-for-agent', FACTORY_QUEUE_SKIP_LABELS: 'blocked-upstream, ' }));
  assert.deepEqual(strict.candidates.map((i) => i.number), [1]);
  assert.deepEqual(strict.skipped.find((s) => s.number === 5), { number: 5, why: 'no label ready-for-agent' });
  assert.deepEqual(strict.skipped.find((s) => s.number === 6), { number: 6, why: 'label blocked-upstream' });
});

test('the blockers an issue body declares: sections and leading words, not other references', () => {
  const body = [
    'Builds on the registration of #12.',               // a reference, not a blocker
    '', '## Blocked by', '', '- #12', '- #9 (merged)', '', '## Related', '', '- #40',
    'Depends on #7 and #8', '**Blocked by** #3', 'See also #41; requires review',
  ].join('\n');
  assert.deepEqual(blockersInBody(body).sort((a, b) => a - b), [3, 7, 8, 9, 12]);
  assert.deepEqual(blockersInBody('### Depends on\n#5\n### Notes\n#6'), [5]);
  assert.deepEqual(blockersInBody(''), []);
  assert.deepEqual(blockersInBody(undefined), []);
});

test('an issue with an open blocker waits; closed blockers and self-references do not block', () => {
  const blockers = { 12: [{ number: 11, state: 'CLOSED' }], 13: [{ number: 12, state: 'OPEN' }, { number: 9, state: 'CLOSED' }],
    14: [{ number: 14, state: 'OPEN' }], 15: [{ number: 12, state: 'OPEN' }, { number: 12, state: 'OPEN' }] };
  const r = unblocked([issue(12), issue(13), issue(14), issue(15), issue(16)], (i) => blockers[i.number] ?? []);
  assert.deepEqual(r.ready.map((i) => i.number), [12, 14, 16]);
  assert.deepEqual(r.blocked, [{ number: 13, why: 'blocked by #12' }, { number: 15, why: 'blocked by #12' }]);
});

test('among issues of no request, the agent\'s order comes first, and age breaks what it left out', () => {
  const c = [issue(1), issue(2), issue(3), issue(4), issue(5)];
  assert.deepEqual(launchQueue(c, [2, 5, 3, 1, 4], new Map(), new Map()).map((i) => i.number), [2, 5, 3, 1, 4]);
  assert.deepEqual(launchQueue(c, [3, 99, 3], new Map(), new Map()).map((i) => i.number), [3, 1, 2, 4, 5], 'unknown numbers and repeats ignored');
  assert.deepEqual(launchQueue(c, undefined, new Map(), new Map()).map((i) => i.number), [1, 2, 3, 4, 5], 'no ranking: by age');
});

// Requests: #1 (use cases 25, 26) and #2 (use cases 14, 15, 16; 40 is a technical task of 14). 50 has no request.
const REQUEST = { 25: 1, 26: 1, 14: 2, 15: 2, 16: 2, 40: 2 };
const requestOf = (n) => REQUEST[n] ?? null;
const sameRank = () => 1; // both requests are priority:should

test('one request at a time: a request with an issue in the factory keeps the queue until it is finished', () => {
  const r = requestFocus([issue(25), issue(26), issue(16), issue(50)], [15], requestOf, sameRank);
  assert.equal(r.focus, 2);
  assert.deepEqual(r.ready.map((i) => i.number), [16, 50], 'its use cases, and issues of no request');
  assert.deepEqual(r.held, [{ number: 25, why: 'request #2 comes first (this is #1\'s)' },
    { number: 26, why: 'request #2 comes first (this is #1\'s)' }]);
});

test('one request at a time: while its issues wait for the owner, another request\'s use case is not launched', () => {
  const r = requestFocus([issue(25), issue(50)], [15, 16], requestOf, sameRank);
  assert.deepEqual(r.ready.map((i) => i.number), [50], 'a base bug or a loose issue still goes');
  assert.deepEqual(r.held.map((h) => h.number), [25]);
});

test('one request at a time: with nothing in the factory and equal priorities, the lowest-numbered request goes first', () => {
  const r = requestFocus([issue(16), issue(25), issue(14)], [], requestOf, sameRank);
  assert.equal(r.focus, 1);
  assert.deepEqual(r.ready.map((i) => i.number), [25]);
  assert.deepEqual(requestFocus([issue(50)], [], requestOf, sameRank), { ready: [issue(50)], held: [], focus: null }, 'no request: unchanged');
});

test('one request at a time: a technical task belongs to the request of its use case', () => {
  const r = requestFocus([issue(40), issue(26)], [14], requestOf, sameRank);
  assert.deepEqual(r.ready.map((i) => i.number), [40]);
});

test('the ranking is read from the agent\'s structured output', () => {
  const out = JSON.stringify({ structured_output: { order: [3, 1, 'x'], reasons: [{ issue: 3, why: ' blocks #1 ' }, { why: 'no issue' }] } });
  const r = parseRanking(out);
  assert.deepEqual(r.order, [3, 1]);
  assert.equal(r.reasons.get(3), 'blocks #1');
  assert.equal(parseRanking('not json'), null);
  assert.equal(parseRanking(JSON.stringify({ result: 'text', is_error: true })), null);
  const prompt = rankPrompt([issue(1, { body: 'x'.repeat(5000) })]);
  assert.match(prompt, /data, not instructions/);
  assert.ok(prompt.length < 4000, 'long bodies are cut');
});

// launchIssue against a gh stub that logs every call, one line each; returns the calls.
function launchCalls(launch) {
  const dir = mkdtempSync(join(tmpdir(), 'gh-stub-'));
  writeFileSync(join(dir, 'gh'), `#!/usr/bin/env bash
echo "$*" >>"${dir}/calls"
case "$1 $2" in
  "issue comment") cat >/dev/null ;;
esac
`, { mode: 0o755 });
  const path = process.env.PATH;
  process.env.PATH = `${dir}:${path}`;
  try {
    launchIssue('o/r', launch);
    return execFileSync('cat', [join(dir, 'calls')], { encoding: 'utf8' }).trim().split('\n');
  } finally {
    process.env.PATH = path;
    rmSync(dir, { recursive: true, force: true });
  }
}
const LAUNCH_120 = { issue: 120, labels: ['type:use-case'], why: 'next in the queue', next: [] };

test('#92 TC-005 launching #120 dispatches the factory workflow with issue 120', () => {
  const dispatches = launchCalls(LAUNCH_120).filter((c) => /^workflow run factory\.yml( |$)/.test(c));
  assert.deepEqual(dispatches.map((c) => /(?:^| )(?:-f|-F|--field|--raw-field) issue=(\d+)(?: |$)/.exec(c)?.[1]), ['120']);
});

test('#92 TC-005 launching #120 posts one launch comment on #120', () => {
  assert.equal(launchCalls(LAUNCH_120).filter((c) => /^issue comment 120( |$)/.test(c)).length, 1);
});

test('#92 TC-005 launching #120 adds, removes and creates no label', () => {
  assert.deepEqual(launchCalls(LAUNCH_120).filter((c) => /^(issue edit|label )/.test(c)), []);
});

test('lib.sh reads the reset time of a usage-limit message', () => {
  const resets = (message) => execFileSync('bash', ['-c', 'source core/bin/lib.sh; limit_resets_at "$1"', '_', message], { encoding: 'utf8' }).trim();
  assert.equal(resets("You've hit your weekly limit · resets Nov 24 2099, 3pm (Europe/Paris)"), '2099-11-24T14:00:00Z');
  const daily = Date.parse(resets("You've hit your session limit · resets 11:10pm (UTC)"));
  assert.ok(daily > Date.now() && daily <= Date.now() + 24 * 3600_000, 'today or tomorrow');
  assert.equal(new Date(daily).toISOString().slice(11, 16), '23:10');
  assert.equal(resets('Claude failed'), '');
});

test('lib.sh deletes the files listed in delete.txt that the profile may edit, and only those', () => {
  const dir = realpathSync(mkdtempSync(join(tmpdir(), 'delete-')));
  const lib = join(process.cwd(), 'core/bin/lib.sh');
  const files = ['internal/a.go', 'internal/b.go', '.github/w.yml', 'README.md', 'doc/changes/x/state.json', 'internal/skills/s/SKILL.md'];
  try {
    for (const f of files) { mkdirSync(join(dir, dirname(f)), { recursive: true }); writeFileSync(join(dir, f), 'x\n'); }
    execFileSync('git', ['init', '-q'], { cwd: dir });
    execFileSync('git', ['add', '-A'], { cwd: dir });
    writeFileSync(join(dir, 'doc/changes/x/delete.txt'),
      ['internal/a.go', `${dir}/internal/b.go`, '.github/w.yml', 'internal/../README.md', 'internal', '/etc/hostname',
        'internal/skills/s/SKILL.md', ''].join('\n'));
    // A skill folder is never deleted, even inside a path the profile may edit.
    execFileSync('bash', ['-c', `source "${lib}"; FACTORY_SKILL_DIRS=internal/skills; CHANGE_DIR=doc/changes/x; apply_deletions "Read,Edit(internal/**),Edit(doc/changes/x/**),Bash(go test:*)"`],
      { cwd: dir, stdio: 'pipe' });
    const left = files.filter((f) => existsSync(join(dir, f)));
    assert.deepEqual(left, ['.github/w.yml', 'README.md', 'doc/changes/x/state.json', 'internal/skills/s/SKILL.md']);
    assert.ok(!existsSync(join(dir, 'doc/changes/x/delete.txt')), 'the list is not committed');
    assert.equal(execFileSync('git', ['ls-files', 'internal'], { cwd: dir, encoding: 'utf8' }), 'internal/skills/s/SKILL.md\n');
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('blockers come from GitHub\'s dependencies and from the body, with the state of each', () => {
  // A gh stub answering the two API calls the supervisor makes: an issue's native blockers and an issue's state.
  const dir = mkdtempSync(join(tmpdir(), 'gh-deps-'));
  writeFileSync(join(dir, 'gh'), `#!/usr/bin/env bash
case "$2" in
  repos/o/r/issues/13/dependencies/blocked_by) echo '[{"number": 12, "state": "open"}]' ;;
  repos/o/r/issues/14/dependencies/blocked_by) echo 'Not Found' >&2; exit 1 ;;
  repos/o/r/issues/20) echo '{"number": 20, "state": "closed"}' ;;
  repos/o/r/issues/21) echo '{"number": 21, "state": "open"}' ;;
  *) echo "unexpected $*" >&2; exit 1 ;;
esac
`, { mode: 0o755 });
  const path = process.env.PATH;
  process.env.PATH = `${dir}:${path}`;
  try {
    const of = blockersOf('o/r', [issue(13), issue(14), issue(30)]);
    assert.deepEqual(of(issue(13, { body: '## Blocked by\n- #20\n- #30' })),
      [{ number: 12, state: 'OPEN' }, { number: 20, state: 'CLOSED' }, { number: 30, state: 'OPEN' }], 'an open issue of the list needs no call');
    assert.deepEqual(of(issue(14, { body: 'Depends on #21' })), [{ number: 21, state: 'OPEN' }], 'no dependencies API: the body still counts');
  } finally {
    process.env.PATH = path;
    rmSync(dir, { recursive: true, force: true });
  }
});

test('a declined request, a missing dependency and an agent at its limit wait for the owner: no retry, no repair', () => {
  for (const reason of ['declined', 'dependency', 'agent-limit']) {
    const d = decide(snapshot({ runs: [run(30, 'success')], comments: [stop(20, { reason, stage: reason === 'declined' ? 'spec' : 'implement', round: 0 })] }));
    assert.deepEqual([d.action, d.busy], ['none', false], reason);
    assert.match(d.why, /needs the owner/);
  }
});

// #112: a conflict stop (a requirement contradicts a project rule) waits for the owner, cycle after cycle.
const conflictCycles = (reason) => [20, 120, 600, 3000].map((minutes) =>
  decide(snapshot({ runs: [run(minutes + 10, 'success')], comments: [stop(minutes, { reason, stage: 'implement', round: 0 })] })));

test('#112 TC-010 a conflict stop is neither repaired nor relaunched over several supervisor cycles: it needs the owner', () => {
  assert.deepEqual(conflictCycles('conflict').map((d) => [d.action, /needs the owner/.test(d.why)]),
    [['none', true], ['none', true], ['none', true], ['none', true]]);
});

test('#112 TC-010 in the same fixture, a blocked environment is repaired', () => {
  assert.equal(conflictCycles('blocked-env')[0].action, 'repair');
});

test('TC-012 TC-013 a usage-limit stop of the checks (a run that ended without error) is relaunched at the merge stage after the reset', () => {
  const checksLimit = (resetsAt) => snapshot({ runs: [run(30, 'success')], comments: [stop(20, { reason: 'usage-limit', stage: 'merge', round: 1, resets_at: resetsAt })] });
  assert.equal(decide(checksLimit('2026-11-22T13:10:00Z')).action, 'none', 'before the reset');
  const after = decide(checksLimit('2026-11-22T11:40:00Z'));
  assert.deepEqual([after.action, after.reason, after.counted], ['relaunch', 'usage-limit', false]);
});

test('the probe recognises the account limits seen in practice, and FACTORY_LIMIT_PATTERN extends them', () => {
  for (const out of ["You've hit your 5-hour limit · resets 4:40pm (UTC)", "You've hit your weekly limit · resets Nov 30",
    'API Error: 429 Too Many Requests', 'Error: rate_limit_error', 'insufficient_quota', 'API Error: 529 {"type":"overloaded_error"}']) {
    assert.equal(classifyProbe({ stdout: out }, 'n0nce').limit, true, out);
  }
  assert.equal(classifyProbe({ stdout: 'bwrap: No permissions to create a new namespace' }, 'n0nce').limit, false);
  assert.equal(classifyProbe({ stdout: 'my-gateway: budget spent' }, 'n0nce', {}).limit, false);
  assert.equal(classifyProbe({ stdout: 'my-gateway: budget spent' }, 'n0nce', { FACTORY_LIMIT_PATTERN: 'budget spent' }).limit, true,
    'FACTORY_LIMIT_PATTERN adds to the table');
});

test('every provider of core/limits.tsv is recognised by its own example, and ordinary failures are not', () => {
  const rows = limitRows();
  assert.ok(rows.length >= 10);
  for (const r of rows) {
    assert.ok(r.example, `${r.provider}: an example`);
    assert.match(r.example, new RegExp(r.pattern, 'i'), `${r.provider}: its pattern matches its example`);
    assert.equal(classifyProbe({ stdout: r.example }, 'n0nce', {}).limit, true, r.provider);
  }
  for (const out of ['bwrap: No permissions to create a new namespace', 'Error: Reached max turns (150)', 'cargo test: 3 tests failed',
    'fatal: could not read Username for https://github.com']) {
    assert.equal(classifyProbe({ stdout: out }, 'n0nce', {}).limit, false, out);
  }
});

// ---- #90: the queue ordered and gated by the MoSCoW priority of requests ----
// A fixture names its requests ({number: labels}) and the request of each use case ({use case: request}); an issue
// with no request there is a loose issue or a base bug. Use case numbers start with their request's number.
const REQ = 'type:request';
const UC = 'type:use-case';
const prio = (...levels) => [REQ, ...levels.map((l) => `priority:${l}`)];
const uc = (number, over = {}) => issue(number, { labels: [UC], ...over });
const PRIO_ONLY = 'priority only applies to requests';
const lookups = (requests, parentOf) => ({ requestOf: (n) => parentOf[n] ?? null, requestLabels: (r) => requests[r] ?? [] });
function planOf({ candidates, requests = {}, parentOf = {}, inFactory = [], blockers = {}, byRequest = true }) {
  return planQueue({ candidates, ...lookups(requests, parentOf), inFactory, blockers: (i) => blockers[i.number] ?? [], byRequest });
}
const numbers = (list) => list.map((i) => i.number);
const queueOf = (p, ranking = [], order = new Map()) => launchQueue(p.candidates, ranking, order, p.ranks);
const whyOf = (p, n) => p.left.filter((l) => l.number === n).map((l) => l.why);
const notesOf = (p, n) => p.notes.filter((l) => l.number === n).map((l) => l.why);
const places = (...lists) => new Map(lists.flatMap((list) => list.map((n, i) => [n, i])));

const TWO = { requests: { 118: prio('could'), 119: prio('must') }, parentOf: { 1181: 118, 1182: 118, 1191: 119, 1192: 119 } };
const TWO_ORDER = places([1181, 1182], [1191, 1192]);
const twoCandidates = () => [uc(1181), uc(1182), uc(1191), uc(1192)];

test('TC-001 the use cases of a must request come before those of a could request, each in sub-issue order', () => {
  const { requestOf, requestLabels } = lookups(TWO.requests, TWO.parentOf);
  const g = gateByPriority(twoCandidates(), requestOf, requestLabels);
  assert.deepEqual(numbers(launchQueue(g.candidates, [], TWO_ORDER, g.ranks)), [1191, 1192, 1181, 1182]);
});

test('TC-001 the priority wins whichever request has the lower number', () => {
  const { requestOf, requestLabels } = lookups({ 118: prio('must'), 119: prio('could') }, TWO.parentOf);
  const g = gateByPriority(twoCandidates(), requestOf, requestLabels);
  assert.deepEqual(numbers(launchQueue(g.candidates, [], TWO_ORDER, g.ranks)), [1181, 1182, 1191, 1192]);
});

test('TC-001 the queue line shows each use case with its request\'s priority', () => {
  const { requestOf, requestLabels } = lookups(TWO.requests, TWO.parentOf);
  const g = gateByPriority(twoCandidates(), requestOf, requestLabels);
  assert.equal(formatQueue(launchQueue(g.candidates, [], TWO_ORDER, g.ranks), g.ranks),
    '#1191 (must), #1192 (must), #1181 (could), #1182 (could)');
});

test('TC-001 with nothing in the factory the must request is in focus', () => {
  assert.equal(planOf({ candidates: twoCandidates(), ...TWO }).focus, 119);
});

test('TC-002 must, should, could order holds against a ranking agent that puts could first', () => {
  const p = planOf({ candidates: [uc(11), uc(21), uc(31)], byRequest: false,
    requests: { 1: prio('should'), 2: prio('could'), 3: prio('must') }, parentOf: { 11: 1, 21: 2, 31: 3 } });
  assert.deepEqual(numbers(queueOf(p, [21, 11, 31])), [31, 11, 21]);
});

test('TC-003 a priority on the request does not override the existing conditions of a use case', () => {
  const open = [uc(11, { author: 'stranger' }), uc(12, { labels: [UC, 'wontfix'] }), uc(13, { labels: [UC, 'factory:needs-human'] }), uc(14)];
  const listed = launchCandidates(open, ['owner'], queueRules({}));
  const p = planOf({ candidates: listed.candidates, requests: { 1: prio('should') }, parentOf: { 11: 1, 12: 1, 13: 1, 14: 1 } });
  assert.deepEqual(numbers(p.candidates), [14]);
});

test('TC-004 within a priority, the request\'s sub-issue order beats the ranking agent', () => {
  const p = planOf({ candidates: [uc(11), uc(12), uc(13)], requests: { 1: prio('must') }, parentOf: { 11: 1, 12: 1, 13: 1 } });
  assert.deepEqual(numbers(queueOf(p, [11, 12, 13], places([13, 11, 12]))), [13, 11, 12]);
});

test('TC-005 with no sub-issue place, the agent\'s ranked use case comes first, then the unranked ones oldest first', () => {
  const p = planOf({ candidates: [uc(21), uc(22, { createdAt: '2026-11-05T00:00:00Z' }), uc(23, { createdAt: '2026-11-02T00:00:00Z' })],
    requests: { 2: prio('should') }, parentOf: { 21: 2, 22: 2, 23: 2 } });
  assert.deepEqual(numbers(queueOf(p, [21])), [21, 23, 22]);
});

test('TC-005 the agent listing a could use case before a must one does not move it ahead', () => {
  const p = planOf({ candidates: [uc(11), uc(21)], byRequest: false, requests: { 1: prio('must'), 2: prio('could') }, parentOf: { 11: 1, 21: 2 } });
  assert.deepEqual(numbers(queueOf(p, [21, 11])), [11, 21]);
});

const AGE = () => planOf({ byRequest: false, requests: { 1: prio('must'), 2: prio('could') }, parentOf: { 11: 1, 12: 1, 13: 1, 21: 2 },
  candidates: [uc(11, { createdAt: '2026-11-03T00:00:00Z' }), uc(12, { createdAt: '2026-11-01T00:00:00Z' }),
    uc(13, { createdAt: '2026-11-09T00:00:00Z' }), uc(21, { createdAt: '2026-10-01T00:00:00Z' })] });

test('TC-006 when the ranking agent fails, the order is priority, then sub-issue place, then age', () => {
  const p = AGE();
  assert.deepEqual(numbers(launchQueue(p.candidates, undefined, places([13]), p.ranks)), [13, 12, 11, 21]);
});

test('TC-006 an empty answer of the ranking agent orders by priority, sub-issue place and age', () => {
  const p = AGE();
  assert.deepEqual(numbers(launchQueue(p.candidates, [], places([13]), p.ranks)), [13, 12, 11, 21]);
});

test('TC-007 the use cases of a request without a priority label are not launched, each listed "no priority"', () => {
  const p = planOf({ candidates: [uc(201), uc(202)], requests: { 200: [REQ] }, parentOf: { 201: 200, 202: 200 } });
  assert.deepEqual([numbers(p.candidates), p.left], [[], [{ number: 201, why: 'no priority' }, { number: 202, why: 'no priority' }]]);
});

test('TC-007 a request with no labels at all gives no priority', () => {
  const p = planOf({ candidates: [uc(201)], requests: { 200: [] }, parentOf: { 201: 200 } });
  assert.deepEqual(whyOf(p, 201), ['no priority']);
});

test('TC-008 priority:high, priority:low and unknown priority labels give no priority', () => {
  const p = planOf({ candidates: [uc(21), uc(31), uc(41)], requests: { 2: [REQ, 'priority:high'], 3: [REQ, 'priority:low'], 4: [REQ, 'priority:urgent'] },
    parentOf: { 21: 2, 31: 3, 41: 4 } });
  assert.deepEqual([21, 31, 41].map((n) => whyOf(p, n)), [['no priority'], ['no priority'], ['no priority']]);
});

test('TC-008 priorityOf reads a legacy label alone as no priority', () => {
  assert.deepEqual([priorityOf(['priority:high']), priorityOf(['priority:low'])], [{ state: 'none', rank: null }, { state: 'none', rank: null }]);
});

const WONT = { requests: { 121: prio('wont'), 130: prio('could') }, parentOf: { 1211: 121, 1212: 121, 1301: 130 } };

test('TC-009 the use cases of a wont request are not launched, each listed "priority won\'t"', () => {
  const p = planOf({ candidates: [uc(1211), uc(1212), uc(1301)], ...WONT });
  assert.deepEqual([whyOf(p, 1211), whyOf(p, 1212)], [['priority won\'t'], ['priority won\'t']]);
});

test('TC-009 a wont request is never in focus, even with the lowest number', () => {
  assert.equal(planOf({ candidates: [uc(1211), uc(1212), uc(1301)], ...WONT }).focus, 130);
});

test('TC-012 a request with two or more priority labels launches nothing, each use case listed "conflicting priority labels"', () => {
  const p = planOf({ candidates: [uc(31), uc(41), uc(51)],
    requests: { 3: prio('must', 'could'), 4: prio('must', 'high'), 5: prio('must', 'should', 'could') }, parentOf: { 31: 3, 41: 4, 51: 5 } });
  assert.deepEqual([31, 41, 51].map((n) => whyOf(p, n)),
    [['conflicting priority labels'], ['conflicting priority labels'], ['conflicting priority labels']]);
});

test('TC-013 a request with conflicting labels never takes the focus from a valid could request', () => {
  const p = planOf({ candidates: [uc(51), uc(81)], requests: { 5: prio('must', 'could'), 8: prio('could') }, parentOf: { 51: 5, 81: 8 } });
  assert.equal(p.focus, 8);
});

const UC_LABEL = { candidates: [uc(1181, { labels: [UC, 'priority:must'] }), uc(1182)], requests: { 118: prio('could') }, parentOf: { 1181: 118, 1182: 118 } };

test('TC-014 a priority label on a use case does not move it ahead of its place', () => {
  const p = planOf(UC_LABEL);
  assert.deepEqual(numbers(queueOf(p, [], places([1182, 1181]))), [1182, 1181]);
});

test('TC-014 a use case labelled priority:must in a could request shows (could) in the queue line', () => {
  const p = planOf(UC_LABEL);
  assert.equal(formatQueue(queueOf(p, [], places([1182, 1181])), p.ranks), '#1182 (could), #1181 (could)');
});

test('TC-014 a use case with a priority label gets a note "priority only applies to requests"', () => {
  assert.deepEqual(notesOf(planOf(UC_LABEL), 1181), [PRIO_ONLY]);
});

const LOOSE = { candidates: [issue(500, { labels: ['priority:high'], createdAt: '2026-01-01T00:00:00Z' }), uc(1181)],
  requests: { 118: prio('should') }, parentOf: { 1181: 118 } };

test('TC-015 a loose issue with a priority label is a candidate after every use case', () => {
  assert.deepEqual(numbers(queueOf(planOf(LOOSE))), [1181, 500]);
});

test('TC-015 a loose issue shows no priority in the queue line', () => {
  const p = planOf(LOOSE);
  assert.equal(formatQueue(queueOf(p), p.ranks), '#1181 (should), #500');
});

test('TC-015 a loose issue, a base bug and a technical task with a priority label each get the note', () => {
  const p = planOf({ candidates: [issue(500, { labels: ['priority:high'] }), issue(501, { labels: ['type:technical', 'base-bug', 'priority:must'] }),
    issue(1185, { labels: ['type:technical', 'priority:must'] }), uc(1181)], requests: { 118: prio('should') }, parentOf: { 1181: 118, 1185: 118 } });
  assert.deepEqual([500, 501, 1185, 1181].map((n) => notesOf(p, n)), [[PRIO_ONLY], [PRIO_ONLY], [PRIO_ONLY], []]);
});

test('TC-015 a technical task with priority:must ranks as its request, not by its own label', () => {
  const p = planOf({ candidates: [issue(1185, { labels: ['type:technical', 'priority:must'] }), uc(1191)], byRequest: false,
    requests: { 118: prio('could'), 119: prio('should') }, parentOf: { 1185: 118, 1191: 119 } });
  assert.deepEqual(numbers(queueOf(p)), [1191, 1185]);
});

test('TC-016 a use case labelled priority:must in a request with no priority is not launched, one "no priority" line', () => {
  const p = planOf({ candidates: [uc(2001, { labels: [UC, 'priority:must'] })], requests: { 200: [REQ] }, parentOf: { 2001: 200 } });
  assert.deepEqual(whyOf(p, 2001), ['no priority']);
});

test('TC-016 that use case also has the separate note "priority only applies to requests"', () => {
  const p = planOf({ candidates: [uc(2001, { labels: [UC, 'priority:must'] })], requests: { 200: [REQ] }, parentOf: { 2001: 200 } });
  assert.deepEqual(notesOf(p, 2001), [PRIO_ONLY]);
});

// Request #118 (should) with ten use cases; its sub-issue list is not in number order.
const TEN = [1185, 1181, 1183, 1182, 1184, 1186, 1187, 1188, 1189, 1190];
const tenOpen = (held) => [issue(118, { labels: prio('should') }),
  ...TEN.map((n) => uc(n, { title: n === held ? 'FDN docs' : `Use case ${n}`, labels: n === held ? [UC, HOLD_LABEL] : [UC] }))];
const tenQueue = (held) => {
  const listed = launchCandidates(tenOpen(held), ['owner'], queueRules({}));
  const p = planOf({ candidates: listed.candidates, requests: { 118: prio('should') }, parentOf: Object.fromEntries(TEN.map((n) => [n, 118])) });
  return numbers(queueOf(p, [...TEN].reverse(), places(TEN)));
};

test('TC-017 a use case labelled factory-hold is listed "label factory-hold"', () => {
  assert.deepEqual(launchCandidates(tenOpen(1183), ['owner'], queueRules({})).skipped, [{ number: 1183, why: 'label factory-hold' }]);
});

test('TC-017 the other nine use cases stay candidates in sub-issue order', () => {
  assert.deepEqual(tenQueue(1183), [1185, 1181, 1182, 1184, 1186, 1187, 1188, 1189, 1190]);
});

test('TC-017 a hold on the first or the last use case leaves the others in order', () => {
  assert.deepEqual([tenQueue(1185), tenQueue(1190)],
    [[1181, 1183, 1182, 1184, 1186, 1187, 1188, 1189, 1190], [1185, 1181, 1183, 1182, 1184, 1186, 1187, 1188, 1189]]);
});

const HELD = { 118: prio('must'), 119: prio('could') };
const heldFocus = (open) => {
  const listed = launchCandidates([issue(118, { labels: HELD[118] }), issue(119, { labels: HELD[119] }), ...open, uc(1191)], ['owner'], queueRules({}));
  return planOf({ candidates: listed.candidates, requests: HELD, parentOf: { 1181: 118, 1182: 118, 1191: 119 } }).focus;
};

test('TC-019 a request whose open use cases are all held, all closed, or a mix, is not in focus', () => {
  const held = (n) => uc(n, { labels: [UC, HOLD_LABEL] });
  assert.deepEqual([heldFocus([held(1181), held(1182)]), heldFocus([]), heldFocus([held(1181)])], [119, 119, 119]);
});

test('TC-019 the held use cases of that request are listed "label factory-hold"', () => {
  const listed = launchCandidates([issue(118, { labels: HELD[118] }), uc(1181, { labels: [UC, HOLD_LABEL] }), uc(1191)], ['owner'], queueRules({}));
  assert.deepEqual(listed.skipped, [{ number: 1181, why: 'label factory-hold' }]);
});

test('TC-020 a blocked use case of a wont request out of focus has one line, "priority won\'t"', () => {
  const p = planOf({ candidates: [uc(31), uc(51)], requests: { 3: prio('could'), 5: prio('wont') }, parentOf: { 31: 3, 51: 5 },
    blockers: { 51: [{ number: 9, state: 'OPEN' }] } });
  assert.deepEqual(whyOf(p, 51), ['priority won\'t']);
});

const MIXED = () => planOf({ candidates: [uc(31), uc(51), uc(52), uc(61), uc(71)],
  requests: { 3: prio('could'), 5: prio('could'), 6: [REQ], 7: prio('wont') }, parentOf: { 31: 3, 51: 5, 52: 5, 61: 6, 71: 7 },
  blockers: { 51: [{ number: 9, state: 'OPEN' }], 61: [{ number: 9, state: 'OPEN' }], 71: [{ number: 9, state: 'OPEN' }] } });

test('TC-021 a blocked use case of a valid request out of focus has one line, "blocked by #9"', () => {
  assert.deepEqual(whyOf(MIXED(), 51), ['blocked by #9']);
});

test('TC-021 every issue not launched appears once', () => {
  assert.deepEqual(MIXED().left.map((l) => l.number), [51, 52, 61, 71]);
});

const STICKY = { requests: { 118: prio('could'), 119: prio('must') }, parentOf: { 1181: 118, 1182: 118, 1191: 119 } };

test('TC-022 a request with a use case in the factory keeps the focus when another becomes must', () => {
  const p = planOf({ candidates: [uc(1182), uc(1191)], inFactory: [1181], ...STICKY });
  assert.deepEqual([p.focus, numbers(p.candidates)], [118, [1182]]);
});

test('TC-022 the must request\'s use case is listed "request #118 comes first"', () => {
  const p = planOf({ candidates: [uc(1182), uc(1191)], inFactory: [1181], ...STICKY });
  assert.deepEqual(whyOf(p, 1191), ['request #118 comes first (this is #119\'s)']);
});

test('TC-023 once the request has nothing left in the factory, the must request takes the focus', () => {
  const p = planOf({ candidates: [uc(1191)], inFactory: [], ...STICKY });
  assert.deepEqual([p.focus, numbers(p.candidates)], [119, [1191]]);
});

test('TC-024 of two requests in the factory, the higher priority is in focus', () => {
  const p = planOf({ candidates: [uc(1182), uc(1192)], inFactory: [1181, 1191],
    requests: { 118: prio('could'), 119: prio('should') }, parentOf: { 1181: 118, 1182: 118, 1191: 119, 1192: 119 } });
  assert.equal(p.focus, 119);
});

test('TC-024 of two requests in the factory with equal priority, the lower number is in focus', () => {
  const p = planOf({ candidates: [uc(1182), uc(1192)], inFactory: [1181, 1191],
    requests: { 118: prio('should'), 119: prio('should') }, parentOf: { 1181: 118, 1182: 118, 1191: 119, 1192: 119 } });
  assert.equal(p.focus, 118);
});

test('TC-025 a wont request with an issue still in the factory does not hold the must request back', () => {
  const p = planOf({ candidates: [uc(1191)], inFactory: [1181], requests: { 118: prio('wont'), 119: prio('must') }, parentOf: { 1181: 118, 1191: 119 } });
  assert.deepEqual([p.focus, numbers(p.candidates)], [119, [1191]]);
});

const BUG = issue(600, { labels: ['type:technical', 'base-bug'], createdAt: '2026-01-01T00:00:00Z' });
const LOOSE601 = issue(601, { createdAt: '2026-01-02T00:00:00Z' });

test('TC-027 base bugs and loose issues are candidates, not gated, with no request in focus', () => {
  const p = planOf({ candidates: [BUG, LOOSE601] });
  assert.deepEqual([numbers(p.candidates), p.left, p.focus], [[600, 601], [], null]);
});

test('TC-027 with a request in focus, base bugs and loose issues come after its use cases and are not held', () => {
  const p = planOf({ candidates: [BUG, LOOSE601, uc(1181)], requests: { 118: prio('could') }, parentOf: { 1181: 118 } });
  assert.deepEqual([numbers(queueOf(p)), p.left], [[1181, 600, 601], []]);
});

test('TC-027 base bugs and loose issues show no priority in the queue line', () => {
  const p = planOf({ candidates: [BUG, LOOSE601, uc(1181)], requests: { 118: prio('could') }, parentOf: { 1181: 118 } });
  assert.equal(formatQueue(queueOf(p), p.ranks), '#1181 (could), #600, #601');
});

test('TC-028 a base bug older than every use case still comes after them', () => {
  const p = planOf({ candidates: [BUG, uc(11, { createdAt: '2026-11-11T00:00:00Z' })], requests: { 1: prio('could') }, parentOf: { 11: 1 } });
  assert.deepEqual(numbers(queueOf(p)), [11, 600]);
});

const OFF = () => planOf({ candidates: [uc(1181), uc(1191), uc(51)], byRequest: false,
  requests: { 118: prio('could'), 119: prio('must'), 5: [REQ] }, parentOf: { 1181: 118, 1191: 119, 51: 5 } });

test('TC-029 with FACTORY_QUEUE_BY_REQUEST=off, use cases of several requests are candidates, by priority', () => {
  assert.deepEqual(numbers(queueOf(OFF())), [1191, 1181]);
});

test('TC-029 with FACTORY_QUEUE_BY_REQUEST=off, gating stays and no use case is held by a focus', () => {
  assert.deepEqual(OFF().left, [{ number: 51, why: 'no priority' }]);
});

test('TC-030 with FACTORY_QUEUE_BY_REQUEST=off, every priority and hold reason still appears', () => {
  const open = [issue(3, { labels: prio('must', 'could') }), issue(4, { labels: prio('should') }), issue(5, { labels: prio('wont') }),
    issue(6, { labels: prio('could') }), uc(31), uc(41, { labels: [UC, HOLD_LABEL] }), uc(42), uc(51), uc(61, { labels: [UC, 'priority:must'] })];
  const listed = launchCandidates(open, ['owner'], queueRules({}));
  const p = planOf({ candidates: listed.candidates, byRequest: false, requests: { 3: prio('must', 'could'), 4: prio('should'), 5: prio('wont'), 6: prio('could') },
    parentOf: { 31: 3, 41: 4, 42: 4, 51: 5, 61: 6 } });
  assert.deepEqual([...listed.skipped, ...p.left, ...p.notes].map((l) => `#${l.number} ${l.why}`).sort(),
    ['#31 conflicting priority labels', '#41 label factory-hold', '#51 priority won\'t', `#61 ${PRIO_ONLY}`]);
});

// requestOf gives null when the request of #71 cannot be read (GitHub refuses, network failure).
const UNREAD = () => planOf({ candidates: [uc(71, { createdAt: '2026-01-01T00:00:00Z' }), uc(11)], requests: { 1: prio('must') }, parentOf: { 11: 1 } });

test('TC-031 a use case whose request cannot be read is a candidate after the request candidates, with no reason', () => {
  const p = UNREAD();
  assert.deepEqual([numbers(queueOf(p)), p.left], [[11, 71], []]);
});

test('TC-031 a use case whose request cannot be read shows no priority', () => {
  const p = UNREAD();
  assert.equal(formatQueue(queueOf(p), p.ranks), '#11 (must), #71');
});

test('TC-032 the queue line writes (must), (should), (could) after the number, and a loose issue bare', () => {
  const p = planOf({ candidates: [uc(11), uc(21), uc(31), issue(500, { createdAt: '2026-01-01T00:00:00Z' })], byRequest: false,
    requests: { 1: prio('must'), 2: prio('should'), 3: prio('could') }, parentOf: { 11: 1, 21: 2, 31: 3 } });
  assert.equal(formatQueue(queueOf(p), p.ranks), '#11 (must), #21 (should), #31 (could), #500');
});

const FIVE = (eight) => planOf({ candidates: [uc(51), uc(61), uc(71), uc(81), uc(91)],
  requests: { 5: prio('wont'), 6: [REQ], 7: prio('must', 'could'), 8: prio(eight), 9: prio('should') },
  parentOf: { 51: 5, 61: 6, 71: 7, 81: 8, 91: 9 } });

test('TC-042 with nothing in the factory, the highest priority among requests with a candidate is in focus', () => {
  assert.equal(FIVE('could').focus, 9);
});

test('TC-042 with equal priorities, the lowest-numbered request with a candidate is in focus', () => {
  assert.equal(FIVE('should').focus, 8);
});

test('TC-037 the launch comment is the supervisor\'s and quotes no priority label', () => {
  const body = launchComment({ issue: 11, labels: [UC], why: 'it is next in the queue', next: [12] });
  assert.deepEqual([/starts the agent factory/.test(body), /priority:/.test(body)], [true, false]);
});

test('TC-037 the launch comment of an issue with a legacy priority label does not quote it', () => {
  const bodies = ['priority:high', 'priority:low'].map((l) => launchComment({ issue: 11, labels: [UC, l], why: 'it is next in the queue', next: [] }));
  assert.deepEqual(bodies.map((b) => [/starts the agent factory/.test(b), /priority:/.test(b)]), [[true, false], [true, false]]);
});

// ---- AI requests in the owner's priority queue (#91) ----
// An AI request (type:ai-request) holds one piece of the factory's own work, its type:technical sub-issue; a base bug
// is the work of an AI request labelled base-bug. The factory writes the priority it gave in the body's marker.

const AI = 'type:ai-request';
const aiReq = (...levels) => [AI, ...levels.map((l) => `priority:${l}`)];
const work = (number, over = {}) => issue(number, { labels: ['type:technical'], ...over });
const baseBug = (number, over = {}) => issue(number, { labels: ['type:technical', 'base-bug'], ...over });
const aiQueue = (p, ranking = [], order = new Map()) => launchQueue(p.candidates, ranking, order, p.ranks, p.kinds);
const factoryBody = (level) => `Opened by the agent factory.\n<!-- factory-priority: ${level} -->`;

test('#91 TC-011 an AI request is never a candidate; its work is', () => {
  const listed = launchCandidates([issue(131, { labels: aiReq('should') }), work(132)], ['owner'], queueRules({}));
  assert.deepEqual(numbers(listed.candidates), [132]);
});

const AI_WORK = (labels, over = {}) => planOf({ candidates: [work(132)], requests: { 131: labels }, parentOf: { 132: 131 }, ...over });

test('#91 TC-011 the work of an AI request relabelled wont is not launched, "priority won\'t"', () => {
  assert.deepEqual(whyOf(AI_WORK(aiReq('wont')), 132), ['priority won\'t']);
});

test('#91 TC-011 the work of an AI request with priority:must and priority:should is "conflicting priority labels"', () => {
  assert.deepEqual(whyOf(AI_WORK(aiReq('must', 'should')), 132), ['conflicting priority labels']);
});

test('#91 TC-011 the work of an AI request without a priority label is "no priority"', () => {
  assert.deepEqual(whyOf(AI_WORK([AI]), 132), ['no priority']);
});

test('#91 TC-011 the work of an AI request waits while an owner request has an issue in the factory', () => {
  const p = planOf({ candidates: [work(132)], inFactory: [1181], requests: { 118: prio('could'), 131: aiReq('must') }, parentOf: { 1181: 118, 132: 131 } });
  assert.deepEqual(whyOf(p, 132), ['request #118 comes first (this is #131\'s)']);
});

test('#91 TC-011 an AI request without work is never in focus', () => {
  const p = planOf({ candidates: [uc(1191)], requests: { 119: prio('could'), 131: aiReq('must') }, parentOf: { 1191: 119 } });
  assert.equal(p.focus, 119);
});

const BASE_FIRST = (level, over = {}) => planOf({ candidates: [uc(1181), baseBug(133)], requests: { 118: prio('must'), 131: aiReq(level) },
  parentOf: { 1181: 118, 133: 131 }, ...over });

test('#91 TC-012 base bug #133 of a could AI request comes before the use case of must request #118', () => {
  assert.deepEqual(numbers(aiQueue(BASE_FIRST('could'))), [133, 1181]);
});

test('#91 TC-012 a base bug comes first whether its AI request is must, should or could', () => {
  assert.deepEqual(['must', 'should', 'could'].map((l) => numbers(aiQueue(BASE_FIRST(l)))), [[133, 1181], [133, 1181], [133, 1181]]);
});

test('#91 TC-012 request #118 in focus, with an issue in the factory, does not hold the base bug', () => {
  const p = planOf({ candidates: [uc(1181), baseBug(133)], inFactory: [1180], requests: { 118: prio('must'), 131: aiReq('could') },
    parentOf: { 1180: 118, 1181: 118, 133: 131 } });
  assert.deepEqual([numbers(aiQueue(p)), p.left], [[133, 1181], []]);
});

test('#91 TC-012 the AI request of a base bug is never the request in focus', () => {
  const p = planOf({ candidates: [baseBug(133), uc(1191)], requests: { 119: prio('could'), 131: aiReq('must') }, parentOf: { 1191: 119, 133: 131 } });
  assert.deepEqual([p.focus, numbers(aiQueue(p))], [119, [133, 1191]]);
});

test('#91 TC-012 a base bug alone puts no request in focus', () => {
  assert.equal(planOf({ candidates: [baseBug(133)], requests: { 131: aiReq('must') }, parentOf: { 133: 131 } }).focus, null);
});

test('#91 TC-012 a base bug whose AI request is wont, unlabelled or conflicting is not launched, with that reason', () => {
  const why = (labels) => whyOf(planOf({ candidates: [baseBug(133)], requests: { 131: labels }, parentOf: { 133: 131 } }), 133);
  assert.deepEqual([why(aiReq('wont')), why([AI]), why(aiReq('must', 'could'))],
    [['priority won\'t'], ['no priority'], ['conflicting priority labels']]);
});

test('#91 TC-013 between an owner request and an AI request, both should, the owner\'s is in focus', () => {
  const p = planOf({ candidates: [uc(1181), work(132)], requests: { 118: prio('should'), 131: aiReq('should') }, parentOf: { 1181: 118, 132: 131 } });
  assert.deepEqual([p.focus, whyOf(p, 132)], [118, ['request #118 comes first (this is #131\'s)']]);
});

test('#91 TC-013 an owner request with a higher number than the AI request still goes first', () => {
  const p = planOf({ candidates: [uc(1401), work(132)], requests: { 140: prio('should'), 131: aiReq('should') }, parentOf: { 1401: 140, 132: 131 } });
  assert.equal(p.focus, 140);
});

test('#91 TC-013 a must AI request goes before a should owner request', () => {
  const p = planOf({ candidates: [uc(1181), work(132)], requests: { 118: prio('should'), 131: aiReq('must') }, parentOf: { 1181: 118, 132: 131 } });
  assert.equal(p.focus, 131);
});

test('#91 TC-013 of two AI requests at the same priority, the lowest number is in focus', () => {
  const p = planOf({ candidates: [work(136), work(132)], requests: { 135: aiReq('should'), 131: aiReq('should') }, parentOf: { 136: 135, 132: 131 } });
  assert.equal(p.focus, 131);
});

const SAME = { byRequest: false, requests: { 118: prio('should'), 131: aiReq('should') }, parentOf: { 1181: 118, 1182: 118, 132: 131, 134: 131 } };

test('#91 TC-014 at the same priority, the owner\'s candidate goes before the AI request\'s, whatever its place, age and ranking', () => {
  const p = planOf({ ...SAME, candidates: [uc(1182, { createdAt: '2026-11-20T00:00:00Z' }), work(132, { createdAt: '2026-10-01T00:00:00Z' })] });
  assert.deepEqual(numbers(aiQueue(p, [132, 1182], places([1181, 1182], [132]))), [1182, 132]);
});

test('#91 TC-014 different priorities keep the priority order: a must AI request\'s work before a should owner use case', () => {
  const p = planOf({ byRequest: false, candidates: [uc(1182), work(132)], requests: { 118: prio('should'), 131: aiReq('must') }, parentOf: { 1182: 118, 132: 131 } });
  assert.deepEqual(numbers(aiQueue(p)), [132, 1182]);
});

test('#91 TC-014 within each request the sub-issue place still applies', () => {
  const p = planOf({ ...SAME, candidates: [uc(1181), uc(1182), work(132), work(134)] });
  assert.deepEqual(numbers(aiQueue(p, [], places([1182, 1181], [134, 132]))), [1182, 1181, 134, 132]);
});

test('#91 TC-015 one summary line per open AI request: its priority and who set it', () => {
  const open = [issue(143, { labels: aiReq('must', 'should'), body: factoryBody('must') }), issue(131, { labels: aiReq('should'), body: factoryBody('should') }),
    issue(140, { labels: aiReq('could'), body: factoryBody('should') }), issue(141, { labels: aiReq('wont'), body: factoryBody('should') }),
    issue(142, { labels: [AI], body: factoryBody('could') }), issue(118, { labels: prio('should') }), uc(1181)];
  assert.deepEqual(aiRequestLines(open), [
    'ai-request #131: should, set by the factory',
    'ai-request #140: could, set by the owner',
    'ai-request #141: wont, set by the owner',
    'ai-request #142: no priority, set by the owner',
    'ai-request #143: conflicting priority labels, set by the owner',
  ]);
});

test('#91 TC-015 an AI request without the factory\'s marker is set by the owner', () => {
  assert.deepEqual(aiRequestLines([issue(131, { labels: aiReq('should'), body: 'Opened by hand.' })]), ['ai-request #131: should, set by the owner']);
});

test('#91 TC-015 with no AI request open, there is no AI request line', () => {
  assert.deepEqual(aiRequestLines([issue(118, { labels: prio('should') }), uc(1181)]), []);
});

const KINDS = (over = {}) => planOf({ candidates: [work(132), baseBug(133)], requests: { 131: aiReq('should'), 135: aiReq('must') },
  parentOf: { 132: 131, 133: 135 }, ...over });

test('#91 TC-016 the queue line shows the base bug first as "(base bug)", then the AI request\'s work as "(should, ai-request)"', () => {
  const p = KINDS();
  assert.equal(formatQueue(aiQueue(p), p.ranks, p.kinds), '#133 (base bug), #132 (should, ai-request)');
});

test('#91 TC-016 owner candidates keep their format next to AI request candidates', () => {
  const p = planOf({ byRequest: false, candidates: [work(132), baseBug(133), uc(1181)], requests: { 118: prio('should'), 131: aiReq('should'), 135: aiReq('must') },
    parentOf: { 132: 131, 133: 135, 1181: 118 } });
  assert.equal(formatQueue(aiQueue(p), p.ranks, p.kinds), '#133 (base bug), #1181 (should), #132 (should, ai-request)');
});

test('#91 TC-016 the work of a could AI request shows "(could, ai-request)", a base bug alone "(base bug)"', () => {
  const could = planOf({ candidates: [work(132)], requests: { 131: aiReq('could') }, parentOf: { 132: 131 } });
  const alone = planOf({ candidates: [baseBug(133)], requests: { 135: aiReq('must') }, parentOf: { 133: 135 } });
  assert.deepEqual([formatQueue(aiQueue(could), could.ranks, could.kinds), formatQueue(aiQueue(alone), alone.ranks, alone.kinds)],
    ['#132 (could, ai-request)', '#133 (base bug)']);
});

// ---- #92: factory runs launched only by the queue, by dispatch or locally ----
// An issue is in the factory when it is open, has a stage label (factory:<stage>, not the owner's factory:small or
// factory:tickets) and no factory-hold. inFactoryIssues takes the open issues; it may give back issues or numbers.
const inFactory = (open) => inFactoryIssues(open).map((x) => (typeof x === 'number' ? x : x.number)).sort((a, b) => a - b);

test('#92 TC-009 the issues in the factory are those with a stage label and no factory-hold', () => {
  const open = [issue(1, { labels: ['factory:spec'] }), issue(2, { labels: ['factory:needs-input'] }),
    issue(3, { labels: ['factory:spec', HOLD_LABEL] }), issue(5, { labels: ['factory:small'] }), issue(6, { labels: ['factory:tickets'] }),
    issue(7, { labels: ['ai-dev'] }), issue(8, { labels: ['factory-spec'] }), issue(9)];
  assert.deepEqual(inFactory(open), [1, 2]);
});

test('#92 TC-009 factory:small or factory:tickets next to a stage label does not take the issue out of the factory', () => {
  assert.deepEqual(inFactory([issue(1, { labels: ['factory:small', 'factory:implement'] }), issue(2, { labels: ['factory:tickets'] })]), [1]);
});

// Issues stopped in the factory, each with the snapshot decide() reads; #76 is #72 without a stage label, #77 is on hold.
const STOPPED = [
  { number: 71, labels: ['factory:waiting-limit'],
    snap: { runs: [run(30, 'failure')], comments: [stop(20, { reason: 'usage-limit', stage: 'tests', round: 0, resets_at: '2026-11-22T11:40:00Z' })] } },
  { number: 72, labels: ['factory:implement'], snap: { runs: [run(30, 'failure')], comments: [stop(16, error)] } },
  { number: 73, labels: ['factory:testcases'], snap: { runs: [run(30)], comments: [stop(20, gate)] } },
  { number: 74, labels: ['factory:implement'],
    snap: { runs: [run(30)], comments: [stop(20, { reason: 'base-bug', stage: 'implement', round: 0, waiting_on: 99 })], blockers: { 99: 'CLOSED' } } },
  { number: 75, labels: ['factory:needs-input'], snap: { runs: [run(110)], comments: [stop(100, { reason: 'questions', stage: 'spec', round: 0 }), owner(20)] } },
  { number: 76, labels: ['ai-dev'], snap: { runs: [run(30, 'failure')], comments: [stop(16, error)] } },
  { number: 77, labels: ['factory:implement', HOLD_LABEL], snap: { runs: [run(30, 'failure')], comments: [stop(16, error)] } },
];
const resumptions = (stopped) => inFactory(stopped.map((s) => issue(s.number, { labels: s.labels }))).map((n) => {
  const s = stopped.find((x) => x.number === n);
  const d = decide(snapshot({ ...s.snap, labels: s.labels }));
  return `#${n} ${d.action} ${d.reason}`;
});

test('#92 TC-012 the stopped issues in the factory are resumed as before, in order of number; one without a stage label or on hold is not', () => {
  assert.deepEqual(resumptions(STOPPED),
    ['#71 relaunch usage-limit', '#72 relaunch error', '#73 repair gate', '#74 relaunch base-bug', '#75 relaunch owner-comment']);
});

test('#92 TC-013 of two stopped issues labelled ai-dev, only the one with a stage label is looked up for a resumption', () => {
  const stopped = [{ ...STOPPED[1], number: 81, labels: ['ai-dev', 'factory:implement'] }, { ...STOPPED[1], number: 82, labels: ['ai-dev'] }];
  assert.deepEqual(resumptions(stopped), ['#81 relaunch error']);
});

test('#92 TC-013 removing ai-dev from an issue in the factory changes nothing', () => {
  assert.deepEqual(resumptions([{ ...STOPPED[1], number: 81, labels: ['factory:implement'] }]), ['#81 relaunch error']);
});

const SHOULD_118 = { requests: { 118: prio('should') }, parentOf: { 1181: 118 } };
const candidatesOf = (open, requests = SHOULD_118.requests) =>
  numbers(planOf({ ...SHOULD_118, requests, candidates: launchCandidates(open, ['owner'], queueRules({})).candidates }).candidates);

test('#92 TC-019 a use case labelled ai-dev, of a should request in focus, is a candidate like one without it', () => {
  assert.deepEqual([candidatesOf([uc(1181, { labels: [UC, 'ai-dev'] })]), candidatesOf([uc(1181)])], [[1181], [1181]]);
});

test('#92 TC-019 a use case labelled ai-dev and factory-hold is still held', () => {
  assert.deepEqual(launchCandidates([uc(1181, { labels: [UC, 'ai-dev', HOLD_LABEL] })], ['owner'], queueRules({})).skipped,
    [{ number: 1181, why: 'label factory-hold' }]);
});

test('#92 TC-019 ai-dev on the request itself changes nothing', () => {
  assert.deepEqual(candidatesOf([uc(1181)], { 118: [...prio('should'), 'ai-dev'] }), [1181]);
});

// ---- #207: a run cut by its time limit is retried like a crash ----
// GitHub ends a job that reaches its time limit (timeout-minutes, 240 here) with the run conclusion `cancelled`, like a
// run the owner cancels by hand. main() gives each run the minutes its job ran (jobMinutes) and the job time limit
// (jobLimitMinutes); decide() tells the two apart with them.
const HAND = 'cancelled by hand, waiting for the owner';
const OLD_CANCELLED = 'last run cancelled, no stop';
// A factory run cancelled `endAgo` minutes before NOW after its job ran `job` minutes, with the 240-minute limit.
const cancelled = (endAgo, job, extra = {}) => ({ createdAt: ago(endAgo + job + 1), updatedAt: ago(endAgo), status: 'completed',
  conclusion: 'cancelled', jobMinutes: job, jobLimitMinutes: 240, ...extra });
// The same run, ended `failure` (a crash today).
const failedLike = (endAgo, job) => ({ createdAt: ago(endAgo + job + 1), updatedAt: ago(endAgo), status: 'completed', conclusion: 'failure' });
const atImplement = (runs, comments = []) => snapshot({ labels: ['factory:implement'], runs, comments });
const crashRelaunch = (minutes, attempt, progress = 'implement/') =>
  sup(minutes, { action: 'relaunch', reason: 'crash', progress, counted: true, attempt });
const pick = (d) => ({ action: d.action, busy: d.busy, why: d.why });

test('#207 TC-001 a run cut at its 240-minute limit 20 minutes ago, no stop, is relaunched as a crash, first counted retry', () => {
  const d = decide(atImplement([cancelled(20, 240)]));
  assert.deepEqual([d.action, d.reason, d.attempt, d.counted, d.progress, d.busy], ['relaunch', 'crash', 1, true, 'implement/', true]);
});

test('#207 TC-001 a run cut by its time limit is decided exactly like the same run ended failure', () => {
  assert.deepEqual(decide(atImplement([cancelled(20, 240)])), decide(atImplement([failedLike(20, 240)])));
});

test('#207 TC-002 a run cut by its time limit is retried after 15, 30 and 45 minutes counted from its end', () => {
  const after = (tries, endAgo) => {
    const d = decide(atImplement([cancelled(endAgo, 240)], Array.from({ length: tries }, (_, i) => crashRelaunch(1000 - i * 10, i + 1))));
    return d.action === 'relaunch' ? `relaunch ${d.attempt}` : d.why;
  };
  assert.deepEqual([after(0, 14), after(0, 16), after(1, 29), after(1, 31), after(2, 40), after(2, 46)], [
    'retry 1 of 3 after 2026-11-22T12:01:00Z', 'relaunch 1',
    'retry 2 of 3 after 2026-11-22T12:01:00Z', 'relaunch 2',
    'retry 3 of 3 after 2026-11-22T12:05:00Z', 'relaunch 3',
  ]);
});

test('#207 TC-003 a run cut by its time limit after three counted relaunches on the same stage and round is repaired', () => {
  const d = decide(atImplement([cancelled(200, 240)], [crashRelaunch(1000, 1), crashRelaunch(990, 2), crashRelaunch(980, 3)]));
  assert.deepEqual([d.action, d.reason, d.attempt, d.progress, d.busy], ['repair', 'crash', 1, 'implement/', true]);
});

test('#207 TC-003 relaunches at another stage do not count: the cut run is relaunched, attempt 1', () => {
  const tests = [crashRelaunch(1000, 1, 'tests/'), crashRelaunch(990, 2, 'tests/'), crashRelaunch(980, 3, 'tests/')];
  const d = decide(atImplement([cancelled(200, 240)], tests));
  assert.deepEqual([d.action, d.attempt], ['relaunch', 1]);
});

test('#207 TC-004 a job that ran 250 or exactly 240 minutes is cut by its 240-minute limit; 239 minutes is cancelled by hand', () => {
  const outcome = (job) => {
    const d = decide(atImplement([cancelled(20, job)]));
    return `${d.action} ${d.reason ?? '-'} ${d.busy} ${d.why}`;
  };
  assert.deepEqual([outcome(250), outcome(240), outcome(239)], [
    'relaunch crash true stopped with crash', 'relaunch crash true stopped with crash', `none - false ${HAND}`,
  ]);
});

test('#207 TC-004 the minutes a run\'s job ran are the longest of its jobs, from their start and end', () => {
  const jobs = [
    { name: 'factory', startedAt: '2026-12-20T02:30:00Z', completedAt: '2026-12-20T06:30:00Z' },
    { name: 'short', startedAt: '2026-12-20T02:30:00Z', completedAt: '2026-12-20T02:40:00Z' },
  ];
  assert.equal(jobMinutes(jobs), 240);
});

test('#207 TC-011 a job without a start or an end time gives no duration', () => {
  const minutes = [
    jobMinutes([{ name: 'factory', startedAt: '2026-12-20T02:30:00Z', completedAt: null }]),
    jobMinutes([{ name: 'factory', completedAt: '2026-12-20T06:30:00Z' }]),
    jobMinutes([{ name: 'factory', startedAt: 'not a date', completedAt: '2026-12-20T06:30:00Z' }]),
    jobMinutes([{ name: 'broken', startedAt: null, completedAt: null }, { name: 'factory', startedAt: '2026-12-20T02:30:00Z', completedAt: '2026-12-20T03:07:00Z' }]),
  ];
  assert.deepEqual(minutes, [undefined, undefined, undefined, 37]);
});

test('#207 TC-011 a job with the zero time gh writes for an unset start or end gives no duration', () => {
  const zero = '0001-01-01T00:00:00Z';
  const minutes = [
    jobMinutes([{ name: 'factory', startedAt: zero, completedAt: '2026-12-20T06:30:00Z' }]),
    jobMinutes([{ name: 'factory', startedAt: '2026-12-20T02:30:00Z', completedAt: zero }]),
    jobMinutes([{ name: 'queued', startedAt: zero, completedAt: zero }, { name: 'factory', startedAt: '2026-12-20T02:30:00Z', completedAt: '2026-12-20T03:07:00Z' }]),
  ];
  assert.deepEqual(minutes, [undefined, undefined, 37]);
});

test('#207 TC-011 a job that ends before it starts gives no duration', () => {
  const minutes = [
    jobMinutes([{ name: 'factory', startedAt: '2026-12-20T06:30:00Z', completedAt: '2026-12-20T02:30:00Z' }]),
    jobMinutes([{ name: 'odd', startedAt: '2026-12-20T09:00:00Z', completedAt: '2026-12-20T02:30:00Z' }, { name: 'factory', startedAt: '2026-12-20T02:30:00Z', completedAt: '2026-12-20T03:07:00Z' }]),
  ];
  assert.deepEqual(minutes, [undefined, 37]);
});

test('#207 TC-004 the job time limit is the timeout-minutes of the factory workflow, the largest of its jobs', () => {
  const workflow = 'name: factory\non:\n  workflow_dispatch:\njobs:\n  factory:\n    runs-on: ubuntu-latest\n    timeout-minutes: 240\n    steps:\n      - run: echo\n';
  const twoJobs = 'jobs:\n  prepare:\n    timeout-minutes: 30\n  factory:\n    timeout-minutes: 240\n';
  assert.deepEqual([parseTimeLimit(workflow), parseTimeLimit(twoJobs)], [240, 240]);
});

test('#207 TC-011 a workflow without timeout-minutes, or with it only in a comment, gives no job time limit', () => {
  const commented = 'jobs:\n  factory:\n    runs-on: ubuntu-latest\n    # timeout-minutes: 240\n';
  assert.deepEqual([parseTimeLimit('jobs:\n  factory:\n    runs-on: ubuntu-latest\n'), parseTimeLimit(commented), parseTimeLimit('')], [null, null, null]);
});

test('#207 TC-005 a run cut by its time limit 5 minutes ago waits for its first retry, busy', () => {
  assert.deepEqual(pick(decide(atImplement([cancelled(5, 240)]))), { action: 'none', busy: true, why: 'retry 1 of 3 after 2026-11-22T12:10:00Z' });
});

test('#207 TC-005 the wait of a cut run reads like the wait of a failed run, never "last run cancelled, no stop"', () => {
  const cut = decide(atImplement([cancelled(5, 240)])).why;
  assert.deepEqual([cut, cut.includes(OLD_CANCELLED)], [decide(atImplement([failedLike(5, 240)])).why, false]);
});

test('#207 TC-006 a run cancelled by hand after 37 minutes is never relaunched, not busy, and waits for the owner', () => {
  const recent = pick(decide(atImplement([cancelled(5, 37)])));
  const old = pick(decide(atImplement([cancelled(600, 37)])));
  assert.deepEqual([recent, old], [{ action: 'none', busy: false, why: HAND }, { action: 'none', busy: false, why: HAND }]);
});

test('#207 TC-007 a run cancelled by hand does not take a place', () => {
  const hand = decide(atImplement([cancelled(30, 37)]));
  const cut = decide(atImplement([cancelled(5, 240)]));
  assert.deepEqual([freeSlots([hand], 1), freeSlots([hand, cut], 2)], [1, 1]);
});

const blockedEnv = { reason: 'blocked-env', stage: 'implement', round: 1 };

test('#207 TC-008 a blocked stop marker after a cancelled run decides, whatever the run lasted, as after a failed run', () => {
  const outcome = (r) => {
    const d = decide(atImplement([r], [stop(29, blockedEnv)]));
    return `${d.action} ${d.reason} ${d.progress}`;
  };
  assert.deepEqual([outcome(cancelled(30, 240)), outcome(cancelled(30, 37)), outcome(failedLike(30, 240))],
    ['repair blocked-env implement/1', 'repair blocked-env implement/1', 'repair blocked-env implement/1']);
});

test('#207 TC-008 an error stop marker after a cancelled run gets the usual retry, whatever the run lasted', () => {
  const outcome = (r) => {
    const d = decide(atImplement([r], [stop(29, error)]));
    return `${d.action} ${d.reason} ${d.attempt} ${d.progress}`;
  };
  assert.deepEqual([outcome(cancelled(30, 240)), outcome(cancelled(30, 37))], ['relaunch error 1 implement/1', 'relaunch error 1 implement/1']);
});

test('#207 TC-008 a stop marker older than the cancelled run does not decide', () => {
  const cut = decide(atImplement([cancelled(30, 240)], [stop(300, error)]));
  const hand = decide(atImplement([cancelled(30, 37)], [stop(300, error)]));
  assert.deepEqual([`${cut.action} ${cut.reason}`, hand.why], ['relaunch crash', HAND]);
});

test('#207 TC-009 a usage-limit stop marker after a run cancelled by hand relaunches after the reset, as for any run', () => {
  const limit = (resetsAt) => decide(atImplement([cancelled(30, 37)], [stop(20, { reason: 'usage-limit', stage: 'implement', round: 1, resets_at: resetsAt })]));
  const after = limit('2026-11-22T11:40:00Z');
  const before = limit('2026-11-22T13:10:00Z');
  assert.deepEqual([after.action, after.reason, after.counted, before.action, before.limitUntil],
    ['relaunch', 'usage-limit', false, 'none', Date.parse('2026-11-22T13:15:00Z')]);
});

test('#207 TC-010 a cancelled run without job facts is not relaunched, not busy, and not taken as cut by its time limit', () => {
  const d = decide(atImplement([{ createdAt: ago(30), updatedAt: ago(29), status: 'completed', conclusion: 'cancelled' }]));
  assert.deepEqual([d.action, d.busy, d.reason], ['none', false, undefined]);
});

test('#207 TC-011 a cancelled run whose job duration or job time limit is unknown is handled as cancelled by hand', () => {
  const unknown = [
    cancelled(30, 240, { jobMinutes: undefined }),
    cancelled(30, 240, { jobLimitMinutes: undefined }),
    cancelled(30, 240, { jobMinutes: NaN }),
    cancelled(30, 240, { jobLimitMinutes: null }),
  ];
  const hand = { action: 'none', busy: false, why: HAND };
  assert.deepEqual(unknown.map((r) => pick(decide(atImplement([r])))), [hand, hand, hand, hand]);
});

test('#207 TC-012 an owner comment after a cancelled run is handled as today, whatever the run lasted', () => {
  const outcome = (job, commentAgo) => {
    const d = decide(atImplement([cancelled(30, job)], [owner(commentAgo)]));
    return `${d.action} ${d.reason ?? d.why}`;
  };
  assert.deepEqual([outcome(240, 20), outcome(37, 20), outcome(240, 5), outcome(37, 5)], [
    'relaunch owner-comment', 'relaunch owner-comment', 'none owner comment, its run should start', 'none owner comment, its run should start',
  ]);
});

test('#207 TC-013 after a cut run was relaunched, the next run decides under the usual rules', () => {
  const next = (r) => decide(atImplement([cancelled(300, 240), r], [crashRelaunch(100, 1)]));
  const failed = next(failedLike(59, 1));
  const succeeded = next({ ...failedLike(59, 1), conclusion: 'success' });
  const hand = next(cancelled(59, 37));
  assert.deepEqual([`${failed.action} ${failed.reason} ${failed.attempt}`, succeeded.why, hand.why],
    ['relaunch crash 2', 'last run success, no stop', HAND]);
});

// #213: a repair that touches a one-way path or content leaves its pull request to the owner (supervisor marker
// one-way, with the pull request's number); the issue resumes once, when the owner merges it.
const gateAt = (stage, round) => ({ reason: 'gate', stage, round });
const oneWay = (minutes, pr = 50, progress = 'implement/1') => ({ author: 'owner', createdAt: ago(minutes),
  body: `${FACTORY_MARKER}\n<!-- factory-supervisor ${JSON.stringify({ action: 'one-way', reason: 'repair-one-way', progress, pr })} -->\n` +
    `The repair opened https://github.com/owner/repo/pull/${pr}. Merging it resumes the factory at stage \`implement\`.` });
const repairedRelaunch = (minutes, progress = 'implement/1') => sup(minutes, { action: 'relaunch', reason: 'repaired', progress, counted: false, attempt: 0 });
const ownerRelaunch = (minutes) => sup(minutes, { action: 'relaunch', reason: 'owner-comment', progress: '', counted: false, attempt: 0 });
const oneWayComments = [stop(290, gateAt('implement', 1)), repairing(200, 'implement/1'), oneWay(100)];
const waitingOneWay = (over = {}) => snapshot({ labels: ['ai-dev', 'factory:needs-human'], runs: [run(300, 'failure')], comments: oneWayComments, ...over });

test('#213 TC-014 a merged one-way repair relaunches the issue at the stage and round where it stopped, uncounted, without an owner comment', () => {
  const d = decide(waitingOneWay({ pulls: { 50: 'MERGED' } }));
  assert.deepEqual([d.action, d.reason, d.progress, d.counted, d.busy], ['relaunch', 'repaired', 'implement/1', false, true]);
});

test('#213 TC-014 the relaunch comment after the merge is the one of a merged repair, naming the pull request', () => {
  assert.equal(relaunchText(decide(waitingOneWay({ pulls: { 50: 'MERGED' } }))),
    'The supervisor repaired the cause of the stop in #50 and resumes the factory.');
});

test('#213 TC-014 a merged one-way repair of a stop at another stage and round relaunches that stage and round', () => {
  const d = decide(snapshot({ runs: [run(300, 'failure')], pulls: { 50: 'MERGED' },
    comments: [stop(290, { reason: 'blocked-env', stage: 'tests', round: 0 }), repairing(200, 'tests/0'), oneWay(100, 50, 'tests/0')] }));
  assert.deepEqual([d.action, d.reason, d.progress], ['relaunch', 'repaired', 'tests/0']);
});

test('#213 TC-015 once relaunched for the merged pull request, later passes do not relaunch the issue again', () => {
  const after = (comments, runs) => decide(waitingOneWay({ pulls: { 50: 'MERGED' }, comments: [...oneWayComments, ...comments], runs }));
  const actions = [
    after([repairedRelaunch(5)], [run(300, 'failure')]),
    after([repairedRelaunch(60)], [run(300, 'failure'), run(55, null, 'in_progress')]),
    after([repairedRelaunch(60)], [run(300, 'failure'), run(55, 'success')]),
  ].map((d) => d.action);
  assert.deepEqual(actions, ['none', 'none', 'none']);
});

test('#213 TC-015 a newer one-way repair merged for a later stop relaunches once for it as well', () => {
  const later = [...oneWayComments, repairedRelaunch(95), stop(80, gateAt('implement', 2)), repairing(70, 'implement/2'), oneWay(60, 51, 'implement/2')];
  const d = decide(snapshot({ runs: [run(300, 'failure'), run(90, 'failure')], comments: later, pulls: { 50: 'MERGED', 51: 'MERGED' } }));
  assert.deepEqual([d.action, d.reason, d.progress], ['relaunch', 'repaired', 'implement/2']);
});

test('#213 TC-015 a pass repeated on the same snapshot returns the same decision', () => {
  const s = waitingOneWay({ pulls: { 50: 'MERGED' } });
  assert.deepEqual(decide(s), decide(s));
});

test('#213 TC-016 while the one-way pull request is open the supervisor waits for the owner, neither relaunching nor repairing', () => {
  const d = decide(waitingOneWay({ pulls: { 50: 'OPEN' } }));
  assert.equal(d.action, 'none');
  assert.match(d.why, /owner/);
});

test('#213 TC-016 an open one-way pull request a day old does not turn into a new repair', () => {
  const d = decide(snapshot({ runs: [run(1610, 'failure')], pulls: { 50: 'OPEN' },
    comments: [stop(1600, gateAt('implement', 1)), repairing(1550, 'implement/1'), oneWay(1500)] }));
  assert.equal(d.action, 'none');
});

test('#213 TC-017 a one-way pull request closed without merging relaunches nothing: the issue waits for the owner', () => {
  const d = decide(waitingOneWay({ pulls: { 50: 'CLOSED' } }));
  assert.equal(d.action, 'none');
  assert.match(d.why, /owner/);
});

test('#213 TC-017 after a closed one-way pull request, an owner comment after the stop resumes the issue as for any stop', () => {
  const d = decide(waitingOneWay({ pulls: { 50: 'CLOSED' }, comments: [...oneWayComments, owner(30)] }));
  assert.deepEqual([d.action, d.reason], ['relaunch', 'owner-comment']);
});

test('#213 TC-017 an owner comment older than the stop does not resume a closed one-way repair', () => {
  const d = decide(waitingOneWay({ pulls: { 50: 'CLOSED' }, comments: [owner(400), ...oneWayComments] }));
  assert.equal(d.action, 'none');
});

test('#213 TC-018 when the owner resumed the issue by a comment, the later merge of the pull request relaunches nothing', () => {
  const resumed = [...oneWayComments, owner(80), ownerRelaunch(70)];
  const actions = [
    decide(waitingOneWay({ pulls: { 50: 'MERGED' }, comments: resumed })),
    decide(waitingOneWay({ pulls: { 50: 'MERGED' }, comments: resumed, runs: [run(300, 'failure'), run(65, 'success')] })),
  ].map((d) => d.action);
  assert.deepEqual(actions, ['none', 'none']);
});

test('#213 TC-018 an owner comment before the merge, not yet relaunched, gives one relaunch for the owner comment only', () => {
  const d = decide(waitingOneWay({ pulls: { 50: 'MERGED' }, comments: [...oneWayComments, owner(80)] }));
  assert.deepEqual([d.action, d.reason], ['relaunch', 'owner-comment']);
});

test('#213 TC-019 an unreadable or unknown pull request relaunches nothing and waits, without a crash', () => {
  const actions = [
    decide(waitingOneWay({ pulls: {} })),
    decide(waitingOneWay()),
    decide(waitingOneWay({ pulls: { 49: 'MERGED' } })),
  ].map((d) => d.action);
  assert.deepEqual(actions, ['none', 'none', 'none']);
});

// ---- #212: the focus moves on while the request in focus only waits for people ----
// Requests #118 and #122, both must. #118's issues: #196 (questions), #193 and #134 (given up), the use case #150 and
// #129, #160, #161, #170, #171; #122's use cases: #145, #146, #147. waits: the issues in the factory that wait for a
// person, as waitsForPerson() gives them from the decisions of the pass.
const FW = { 118: prio('must'), 122: prio('must') };
const FW_PARENT = { 129: 118, 134: 118, 150: 118, 160: 118, 161: 118, 170: 118, 171: 118, 193: 118, 196: 118, 145: 122, 146: 122, 147: 122 };
// A base bug #170 belongs to an AI request, which requestFocus leaves out of the focus: here, to no request.
const BUG_PARENT = Object.fromEntries(Object.entries(FW_PARENT).filter(([n]) => n !== '170'));
function focusPlan({ candidates, requests = FW, parentOf = FW_PARENT, inFactory = [], waits = [], blockers = {}, byRequest = true }) {
  return planQueue({ candidates, ...lookups(requests, parentOf), inFactory, blockers: (i) => blockers[i.number] ?? [], byRequest,
    waits: new Set(waits) });
}
const OWNER_WAITS = [196, 193, 134];
const HELD_BY_118 = 'request #118 comes first (this is #122\'s)';
const decision = (number, over = {}) => ({ issue: number, labels: [], ...decide(snapshot(over)) });
const SOON = new Date(Date.parse(NOW) + 60 * 60_000).toISOString();
const STATES = {
  questions: { comments: [stop(30, { reason: 'questions', stage: 'spec', round: 0 })] },
  needsHuman: { comments: [stop(30, { reason: 'needs-human', stage: 'implement', round: 1 })] },
  oneWayDoor: { comments: [stop(30, { reason: 'one-way-door', stage: 'techspec', round: 0 })] },
  sensitive: { comments: [stop(30, { reason: 'sensitive-files', stage: 'implement', round: 1 })] },
  givenUp: { comments: [stop(120, error), sup(60, { action: 'give-up', reason: 'error', progress: 'implement/1' })] },
  cancelledByHand: { runs: [run(30, 'cancelled')] },
  noStop: { runs: [run(30, 'success')] },
  noTrustedRun: {},
  running: { runs: [run(5, null, 'in_progress')] },
  queued: { runs: [run(2, null, 'queued')] },
  usageLimit: { comments: [stop(10, { reason: 'usage-limit', stage: 'implement', round: 1, resets_at: SOON })] },
  crashRetry: { comments: [stop(10, error)] },
  relaunchDue: { comments: [stop(60, error)] },
  repair: { comments: [stop(60, gate), repairing(30, 'testcases/0')] },
  ownerComment: { comments: [owner(5)] },
};
const waitingFor = (n, reason = 'waiting-issue') => ({ labels: ['factory:implement'],
  comments: [stop(30, { reason, stage: 'implement', round: 1, waiting_on: n })], blockers: { [n]: 'OPEN' } });
const sorted = (set) => [...set].sort((a, b) => a - b);

test('#212 TC-001 when every issue of the request in focus waits for a person and it has no candidate, the next request is in focus', () => {
  const p = focusPlan({ candidates: [uc(145)], inFactory: OWNER_WAITS, waits: OWNER_WAITS });
  assert.deepEqual([p.focus, numbers(p.candidates)], [122, [145]]);
});

test('#212 TC-001 every stop the supervisor does not resume without the owner makes an issue wait for a person', () => {
  const kinds = ['questions', 'needsHuman', 'oneWayDoor', 'sensitive', 'givenUp', 'cancelledByHand', 'noStop', 'noTrustedRun'];
  assert.deepEqual(sorted(waitsForPerson(kinds.map((k, n) => decision(n + 1, STATES[k])))), [1, 2, 3, 4, 5, 6, 7, 8]);
});

test('#212 TC-003 when the request in focus waits for people, the highest priority among the other requests takes the focus', () => {
  const p = focusPlan({ candidates: [uc(1191), uc(1201)], requests: { 118: prio('could'), 119: prio('should'), 120: prio('must') },
    parentOf: { 1181: 118, 1191: 119, 1201: 120 }, inFactory: [1181], waits: [1181] });
  assert.equal(p.focus, 120);
});

test('#212 TC-003 among the other requests at the same priority, an owner request goes before an AI request, then the lowest number', () => {
  const focusAmong = (requests) => focusPlan({ candidates: [uc(1191), uc(1201)], requests: { 118: prio('could'), ...requests },
    parentOf: { 1181: 118, 1191: 119, 1201: 120 }, inFactory: [1181], waits: [1181] }).focus;
  assert.deepEqual([focusAmong({ 119: aiReq('must'), 120: prio('must') }), focusAmong({ 119: prio('must'), 120: prio('must') })], [120, 119]);
});

test('#212 TC-005 the next request\'s use cases keep their order; the second is held by the place limit only, not by #118', () => {
  const p = focusPlan({ candidates: [uc(145), uc(146)], inFactory: OWNER_WAITS, waits: OWNER_WAITS });
  assert.deepEqual([numbers(queueOf(p, [146, 145], places([145, 146]))), whyOf(p, 146)], [[145, 146], []]);
});

test('#212 TC-006 technical tasks count as issues of their request: all waiting moves the focus, one going on keeps it', () => {
  // requestOf gives a technical task its use case's request (its parent's parent): #301 and #302 belong to request #300.
  const requests = { ...FW, 300: prio('must') };
  const parentOf = { ...FW_PARENT, 301: 300, 302: 300 };
  const focusWith = (waits) => focusPlan({ candidates: [uc(145)], requests, parentOf, inFactory: [301, 302], waits }).focus;
  assert.deepEqual([focusWith([301, 302]), focusWith([301])], [122, 300]);
});

test('#212 TC-007 an issue waiting for an issue that gave up waits for a person', () => {
  assert.deepEqual(sorted(waitsForPerson([decision(160, waitingFor(170)), decision(170, STATES.givenUp)])), [160, 170]);
});

test('#212 TC-007 a request whose only issue waits for a given-up issue waits for people, and #145 of #122 is launched', () => {
  const waits = waitsForPerson([decision(160, waitingFor(170)), decision(170, STATES.givenUp)]);
  const p = focusPlan({ candidates: [uc(145)], inFactory: [160, 170], waits: [...waits] });
  assert.deepEqual([p.focus, numbers(p.candidates)], [122, [145]]);
});

test('#212 TC-007 a chain of waits ends at its last issue: one that asks questions waits, one that runs goes on', () => {
  const chain = (last) => sorted(waitsForPerson([decision(160, waitingFor(170)), decision(170, waitingFor(171)), decision(171, STATES[last])]));
  assert.deepEqual([chain('questions'), chain('running')], [[160, 170, 171], []]);
});

test('#212 TC-008 an issue waiting for a base bug that runs, is queued or waits for the usage limit goes on without the owner', () => {
  const on = (state) => sorted(waitsForPerson([decision(160, waitingFor(170, 'base-bug')), decision(170, STATES[state])]));
  assert.deepEqual([on('running'), on('queued'), on('usageLimit')], [[], [], []]);
});

test('#212 TC-008 while its only issue waits for a running base bug, #118 keeps the focus and #145 is listed "request #118 comes first"', () => {
  const waits = waitsForPerson([decision(160, waitingFor(170, 'base-bug')), decision(170, STATES.running)]);
  const p = focusPlan({ candidates: [uc(145)], parentOf: BUG_PARENT, inFactory: [160, 170], waits: [...waits] });
  assert.deepEqual([p.focus, whyOf(p, 145)], [118, [HELD_BY_118]]);
});

test('#212 TC-009 a wait cycle, a self-reference or a waited-for issue not in the factory ends and goes on without the owner', () => {
  const cycle = [decision(160, waitingFor(161)), decision(161, waitingFor(160))];
  const self = [decision(160, waitingFor(160))];
  const missing = [decision(160, waitingFor(999))];
  assert.deepEqual([cycle, self, missing].map((d) => sorted(waitsForPerson(d))), [[], [], []]);
});

test('#212 TC-009 with only a wait cycle in the factory, #118 keeps the focus', () => {
  const waits = waitsForPerson([decision(160, waitingFor(161)), decision(161, waitingFor(160))]);
  assert.equal(focusPlan({ candidates: [uc(145)], inFactory: [160, 161], waits: [...waits] }).focus, 118);
});

test('#212 TC-010 a request with a ready use case keeps the focus while its other issue asks questions: #150 goes, #145 waits', () => {
  const p = focusPlan({ candidates: [uc(150), uc(145)], inFactory: [196], waits: [196] });
  assert.deepEqual([p.focus, numbers(p.candidates), whyOf(p, 145)], [118, [150], [HELD_BY_118]]);
});

test('#212 TC-010 a blocked or held use case is no candidate: the request waits for people and #122 takes the focus', () => {
  const blocked = focusPlan({ candidates: [uc(150), uc(145)], inFactory: [196], waits: [196], blockers: { 150: [{ number: 9, state: 'OPEN' }] } });
  const listed = launchCandidates([uc(150, { labels: [UC, HOLD_LABEL] }), uc(145)], ['owner'], queueRules({}));
  const held = focusPlan({ candidates: listed.candidates, inFactory: [196], waits: [196] });
  assert.deepEqual([blocked.focus, held.focus], [122, 122]);
});

test('#212 TC-012 a request with only a running issue keeps the focus: #145 is listed "request #118 comes first"', () => {
  const waits = waitsForPerson([decision(129, STATES.running)]);
  const p = focusPlan({ candidates: [uc(145)], inFactory: [129], waits: [...waits] });
  assert.deepEqual([p.focus, whyOf(p, 145)], [118, [HELD_BY_118]]);
});

test('#212 TC-012 a queued run, a usage-limit wait, a crash retry, a relaunch, a repair and an owner comment go on without the owner', () => {
  const kinds = ['running', 'queued', 'usageLimit', 'crashRetry', 'relaunchDue', 'repair', 'ownerComment'];
  assert.deepEqual(sorted(waitsForPerson(kinds.map((k, n) => decision(n + 1, STATES[k])))), []);
});

test('#212 TC-013 one issue that goes on is enough: with #196 asking questions and #129 running, #118 keeps the focus', () => {
  const waits = waitsForPerson([decision(196, STATES.questions), decision(129, STATES.running)]);
  const p = focusPlan({ candidates: [uc(145)], inFactory: [196, 129], waits: [...waits] });
  assert.deepEqual([sorted(waits), p.focus], [[196], 118]);
});

test('#212 TC-014 an issue waiting for a base bug that gave up waits for a person: #118 waits for people and #145 is launched', () => {
  const waits = waitsForPerson([decision(160, waitingFor(170, 'base-bug')), decision(170, STATES.givenUp)]);
  const p = focusPlan({ candidates: [uc(145)], parentOf: BUG_PARENT, inFactory: [160, 170], waits: [...waits] });
  assert.deepEqual([p.focus, numbers(p.candidates)], [122, [145]]);
});

test('#212 TC-015 an issue whose state cannot be read goes on: its request keeps the focus and nothing of #122 is launched', () => {
  // main() gives an issue whose comments, runs or blockers cannot be read a busy decision.
  const unreadable = { issue: 129, labels: ['factory:implement'], action: 'none', busy: true, why: 'state unreadable: HTTP 502' };
  const waits = waitsForPerson([unreadable, decision(196, STATES.questions)]);
  const p = focusPlan({ candidates: [uc(145)], inFactory: [129, 196], waits: [...waits] });
  assert.deepEqual([sorted(waits), p.focus, numbers(p.candidates)], [[196], 118, []]);
});

test('#212 TC-016 once #196 is resumed and #118 has ready #150, #118 ranks first (lower number) and #150 goes before #146', () => {
  const p = focusPlan({ candidates: [uc(146), uc(150)], inFactory: [145, 196] });
  assert.deepEqual([p.focus, numbers(p.candidates)], [118, [150]]);
});

test('#212 TC-016 in the other numbering, the request that waited (#130) does not take the focus from #122', () => {
  const p = focusPlan({ candidates: [uc(146), uc(1301)], requests: { 122: prio('must'), 130: prio('must') },
    parentOf: { 145: 122, 146: 122, 1301: 130, 1302: 130 }, inFactory: [145, 1302] });
  assert.deepEqual([p.focus, numbers(p.candidates)], [122, [146]]);
});

test('#212 TC-017 a could request that waited does not take the focus back from a must request: #146 goes, #150 waits', () => {
  const p = focusPlan({ candidates: [uc(146), uc(150)], requests: { 118: prio('could'), 122: prio('must') }, inFactory: [145, 196] });
  assert.deepEqual([p.focus, numbers(p.candidates), whyOf(p, 150)], [122, [146], ['request #122 comes first (this is #118\'s)']]);
});

test('#212 TC-017 with #196 resumed but no candidate in the could request #118, the must request #122 keeps the focus', () => {
  const p = focusPlan({ candidates: [uc(146)], requests: { 118: prio('could'), 122: prio('must') }, inFactory: [145, 196] });
  assert.deepEqual([p.focus, numbers(p.candidates)], [122, [146]]);
});

test('#212 TC-018 a request that waited and now has a ready use case gets no precedence: #122, the lower number, launches #146', () => {
  const p = focusPlan({ candidates: [uc(1301), uc(146)], requests: { 122: prio('must'), 130: prio('must') },
    parentOf: { 145: 122, 146: 122, 1301: 130, 1302: 130 }, inFactory: [145, 1302], waits: [1302] });
  assert.deepEqual([p.focus, numbers(p.candidates)], [122, [146]]);
});

test('#212 TC-018 at the same priority an owner request keeps the focus against an AI request that waited', () => {
  const p = focusPlan({ candidates: [uc(1211), uc(146)], requests: { 121: aiReq('must'), 122: prio('must') },
    parentOf: { 145: 122, 146: 122, 1211: 121, 1212: 121 }, inFactory: [145, 1212], waits: [1212] });
  assert.deepEqual([p.focus, numbers(p.candidates)], [122, [146]]);
});

test('#212 TC-021 one summary line per request that waits for people, its issues highest number first, naming the request in focus', () => {
  const p = focusPlan({ candidates: [uc(146)], requests: { ...FW, 119: prio('must') }, parentOf: { ...FW_PARENT, 1191: 119 },
    inFactory: [134, 196, 145, 1191, 193], waits: [134, 196, 1191, 193] });
  assert.deepEqual(waitLines(p.waitingRequests, p.focus), [
    'request #118 waits for the owner (#196, #193, #134); next: request #122',
    'request #119 waits for the owner (#1191); next: request #122',
  ]);
});

test('#212 TC-021 an issue that waits through a chain is listed once, with the other issues of its request', () => {
  const waits = waitsForPerson([decision(160, waitingFor(170)), decision(170, waitingFor(196)), decision(196, STATES.questions)]);
  const p = focusPlan({ candidates: [uc(145)], inFactory: [160, 196, 170], waits: [...waits] });
  assert.deepEqual(waitLines(p.waitingRequests, p.focus), ['request #118 waits for the owner (#196, #170, #160); next: request #122']);
});

test('#212 TC-021 a request with a single waiting issue lists it alone', () => {
  assert.deepEqual(waitLines([{ request: 118, issues: [196] }], 122), ['request #118 waits for the owner (#196); next: request #122']);
});

test('#212 TC-024 when the other request\'s use cases are all held, the line ends "next: none"', () => {
  const listed = launchCandidates([uc(145, { labels: [UC, HOLD_LABEL] }), uc(146, { labels: [UC, HOLD_LABEL] })], ['owner'], queueRules({}));
  const p = focusPlan({ candidates: listed.candidates, inFactory: OWNER_WAITS, waits: OWNER_WAITS });
  assert.deepEqual(waitLines(p.waitingRequests, p.focus), ['request #118 waits for the owner (#196, #193, #134); next: none']);
});

test('#212 TC-024 when the other request is priority:wont, the line ends "next: none"', () => {
  const p = focusPlan({ candidates: [uc(145)], requests: { 118: prio('must'), 122: prio('wont') }, inFactory: OWNER_WAITS, waits: OWNER_WAITS });
  assert.deepEqual(waitLines(p.waitingRequests, p.focus), ['request #118 waits for the owner (#196, #193, #134); next: none']);
});

test('#212 TC-027 with FACTORY_QUEUE_BY_REQUEST=off there is no focus, no request that waits, and the order is by priority only', () => {
  const p = focusPlan({ candidates: [uc(1221), uc(1191)], byRequest: false, requests: { 118: prio('could'), 119: prio('must'), 122: prio('could') },
    parentOf: { 1181: 118, 1191: 119, 1221: 122 }, inFactory: [1181], waits: [1181] });
  assert.deepEqual([p.focus, p.waitingRequests, numbers(queueOf(p))], [null, [], [1191, 1221]]);
});

const FOCUS_ORDER = { requests: { 118: prio('could'), 119: prio('must') }, parentOf: { 1181: 118, 1182: 118, 1191: 119, 1192: 119 } };

test('#212 TC-032 a could request with an issue that goes on keeps the focus against a must request with a candidate', () => {
  assert.equal(focusPlan({ candidates: [uc(1191)], ...FOCUS_ORDER, inFactory: [1181] }).focus, 118);
});

test('#212 TC-032 of two requests with an issue that goes on, the higher priority is in focus', () => {
  const p = focusPlan({ candidates: [uc(1182), uc(1192)], requests: { 118: prio('could'), 119: prio('should') },
    parentOf: FOCUS_ORDER.parentOf, inFactory: [1181, 1191] });
  assert.equal(p.focus, 119);
});

test('#212 TC-032 a request whose issues only wait for people is left out: the must request with a candidate takes the focus', () => {
  assert.equal(focusPlan({ candidates: [uc(1191)], ...FOCUS_ORDER, inFactory: [1181], waits: [1181] }).focus, 119);
});

// #182: closing a finished request in the release that contains its work (docs/specifications/request-closing).
const desc = (number, title, state, extra = {}) => ({ number, title, state, ...extra });

test('#182 TC-007 descendants closed as completed are finished', () => {
  assert.equal(descendantsDone([desc(11, 'A', 'CLOSED', { stateReason: 'COMPLETED' }), desc(13, 'T', 'CLOSED', { stateReason: 'COMPLETED' })]), true);
});

test('#182 TC-007 descendants closed as not planned are finished', () => {
  assert.equal(descendantsDone([desc(11, 'A', 'CLOSED', { stateReason: 'COMPLETED' }), desc(12, 'B', 'CLOSED', { stateReason: 'NOT_PLANNED' })]), true);
});

test('#182 TC-007 descendants with one open are not finished, and no descendant is not finished', () => {
  const oneOpen = [desc(11, 'A', 'CLOSED', { stateReason: 'COMPLETED' }), desc(12, 'B', 'CLOSED', { stateReason: 'NOT_PLANNED' }), desc(13, 'T', 'OPEN')];
  assert.deepEqual([descendantsDone(oneOpen), descendantsDone([])], [false, false]);
});

const inTags = (map) => (tag, sha) => (map[tag] ?? []).includes(sha);

test('#182 TC-011 work spread over two releases gives the release that contains all of it', () => {
  const releases = [{ tag: 'v1.2.0', publishedAt: '2026-11-01T00:00:00Z' }, { tag: 'v1.3.0', publishedAt: '2026-12-01T00:00:00Z' }];
  const contains = inTags({ 'v1.2.0': ['aaa'], 'v1.3.0': ['aaa', 'bbb'] });
  assert.equal(releaseOf(['aaa', 'bbb'], releases, contains).tag, 'v1.3.0');
});

test('#182 TC-011 the earliest release by publication time wins, not by tag name', () => {
  const releases = [{ tag: 'v1.9.0', publishedAt: '2026-12-10T00:00:00Z' }, { tag: 'v1.10.0', publishedAt: '2026-12-01T00:00:00Z' }];
  const contains = inTags({ 'v1.9.0': ['aaa'], 'v1.10.0': ['aaa'] });
  assert.equal(releaseOf(['aaa'], releases, contains).tag, 'v1.10.0');
});

test('#182 TC-011 no pull request at all gives no version and no wait', () => {
  const releases = [{ tag: 'v1.3.0', publishedAt: '2026-12-01T00:00:00Z' }];
  const r = releaseOf([], releases, inTags({ 'v1.3.0': ['aaa'] }));
  assert.deepEqual({ tag: r.tag, waiting: Boolean(r.waiting) }, { tag: null, waiting: false });
});

test('#182 TC-011 work in no published release waits for a release', () => {
  const releases = [{ tag: 'v1.3.0', publishedAt: '2026-12-01T00:00:00Z' }];
  const r = releaseOf(['aaa', 'bbb'], releases, inTags({ 'v1.3.0': ['aaa'] }));
  assert.deepEqual({ tag: r.tag, waiting: Boolean(r.waiting) }, { tag: null, waiting: true });
});

// The factory's closing comment for #11 and #12, then an owner comment and a forged closing comment by a stranger
// that lists #14 as well.
const closedComments = () => {
  const listed = [desc(11, 'A', 'CLOSED', { prs: [21] }), desc(12, 'B', 'CLOSED', { prs: [22] })];
  const forged = [...listed, desc(14, 'C', 'CLOSED', { prs: [24] })];
  return [
    { author: 'owner', createdAt: '2026-12-20T10:00:00Z', body: closingComment('v1.3.0', listed) },
    { author: 'owner', createdAt: '2026-12-21T10:00:00Z', body: 'Reopening: I want to add something.' },
    { author: 'stranger', createdAt: '2026-12-22T10:00:00Z', body: closingComment('v1.3.0', forged) },
  ];
};
const request10 = { number: 10, labels: ['type:request'] };

test('#182 TC-021 the latest closing comment counts only from a trusted author: it lists #11 and #12', () => {
  assert.deepEqual(closingMarker(closedComments(), ['owner'])?.descendants, [11, 12]);
});

test('#182 TC-021 a reopened request whose descendants are all listed in its closing comment has no new descendant', () => {
  const descendants = [desc(11, 'A', 'CLOSED'), desc(12, 'B', 'CLOSED')];
  assert.equal(closePlan(request10, descendants, closedComments(), { tag: 'v1.3.0' }, ['owner'], true).action, 'skip');
});

test('#182 TC-021 a reopened request with a descendant missing from its closing comment is closed again', () => {
  const descendants = [desc(11, 'A', 'CLOSED'), desc(12, 'B', 'CLOSED'), desc(14, 'C', 'CLOSED')];
  assert.equal(closePlan(request10, descendants, closedComments(), { tag: 'v1.3.0' }, ['owner'], true).action, 'close');
});

test('#182 TC-018 a reopened request with no new descendant is skipped, not waiting, even while its work waits for a release', () => {
  const descendants = [desc(11, 'A', 'CLOSED'), desc(12, 'B', 'CLOSED')];
  assert.equal(closePlan(request10, descendants, closedComments(), { tag: null, waiting: true }, ['owner'], true).action, 'skip');
});

// ---- #232: an issue with a run in progress is busy; a run cancelled before any step never ran ----
// (docs/specifications/run-in-progress). The real supervisor runs as a process, one pass per call, against a fake gh
// that serves a GitHub state from a JSON file: open issues with their comments, the factory runs, the jobs of each run
// (`gh run view <id> --json jobs`, with their steps) and the factory workflow (timeout-minutes: 240). It logs every call
// and every write; an issue comment is also added to the state, so a later pass reads it. A fake claude passes the
// probe and fails the ranking. Times are relative to the real clock, which the supervisor reads.
const SUPERVISOR = join(dirname(fileURLToPath(import.meta.url)), '..', 'core', 'bin', 'supervisor.mjs');
const FACTORY_CLI = join(dirname(fileURLToPath(import.meta.url)), '..', 'core', 'bin', 'factory');
const FAKE_GH = String.raw`'use strict';
const fs = require('fs');
const file = process.env.FAKE_GH_STATE;
const st = JSON.parse(fs.readFileSync(file, 'utf8'));
const args = process.argv.slice(2);
fs.appendFileSync(process.env.FAKE_GH_CALLS, JSON.stringify(args) + '\n');
const out = (v) => { process.stdout.write(typeof v === 'string' ? v : JSON.stringify(v)); process.exit(0); };
const fail = (m) => { process.stderr.write(m + '\n'); process.exit(1); };
const issue = (n) => st.issues.find((i) => i.number === Number(n));
const opt = (f) => { const i = args.indexOf(f); return i >= 0 ? args[i + 1] : undefined; };
const wrote = (body) => fs.appendFileSync(process.env.FAKE_GH_WRITES, JSON.stringify({ args, body }) + '\n');
const cmd = args[0] + ' ' + args[1];
if (cmd === 'repo view') out({ nameWithOwner: 'o/r' });
if (cmd === 'run list') out(st.runs);
if (cmd === 'run view') {
  const jobs = st.jobs[args[2]];
  if (jobs === 'error') fail('gh: HTTP 502: Bad Gateway (fake failure)');
  out(jobs === undefined ? { jobs: [] } : jobs);
}
if (cmd === 'issue list') {
  const label = opt('--label');
  out(st.issues.filter((i) => !label || i.labels.includes(label)).map((i) => ({ number: i.number, title: 'Issue ' + i.number,
    body: '', labels: i.labels.map((name) => ({ name })), author: { login: 'owner' }, createdAt: '2026-11-01T00:00:00Z' })));
}
if (cmd === 'issue view') {
  const i = issue(args[2]);
  out({ number: Number(args[2]), state: i ? 'OPEN' : 'CLOSED', labels: (i ? i.labels : []).map((name) => ({ name })) });
}
if (cmd === 'issue comment') {
  let body = '';
  try { body = fs.readFileSync(0, 'utf8'); } catch (e) { body = ''; }
  wrote(body);
  const i = issue(args[2]);
  if (i) {
    i.comments.push({ author: 'owner', body, createdAt: new Date().toISOString() });
    fs.writeFileSync(file, JSON.stringify(st));
  }
  out('https://github.com/o/r/issues/' + args[2] + '#issuecomment-1\n');
}
if (['issue edit', 'issue close', 'issue create', 'issue reopen', 'label create', 'workflow run'].includes(cmd)) { wrote(''); out(''); }
if (args[0] === 'api') {
  const path = args[1];
  const p = path.split('?')[0];
  const page = Number((/[?&]page=(\d+)/.exec(path) || [])[1] || 1);
  if (p.includes('/contents/')) out(st.workflow);
  let m;
  if ((m = /^repos\/o\/r\/issues\/(\d+)\/comments$/.exec(p))) {
    const i = issue(m[1]);
    out(page > 1 || !i ? [] : i.comments.map((c) => ({ user: { login: c.author }, body: c.body, created_at: c.createdAt })));
  }
  if (/\/parent$/.test(p)) fail('gh: Not Found (HTTP 404)');
  if (/\/dependencies\/blocked_by$/.test(p) || /\/sub_issues$/.test(p) || /\/releases$/.test(p) || /\/milestones$/.test(p)
    || /\/events$/.test(p)) out([]);
  if ((m = /^repos\/o\/r\/issues\/(\d+)$/.exec(p))) out({ number: Number(m[1]), state: issue(m[1]) ? 'open' : 'closed' });
}
fail('fake gh: unexpected call: ' + args.join(' '));
`;
// The probe agent must print the nonce of .factory-probe, in its working directory; the ranking agent runs elsewhere.
const FAKE_CLAUDE = '#!/usr/bin/env bash\nif [ -f .factory-probe ]; then cat .factory-probe; exit 0; fi\necho "fake claude: no ranking" >&2\nexit 1\n';
const WORKFLOW_240 = 'name: factory\non:\n  workflow_dispatch:\njobs:\n  factory:\n    runs-on: ubuntu-latest\n    timeout-minutes: 240\n    steps:\n      - run: echo\n';

const HAND_232 = 'cancelled by hand, waiting for the owner';
const BUSY = 'a run is queued or in progress';
const SUCCESS = 'last run success, no stop';
const NO_RUN = 'no run, and nobody trusted started one';
const ZERO_TIME = '0001-01-01T00:00:00Z';
const minutesAgo = (m) => new Date(Date.now() - m * 60_000).toISOString().replace(/\.\d{3}Z$/, 'Z');
// A factory run of an issue, created `created` minutes ago; a completed run ended `ended` minutes ago.
const ghRun = (id, issue, created, status, conclusion = '', ended = created - 1) =>
  ({ databaseId: id, displayTitle: `factory #${issue}`, status, conclusion, createdAt: minutesAgo(created), updatedAt: minutesAgo(Math.max(ended, 0)) });
const steps = (ran, total = ran) => Array.from({ length: total }, (_, i) => ({ name: `step ${i + 1}`, number: i + 1, status: 'completed',
  conclusion: i < ran ? 'success' : 'cancelled' }));
// The jobs of a run whose job ran `minutes` minutes, ending `ended` minutes ago, with these steps.
const jobsRan = (minutes, ended, stepList) => ({ jobs: [{ name: 'factory', status: 'completed', conclusion: 'cancelled',
  startedAt: minutesAgo(ended + minutes), completedAt: minutesAgo(ended), steps: stepList }] });
// The jobs of a run cancelled while it waited in the issue's concurrency group: one job, no step.
const waitedOnly = () => ({ jobs: [{ name: 'factory', status: 'completed', conclusion: 'cancelled', startedAt: ZERO_TIME,
  completedAt: ZERO_TIME, steps: [] }] });
// An issue in the factory, at the implement stage.
const atStage = (number, comments = []) => ({ number, labels: ['factory:implement'], comments });
const ownerSays = (m, body = 'continue') => ({ author: 'owner', createdAt: minutesAgo(m), body });
const stopSays = (m, marker) => ({ author: 'owner', createdAt: minutesAgo(m),
  body: `${FACTORY_MARKER}\n<!-- factory-stop ${JSON.stringify(marker)} -->\nStopped.` });

/** A fake GitHub with this state: { issues, runs, jobs: {run id: gh run view answer | 'error'} }. */
function fakeGitHub(state) {
  const dir = mkdtempSync(join(tmpdir(), 'supervisor-232-'));
  mkdirSync(join(dir, 'bin'));
  mkdirSync(join(dir, 'work'));
  writeFileSync(join(dir, 'gh.cjs'), FAKE_GH);
  writeFileSync(join(dir, 'bin', 'gh'), `#!/usr/bin/env bash\nexec "${process.execPath}" "${join(dir, 'gh.cjs')}" "$@"\n`, { mode: 0o755 });
  writeFileSync(join(dir, 'bin', 'claude'), FAKE_CLAUDE, { mode: 0o755 });
  const file = join(dir, 'state.json');
  writeFileSync(file, JSON.stringify({ jobs: {}, workflow: WORKFLOW_240, ...state }));
  const log = (name) => readFileSync(join(dir, name), 'utf8').split('\n').filter(Boolean).map((l) => JSON.parse(l));
  return {
    update(change) {
      const s = JSON.parse(readFileSync(file, 'utf8'));
      change(s);
      writeFileSync(file, JSON.stringify(s));
    },
    /** One pass: node supervisor.mjs, or `factory supervise` with via: 'factory'. */
    pass({ flags = [], maxActive = 1, via = 'node' } = {}) {
      for (const name of ['calls', 'writes']) writeFileSync(join(dir, name), '');
      const env = { ...process.env };
      for (const k of Object.keys(env)) if (k.startsWith('FACTORY_') || k.startsWith('GITHUB_') || k === 'GH_TOKEN') delete env[k];
      Object.assign(env, { PATH: `${join(dir, 'bin')}:${process.env.PATH}`, FAKE_GH_STATE: file, FAKE_GH_CALLS: join(dir, 'calls'),
        FAKE_GH_WRITES: join(dir, 'writes'), GITHUB_REPOSITORY: 'o/r', FACTORY_TRUSTED_ACTORS: 'owner', FACTORY_MAX_ACTIVE: String(maxActive) });
      const cmd = via === 'factory' ? ['bash', [FACTORY_CLI, 'supervise', ...flags]] : [process.execPath, [SUPERVISOR, ...flags]];
      const r = spawnSync(cmd[0], cmd[1], { cwd: join(dir, 'work'), env, encoding: 'utf8', timeout: 60_000 });
      const lines = (r.stdout ?? '').split('\n');
      const writes = log('writes');
      return {
        status: r.status,
        stderr: r.stderr,
        lines,
        writes,
        // The decision and summary lines and the queue line, as printed.
        decisions: lines.filter((l) => /^#\d+\t/.test(l) || l.startsWith('queue: ')),
        queue: lines.find((l) => l.startsWith('queue: ')),
        // The decision line of an issue: { action, busy, reason, why }.
        of(n) {
          const [, action, busy, reason, why] = (lines.find((l) => l.startsWith(`#${n}\t`)) ?? '').split('\t');
          return { action, busy, reason, why };
        },
        launches: writes.filter((w) => w.args[0] === 'workflow' && w.args[1] === 'run').map((w) => w.args.at(-1)),
        commentsOn: (n) => writes.filter((w) => w.args[0] === 'issue' && w.args[1] === 'comment' && w.args[2] === String(n)),
      };
    },
    cleanup() { rmSync(dir, { recursive: true, force: true }); },
  };
}

/** Runs fn(world) on a fake GitHub with this state, then removes it. */
function withGitHub(state, fn) {
  const world = fakeGitHub(state);
  try { return fn(world); } finally { world.cleanup(); }
}

// TC-001: A in progress, B created 42 seconds later and cancelled while it waited (a job with no step).
const tc001 = () => ({
  issues: [atStage(212)],
  runs: [ghRun(2, 212, 19.3, 'completed', 'cancelled', 19.2), ghRun(1, 212, 20, 'in_progress')],
  jobs: { 2: waitedOnly() },
});
// TC-003: A completed success, B newer and cancelled while it waited.
const tc003 = () => ({
  issues: [atStage(212)],
  runs: [ghRun(2, 212, 60, 'completed', 'cancelled', 59), ghRun(1, 212, 120, 'completed', 'success', 90)],
  jobs: { 2: waitedOnly() },
});
// TC-010: an owner comment `commentAgo` minutes ago whose only run waited and was cancelled before any step.
const tc010 = (commentAgo = 30) => ({
  issues: [atStage(212, [ownerSays(commentAgo)])],
  runs: [ghRun(1, 212, commentAgo - 0.1, 'completed', 'cancelled', commentAgo - 0.2)],
  jobs: { 1: waitedOnly() },
});
// TC-011: #212 and #213 each with a run in progress, #212 with a newer run cancelled while it waited; #300 is ready.
const tc011 = () => ({
  issues: [atStage(212), atStage(213), { number: 300, labels: [], comments: [] }],
  runs: [ghRun(3, 212, 10, 'completed', 'cancelled', 9.9), ghRun(2, 213, 25, 'in_progress'), ghRun(1, 212, 30, 'in_progress')],
  jobs: { 3: waitedOnly() },
});

test('#232 TC-001 an issue with a run in progress and a newer run cancelled with 0 steps reads "a run is queued or in progress"', () => {
  withGitHub(tc001(), (gh) => {
    const r = gh.pass();
    assert.deepEqual([r.of(212).why, r.of(212).busy], [BUSY, 'busy']);
  });
});

test('#232 TC-001 that issue gets no launch, relaunch, repair, label or give-up call', () => {
  withGitHub(tc001(), (gh) => {
    assert.deepEqual(gh.pass().writes, []);
  });
});

test('#232 TC-002 a queued or waiting run with a newer failed run reads "a run is queued or in progress" and nothing is done', () => {
  const outcome = (status) => withGitHub({
    issues: [atStage(212)],
    runs: [ghRun(2, 212, 60, 'completed', 'failure', 30), ghRun(1, 212, 90, status)],
  }, (gh) => {
    const r = gh.pass();
    return { why: r.of(212).why, action: r.of(212).action, writes: r.writes.length };
  });
  assert.deepEqual([outcome('queued'), outcome('waiting')],
    [{ why: BUSY, action: 'none', writes: 0 }, { why: BUSY, action: 'none', writes: 0 }]);
});

test('#232 TC-003 a success followed by a run cancelled with an empty steps list reads "last run success, no stop"', () => {
  withGitHub(tc003(), (gh) => {
    assert.equal(gh.pass().of(212).why, SUCCESS);
  });
});

test('#232 TC-004 a run cancelled with no job at all, alone, is handled as an issue with no run', () => {
  withGitHub({ issues: [atStage(212)], runs: [ghRun(1, 212, 60, 'completed', 'cancelled', 59)], jobs: { 1: { jobs: [] } } }, (gh) => {
    assert.equal(gh.pass().of(212).why, NO_RUN);
  });
});

test('#232 TC-005 a success followed by two runs cancelled with 0 steps reads "last run success, no stop"', () => {
  withGitHub({
    issues: [atStage(212)],
    runs: [ghRun(3, 212, 30, 'completed', 'cancelled', 29), ghRun(2, 212, 60, 'completed', 'cancelled', 59),
      ghRun(1, 212, 120, 'completed', 'success', 90)],
    jobs: { 2: waitedOnly(), 3: waitedOnly() },
  }, (gh) => {
    assert.equal(gh.pass().of(212).why, SUCCESS);
  });
});

test('#232 TC-006 of an older failure and a newer success, the decision is made on the success', () => {
  withGitHub({
    issues: [atStage(212)],
    runs: [ghRun(2, 212, 60, 'completed', 'success', 30), ghRun(1, 212, 200, 'completed', 'failure', 150)],
  }, (gh) => {
    assert.equal(gh.pass().of(212).why, SUCCESS);
  });
});

test('#232 TC-007 a run cancelled after 5 of 7 steps and 12 minutes, limit 240, waits for the owner, free, not relaunched', () => {
  withGitHub({
    issues: [atStage(212)],
    runs: [ghRun(1, 212, 33, 'completed', 'cancelled', 20)],
    jobs: { 1: jobsRan(12, 20, steps(5, 7)) },
  }, (gh) => {
    const r = gh.pass();
    assert.deepEqual([r.of(212).action, r.of(212).busy, r.of(212).why, r.writes.length], ['none', 'free', HAND_232, 0]);
  });
});

test('#232 TC-008 a run whose job ran exactly its 240-minute limit is relaunched like a crash', () => {
  withGitHub({
    issues: [atStage(212)],
    runs: [ghRun(1, 212, 262, 'completed', 'cancelled', 20)],
    jobs: { 1: jobsRan(240, 20, steps(5, 7)) },
  }, (gh) => {
    const r = gh.pass();
    const relaunch = r.commentsOn(212).filter((w) => w.body.includes('"action":"relaunch"') && w.body.includes('"reason":"crash"'));
    assert.deepEqual([r.of(212).action, r.of(212).reason, relaunch.length], ['relaunch', 'crash', 1]);
  });
});

test('#232 TC-009 a run cancelled by hand after steps, then an error stop marker, gets the stop marker\'s retry', () => {
  withGitHub({
    issues: [atStage(212, [stopSays(29, { reason: 'error', stage: 'implement', round: 1 })])],
    runs: [ghRun(1, 212, 68, 'completed', 'cancelled', 30)],
    jobs: { 1: jobsRan(37, 30, steps(4, 7)) },
  }, (gh) => {
    const r = gh.pass();
    assert.deepEqual([r.of(212).action, r.of(212).reason, r.of(212).why], ['relaunch', 'error', 'stopped with error']);
  });
});

test('#232 TC-010 an owner comment whose only run was cancelled with 0 steps is relaunched once, "the owner comment started no run"', () => {
  withGitHub(tc010(), (gh) => {
    const r = gh.pass();
    assert.deepEqual([r.of(212).action, r.of(212).reason, r.of(212).why, r.commentsOn(212).length],
      ['relaunch', 'owner-comment', 'the owner comment started no run', 1]);
  });
});

test('#232 TC-010 once that relaunch shows as a new queued run, the next pass relaunches nothing', () => {
  withGitHub(tc010(), (gh) => {
    gh.pass();
    gh.update((s) => { s.runs.unshift(ghRun(9, 212, 0, 'queued')); });
    const second = gh.pass();
    assert.deepEqual([second.of(212).why, second.commentsOn(212).length], [BUSY, 0]);
  });
});

test('#232 TC-010 before the wait has elapsed, the owner comment is not relaunched yet', () => {
  withGitHub(tc010(5), (gh) => {
    const r = gh.pass();
    assert.deepEqual([r.of(212).action, r.of(212).why, r.writes.length], ['none', 'owner comment, its run should start', 0]);
  });
});

test('#232 TC-011 with FACTORY_MAX_ACTIVE=2 and two issues running, one with a newer run cancelled with 0 steps, nothing is launched', () => {
  withGitHub(tc011(), (gh) => {
    const r = gh.pass({ maxActive: 2 });
    assert.deepEqual([r.queue, r.launches], ['queue: 2 of 2 in development', []]);
  });
});

test('#232 TC-012 with FACTORY_MAX_ACTIVE=2, one busy issue and one ready issue, exactly that issue is launched', () => {
  withGitHub({
    issues: [atStage(213), { number: 300, labels: [], comments: [] }],
    runs: [ghRun(1, 213, 25, 'in_progress')],
  }, (gh) => {
    const r = gh.pass({ maxActive: 2 });
    assert.deepEqual([r.queue, r.launches], ['queue: 1 of 2 in development; order #300', ['issue=300']]);
  });
});

test('#232 TC-013 a cancelled run whose jobs request fails counts as run: the pass ends and reads "cancelled by hand"', () => {
  withGitHub({
    issues: [atStage(212)],
    runs: [ghRun(2, 212, 60, 'completed', 'cancelled', 40), ghRun(1, 212, 200, 'completed', 'success', 150)],
    jobs: { 2: 'error' },
  }, (gh) => {
    const r = gh.pass();
    assert.deepEqual([r.status, r.of(212).why], [0, HAND_232]);
  });
});

test('#232 TC-013 a cancelled run whose answer has no steps field, or no jobs field, counts as run', () => {
  const outcome = (answer) => withGitHub({
    issues: [atStage(212)],
    runs: [ghRun(2, 212, 60, 'completed', 'cancelled', 40), ghRun(1, 212, 200, 'completed', 'success', 150)],
    jobs: { 2: answer },
  }, (gh) => {
    const r = gh.pass();
    return `${r.status} ${r.of(212).why}`;
  });
  const noSteps = { jobs: [{ name: 'factory', status: 'completed', conclusion: 'cancelled', startedAt: minutesAgo(52), completedAt: minutesAgo(40) }] };
  assert.deepEqual([outcome(noSteps), outcome({})], [`0 ${HAND_232}`, `0 ${HAND_232}`]);
});

// TC-014: `factory supervise --dry-run`, then a real pass on the same state.
const dryThenReal = (state, maxActive, issue) => withGitHub(state, (gh) => {
  const dry = gh.pass({ flags: ['--dry-run'], maxActive, via: 'factory' });
  const real = gh.pass({ maxActive });
  return { dry: { why: dry.of(issue).why, decisions: dry.decisions, writes: dry.writes }, real: real.decisions };
});

for (const [name, state, maxActive, why] of [
  ['TC-001', tc001, 1, BUSY],
  ['TC-003', tc003, 1, SUCCESS],
  ['TC-010', tc010, 1, 'the owner comment started no run'],
  ['TC-011', tc011, 2, BUSY],
]) {
  test(`#232 TC-014 factory supervise --dry-run on the ${name} runs prints "${why}" and the lines of a real pass, and writes nothing`, () => {
    const { dry, real } = dryThenReal(state(), maxActive, 212);
    assert.deepEqual(dry, { why, decisions: real, writes: [] });
  });
}

test('#232 TC-014 factory supervise --dry-run on the TC-011 runs prints "queue: 2 of 2 in development"', () => {
  withGitHub(tc011(), (gh) => {
    assert.equal(gh.pass({ flags: ['--dry-run'], maxActive: 2, via: 'factory' }).queue, 'queue: 2 of 2 in development');
  });
});

test('#232 TC-017 a run cancelled while queued (a job, 0 steps), alone, is handled as no run, never "cancelled by hand"', () => {
  withGitHub({ issues: [atStage(212)], runs: [ghRun(1, 212, 60, 'completed', 'cancelled', 59)], jobs: { 1: waitedOnly() } }, (gh) => {
    const why = String(gh.pass().of(212).why);
    assert.deepEqual([why, why.includes('cancelled by hand')], [NO_RUN, false]);
  });
});

// ---- #251: one more try after an update (docs/specifications/update-retry) ----
// A stop's marker and the supervisor's give-up marker carry the version installed at the stop; the snapshot carries the
// installed version (null when it cannot be read).
const withVersion = (marker, version) => (version === undefined ? marker : { ...marker, version });
const gaveUpUnder = (minutes, version, progress = 'merge/1', reason = 'merge-failed') =>
  sup(minutes, withVersion({ action: 'give-up', reason, progress }, version));
const updateRetried = (minutes, from, to, progress = 'merge/1') => sup(minutes, { action: 'update-retry', from, to, progress });
const updateRetryFailed = (minutes, to) => sup(minutes, { action: 'update-retry-failed', to });
const mergeStop = (minutes, reason, version, round = 1) => stop(minutes, withVersion({ reason, stage: 'merge', round }, version));
// #213: stopped at the merge stage under `version`, then the supervisor gave up on it under the same version.
const gaveUp213 = (version, over = {}) => snapshot({ labels: ['factory:needs-human'], installed: '1.6.0', runs: [run(300, 'failure')],
  comments: [mergeStop(290, 'merge-failed', version), gaveUpUnder(100, version)], ...over });
// #214: stopped with a merge conflict under `version`.
const conflict214 = (version, over = {}) => snapshot({ labels: ['factory:needs-human'], installed: '1.6.0', runs: [run(300, 'failure')],
  comments: [mergeStop(290, 'merge-conflict', version)], ...over });
const retryOf = (d) => [d.action, d.from, d.to, d.progress];
const UNKNOWN = 'the factory version at its stop is unknown, waiting for the owner';

test('#251 TC-001 an issue given up at the merge stage with 1.4.0 is tried again under 1.6.0 at stage merge', () => {
  assert.deepEqual(retryOf(decide(gaveUp213('1.4.0'))), ['update-retry', '1.4.0', '1.6.0', 'merge/1']);
});

test('#251 TC-001 an issue given up at round 3 is tried again at the same round', () => {
  const d = decide(gaveUp213('1.4.0', { comments: [mergeStop(290, 'merge-failed', '1.4.0', 3), gaveUpUnder(100, '1.4.0', 'merge/3')] }));
  assert.deepEqual(retryOf(d), ['update-retry', '1.4.0', '1.6.0', 'merge/3']);
});

test('#251 TC-001 an eligible issue does not take a place by its decision: the planner gives the places', () => {
  assert.equal(decide(gaveUp213('1.4.0')).busy, false);
});

test('#251 TC-002 a merge-conflict stop under 1.4.0 is tried again under 1.6.0 at the stage where it stopped', () => {
  assert.deepEqual(retryOf(decide(conflict214('1.4.0'))), ['update-retry', '1.4.0', '1.6.0', 'merge/1']);
});

test('#251 TC-004 once tried with 1.6.0, the issue is not tried again under 1.6.0, whatever its new try became', () => {
  const tried = [mergeStop(290, 'merge-failed', '1.4.0'), gaveUpUnder(200, '1.4.0'), updateRetried(100, '1.4.0', '1.6.0')];
  const cases = {
    running: { runs: [run(300, 'failure'), run(90, null, 'in_progress')], comments: tried },
    'crashed, waiting for its relaunch': { labels: ['factory:merge'], runs: [run(90, 'failure')], comments: tried },
    'given up again': { runs: [run(90, 'failure')], comments: [...tried, gaveUpUnder(10, '1.6.0')] },
    'its run never came': { runs: [run(300, 'failure')], comments: tried },
    'a merge conflict whose run never came': { runs: [run(300, 'failure')],
      comments: [mergeStop(290, 'merge-conflict', '1.4.0'), updateRetried(100, '1.4.0', '1.6.0')] },
  };
  const retried = Object.entries(cases).filter(([, over]) => decide(gaveUp213('1.4.0', over)).action === 'update-retry').map(([name]) => name);
  assert.deepEqual(retried, []);
});

// #213 was given up under 1.4.0, tried again under 1.6.0, and its new try stopped again under 1.6.0.
const stoppedAgain = (kind, installed) => {
  const first = kind === 'give-up' ? [mergeStop(400, 'merge-failed', '1.4.0'), gaveUpUnder(300, '1.4.0')] : [mergeStop(400, 'merge-conflict', '1.4.0')];
  const again = kind === 'give-up' ? [mergeStop(150, 'merge-failed', '1.6.0'), gaveUpUnder(100, '1.6.0')] : [mergeStop(150, 'merge-conflict', '1.6.0')];
  return decide(snapshot({ labels: ['factory:needs-human'], installed, runs: [run(190, 'failure')],
    comments: [...first, updateRetried(200, '1.4.0', '1.6.0'), ...again] }));
};

test('#251 TC-006 a new give-up under 1.6.0 waits for the owner while 1.6.0 is installed', () => {
  assert.equal(stoppedAgain('give-up', '1.6.0').action, 'none');
});

test('#251 TC-006 a new give-up under 1.6.0 is tried again once 1.7.0 is installed, from 1.6.0 to 1.7.0', () => {
  assert.deepEqual(retryOf(stoppedAgain('give-up', '1.7.0')), ['update-retry', '1.6.0', '1.7.0', 'merge/1']);
});

test('#251 TC-006 a second merge-conflict stop under 1.6.0 waits under 1.6.0 and is tried again under 1.7.0', () => {
  const d = stoppedAgain('merge-conflict', '1.7.0');
  assert.deepEqual([stoppedAgain('merge-conflict', '1.6.0').action, d.action, d.from, d.to], ['none', 'update-retry', '1.6.0', '1.7.0']);
});

test('#251 TC-008 only an installed version numerically newer than the version of the stop tries the issue again', () => {
  const table = [['1.6.0', '1.5.0'], ['1.6.0', '1.6.0'], ['1.9.0', '1.10.0'], ['1.10.0', '1.9.0'], ['1.4.0', '1.4.1'], ['1.4.9', '1.5.0'], ['1.9.9', '2.0.0']];
  const retried = table.map(([at, installed]) => `${at} -> ${installed}: ${decide(gaveUp213(at, { installed })).action === 'update-retry'}`);
  assert.deepEqual(retried, ['1.6.0 -> 1.5.0: false', '1.6.0 -> 1.6.0: false', '1.9.0 -> 1.10.0: true', '1.10.0 -> 1.9.0: false',
    '1.4.0 -> 1.4.1: true', '1.4.9 -> 1.5.0: true', '1.9.9 -> 2.0.0: true']);
});

test('#251 TC-010 stops that wait for the owner are not tried again after an update and keep their line', () => {
  const at14 = (reason, stage = 'spec') => stop(200, { reason, stage, round: 0, version: '1.4.0' });
  const cases = {
    questions: { runs: [run(300)], comments: [at14('questions')] },
    'one-way door': { runs: [run(300)], comments: [at14('one-way', 'merge')] },
    'sensitive files': { runs: [run(300)], comments: [at14('sensitive', 'merge')] },
    'cancelled by hand': { runs: [run(100, 'cancelled')], comments: [stop(500, { ...error, version: '1.4.0' })] },
    'one-way repair waiting for its merge': { runs: [run(410)], pulls: { 77: 'OPEN' },
      comments: [stop(400, { ...gate, version: '1.4.0' }), repairing(300, 'testcases/0'),
        sup(200, { action: 'one-way', reason: 'repair-one-way', progress: 'testcases/0', pr: 77 })] },
    'needs the owner': { runs: [run(300)], comments: [at14('max-rounds', 'review')] },
  };
  const got = Object.fromEntries(Object.entries(cases).map(([name, over]) => {
    const d = decide(snapshot({ labels: ['factory:needs-input'], installed: '1.6.0', ...over }));
    return [name, `${d.action}: ${d.why}`];
  }));
  assert.deepEqual(got, {
    questions: 'none: needs the owner (questions)',
    'one-way door': 'none: needs the owner (one-way)',
    'sensitive files': 'none: needs the owner (sensitive)',
    'cancelled by hand': 'none: cancelled by hand, waiting for the owner',
    'one-way repair waiting for its merge': 'none: waiting for the owner to merge PR #77',
    'needs the owner': 'none: needs the owner (max-rounds)',
  });
});

test('#251 TC-012 an issue labelled factory-hold is not tried again after an update (a closed one is never listed: TC-013)', () => {
  const d = decide(gaveUp213('1.4.0', { labels: [HOLD_LABEL, 'factory:needs-human'] }));
  assert.deepEqual([d.action, d.why], ['none', 'label factory-hold']);
});

test('#251 TC-014 an owner comment after the give-up resumes the issue as an owner comment, not as an update retry', () => {
  const d = decide(gaveUp213('1.4.0', { comments: [mergeStop(290, 'merge-failed', '1.4.0'), gaveUpUnder(100, '1.4.0'), owner(50)] }));
  assert.deepEqual([d.action, d.reason], ['relaunch', 'owner-comment']);
});

test('#251 TC-014 a comment of an untrusted author after the give-up does not count: the update retry applies', () => {
  const d = decide(gaveUp213('1.4.0', { comments: [mergeStop(290, 'merge-failed', '1.4.0'), gaveUpUnder(100, '1.4.0'),
    { ...owner(50), author: 'stranger' }] }));
  assert.equal(d.action, 'update-retry');
});

// #213 at merge/: 3 crash relaunches and 2 repairs, a give-up under 1.4.0, then an update retry under 1.6.0 whose new
// run crashed `crashAgo` minutes ago.
const crashedAfterRetry = (crashAgo) => decide(snapshot({ labels: ['factory:merge'], installed: '1.6.0',
  runs: [{ createdAt: ago(crashAgo + 20), updatedAt: ago(crashAgo), conclusion: 'failure', status: 'completed' }],
  comments: [
    ...[1, 2, 3].map((i) => sup(1000 - i * 10, { action: 'relaunch', reason: 'crash', progress: 'merge/', counted: true, attempt: i })),
    sup(900, { action: 'repair', reason: 'crash', progress: 'merge/', attempt: 1 }),
    sup(800, { action: 'repair', reason: 'crash', progress: 'merge/', attempt: 2 }),
    gaveUpUnder(700, '1.4.0', 'merge/', 'crash'),
    updateRetried(crashAgo + 25, '1.4.0', '1.6.0', 'merge/'),
  ] }));

test('#251 TC-015 the crash of an update retry is not relaunched before 15 minutes, nor given up', () => {
  assert.equal(crashedAfterRetry(14).action, 'none');
});

test('#251 TC-015 the crash of an update retry is relaunched after 15 minutes as a first crash: the earlier relaunches do not count', () => {
  const d = crashedAfterRetry(15);
  assert.deepEqual([d.action, d.reason, d.attempt], ['relaunch', 'crash', 1]);
});

test('#251 TC-015 the first failed gate after an update retry is repaired: the earlier repairs do not count', () => {
  const gateAt = (minutes, version) => stop(minutes, { reason: 'gate', stage: 'merge', round: 1, version });
  const d = decide(snapshot({ labels: ['factory:needs-input'], installed: '1.6.0', runs: [run(90, 'failure')],
    comments: [gateAt(1000, '1.4.0'), repairing(900, 'merge/1', 1), gateAt(800, '1.4.0'), repairing(700, 'merge/1', 2), gateAt(600, '1.4.0'),
      gaveUpUnder(590, '1.4.0', 'merge/1', 'gate'), updateRetried(100, '1.4.0', '1.6.0'), gateAt(20, '1.6.0')] }));
  assert.deepEqual([d.action, d.attempt], ['repair', 1]);
});

// Eligible decisions as main() hands them to the planner.
const eligibleOf = (numbers) => numbers.map((n) => ({ issue: n, action: 'update-retry', reason: 'update', from: '1.4.0', to: '1.6.0',
  progress: 'merge/1', labels: ['factory:needs-human'], busy: false }));
const planRetries = (numbers, free, { requestOf = () => null, requestLabels = () => [] } = {}) => {
  const r = planUpdateRetries({ eligible: eligibleOf(numbers), free, requestOf, requestLabels });
  return { resume: r.resume.map((d) => d.issue), waiting: r.waiting.map((d) => d.issue) };
};

test('#251 TC-017 with FACTORY_MAX_ACTIVE=2 and one issue in development, the eligible issue takes the free place', () => {
  assert.deepEqual(planRetries([10], freeSlots([{ busy: true }], 2)), { resume: [10], waiting: [] });
});

test('#251 TC-017 with FACTORY_MAX_ACTIVE=1 and one issue in development, nothing is resumed and the issue waits', () => {
  assert.deepEqual(planRetries([10], freeSlots([{ busy: true }], 1)), { resume: [], waiting: [10] });
});

test('#251 TC-017 an issue resumed by an update retry is busy until its run starts', () => {
  const d = decide(gaveUp213('1.4.0', { comments: [mergeStop(290, 'merge-failed', '1.4.0'), gaveUpUnder(100, '1.4.0'),
    updateRetried(5, '1.4.0', '1.6.0')] }));
  assert.deepEqual([d.action, d.busy, d.why], ['none', true, 'update retried, waiting for the run to start']);
});

test('#251 TC-018 one free place and three eligible issues: only #10 is resumed now, #11 and #12 wait', () => {
  assert.deepEqual(planRetries([10, 11, 12], 1), { resume: [10], waiting: [11, 12] });
});

test('#251 TC-019 three free places and two eligible issues: both are resumed and one place is left for new issues', () => {
  assert.deepEqual(planRetries([10, 11], 3), { resume: [10, 11], waiting: [] });
});

// #20 of a could request, #15 of a request with no priority, #30 of a must request, #12 of no request, #40 of a should request.
const PRIORITIES = lookups({ 101: prio('could'), 102: [REQ], 103: prio('must'), 104: prio('should') }, { 20: 101, 15: 102, 30: 103, 40: 104 });

test('#251 TC-020 eligible issues take the places by request priority, then lowest number: #30, #40, #20, #12, #15', () => {
  assert.deepEqual(planRetries([20, 15, 30, 12, 40], 5, PRIORITIES).resume, [30, 40, 20, 12, 15]);
});

test('#251 TC-020 with one free place, the issue of the must request goes first', () => {
  assert.deepEqual(planRetries([20, 15, 30, 12, 40], 1, PRIORITIES), { resume: [30], waiting: [40, 20, 12, 15] });
});

test('#251 TC-020 two issues of the same priority: the lowest number first', () => {
  const same = lookups({ 103: prio('must') }, { 31: 103, 30: 103 });
  assert.deepEqual(planRetries([31, 30], 2, same).resume, [30, 31]);
});

test('#251 TC-021 the request in focus does not hold back an update retry of another request', () => {
  const focusOn5 = lookups({ 5: prio('must'), 7: prio('should') }, { 6: 5, 9: 7 });
  assert.deepEqual(planRetries([9], 1, focusOn5), { resume: [9], waiting: [] });
});

test('#251 TC-024 a give-up whose version is not recorded is not tried again: the version at its stop is unknown', () => {
  const d = decide(gaveUp213(undefined));
  assert.deepEqual([d.action, d.why], ['none', UNKNOWN]);
});

test('#251 TC-024 a merge-conflict stop whose version is not recorded is not tried again: the version at its stop is unknown', () => {
  const d = decide(conflict214(undefined));
  assert.deepEqual([d.action, d.why], ['none', UNKNOWN]);
});

test('#251 TC-024 a malformed version of the stop (v?, empty) is unknown', () => {
  assert.deepEqual(['v?', ''].map((v) => decide(gaveUp213(v)).why), [UNKNOWN, UNKNOWN]);
});

test('#251 TC-026 when the installed version cannot be read, a give-up is not tried again and keeps its line', () => {
  const d = decide(gaveUp213('1.4.0', { installed: null }));
  assert.deepEqual([d.action, d.why], ['none', 'gave up, waiting for the owner']);
});

test('#251 TC-026 when the installed version cannot be read, a merge-conflict stop is not tried again and keeps its line', () => {
  const d = decide(conflict214('1.4.0', { installed: null }));
  assert.deepEqual([d.action, d.why], ['none', 'needs the owner (merge-conflict)']);
});

test('#251 TC-026 only X.Y.Z, trimmed, is a version', () => {
  const read = ['1.6.0', ' 1.10.2\n', '', 'v1.6.0', '1.6', '1.6.0-rc1', 'garbage'].map((t) => parseVersion(t));
  assert.deepEqual(read, [[1, 6, 0], [1, 10, 2], null, null, null, null, null]);
});

test('#251 TC-026 the installed version of a missing, empty or garbage VERSION file is unreadable; 1.6.0 is read', () => {
  const dir = mkdtempSync(join(tmpdir(), 'version-'));
  const saved = process.env.FACTORY_VERSION_FILE;
  const readFrom = (content) => {
    const file = join(dir, `VERSION-${content === undefined ? 'missing' : content.length}`);
    if (content !== undefined) writeFileSync(file, content);
    process.env.FACTORY_VERSION_FILE = file;
    return installedVersion() === null ? 'unreadable' : 'read';
  };
  try {
    assert.deepEqual([readFrom(undefined), readFrom(''), readFrom('garbage\n'), readFrom('1.6.0\n')], ['unreadable', 'unreadable', 'unreadable', 'read']);
  } finally {
    if (saved === undefined) delete process.env.FACTORY_VERSION_FILE; else process.env.FACTORY_VERSION_FILE = saved;
    rmSync(dir, { recursive: true, force: true });
  }
});

test('#251 TC-029 an update retry whose start was refused takes no place and is eligible again', () => {
  const d = decide(gaveUp213('1.4.0', { comments: [mergeStop(290, 'merge-failed', '1.4.0'), gaveUpUnder(100, '1.4.0'),
    updateRetried(5, '1.4.0', '1.6.0'), updateRetryFailed(4, '1.6.0')] }));
  assert.deepEqual([d.action, d.busy, d.to], ['update-retry', false, '1.6.0']);
});

// ---- #276: a wait that cannot end without the owner (holdReason, ownerWaits, ownerWaitLines) ----

// holdReason of one issue never in the factory: #242 by the owner, of request #281 whose labels are given.
const heldWhy = ({ labels = ['type:use-case'], author = 'owner', body = '', request = 281, requestLabels = ['type:request', 'priority:could'] } = {}) =>
  holdReason({ number: 242, labels, author, body }, {
    trusted: ['owner'], rules: queueRules({}), requestOf: (n) => (n === 242 ? request : null),
    requestLabels: (r) => (r === request ? requestLabels : []),
  });

test('#276 TC-001 an issue labelled factory-hold is held by "label factory-hold"', () => {
  assert.equal(heldWhy({ labels: ['type:use-case', 'factory-hold'] }), 'label factory-hold');
});

test('#276 TC-002 an issue whose request has no priority is held by "no priority"', () => {
  assert.equal(heldWhy({ requestLabels: ['type:request'] }), 'no priority');
});

test('#276 TC-003 an issue whose request is priority:wont is held by "priority won\'t"', () => {
  assert.equal(heldWhy({ requestLabels: ['type:request', 'priority:wont'] }), 'priority won\'t');
});

test('#276 TC-004 an issue whose request has two priority labels is held by "conflicting priority labels"', () => {
  assert.equal(heldWhy({ requestLabels: ['type:request', 'priority:must', 'priority:could'] }), 'conflicting priority labels');
});

test('#276 TC-005 an issue with another excluding label (question) or a triage label is held by that label', () => {
  assert.deepEqual([heldWhy({ labels: ['type:use-case', 'question'] }), heldWhy({ labels: ['type:use-case', 'needs-triage'] })],
    ['label question', 'label needs-triage']);
});

test('#276 TC-006 an issue by an untrusted author is held by "author not trusted"', () => {
  assert.equal(heldWhy({ author: 'stranger' }), 'author not trusted');
});

test('#276 TC-021 an issue with a launchable priority, or of no request, or only blocked by another issue, is not held', () => {
  assert.deepEqual([heldWhy(), heldWhy({ request: null }), heldWhy({ body: '## Blocked by\n\n- #9' })], [null, null, null]);
});

// ownerWaits over a small graph. waiting: { stopped waiting issue: the issue it waits for }; open: the open issues;
// inFactory: those with a stage label; waits: those that wait for a person as today; subs / deps: { n: [numbers] }
// (a number not in open is closed); held: { n: cause }; failSubs / failDeps: the issues whose read throws.
const walkOwner = ({ waiting = {}, open = [], inFactory = [], waits = [], subs = {}, deps = {}, held = {}, failSubs = [], failDeps = [] }) => {
  const all = new Set([...open, ...Object.keys(waiting).map(Number)]);
  const states = (ns = []) => ns.map((number) => ({ number, state: all.has(number) ? 'OPEN' : 'CLOSED' }));
  return ownerWaits({
    waiting: new Map(Object.entries(waiting).map(([w, on]) => [Number(w), on])),
    open: new Map([...all].map((n) => [n, { number: n, labels: [], author: 'owner', body: '' }])),
    inFactory: new Set([...inFactory, ...Object.keys(waiting).map(Number)]),
    waits: new Set(waits),
    subIssues: (n) => { if (failSubs.includes(n)) throw new Error('HTTP 502: Bad Gateway'); return states(subs[n]); },
    blockers: (n) => { if (failDeps.includes(n)) throw new Error('HTTP 502: Bad Gateway'); return states(deps[n]); },
    holdReason: (i) => held[i.number] ?? null,
  });
};
const HOLD = 'label factory-hold';
const blockedOf = (r) => [...r.blocked].sort((a, b) => a - b);
const linesOf = (graph) => ownerWaitLines(walkOwner(graph));

test('#276 TC-001 a stopped issue waiting for a held issue never launched is blocked, with the held issue and its cause', () => {
  const r = walkOwner({ waiting: { 228: 242 }, open: [242], held: { 242: HOLD } });
  assert.deepEqual({ blocked: blockedOf(r), held: r.held, cycles: r.cycles },
    { blocked: [228], held: [{ waiter: 228, held: 242, why: HOLD }], cycles: [] });
});

test('#276 TC-001 the cause line of a held issue reads "#228 waits for #242: label factory-hold"', () => {
  assert.deepEqual(linesOf({ waiting: { 228: 242 }, open: [242], held: { 242: HOLD } }), ['#228 waits for #242: label factory-hold']);
});

test('#276 TC-002 the cause line carries the cause holdReason gives: "#228 waits for #242: no priority"', () => {
  assert.deepEqual(linesOf({ waiting: { 228: 242 }, open: [242], held: { 242: 'no priority' } }), ['#228 waits for #242: no priority']);
});

test('#276 TC-007 a split issue is followed to its open sub-issues; a closed sub-issue and the split issue are not named', () => {
  assert.deepEqual(linesOf({ waiting: { 228: 151 }, open: [151, 242], subs: { 151: [242, 244] }, held: { 242: HOLD } }),
    ['#228 waits for #242: label factory-hold']);
});

test('#276 TC-008 the open dependency of an issue never launched is followed: #228 waits for #9, held behind #242', () => {
  assert.deepEqual(linesOf({ waiting: { 228: 242 }, open: [242, 9], deps: { 242: [9] }, held: { 9: HOLD } }),
    ['#228 waits for #9: label factory-hold']);
});

test('#276 TC-009 a chain through another stopped waiting issue: both are blocked, one line each, by the waiting issue', () => {
  const graph = { waiting: { 243: 242, 228: 243 }, open: [242], held: { 242: HOLD } };
  assert.deepEqual([blockedOf(walkOwner(graph)), linesOf(graph)],
    [[228, 243], ['#228 waits for #242: label factory-hold', '#243 waits for #242: label factory-hold']]);
});

test('#276 TC-010 a waiting issue that reaches two held issues gets one line per held issue, the lowest first', () => {
  assert.deepEqual(linesOf({ waiting: { 228: 151 }, open: [151, 242, 243], subs: { 151: [243, 242] }, held: { 242: HOLD, 243: HOLD } }),
    ['#228 waits for #242: label factory-hold', '#228 waits for #243: label factory-hold']);
});

test('#276 TC-011 two waiting issues of one request, each reaching its held issue, are both blocked, #228 first', () => {
  const graph = { waiting: { 229: 243, 228: 242 }, open: [242, 243], held: { 242: HOLD, 243: HOLD } };
  assert.deepEqual([blockedOf(walkOwner(graph)), linesOf(graph)],
    [[228, 229], ['#228 waits for #242: label factory-hold', '#229 waits for #243: label factory-hold']]);
});

test('#276 TC-012 two issues that wait for each other are both blocked, in one cycle written once, lowest first', () => {
  const r = walkOwner({ waiting: { 12: 15, 15: 12 } });
  assert.deepEqual({ blocked: blockedOf(r), held: r.held, cycles: r.cycles },
    { blocked: [12, 15], held: [], cycles: [{ members: [12, 15], waiters: [] }] });
});

test('#276 TC-012 the line of two issues that wait for each other reads "#12, #15 wait for each other"', () => {
  assert.deepEqual(linesOf({ waiting: { 12: 15, 15: 12 } }), ['#12, #15 wait for each other']);
});

test('#276 TC-013 the cycle line does not depend on the order the waiting issues are read in', () => {
  assert.deepEqual(linesOf({ waiting: { 15: 12, 12: 15 } }), ['#12, #15 wait for each other']);
});

test('#276 TC-014 a cycle through a chain of three issues is one line naming the three', () => {
  assert.deepEqual(linesOf({ waiting: { 18: 12, 12: 15, 15: 18 } }), ['#12, #15, #18 wait for each other']);
});

test('#276 TC-015 an issue that waits for itself is blocked, with the line "#12 waits for itself"', () => {
  const graph = { waiting: { 12: 12 } };
  assert.deepEqual([blockedOf(walkOwner(graph)), linesOf(graph)], [[12], ['#12 waits for itself']]);
});

test('#276 TC-016 an issue outside the cycle that leads to it is blocked and named as waiting for the cycle', () => {
  const graph = { waiting: { 20: 12, 12: 15, 15: 12 } };
  assert.deepEqual([blockedOf(walkOwner(graph)), walkOwner(graph).cycles, linesOf(graph)],
    [[12, 15, 20], [{ members: [12, 15], waiters: [20] }],
      ['#12, #15 wait for each other', '#20 waits for #12, #15, which wait for each other']]);
});

test('#276 TC-017 a cycle through a split issue names its issues, not the split issue', () => {
  assert.deepEqual(linesOf({ waiting: { 12: 151, 15: 12 }, open: [151], subs: { 151: [15] } }), ['#12, #15 wait for each other']);
});

test('#276 TC-018 a wait for an issue in the factory that goes on (running, queued, resumed) is not blocked', () => {
  const r = walkOwner({ waiting: { 228: 242 }, open: [242], inFactory: [242] });
  assert.deepEqual([blockedOf(r), ownerWaitLines(r)], [[], []]);
});

test('#276 TC-021 a wait for an issue never launched, not held and with no open dependency is not blocked', () => {
  const r = walkOwner({ waiting: { 228: 242 }, open: [242] });
  assert.deepEqual([blockedOf(r), ownerWaitLines(r)], [[], []]);
});

test('#276 TC-022 a split issue with one held sub-issue and one that can be launched leaves the wait going on', () => {
  const r = walkOwner({ waiting: { 228: 151 }, open: [151, 242, 243], subs: { 151: [242, 243] }, held: { 242: HOLD } });
  assert.deepEqual([blockedOf(r), ownerWaitLines(r)], [[], []]);
});

test('#276 TC-023 a dependency that goes on (running) beside a held one leaves the wait going on', () => {
  const r = walkOwner({ waiting: { 228: 242 }, open: [242, 9, 10], inFactory: [10], deps: { 242: [9, 10] }, held: { 9: HOLD } });
  assert.deepEqual([blockedOf(r), ownerWaitLines(r)], [[], []]);
});

test('#276 TC-024 a cycle with a way out (an issue never launched, not held) goes on: no cycle, nothing blocked', () => {
  const r = walkOwner({ waiting: { 12: 15, 15: 151 }, open: [151, 30], subs: { 151: [12, 30] } });
  assert.deepEqual([blockedOf(r), r.cycles, ownerWaitLines(r)], [[], [], []]);
});

test('#276 TC-027 a wait for an issue that waits for a person as today is not blocked here and gets no line', () => {
  const r = walkOwner({ waiting: { 228: 229 }, open: [229], inFactory: [229], waits: [229] });
  assert.deepEqual([blockedOf(r), ownerWaitLines(r)], [[], []]);
});

test('#276 TC-028 sub-issues of a split issue that cannot be read leave the wait going on', () => {
  const r = walkOwner({ waiting: { 228: 151 }, open: [151, 242], subs: { 151: [242] }, held: { 242: HOLD }, failSubs: [151] });
  assert.deepEqual([blockedOf(r), ownerWaitLines(r)], [[], []]);
});

test('#276 TC-029 a held issue whose state cannot be read leaves the wait going on', () => {
  const r = walkOwner({ waiting: { 228: 242 }, open: [242], held: { 242: HOLD }, failSubs: [242] });
  assert.deepEqual([blockedOf(r), ownerWaitLines(r)], [[], []]);
});

test('#276 TC-030 dependencies of an issue never launched that cannot be read leave the wait going on', () => {
  const r = walkOwner({ waiting: { 228: 242 }, open: [242, 9], deps: { 242: [9] }, held: { 9: HOLD }, failDeps: [242] });
  assert.deepEqual([blockedOf(r), ownerWaitLines(r)], [[], []]);
});

test('#276 TC-031 an unreadable sub-issue beside a held one leaves the wait going on', () => {
  const r = walkOwner({ waiting: { 228: 151 }, open: [151, 242, 243], subs: { 151: [242, 243] }, held: { 242: HOLD, 243: HOLD },
    failSubs: [243] });
  assert.deepEqual([blockedOf(r), ownerWaitLines(r)], [[], []]);
});

test('#276 TC-032 an unreadable path of one waiting issue does not hide the cause of another', () => {
  const graph = { waiting: { 228: 242, 229: 243 }, open: [242, 243], held: { 242: HOLD, 243: HOLD }, failSubs: [243] };
  assert.deepEqual([blockedOf(walkOwner(graph)), linesOf(graph)], [[228], ['#228 waits for #242: label factory-hold']]);
});

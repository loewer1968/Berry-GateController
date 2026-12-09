'use strict';

const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

test('location display preserves browser coordinates on GPS reload', () => {
  const html = fs.readFileSync(path.join(__dirname, '..', 'src', 'web', 'index.html'), 'utf8');
  const script = html.match(/<script>([\s\S]*?)<\/script>/);
  assert.ok(script, 'page script not found');
  const elements = new Map();
  const document = {
    cookie: '',
    addEventListener() {},
    getElementById(id) {
      if (!elements.has(id)) elements.set(id, { textContent: '', addEventListener() {}, setAttribute() {} });
      return elements.get(id);
    },
    querySelectorAll: () => []
  };
  let coords = {latitude: 48.123456789, longitude: -11.987654321};
  const context = vm.createContext({
    document,
    window: {isSecureContext: true},
    navigator: {geolocation: {getCurrentPosition: success => success({coords})}},
    location: {search: '', protocol: 'https:'},
    URLSearchParams, AbortController,
    setInterval() {},
    fetch: () => new Promise(() => {})
  });

  vm.runInContext(script[1], context);
  vm.runInContext("geoEnabled = true; latest = {mode: 'offline', state: 'IDLE', geo_interval_s: 15}; requestLocation()", context);
  assert.equal(elements.get('geo').textContent, 'Geo: 48.123456789, -11.987654321');

  coords = {latitude: -0.123456789123, longitude: 1.000000123456};
  vm.runInContext('requestLocation(true)', context);
  assert.equal(elements.get('geo').textContent, 'Geo: -0.123456789123, 1.000000123456');
});

test('mapping fault disables all real commands, including stop', () => {
  const html = fs.readFileSync(path.join(__dirname, '..', 'src', 'web', 'index.html'), 'utf8');
  const script = html.match(/<script>([\s\S]*?)<\/script>/);
  const actions = ['open', 'close', 'stop'].map(action => ({
    dataset: {action}, addEventListener() {}, disabled: false,
    style: {setProperty() {}}, classList: {toggle() {}}, setAttribute() {}
  }));
  const elements = new Map();
  const document = {
    cookie: '',
    addEventListener() {},
    getElementById(id) {
      if (!elements.has(id)) elements.set(id, {textContent: '', addEventListener() {}, setAttribute() {}});
      return elements.get(id);
    },
    querySelectorAll: () => actions
  };
  const context = vm.createContext({
    document, window: {}, navigator: {}, location: {search: '', protocol: 'https:'},
    URLSearchParams, AbortController, setInterval() {}, fetch: () => new Promise(() => {})
  });
  vm.runInContext(script[1], context);
  vm.runInContext("latest = {mode: 'real_live', mapping_fault: true}; updateActionAvailability()", context);
  assert.ok(actions.every(button => button.disabled));
  assert.match(elements.get('safety-label').textContent, /Software-Stopp gesperrt/);
});

function mainPage(stubCommand = true) {
  const html = fs.readFileSync(path.join(__dirname, '..', 'src', 'web', 'index.html'), 'utf8');
  const script = html.match(/<script>([\s\S]*?)<\/script>/)[1];
  const elements = new Map();
  const intervals = [];
  const clearedIntervals = [];
  const timeouts = [];
  const documentListeners = {};
  function element(action) {
    const listeners = {};
    const classes = new Set();
    return {
      dataset: action ? {action} : {}, disabled: false, textContent: '', className: '',
      style: {setProperty() {}}, setAttribute() {}, setPointerCapture() {}, replaceChildren() {}, append() {}, appendChild() {}, focus() {},
      classList: {
        toggle(name, enabled) { if (enabled) classes.add(name); else classes.delete(name); },
        contains(name) { return classes.has(name); }
      },
      contains(target) { return target === this; },
      getBoundingClientRect: () => ({width: 100}),
      addEventListener(name, callback) { listeners[name] = callback; },
      fire(name, event = {}) { listeners[name]({preventDefault() {}, ...event}); }
    };
  }
  const actions = ['open', 'close', 'stop'].map(element);
  const document = {
    cookie: '', body: {classList: {toggle() {}, remove() {}}},
    addEventListener(name, callback) { documentListeners[name] = callback; },
    getElementById(id) {
      if (!elements.has(id)) elements.set(id, element());
      return elements.get(id);
    },
    createElement: () => element(),
    querySelectorAll: () => actions
  };
  const context = vm.createContext({
    document, window: {scrollTo() {}}, navigator: {}, location: {search: '', protocol: 'https:'},
    URLSearchParams, AbortController, setInterval(fn, ms) { intervals.push({fn, ms}); return intervals.length; },
    clearInterval(id) { clearedIntervals.push(id); },
    setTimeout(fn, ms) { timeouts.push({fn, ms, cleared: false}); return timeouts.length; },
    clearTimeout(id) { timeouts[id - 1].cleared = true; },
    fetch: () => new Promise(() => {}), commands: []
  });
  vm.runInContext(script, context);
  vm.runInContext("latest = {mode: 'simulation_auto', state: 'OPEN'}; updateActionAvailability()", context);
  if (stubCommand) vm.runInContext("command = action => commands.push(action)", context);
  return {context, elements, actions, intervals, clearedIntervals, documentListeners, timeouts};
}

test('timeout watches GPS locally and uses the last loaded radius', () => {
  const {context, elements, documentListeners, timeouts} = mainPage(false);
  vm.runInContext('Date.now = () => clock; clock = 0; lastActivity = 0', context);
  let success;
  let failure;
  let watchOptions;
  let fetches = 0;
  context.fetch = () => { fetches++; return new Promise(() => {}); };
  context.window.isSecureContext = true;
  context.navigator.geolocation = {watchPosition(onSuccess, onFailure, options) {
    success = onSuccess; failure = onFailure; watchOptions = options;
    return 17;
  }};
  vm.runInContext(`
    geoEnabled = true;
    lastGeoPolicy = {lat_e6: 0, lon_e6: 0, radius_m: 158};
    latest = null;
  `, context);
  context.clock = 180000;
  documentListeners.visibilitychange();
  assert.equal(watchOptions.maximumAge, 0);
  assert.equal(watchOptions.enableHighAccuracy, true);
  assert.match(elements.get('timeout-distance').textContent, /wird ermittelt/);
  success({coords: {latitude: 0.001, longitude: 0.001}, timestamp: context.clock});
  assert.match(elements.get('timeout-distance').textContent, /157 m.*innerhalb/);
  assert.equal(elements.get('timeout-screen').className, 'geo-inside');
  context.clock++;
  success({coords: {latitude: 0.002, longitude: 0}, timestamp: context.clock});
  assert.match(elements.get('timeout-distance').textContent, /außerhalb/);
  assert.equal(elements.get('timeout-screen').className, 'geo-outside');
  assert.equal(timeouts[0].cleared, true);
  success({coords: {latitude: 0, longitude: 0}, timestamp: context.clock - 1});
  assert.equal(elements.get('timeout-screen').className, 'geo-outside');
  failure({message: 'Keine Berechtigung'});
  assert.match(elements.get('timeout-distance').textContent, /Keine Berechtigung/);
  assert.equal(elements.get('timeout-screen').className, '');
  success({coords: {latitude: 0, longitude: 0}, timestamp: context.clock});
  assert.equal(elements.get('timeout-screen').className, 'geo-inside');
  context.clock += 60000;
  timeouts.at(-1).fn();
  assert.match(elements.get('timeout-distance').textContent, /veraltet/);
  assert.equal(elements.get('timeout-screen').className, '');
  assert.equal(fetches, 0);
});

test('timeout does not request GPS when disabled or without a target', () => {
  for (const [enabled, policy, expected] of [
    [false, {lat_e6: 0, lon_e6: 0, radius_m: 1}, /ausgeschaltet/],
    [true, null, /Ziel oder Toleranz nicht verfügbar/]
  ]) {
    const {context, elements, documentListeners} = mainPage(false);
    vm.runInContext('Date.now = () => clock; clock = 0; lastActivity = 0', context);
    context.window.isSecureContext = true;
    context.navigator.geolocation = {watchPosition() { assert.fail('GPS watch should not start'); }};
    context.enabled = enabled;
    context.policy = policy;
    vm.runInContext('geoEnabled = enabled; latest.geo_policy = policy', context);
    context.clock = 180000;
    documentListeners.visibilitychange();
    assert.match(elements.get('timeout-distance').textContent, expected);
    assert.equal(elements.get('timeout-screen').className, '');
  }
});

test('inactivity pauses polling after three minutes and activity resets the deadline', () => {
  const {context, elements, actions, intervals, clearedIntervals, documentListeners} = mainPage(false);
  vm.runInContext('Date.now = () => clock; clock = 0; lastActivity = 0; statusPending.started = 0', context);
  const pendingSignal = vm.runInContext('statusPending.controller.signal', context);
  context.clock = 179999;
  documentListeners.pointerdown({target: actions[0]});
  context.clock = 359998;
  intervals[0].fn();
  assert.equal(vm.runInContext('timedOut', context), false);
  assert.equal(pendingSignal.aborted, true); // The normal status-request deadline elapsed.
  context.clock = 359999;
  intervals[0].fn();
  assert.equal(elements.get('timeout-screen').hidden, false);
  assert.deepEqual(clearedIntervals, [1]);
  assert.ok(actions.every(button => button.disabled));
  assert.equal(elements.get('countdown').disabled, true);
  assert.equal(vm.runInContext('statusPending', context), null);
});

test('timeout counter counts down, resets on activity and can pause the page immediately', () => {
  const {context, elements, actions, intervals, clearedIntervals, documentListeners} = mainPage(false);
  vm.runInContext('Date.now = () => clock; clock = 0; lastActivity = 0; nextPollAt = Infinity', context);
  const pendingSignal = vm.runInContext('statusPending.controller.signal', context);
  const counter = elements.get('timeout-counter');
  context.clock = 61000;
  vm.runInContext('lastStatus = clock; statusPending.started = clock', context);
  intervals[0].fn();
  assert.equal(counter.textContent, 'Timeout: 01:59');
  documentListeners.pointerdown({target: actions[0]});
  assert.equal(counter.textContent, 'Timeout: 03:00');
  context.clock += 179999;
  vm.runInContext('lastStatus = clock; statusPending.started = clock', context);
  intervals[0].fn();
  assert.equal(counter.textContent, 'Timeout: 00:01');
  assert.equal(pendingSignal.aborted, false);
  counter.fire('click');
  assert.equal(elements.get('timeout-screen').hidden, false);
  assert.ok(actions.every(button => button.disabled));
  assert.deepEqual(clearedIntervals, [1]);
  assert.equal(pendingSignal.aborted, true);
});

test('a late interaction or GPS result cannot revive an expired page', () => {
  const {context, elements, actions, documentListeners} = mainPage(false);
  vm.runInContext('Date.now = () => clock; clock = 0; lastActivity = 0', context);
  let gpsSuccess;
  context.window.isSecureContext = true;
  context.navigator.geolocation = {getCurrentPosition(success) { gpsSuccess = success; }};
  vm.runInContext("geoEnabled = true; latest.state = 'IDLE'; requestLocation(true)", context);
  const signal = vm.runInContext('statusPending.controller.signal', context);
  context.clock = 180000;
  let prevented = false;
  let stopped = false;
  documentListeners.pointerdown({
    target: actions[0],
    preventDefault() { prevented = true; },
    stopImmediatePropagation() { stopped = true; }
  });
  assert.equal(elements.get('timeout-screen').hidden, false);
  assert.equal(signal.aborted, true);
  assert.ok(prevented && stopped);
  gpsSuccess({coords: {latitude: 48, longitude: 11}, timestamp: 180000});
  assert.notEqual(elements.get('geo')?.textContent, 'Geo: 48, 11');
  vm.runInContext('refresh(true); command("open")', context);
  assert.equal(vm.runInContext('statusPending', context), null);
});

test('a command finishing after timeout does not refresh or send a queued stop', async () => {
  const {context, elements, documentListeners} = mainPage(false);
  vm.runInContext('Date.now = () => clock; clock = 0; lastActivity = 0', context);
  let finishCommand;
  const requests = [];
  context.fetch = (url, options) => {
    requests.push(url);
    return new Promise(resolve => { finishCommand = resolve; });
  };
  const command = vm.runInContext('command("open")', context);
  elements.get('countdown').fire('click');
  context.clock = 180000;
  documentListeners.visibilitychange();
  finishCommand({ok: true, json: async () => ({ok: true, message: 'accepted'})});
  await command;
  assert.deepEqual(requests, ['/tor159/action']);
  assert.notEqual(elements.get('notice')?.textContent, 'accepted');
  assert.equal(elements.get('timeout-screen').hidden, false);
});

test('sliding needs movement beyond the midpoint; cancellation and click do nothing', () => {
  const {context, actions} = mainPage();
  const button = actions[0];
  const pointer = {isPrimary: true, pointerType: 'touch', pointerId: 1, clientX: 0};
  button.fire('pointerdown', pointer);
  button.fire('pointerup', pointer);
  assert.deepEqual(Array.from(context.commands), []);
  button.fire('pointerdown', pointer);
  button.fire('pointermove', {...pointer, clientX: 50});
  assert.equal(button.classList.contains('slider-ready'), false);
  button.fire('pointerup', pointer);
  assert.deepEqual(Array.from(context.commands), []);
  button.fire('pointerdown', pointer);
  button.fire('pointermove', {...pointer, clientX: 70});
  assert.equal(button.classList.contains('slider-ready'), true);
  button.fire('pointercancel');
  assert.equal(button.classList.contains('slider-ready'), false);
  button.fire('pointerup', pointer);
  assert.deepEqual(Array.from(context.commands), []);
  button.fire('pointerdown', pointer);
  button.fire('pointermove', {...pointer, clientX: 51});
  button.fire('pointerup', pointer);
  assert.deepEqual(Array.from(context.commands), ['open']);
  button.fire('keydown', {key: 'End'});
  button.fire('keydown', {key: 'Enter'});
  assert.deepEqual(Array.from(context.commands), ['open', 'open']);
});

test('confirmed slider stays green through movement and clears on completion', async () => {
  const {context, actions} = mainPage(false);
  const button = actions[0];
  const pointer = {isPrimary: true, pointerType: 'touch', pointerId: 1, clientX: 0};
  let finishCommand;
  context.fetch = () => new Promise(resolve => { finishCommand = resolve; });
  vm.runInContext(`
    syncPreferences = () => {};
    renderHistory = () => {};
    updateGeoDistance = () => {};
    latest = {mode: 'simulation_auto', mode_token: 'm', config_token: 'c', state: 'IDLE'};
    updateActionAvailability();
    refresh = async () => display({mode: 'simulation_auto', mode_token: 'm', state: 'OPEN',
      source: 'simulation', error: '', mapping_fault: false, history: [], countdown_s: 9});
  `, context);
  button.fire('pointerdown', pointer);
  button.fire('pointermove', {...pointer, clientX: 70});
  button.fire('pointerup', pointer);
  button.fire('lostpointercapture');
  assert.equal(button.disabled, true);
  assert.equal(button.classList.contains('slider-ready'), true);
  finishCommand({ok: true, json: async () => ({ok: true, message: 'OK'})});
  await new Promise(setImmediate);
  vm.runInContext('updateActionAvailability()', context);
  assert.equal(button.classList.contains('slider-ready'), true);
  vm.runInContext("display({...latest, state: 'DONE', countdown_s: 0})", context);
  assert.equal(button.classList.contains('slider-ready'), false);
});

test('rejected slider command and unavailable status clear green feedback', async () => {
  const {context, actions} = mainPage(false);
  const button = actions[0];
  const pointer = {isPrimary: true, pointerType: 'touch', pointerId: 1, clientX: 0};
  context.fetch = async () => ({ok: false, json: async () => ({ok: false, message: 'Abgelehnt'})});
  vm.runInContext('refresh = async () => {}', context);
  button.fire('pointerdown', pointer);
  button.fire('pointermove', {...pointer, clientX: 70});
  button.fire('pointerup', pointer);
  await new Promise(setImmediate);
  assert.equal(button.classList.contains('slider-ready'), false);
  vm.runInContext('updateActionAvailability()', context);
  button.fire('pointerdown', pointer);
  button.fire('pointermove', {...pointer, clientX: 70});
  assert.equal(button.classList.contains('slider-ready'), true);
  vm.runInContext("unavailable('offline')", context);
  assert.equal(button.classList.contains('slider-ready'), false);
});

test('unchanged idle status clears feedback for a completed command', async () => {
  const {context, actions} = mainPage(false);
  const button = actions[0];
  const pointer = {isPrimary: true, pointerType: 'touch', pointerId: 1, clientX: 0};
  vm.runInContext(`
    latest = {mode: 'simulation_auto', mode_token: 'm', config_token: 'c',
      state: 'IDLE', source: 'simulation', error: '', mapping_fault: false};
    statusVersion = 'v1';
    updateActionAvailability();
  `, context);
  context.fetch = async (url, options) => {
    if (options && options.method === 'POST') return {ok: true, json: async () => ({ok: true})};
    const nonce = new URL(url, 'https://example.test').searchParams.get('nonce');
    return {ok: true, json: async () => ({unchanged: true, version: 'v1', nonce})};
  };
  button.fire('pointerdown', pointer);
  button.fire('pointermove', {...pointer, clientX: 70});
  button.fire('pointerup', pointer);
  await new Promise(setImmediate);
  assert.equal(button.classList.contains('slider-ready'), false);
});

test('countdown stops only while motion is actionable', () => {
  const {context, elements} = mainPage();
  const countdown = elements.get('countdown');
  countdown.fire('click');
  assert.deepEqual(Array.from(context.commands), ['stop']);
  vm.runInContext("latest.state = 'IDLE'; updateActionAvailability()", context);
  assert.equal(countdown.disabled, true);
  countdown.fire('click');
  vm.runInContext("latest = {mode: 'real_live', state: 'OPEN', mapping_fault: true}; updateActionAvailability()", context);
  assert.equal(countdown.disabled, true);
  countdown.fire('click');
  assert.deepEqual(Array.from(context.commands), ['stop']);
});

test('refresh button requests a forced status update and is disabled during commands', () => {
  const {context, elements} = mainPage();
  context.refreshCalls = [];
  vm.runInContext('refresh = force => refreshCalls.push(force)', context);
  elements.get('refresh-status').fire('click');
  assert.deepEqual(Array.from(context.refreshCalls), [true]);
  vm.runInContext('busy = true; updateActionAvailability()', context);
  assert.equal(elements.get('refresh-status').disabled, true);
  elements.get('refresh-status').fire('click');
  assert.deepEqual(Array.from(context.refreshCalls), [true]);
});

test('countdown queues stop behind an in-flight command without reversing their order', async () => {
  const {context, elements} = mainPage(false);
  const requests = [];
  let finishOpen;
  context.fetch = (_url, options) => {
    requests.push(new URLSearchParams(options.body).get('action'));
    if (requests.length === 1) return new Promise(resolve => { finishOpen = resolve; });
    return Promise.resolve({ok: true, json: async () => ({ok: true, message: 'OK'})});
  };
  vm.runInContext('refresh = async () => {}', context);
  const pending = vm.runInContext("command('open')", context);
  elements.get('countdown').fire('click');
  assert.deepEqual(requests, ['open']);
  assert.equal(elements.get('countdown-stop').textContent, 'Stopp vorgemerkt');
  finishOpen({ok: true, json: async () => ({ok: true, message: 'OK'})});
  await pending;
  assert.deepEqual(requests, ['open', 'stop']);
});

test('drive uses the last GPS fix without waiting for a pending refresh', async () => {
  const {context, elements} = mainPage(false);
  const requests = [];
  let finishLocation;
  let locationRequests = 0;
  context.window.isSecureContext = true;
  context.navigator.geolocation = {getCurrentPosition: success => { locationRequests++; finishLocation = success; }};
  context.fetch = async (_url, options) => {
    requests.push(new URLSearchParams(options.body));
    return {ok: true, json: async () => ({ok: true, message: 'OK'})};
  };
  vm.runInContext(`
    refresh = async () => {};
    latest = {mode: 'real_live', state: 'IDLE', mapping_fault: false, geo_interval_s: 15,
      geo_policy: {lat_e6: 0, lon_e6: 0, radius_m: 158}};
    geoEnabled = true; requestContextAvailable = true;
    locationFix = {latitude: 0, longitude: 0, time: Date.now()};
    updateActionAvailability();
  `, context);
  vm.runInContext('requestLocation()', context);
  assert.equal(locationRequests, 1);
  await vm.runInContext("command('open')", context);
  assert.equal(locationRequests, 1);
  assert.equal(requests[0].get('action'), 'open');
  assert.equal(requests[0].get('client_latitude_e6'), '0');
  finishLocation({coords: {latitude: 0, longitude: 0}});
  assert.equal(requests.length, 1);
});

test('distance is measured to the point and color follows the radius', () => {
  const {context, elements} = mainPage();
  vm.runInContext(`
    geoEnabled = true;
    latest.geo_policy = {lat_e6: 0, lon_e6: 0, radius_m: 158};
    locationFix = {latitude: 0.001, longitude: 0.001, time: Date.now()};
    updateGeoDistance();
  `, context);
  assert.match(elements.get('geo-distance').textContent, /157 m.*innerhalb/);
  assert.equal(elements.get('geo-distance').className, 'geo-inside');
  vm.runInContext('locationFix.latitude = 0.002; requestContextAvailable = true; hostBypass = true; updateGeoDistance()', context);
  assert.match(elements.get('geo-distance').textContent, /außerhalb.*umgangen/);
  assert.equal(elements.get('geo-distance').className, 'geo-outside');
  vm.runInContext('locationFix.time = Date.now() - 60001; updateGeoDistance()', context);
  assert.equal(elements.get('geo-distance').textContent, 'Entfernung: nicht verfügbar');
  assert.equal(elements.get('geo-distance').className, '');
});

test('a status without a meter radius cannot enable GPS-protected actions', () => {
  const {context, actions} = mainPage();
  vm.runInContext(`
    geoEnabled = true; requestContextAvailable = true;
    latest = {mode: 'real_live', state: 'IDLE', mapping_fault: false,
      geo_policy: {lat_e6: 0, lon_e6: 0, lat_tolerance_e6: 1000, lon_tolerance_e6: 1000}};
    locationFix = {latitude: 0, longitude: 0, time: Date.now()};
    updateActionAvailability();
  `, context);
  assert.equal(actions[0].disabled, true);
  assert.equal(actions[1].disabled, true);
  assert.equal(actions[2].disabled, false);
});

test('GPS reload respects the interval, pending request, motion and manual retry', () => {
  const {context, elements, intervals} = mainPage();
  const pending = [];
  let now = 100000;
  context.Date = {now: () => now};
  context.window.isSecureContext = true;
  context.navigator.geolocation = {getCurrentPosition: callback => pending.push(callback)};
  vm.runInContext(`
    cancelStatus(); nextPollAt = Infinity;
    geoEnabled = true; latest.state = 'IDLE'; latest.geo_interval_s = 15;
    latest.geo_policy = {lat_e6: 0, lon_e6: 0, radius_m: 158};
  `, context);
  const tick = () => {
    vm.runInContext('lastStatus = Date.now()', context);
    intervals.find(item => item.ms === 100).fn();
  };
  tick();
  tick();
  assert.equal(pending.length, 1);
  pending.shift()({coords: {latitude: 0, longitude: 0}});
  assert.match(elements.get('geo-distance').textContent, /0 m/);
  now += 14999;
  tick();
  assert.equal(pending.length, 0);
  now++;
  vm.runInContext("latest.state = 'OPEN'; requestLocation(true)", context);
  tick();
  assert.equal(pending.length, 0);
  vm.runInContext("latest.state = 'IDLE'", context);
  tick();
  assert.equal(pending.length, 1);
  pending.shift()({coords: {latitude: 0.001, longitude: 0}});
  vm.runInContext('requestLocation(true)', context);
  assert.equal(pending.length, 1);
});

test('a failed GPS update retains a valid fix for at most 60 seconds', async () => {
  const {context, elements, actions} = mainPage(false);
  let now = 100000;
  context.Date = {now: () => now};
  context.window.isSecureContext = true;
  context.navigator.geolocation = {getCurrentPosition: (_success, error) => error({code: 2, message: 'unavailable'})};
  const sent = [];
  context.fetch = async (_url, options) => {
    sent.push(new URLSearchParams(options.body).get('action'));
    return {ok: true, json: async () => ({ok: true, message: 'OK'})};
  };
  vm.runInContext(`
    refresh = async () => {};
    latest = {mode: 'real_live', state: 'IDLE', mapping_fault: false, geo_interval_s: 15,
      geo_policy: {lat_e6: 0, lon_e6: 0, radius_m: 158}};
    geoEnabled = true; requestContextAvailable = true;
    locationFix = {latitude: 0, longitude: 0, time: Date.now()};
    requestLocation(); updateActionAvailability();
  `, context);
  assert.equal(elements.get('get-location').hidden, false);
  assert.equal(actions[0].disabled, false);
  await vm.runInContext("command('open')", context);
  assert.deepEqual(sent, ['open']);
  now += 60001;
  vm.runInContext('updateActionAvailability()', context);
  assert.equal(actions[0].disabled, true);
  assert.equal(actions[2].disabled, false);
  await vm.runInContext("command('open')", context);
  assert.deepEqual(sent, ['open']);
  await vm.runInContext("command('stop')", context);
  assert.deepEqual(sent, ['open', 'stop']);
});

test('GPS reload button is hidden for an in-range fix and shown outside tolerance', () => {
  const {context, elements} = mainPage();
  vm.runInContext(`
    latest.state = 'IDLE'; geoEnabled = true;
    latest.geo_policy = {lat_e6: 0, lon_e6: 0, radius_m: 158};
    locationFix = {latitude: 0, longitude: 0, time: Date.now()};
    updateActionAvailability();
  `, context);
  assert.equal(elements.get('get-location').hidden, true);
  vm.runInContext('locationFix.latitude = 1; updateActionAvailability()', context);
  assert.equal(elements.get('get-location').hidden, false);
  assert.equal(elements.get('get-location').disabled, false);
  vm.runInContext("latest.state = 'OPEN'; updateActionAvailability()", context);
  assert.equal(elements.get('get-location').disabled, true);
});

test('three countdown columns show motion, seconds and only a known simulation position', () => {
  const {context, elements} = mainPage();
  context.testData = {
    mode: 'simulation_auto', state: 'OPEN', source: 'simulation', error: '',
    countdown_s: 9, sim_position: 4200, history: [], audio_default: false, geo_default: false,
    request_context: {host_bypass: false}
  };
  vm.runInContext('display(testData)', context);
  assert.equal(elements.get('state').textContent, 'Läuft AUF');
  assert.equal(elements.get('seconds').textContent, 9);
  assert.equal(elements.get('position').textContent, '42 %');
  context.testData.state = 'CLOSE';
  vm.runInContext('display(testData)', context);
  assert.equal(elements.get('state').textContent, 'Läuft ZU');
  context.testData.mode = 'real_live';
  context.testData.source = 'real';
  context.testData.sim_position = null;
  vm.runInContext('display(testData)', context);
  assert.equal(elements.get('position').textContent, '–');
  context.testData.state = 'IDLE';
  context.testData.endpoint = 'open';
  vm.runInContext('display(testData)', context);
  assert.equal(elements.get('state').textContent, 'AUF');
  assert.equal(elements.get('state-note').textContent, 'geschätzt');
});

test('adaptive status polls every five seconds when idle and one second during motion', async () => {
  const {context, elements, intervals} = mainPage(false);
  let now = 100000;
  context.Date = {now: () => now};
  const requests = [];
  let state = 'IDLE';
  context.fetch = async url => {
    const query = new URL(url, 'https://example.test').searchParams;
    requests.push({at: now, version: query.get('version')});
    const nonce = query.get('nonce');
    let data;
    if (requests.length === 2) {
      data = {unchanged: true, version: 'v1', nonce};
    } else if (requests.length === 4) {
      data = {partial: true, version: 'v2', nonce, mode: 'simulation_auto', mode_token: 'm',
        config_token: 'c', state: 'OPEN', source: 'simulation', error: '', mapping_fault: false,
        endpoint: 'unknown', countdown_s: 8, sim_position: 5000};
    } else {
      data = {version: state === 'IDLE' ? 'v1' : 'v2', nonce, mode: 'simulation_auto', mode_token: 'm',
        config_token: 'c', state, source: 'simulation', error: '', mapping_fault: false,
        endpoint: 'unknown', countdown_s: 9, sim_position: 4200, history: [], geo_policy: {},
        audio_default: false, geo_default: false, geo_interval_s: 15,
        request_context: {host_bypass: false}};
    }
    return {ok: true, json: async () => data};
  };
  await vm.runInContext('refresh(true)', context);
  const tick = intervals.find(item => item.ms === 100).fn;
  now += 4999;
  tick();
  assert.equal(requests.length, 1);
  now++;
  tick();
  await new Promise(setImmediate);
  assert.equal(requests.length, 2);
  assert.equal(vm.runInContext('lastStatus', context), now);
  state = 'OPEN';
  now += 5000;
  tick();
  await new Promise(setImmediate);
  assert.equal(elements.get('state').textContent, 'Läuft AUF');
  now += 999;
  tick();
  assert.equal(requests.length, 3);
  now++;
  tick();
  await new Promise(setImmediate);
  assert.equal(requests.length, 4);
  assert.equal(elements.get('seconds').textContent, 8);
  assert.equal(elements.get('position').textContent, '50 %');
});

test('a pending status is aborted before STOP and cached responses fail closed', async () => {
  const {context, elements} = mainPage(false);
  let statusSignal;
  let finishStatus;
  const actions = [];
  context.fetch = (url, options) => {
    if (url.startsWith('/tor159/action')) {
      actions.push(new URLSearchParams(options.body).get('action'));
      return Promise.resolve({ok: true, json: async () => ({ok: true, message: 'OK'})});
    }
    statusSignal = options.signal;
    return new Promise(resolve => { finishStatus = resolve; });
  };
  vm.runInContext('cancelStatus(); latest = {mode: "simulation_auto", state: "OPEN"}; updateActionAvailability(); refresh()', context);
  assert.equal(statusSignal.aborted, false);
  const stop = vm.runInContext("command('stop')", context);
  assert.equal(statusSignal.aborted, true);
  assert.deepEqual(actions, ['stop']);
  await new Promise(setImmediate);
  finishStatus({ok: true, json: async () => ({nonce: 'stale', version: 'v1'})});
  await stop;
  assert.equal(elements.get('countdown').disabled, true);
  assert.match(elements.get('error-message').textContent, /zwischengespeicherte/);
});

test('slow status requests do not overlap and time out safely', () => {
  const {context, elements, intervals} = mainPage(false);
  let now = 100000;
  context.Date = {now: () => now};
  let calls = 0;
  let signal;
  context.fetch = (_url, options) => {
    calls++;
    signal = options.signal;
    return new Promise(() => {});
  };
  vm.runInContext('lastStatus = Date.now(); refresh(true)', context);
  const tick = intervals.find(item => item.ms === 100).fn;
  now += 1000;
  tick();
  tick();
  assert.equal(calls, 1);
  now += 2501;
  tick();
  assert.equal(signal.aborted, true);
  assert.equal(elements.get('countdown').disabled, true);
  assert.match(elements.get('error-message').textContent, /überschritten/);
  now += 4999;
  tick();
  assert.equal(calls, 1);
  now++;
  tick();
  assert.equal(calls, 2);
});

test('a partial status without safety fields disables controls', async () => {
  const {context, elements} = mainPage(false);
  const full = {mode: 'real_live', mode_token: 'm', config_token: 'c', state: 'OPEN',
    source: 'real', error: '', mapping_fault: false, endpoint: 'unknown', countdown_s: 9,
    sim_position: null, history: [], geo_policy: {}, audio_default: false, geo_default: false, geo_interval_s: 15,
    request_context: {host_bypass: true}};
  let first = true;
  context.fetch = async url => {
    const nonce = new URL(url, 'https://example.test').searchParams.get('nonce');
    const data = first ? {...full, nonce, version: 'v1'}
      : {partial: true, nonce, version: 'v1', mode: 'real_live', mode_token: 'm', config_token: 'c', state: 'OPEN', countdown_s: 8};
    first = false;
    return {ok: true, json: async () => data};
  };
  await vm.runInContext('refresh(true)', context);
  assert.equal(elements.get('countdown').disabled, false);
  await vm.runInContext('refresh()', context);
  assert.equal(elements.get('countdown').disabled, true);
  assert.match(elements.get('error-message').textContent, /Ungültiger Teilstatus/);
});

test('completion missed between idle polls is detected once from the event history', () => {
  const {context} = mainPage();
  context.tones = [];
  vm.runInContext(`
    tone = duration => tones.push(duration);
    latest = {mode: 'simulation_auto', mode_token: 'm', state: 'IDLE', history: [{id: 1}]};
    display({mode: 'simulation_auto', mode_token: 'm', state: 'IDLE', source: 'simulation',
      error: '', countdown_s: 0, sim_position: 10000, final_tone_ms: 2200,
      audio_default: false, geo_default: false, request_context: {host_bypass: false},
      history: [{id: 1}, {id: 2, state: 'DONE'}]});
  `, context);
  assert.deepEqual(Array.from(context.tones), [2200]);
  vm.runInContext('display(latest)', context);
  assert.deepEqual(Array.from(context.tones), [2200]);
});

test('PWA manifest contains usable PNG icons and the Tor start URL', () => {
  const root = path.join(__dirname, '..', 'src', 'web');
  const html = fs.readFileSync(path.join(root, 'index.html'), 'utf8');
  const manifest = JSON.parse(fs.readFileSync(path.join(root, 'manifest.webmanifest'), 'utf8'));
  assert.match(html, /rel="manifest" href="\/tor159\/manifest\.webmanifest"/);
  assert.equal(manifest.start_url, '/tor159/');
  for (const size of [192, 512]) {
    const icon = manifest.icons.find(item => item.sizes === `${size}x${size}`);
    assert.ok(icon.src.startsWith('data:image/png;base64,'));
    const png = Buffer.from(icon.src.split(',')[1], 'base64');
    assert.equal(png.readUInt32BE(16), size);
    assert.equal(png.readUInt32BE(20), size);
  }
});

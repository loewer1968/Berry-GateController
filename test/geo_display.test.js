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
    getElementById(id) {
      if (!elements.has(id)) elements.set(id, { textContent: '', addEventListener() {} });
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
    style: {setProperty() {}}, setAttribute() {}
  }));
  const elements = new Map();
  const document = {
    cookie: '',
    getElementById(id) {
      if (!elements.has(id)) elements.set(id, {textContent: '', addEventListener() {}});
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
  function element(action) {
    const listeners = {};
    return {
      dataset: action ? {action} : {}, disabled: false, textContent: '', className: '',
      style: {setProperty() {}}, setAttribute() {}, setPointerCapture() {}, replaceChildren() {}, append() {}, appendChild() {},
      getBoundingClientRect: () => ({width: 100}),
      addEventListener(name, callback) { listeners[name] = callback; },
      fire(name, event = {}) { listeners[name]({preventDefault() {}, ...event}); }
    };
  }
  const actions = ['open', 'close', 'stop'].map(element);
  const document = {
    cookie: '', body: {classList: {toggle() {}, remove() {}}},
    getElementById(id) {
      if (!elements.has(id)) elements.set(id, element());
      return elements.get(id);
    },
    createElement: () => element(),
    querySelectorAll: () => actions
  };
  const context = vm.createContext({
    document, window: {}, navigator: {}, location: {search: '', protocol: 'https:'},
    URLSearchParams, AbortController, setInterval(fn, ms) { intervals.push({fn, ms}); }, fetch: () => new Promise(() => {}), commands: []
  });
  vm.runInContext(script, context);
  vm.runInContext("latest = {mode: 'simulation_auto', state: 'OPEN'}; updateActionAvailability()", context);
  if (stubCommand) vm.runInContext("command = action => commands.push(action)", context);
  return {context, elements, actions, intervals};
}

test('sliding needs movement beyond the midpoint; cancellation and click do nothing', () => {
  const {context, actions} = mainPage();
  const button = actions[0];
  const pointer = {isPrimary: true, pointerType: 'touch', pointerId: 1, clientX: 0};
  button.fire('pointerdown', pointer);
  button.fire('pointerup', pointer);
  assert.deepEqual(Array.from(context.commands), []);
  button.fire('pointerdown', pointer);
  button.fire('pointermove', {...pointer, clientX: 50});
  button.fire('pointerup', pointer);
  assert.deepEqual(Array.from(context.commands), []);
  button.fire('pointerdown', pointer);
  button.fire('pointermove', {...pointer, clientX: 70});
  button.fire('pointercancel');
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
      geo_policy: {lat_e6: 0, lon_e6: 0, lat_tolerance_e6: 1000, lon_tolerance_e6: 1000}};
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

test('distance is measured to the point while color follows the tolerance rectangle', () => {
  const {context, elements} = mainPage();
  vm.runInContext(`
    geoEnabled = true;
    latest.geo_policy = {lat_e6: 0, lon_e6: 0, lat_tolerance_e6: 1000, lon_tolerance_e6: 1000};
    locationFix = {latitude: 0.001, longitude: 0.001, time: Date.now()};
    updateGeoDistance();
  `, context);
  assert.match(elements.get('geo-distance').textContent, /157 m.*innerhalb/);
  assert.equal(elements.get('geo-distance').className, 'geo-inside');
  vm.runInContext('locationFix.latitude = 0.001001; requestContextAvailable = true; hostBypass = true; updateGeoDistance()', context);
  assert.match(elements.get('geo-distance').textContent, /außerhalb.*umgangen/);
  assert.equal(elements.get('geo-distance').className, 'geo-outside');
  vm.runInContext('locationFix.time = Date.now() - 60001; updateGeoDistance()', context);
  assert.equal(elements.get('geo-distance').textContent, 'Entfernung: nicht verfügbar');
  assert.equal(elements.get('geo-distance').className, '');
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
    latest.geo_policy = {lat_e6: 0, lon_e6: 0, lat_tolerance_e6: 1000, lon_tolerance_e6: 1000};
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
      geo_policy: {lat_e6: 0, lon_e6: 0, lat_tolerance_e6: 1000, lon_tolerance_e6: 1000}};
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
    latest.geo_policy = {lat_e6: 0, lon_e6: 0, lat_tolerance_e6: 1000, lon_tolerance_e6: 1000};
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

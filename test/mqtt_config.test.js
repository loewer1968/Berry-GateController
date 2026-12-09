'use strict';

const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function setup() {
  const html = fs.readFileSync(path.join(__dirname, '..', 'src', 'web', 'simulation.html'), 'utf8');
  const script = html.match(/<script>([\s\S]*?)<\/script>/);
  assert.ok(script, 'page script not found');
  const elements = new Map();
  const intervals = [];
  const document = {
    cookie: '',
    getElementById(id) {
      if (!elements.has(id)) elements.set(id, {
        id, value: '', checked: false, validity: {valid: true}, listeners: {},
        addEventListener(event, callback) { this.listeners[event] = callback; },
        replaceChildren() {}, append() {}
      });
      return elements.get(id);
    },
    querySelectorAll: () => []
  };
  let posted;
  const context = vm.createContext({
    document, window: {isSecureContext: false}, navigator: {}, location: {protocol: 'https:'}, URLSearchParams, AbortController, console,
    setInterval(fn, ms) { intervals.push({fn, ms}); }, confirm: () => true,
    fetch(url, options) {
      if (options && options.method === 'POST') posted = new URLSearchParams(options.body);
      return new Promise(() => {});
    }
  });
  vm.runInContext(script[1], context);
  context.testData = {
    mode: 'offline', state: 'IDLE', mapping_fault: false, source: 'unavailable', inputs: {}, startup_mode: 'offline',
    error: '', endpoint: 'unknown', countdown_s: 0, sim_position: null, history: [],
    mode_token: 'mode', config_token: 'config', open_duration_s: 22, close_duration_s: 22,
    endpoint_tolerance_s: 2, final_tone_ms: 2200, beep_interval_ms: 1000,
    audio_default: true, geo_default: true, geo_interval_s: 15, mqtt_mode: 'off', mqtt_device: 'GateController',
    mqtt_topic: '/home/GateController', mqtt_topic_auto: true,
    geo_policy: {lat_e6: null, lon_e6: null, radius_m: 1, internal_hosts: '', lan_cidr: '192.0.2.0/24'}
  };
  vm.runInContext('display(testData)', context);
  return {elements, context, intervals, posted: () => posted};
}

test('relay display distinguishes ON, OFF and unavailable', () => {
  const {elements, context} = setup();
  context.testData.relays = [true, false, null];
  context.testData.sensor_pins = {open: 32, close: 4};
  context.testData.relay_pins = [33, 5, null];
  context.testData.relay_roles = ['Relay_i1', 'Relay2', null];
  vm.runInContext('display(testData)', context);
  assert.equal(elements.get('relay-open').textContent, 'ON');
  assert.equal(elements.get('relay-close').textContent, 'OFF');
  assert.equal(elements.get('relay-stop').textContent, 'Nicht verfügbar');
  assert.match(elements.get('sensor-pin-open').textContent, /Switch4.*GPIO32/);
  assert.equal(elements.get('relay-pin-open').textContent, 'Power1 · Relay_i1 · GPIO33 · ON: AUF');
  assert.match(elements.get('relay-pin-stop').textContent, /Relay-Rolle unbekannt.*GPIO unbekannt/);
  vm.runInContext("unavailable('offline')", context);
  assert.equal(elements.get('relay-open').textContent, 'Nicht verfügbar');
});

test('mapping recovery requires confirmation and sends explicit acknowledgement', () => {
  const {elements, context, posted} = setup();
  context.testData.mode = 'real_live';
  context.testData.mapping_fault = true;
  vm.runInContext('display(testData)', context);
  elements.get('mode').value = 'offline';
  context.confirm = () => false;
  elements.get('apply-mode').listeners.click();
  assert.equal(posted(), undefined);
  context.confirm = () => true;
  elements.get('apply-mode').listeners.click();
  assert.equal(posted().get('mapping_ack'), '1');
});

test('a persisted mapping fault can be acknowledged while already offline', () => {
  const {elements, context, posted} = setup();
  context.testData.mapping_fault = true;
  vm.runInContext('display(testData)', context);
  elements.get('mode').value = 'offline';
  elements.get('apply-mode').listeners.click();
  assert.equal(posted().get('mapping_ack'), '1');
});

test('automatic Real Live startup requires user confirmation when saving', () => {
  const {elements, context, posted} = setup();
  elements.get('startup-mode').value = 'real_live';
  context.confirm = () => false;
  elements.get('save-config').listeners.click();
  assert.equal(posted(), undefined);
  context.confirm = () => true;
  elements.get('save-config').listeners.click();
  assert.equal(posted().get('startup_mode'), 'real_live');
});

test('GPS interval is loaded and submitted with the configuration', () => {
  const {elements, posted} = setup();
  assert.equal(elements.get('geo-interval').value, 15);
  elements.get('geo-interval').value = '20';
  elements.get('save-config').listeners.click();
  assert.equal(posted().get('geo_interval_s'), '20');
});

test('setup status is read separately and a denied response disables setup controls', async () => {
  const {elements, context} = setup();
  context.fetch = async url => {
    const nonce = new URL(url, 'https://example.test').searchParams.get('nonce');
    return url.startsWith('/tor159/status.json?')
      ? {ok: true, json: async () => ({...context.testData, nonce, version: 'v1'})}
      : {ok: true, json: async () => ({nonce, sensor_pins: {}, relays: [true, false, false], relay_pins: [33, 5, 2], relay_roles: ['Relay_i1', 'Relay_i2', 'Relay_i3']})};
  };
  await vm.runInContext('refresh(true)', context);
  assert.equal(elements.get('relay-open').textContent, 'ON');
  assert.match(elements.get('relay-pin-open').textContent, /Relay_i1.*GPIO33/);
  context.fetch = async url => url.startsWith('/tor159/status.json?')
    ? {ok: true, json: async () => ({...context.testData, nonce: new URL(url, 'https://example.test').searchParams.get('nonce'), version: 'v1'})}
    : {ok: false, status: 403};
  await vm.runInContext('refresh(true)', context);
  assert.equal(elements.get('relay-open').textContent, 'Nicht verfügbar');
  assert.equal(elements.get('apply-mode').disabled, true);
  assert.equal(elements.get('save-config').disabled, true);
});

test('setup polls movement every second but reads relay details every five seconds', async () => {
  const {context, intervals} = setup();
  let now = 100000;
  context.Date = {now: () => now};
  context.testData.mode = 'simulation_auto';
  context.testData.state = 'OPEN';
  context.testData.source = 'simulation';
  context.testData.countdown_s = 9;
  const requests = [];
  context.fetch = async url => {
    const query = new URL(url, 'https://example.test').searchParams;
    const nonce = query.get('nonce');
    const isSetup = url.startsWith('/tor159/setup/');
    requests.push({at: now, isSetup});
    return {ok: true, json: async () => isSetup
      ? {nonce, sensor_pins: {}, relay_pins: [null, null, null], relay_roles: [null, null, null], relays: [false, false, false]}
      : query.get('version') === 'v1'
        ? {nonce, version: 'v1', partial: true, mode: 'simulation_auto', mode_token: 'mode',
          config_token: 'config', state: 'OPEN', source: 'simulation', error: '', mapping_fault: false,
          endpoint: 'unknown', countdown_s: 8, sim_position: 500}
        : {...context.testData, nonce, version: 'v1'}};
  };
  await vm.runInContext('refresh(true)', context);
  const tick = intervals.find(item => item.ms === 100).fn;
  for (let second = 1; second <= 5; second++) {
    now += 1000;
    tick();
    await new Promise(setImmediate);
  }
  assert.equal(requests.filter(request => !request.isSetup).length, 6);
  assert.equal(requests.filter(request => request.isSetup).length, 2);
});

test('malformed relay status disables setup controls', async () => {
  const {elements, context} = setup();
  context.fetch = async url => {
    const nonce = new URL(url, 'https://example.test').searchParams.get('nonce');
    return url.startsWith('/tor159/setup/')
      ? {ok: true, json: async () => ({nonce, relays: [false]})}
      : {ok: true, json: async () => ({...context.testData, nonce, version: 'v1'})};
  };
  await vm.runInContext('refresh(true)', context);
  assert.equal(elements.get('apply-mode').disabled, true);
  assert.match(elements.get('mode-label').textContent, /Ungültige/);
});

test('default MQTT topic follows device name and saves automatic mode', () => {
  const {elements, posted} = setup();
  const device = elements.get('mqtt-device');
  const topic = elements.get('mqtt-topic');
  assert.equal(topic.value, '/home/GateController');
  device.value = 'Gate2';
  device.listeners.input();
  assert.equal(topic.value, '/home/Gate2');
  elements.get('mqtt-mode').value = 'readonly';
  elements.get('save-config').listeners.click();
  assert.equal(posted().get('mqtt_mode'), 'readonly');
  assert.equal(posted().get('mqtt_device'), 'Gate2');
  assert.equal(posted().get('mqtt_topic'), '');
});

test('custom MQTT topic is preserved when the device changes', () => {
  const {elements, posted} = setup();
  const device = elements.get('mqtt-device');
  const topic = elements.get('mqtt-topic');
  topic.value = 'custom/gate';
  topic.listeners.input();
  device.value = 'Gate2';
  device.listeners.input();
  assert.equal(topic.value, 'custom/gate');
  elements.get('save-config').listeners.click();
  assert.equal(posted().get('mqtt_topic'), 'custom/gate');
});

test('empty MQTT topic restores automatic mode', () => {
  const {elements, posted} = setup();
  const device = elements.get('mqtt-device');
  const topic = elements.get('mqtt-topic');
  topic.value = 'custom/gate';
  topic.listeners.input();
  topic.value = '';
  topic.listeners.input();
  device.value = 'Gate3';
  device.listeners.input();
  assert.equal(topic.value, '/home/Gate3');
  elements.get('save-config').listeners.click();
  assert.equal(posted().get('mqtt_topic'), '');
});

test('location configuration preserves all entered digits and sends compatible microdegrees', () => {
  const {elements, posted} = setup();
  elements.get('geo-lat').value = '48.123456789012';
  elements.get('geo-lon').value = '-11.987654321';
  elements.get('geo-radius').value = '25';
  elements.get('save-config').listeners.click();
  assert.equal(posted().get('geo_lat_text'), '48.123456789012');
  assert.equal(posted().get('geo_lat_e6'), '48123457');
  assert.equal(posted().get('geo_lon_text'), '-11.987654321');
  assert.equal(posted().get('geo_lon_e6'), '-11987654');
  assert.equal(posted().get('geo_radius_m'), '25');
});

test('stored full precision is displayed after loading configuration', () => {
  const {elements, context} = setup();
  context.testData.geo_policy = {
    lat_e6: 48123457, lon_e6: -11987654, radius_m: 15,
    lat_text: '48.123456789012', lon_text: '-11.987654321',
    lat_tolerance_text: '0.0000005', lon_tolerance_text: '0.001000000000', internal_hosts: ''
  };
  vm.runInContext('configInitialized = false; display(testData)', context);
  assert.equal(elements.get('geo-lat').value, '48.123456789012');
  assert.equal(elements.get('geo-radius').value, 15);
});

test('live GPS updates distance and color from edited target and radius, and copies coordinates only on request', () => {
  const {elements, context} = setup();
  let success;
  let error;
  context.window.isSecureContext = true;
  context.navigator.geolocation = {
    watchPosition(onSuccess, onError) { success = onSuccess; error = onError; return 42; },
    clearWatch() {}
  };
  vm.runInContext('geoWatchEnabled = false; syncLocationWatch()', context);
  elements.get('geo-lat').value = '0';
  elements.get('geo-lon').value = '0';
  elements.get('geo-radius').value = '100';
  success({coords: {latitude: 0.0004, longitude: 0}, timestamp: Date.now()});
  assert.match(elements.get('geo-current-distance').textContent, /44\.5 m/);
  assert.equal(elements.get('geo-live').className, 'geo-live geo-green');
  elements.get('geo-radius').value = '60';
  elements.get('geo-radius').listeners.input();
  assert.equal(elements.get('geo-live').className, 'geo-live geo-yellow');
  elements.get('geo-radius').value = '20';
  elements.get('geo-radius').listeners.input();
  assert.equal(elements.get('geo-live').className, 'geo-live geo-red');
  elements.get('geo-lat').value = '0.0003';
  elements.get('geo-lat').listeners.input();
  assert.equal(elements.get('geo-live').className, 'geo-live geo-yellow');
  elements.get('geo-radius').value = '';
  elements.get('geo-radius').listeners.input();
  assert.equal(elements.get('geo-live').className, 'geo-live geo-red');
  assert.equal(elements.get('geo-lat').value, '0.0003');
  elements.get('geo-use-current').listeners.click();
  assert.equal(elements.get('geo-lat').value, '0.0004');
  assert.equal(elements.get('geo-live').className, 'geo-live geo-green');
  error({message: 'Keine Freigabe'});
  assert.match(elements.get('geo-current').textContent, /Keine Freigabe/);
  assert.equal(elements.get('geo-use-current').disabled, true);
  assert.equal(elements.get('geo-live').className, 'geo-live');
  const previousSuccess = success;
  context.document.cookie = 'tor_geo=off';
  vm.runInContext('syncLocationWatch()', context);
  context.document.cookie = 'tor_geo=on';
  vm.runInContext('syncLocationWatch()', context);
  previousSuccess({coords: {latitude: 1, longitude: 1}, timestamp: Date.now()});
  assert.equal(elements.get('geo-use-current').disabled, true);
  success({coords: {latitude: 0.0004, longitude: 0}, timestamp: Date.now()});
  assert.equal(elements.get('geo-use-current').disabled, false);
});

test('invalid meter radius is rejected and an empty radius is sent as the default', () => {
  const {elements, posted} = setup();
  elements.get('geo-radius').value = '0';
  elements.get('save-config').listeners.click();
  assert.equal(posted(), undefined);
  assert.match(elements.get('notice').textContent, /Radius/);
  elements.get('geo-radius').value = '';
  elements.get('save-config').listeners.click();
  assert.equal(posted().get('geo_radius_m'), '');
});

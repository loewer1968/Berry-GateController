import gpio
import webserver
import json
import path
import mqtt

config_write_fail = false
setup_read_fail = false
class MockFile
  var filename
  def init(filename) self.filename = filename end
  def read()
    if self.filename == "/setup_access.conf" && setup_read_fail raise "io_error", "mock read failure" end
    return path.files[self.filename]
  end
  def write(content)
    if config_write_fail raise "io_error", "mock write failure" end
    path.files[self.filename] = content
  end
  def close() end
end
def open(filename, mode)
  if mode == "w" path.files[filename] = "" end
  return MockFile(filename)
end
path.files["/setup_access.conf"] = "Bearer CN=Test\r\nBearer CN=Other\n"
webserver.headers["Authorization"] = "Bearer CN=Test"

class MockTasmota
  var powers
  var switched
  var pulse
  var pins
  var messages
  var now
  var clock_valid
  def init()
    self.powers = [false, false, false]
    self.switched = 0
    self.pulse = 5
    self.pins = {"GPIO32": {"Switch4": 1}, "GPIO14": {"Switch2": 1}, "GPIO15": {"Switch1": 1}, "GPIO4": {"Switch3": 1}, "GPIO33": {"Relay_i1": 1}, "GPIO5": {"Relay_i2": 1}, "GPIO2": {"Relay_i3": 1}}
    self.messages = []
    self.now = 0
    self.clock_valid = true
  end
  def millis() return self.now end
  def rtc() return {"utc": self.clock_valid ? 1700000000 : 0, "local": 1700003600} end
  def add_driver(driver) end
  def is_network_up() return true end
  def get_power(relay) return self.powers[relay] end
  def set_power(relay, value)
    self.switched += 1
    self.powers[relay] = value
    return true
  end
  def cmd(name, parse)
    if name == "GPIO" return self.pins end
    if name == "PulseTime1" || name == "PulseTime2" || name == "PulseTime3"
      return {name: {"Set": self.pulse}}
    end
    return nil
  end
  def publish(topic, payload, retained) self.messages.push({"topic": topic, "payload": payload}) end
end

tasmota = MockTasmota()
TorCore = nil
TorController = nil
tor_countdown = nil
compile("tor_core.be", "file")()
compile("tor_countdown.be", "file")()
var tor = tor_countdown
def test_proxy_entry(controller)
  assert(controller.setup_proxy_entry("Bearer User=alice-1") == "Bearer User=alice-1")
  assert(controller.setup_proxy_entry("Bearer User=") == "")
  assert(controller.setup_proxy_entry("Basic c2VjcmV0") == "")
  assert(controller.setup_proxy_entry("Bearer User=alice\nBasic secret") == "")
  assert(controller.setup_proxy_entry("Bearer CN=alice") == "")
end
test_proxy_entry(tor)
def test_geo_precision()
  var controller = TorController()
  assert(controller.decimal_e6("48.123456789012", 90, true) == 48123457)
  assert(controller.decimal_e6("-0.0000005", 90, true) == 0)
  assert(controller.decimal_e6("-0.00000050001", 90, true) == -1)
  assert(controller.decimal_e6("90.00000001", 90, true) == nil)
  assert(controller.decimal_e6("1e-3", 90, true) == nil)
  var policy = {
    "geo_lat_e6": "48123457", "geo_lon_e6": "-11987654",
    "geo_radius_m": "25",
    "geo_lat_text": "48.123456789012", "geo_lon_text": "-11.987654321",
    "geo_lan_cidr": "192.0.2.0/24"
  }
  assert(controller.save_config("offline", "22", "22", "2200", "1000", true, true, "2", policy, nil, "15") == "")
  var restored = TorController()
  assert(restored.config["geo_lat_text"] == "48.123456789012")
  assert(restored.status()["geo_policy"]["lon_text"] == "-11.987654321")
  assert(restored.status()["geo_policy"]["radius_m"] == 25)
  policy["geo_lat_e6"] = "48123456"
  assert(restored.save_config("offline", "22", "22", "2200", "1000", true, true, "2", policy, nil, "15") != "")
  policy["geo_lat_e6"] = "48123457"
  webserver.args = policy
  webserver.args["expected_mode"] = "offline"
  webserver.args["mode_token"] = restored.mode_token
  webserver.args["config_token"] = restored.config_token
  webserver.args["startup_mode"] = "offline"
  webserver.args["open_duration_s"] = "22"
  webserver.args["close_duration_s"] = "22"
  webserver.args["final_tone_ms"] = "2200"
  webserver.args["beep_interval_ms"] = "1000"
  webserver.routes["/tor159/config2"]()
  assert(webserver.status == 200)
  assert(json.load(webserver.body)["status"]["geo_policy"]["lat_text"] == "48.123456789012")
  webserver.args = {}
  webserver.body = ""
  path.files.remove("/tor.conf")
  var legacy = controller.defaults()
  legacy.remove("geo_radius_m")
  legacy["geo_lat_e6"] = 48000000
  legacy["geo_lon_e6"] = 11000000
  legacy["geo_lat_tolerance_e6"] = 1000
  legacy["geo_lon_tolerance_e6"] = 2000
  path.files["/tor.conf"] = json.dump(legacy)
  var migrated = TorController()
  assert(migrated.config_error == "" && migrated.config["geo_radius_m"] == 1)
  assert(migrated.location_allowed("outside", "48000008", "11000000"))
  assert(!migrated.location_allowed("outside", "48000010", "11000000"))
  path.files.remove("/tor.conf")
end
test_geo_precision()
def test_adaptive_status()
  var controller = TorController()
  webserver.headers = {"Host": "gate.example"}
  webserver.args = {"adaptive": "1", "nonce": "request-1"}
  controller.api_status()
  var full = json.load(webserver.body)
  assert(webserver.status == 200 && full["nonce"] == "request-1" && full["version"] != nil)
  var version = full["version"]
  webserver.args["version"] = version
  webserver.args["nonce"] = "request-2"
  controller.api_status()
  var same = json.load(webserver.body)
  assert(webserver.status == 200 && same["unchanged"] && same["version"] == version && same["nonce"] == "request-2")
  webserver.headers["Host"] = "other.example"
  controller.api_status()
  full = json.load(webserver.body)
  assert(full["version"] != version && full["request_context"]["host"] == "other.example")
  assert(controller.set_mode("simulation_auto") == "")
  assert(controller.command("open", controller.core.mode, controller.mode_token) == "")
  controller.api_status()
  full = json.load(webserver.body)
  assert(full["state"] == "OPEN" && full["history"][-1]["id"] > 0)
  var full_size = size(webserver.body)
  webserver.args["version"] = full["version"]
  controller.core.remaining_ms -= 1000
  controller.api_status()
  var partial = json.load(webserver.body)
  assert(partial["partial"] && partial["state"] == "OPEN" && partial["countdown_s"] == full["countdown_s"] - 1)
  assert(!partial.contains("history") && !partial.contains("geo_policy"))
  assert(size(webserver.body) < full_size)
  controller.mapping_fault = true
  controller.api_status()
  full = json.load(webserver.body)
  assert(full["mapping_fault"] && full.contains("history"))
  var restarted = TorController()
  webserver.args["version"] = full["version"]
  restarted.api_status()
  assert(json.load(webserver.body)["version"] != full["version"])
  webserver.args = {"adaptive": "1", "nonce": ""}
  controller.api_status()
  assert(webserver.status == 400)
  webserver.args = {}
  webserver.headers = {"Authorization": "Bearer CN=Test"}
  webserver.body = ""
end
test_adaptive_status()
assert(tor.core.mode == "offline")
assert(tor.config["mqtt_mode"] == "off" && tor.mqtt_prefix() == "/home/GateController")
assert(size(tasmota.messages) == 0)
tor.every_second()
assert(size(tasmota.messages) == 0)
tor.config["mqtt_mode"] = "readonly"
tor.mqtt_was_connected = false
tor.every_second()
gpio.levels[4] = 0
gpio.levels[14] = 1
var swapped = tor.read_real()
assert(swapped["close"] == true && swapped["light"] == false)
gpio.levels[4] = 1
gpio.levels[14] = 0
swapped = tor.read_real()
assert(swapped["close"] == false && swapped["light"] == true)
gpio.levels[14] = 1
assert(tor.command("open", tor.core.mode, tor.mode_token) != "" && tor.command("stop", tor.core.mode, tor.mode_token) != "")
assert(tasmota.switched == 0)
assert(tor.set_mode("simulation_manual") == "")
assert(tor.command("open", tor.core.mode, tor.mode_token) != "" && tasmota.switched == 0)
assert(tor.core.set_input("open", true, 0) && tor.core.state == "OPEN")
assert(tor.set_mode("simulation_auto") == "")
var auto_token = tor.mode_token
assert(tor.command("open", tor.core.mode, tor.mode_token) == "")
assert(tor.set_mode("simulation_auto") == "" && tor.core.state == "OPEN")
assert(tasmota.switched == 0)
assert(tor.set_mode("real_live") == "")
assert(tor.command("open", "simulation_auto", auto_token) != "" && tasmota.switched == 0)
assert(tor.command("open", "real_live", auto_token) != "" && tasmota.switched == 0)
tasmota.powers[1] = true
assert(tor.set_mode("offline") != "" && tor.core.mode == "real_live")
tasmota.powers[1] = false
gpio.levels[32] = 0
assert(tor.set_mode("offline") != "" && tor.core.mode == "real_live")
gpio.levels[32] = 1
tasmota.pins = {}
assert(tor.set_mode("offline") != "" && tor.core.mode == "real_live")
tasmota.pins = {"GPIO32": {"Switch4": 1}, "GPIO14": {"Switch2": 1}, "GPIO15": {"Switch1": 1}, "GPIO4": {"Switch3": 1}, "GPIO33": {"Relay_i1": 1}, "GPIO5": {"Relay_i2": 1}, "GPIO2": {"Relay_i3": 1}}
assert(tor.command("open", tor.core.mode, tor.mode_token) != "" && tasmota.switched == 0)
assert(tor.set_mode("offline") != "")
assert(tor.set_mode_checked("offline", true) == "")
assert(tor.set_mode("real_live") == "")
tasmota.pulse = 4
assert(tor.command("open", tor.core.mode, tor.mode_token) != "" && tasmota.switched == 0)
tasmota.pulse = 5
assert(tor.command("open", tor.core.mode, tor.mode_token) == "" && tasmota.switched == 1)
assert(tor.set_mode("offline") != "")
tasmota.powers[0] = false
tor.every_second()
tor.every_100ms()
tor.every_second()
assert(tasmota.messages[-1]["payload"] == "Online")
assert(tor.set_mode("offline") == "")
assert(tor.command("open", tor.core.mode, tor.mode_token) != "" && tasmota.switched == 1)
assert(tasmota.messages[-1]["payload"] == "Offline")
mqtt.online = false
tor.every_second()
var message_count = size(tasmota.messages)
mqtt.online = true
tor.every_second()
assert(size(tasmota.messages) > message_count)
assert(tasmota.messages[message_count]["payload"] == "Offline")

var bad = tor.defaults()
bad["startup_mode"] = "invalid"
assert(!tor.validate(bad))
bad = tor.defaults()
bad["open_duration_s"] = 0
assert(!tor.validate(bad))
bad = tor.defaults()
bad["close_duration_s"] = "22"
assert(!tor.validate(bad))
bad = tor.defaults()
bad["audio_default"] = "true"
assert(!tor.validate(bad))

var history_test = TorController()
assert(history_test.config["audio_default"] && history_test.config["geo_default"])
assert(history_test.set_mode("simulation_auto") == "")
var initial_events = size(history_test.history)
assert(history_test.command("close", history_test.core.mode, history_test.mode_token) != "")
assert(size(history_test.history) == initial_events)
assert(history_test.command("open", history_test.core.mode, history_test.mode_token) == "")
assert(history_test.history[-1]["kind"] == "command" && history_test.history[-1]["action"] == "open")
tasmota.now = 0
history_test.every_100ms()
tasmota.now = 22000
history_test.every_100ms()
assert(history_test.history[-1]["state"] == "DONE" && history_test.history[-1]["previous"] == "OPEN")
tasmota.now = 24000
history_test.every_100ms()
assert(history_test.history[-1]["state"] == "DONE")
assert(history_test.history[-1]["time"] == "23:13:20")
tasmota.clock_valid = false
history_test.record_event("command", "stop", "", "")
assert(history_test.history[-1]["time"] == nil)
tasmota.clock_valid = true
assert(history_test.command("close", history_test.core.mode, history_test.mode_token) == "")
assert(history_test.command("stop", history_test.core.mode, history_test.mode_token) == "")
assert(size(history_test.status()["history"]) == 5 && history_test.history[-1]["action"] == "stop")

webserver.args = {"action": "open"}
tor.web_add_handler()
TorWeb = nil
tor_web = nil
compile("tor.be", "file")()
assert(webserver.routes.contains("/tor159/simulation1"))
assert(!webserver.routes.contains("/tor2") && !webserver.routes.contains("/tor-mode2") && !webserver.routes.contains("/tor-status.json1"))
tor_web.web_add_main_button()
assert(webserver.body == "<p><a href='/tor159/'><button>Torsteuerung</button></a></p><p><a href='/tor159/simulation'><button>Simulation</button></a></p>")
webserver.headers = {}
webserver.routes["/tor159/simulation1"]()
assert(webserver.status == 403 && webserver.body == "Auth: [nicht vorhanden] hat keine Berechtigung")
webserver.args = {"mode": "simulation_auto", "expected_mode": "offline", "mode_token": tor.mode_token}
webserver.routes["/tor159/mode2"]()
assert(webserver.status == 403 && tor.core.mode == "offline")
webserver.routes["/tor159/sensors2"]()
assert(webserver.status == 403)
webserver.routes["/tor159/config2"]()
assert(webserver.status == 403)
assert(tor.config["startup_mode"] == "offline")
webserver.routes["/tor159/setup/status.json1"]()
assert(webserver.status == 403)
webserver.args = {"action": "open", "mode": "simulation_auto", "mode_token": tor.mode_token, "preview": "1"}
webserver.routes["/tor159/action2"]()
assert(webserver.status == 403 && tasmota.switched == 1)
webserver.headers["Authorization"] = "Bearer CN=No"
webserver.routes["/tor159/simulation1"]()
assert(webserver.status == 403 && webserver.body == "Auth: [maskiert] hat keine Berechtigung")
webserver.headers["Authorization"] = "Bearer CN=Test"
path.files.remove("/setup_access.conf")
webserver.routes["/tor159/simulation1"]()
assert(webserver.status == 403)
path.files["/setup_access.conf"] = "Bearer CN=Test\r\nBearer CN=Other\n"
assert(tor.require_setup_access(false))
webserver.headers["Authorization"] = "bearer CN=Test"
assert(!tor.require_setup_access(false) && webserver.status == 403)
webserver.headers["Authorization"] = "Bearer CN=Other"
assert(tor.require_setup_access(false))
webserver.headers["Authorization"] = "Bearer CN=Test"
setup_read_fail = true
assert(!tor.require_setup_access(false) && webserver.status == 403)
setup_read_fail = false
path.files["/setup_access.conf"] = "\r\nBearer \r\n"
webserver.headers["Authorization"] = "Bearer "
assert(!tor.require_setup_access(false) && webserver.status == 403)
path.files["/setup_access.conf"] = "Bearer CN=Test\r\nBearer CN=Other\n"
webserver.headers["Authorization"] = "Bearer CN=Test"
var oversized = ""
var count = 0
while count < 8193
  oversized = oversized + "x"
  count += 1
end
path.files["/setup_access.conf"] = oversized + "\nBearer CN=Test"
assert(!tor.require_setup_access(false) && webserver.status == 403)
path.files["/setup_access.conf"] = "Bearer CN=Test\r\nBearer CN=Other\n"
class TestTorWeb : TorWeb
  def init() end
  def send_page(filename)
    webserver.content_open(200, "text/plain")
    webserver.content_send(filename)
    webserver.content_close()
  end
end
var test_web = TestTorWeb()
test_web.simulation_page()
assert(webserver.status == 200 && webserver.body == "/tor/simulation.html")
webserver.allowed = false
webserver.status = nil
test_web.simulation_page()
assert(webserver.status == nil)
webserver.allowed = true
tasmota.powers[1] = true
tasmota.powers[2] = nil
webserver.routes["/tor159/setup/status.json1"]()
var relay_status = json.load(webserver.body)["relays"]
assert(webserver.status == 200 && relay_status[0] == false && relay_status[1] == true && relay_status[2] == nil)
assert(tasmota.switched == 1)
tasmota.powers[1] = false
tasmota.powers[2] = false
webserver.args = {"action": "open"}
webserver.routes["/tor159/action2"]()
assert(webserver.status == 409 && tasmota.switched == 1)
assert(json.load(webserver.body)["ok"] == false)
assert(tor.history[-1]["kind"] == "rejected" && tor.history[-1]["action"] == "open")
webserver.args = {"mode": "simulation_auto", "expected_mode": "offline", "mode_token": "stale"}
webserver.routes["/tor159/mode2"]()
assert(webserver.status == 409 && tor.core.mode == "offline")
webserver.args["mode_token"] = tor.mode_token
webserver.routes["/tor159/mode2"]()
assert(webserver.status == 200 && tor.core.mode == "simulation_auto")
webserver.args = {"mode": "offline", "expected_mode": "offline", "mode_token": "stale"}
webserver.routes["/tor159/mode2"]()
assert(webserver.status == 409 && tor.core.mode == "simulation_auto")
webserver.args = {"action": "open", "mode": "simulation_auto", "mode_token": tor.mode_token, "preview": "1"}
webserver.routes["/tor159/action2"]()
assert(webserver.status == 200 && tor.core.state == "OPEN" && tasmota.switched == 1)
assert(tor.set_mode("offline") == "")
assert(tor.set_mode("real_live") == "")
test_web.simulation_page()
assert(webserver.status == 200 && webserver.body == "/tor/simulation.html")
webserver.headers["Authorization"] = "Bearer CN=No"
test_web.simulation_page()
assert(webserver.status == 403)
webserver.headers["Authorization"] = "Bearer User=alice"
test_web.simulation_page()
assert(webserver.status == 403)
path.files["/setup_access.conf"] = "Bearer CN=Test\r\nBearer User=alice\n"
test_web.simulation_page()
assert(webserver.status == 200)
path.files["/setup_access.conf"] = "Bearer CN=Test\r\nBearer CN=Other\n"
webserver.headers["Authorization"] = "Bearer CN=Test"
webserver.args = {"action": "open", "mode": "real_live", "mode_token": tor.mode_token, "preview": "1"}
webserver.routes["/tor159/action2"]()
assert(webserver.status == 409 && tasmota.switched == 1)
webserver.args["mode"] = "simulation_auto"
webserver.routes["/tor159/action2"]()
assert(webserver.status == 409 && tasmota.switched == 1)
webserver.args = {"action": "open", "mode": "real_live", "mode_token": tor.mode_token, "config_token": "stale"}
webserver.routes["/tor159/action2"]()
assert(webserver.status == 409 && tasmota.switched == 1)
assert(tor.valid_internal_hosts("") && tor.valid_internal_hosts("192.0.2.101;tor.local:8080"))
assert(!tor.valid_internal_hosts("tor.local;;other") && !tor.valid_internal_hosts("tor local"))
tor.config["internal_hosts"] = "192.0.2.101;Tor.Local:8080"
assert(tor.is_internal_host("tor.local:8080") && !tor.is_internal_host("tor.local") && !tor.is_internal_host("192.0.2.101.evil"))
tor.config["geo_lat_e6"] = 48000000
tor.config["geo_lon_e6"] = 11000000
tor.config["geo_radius_m"] = 100
assert(tor.location_allowed("outside", "48000800", "11000000"))
assert(!tor.location_allowed("outside", "48001000", "11000000"))
tor.config["geo_radius_m"] = 1
assert(tor.geo_sine(0.0) == 0.0)
assert(tor.geo_sine(0.000000078480615) > 0.0000000784806)
assert(tor.geo_sine(0.000000078480615) < 0.0000000784807)
assert(tor.location_allowed("outside", "48000008", "11000000"))
assert(!tor.location_allowed("outside", "48000009", "11000000"))
assert(!tor.location_allowed("outside", "48000010", "11000000"))
assert(!tor.location_allowed("outside", "48000000x", "11000000"))
tor.config["geo_lat_e6"] = 0
tor.config["geo_lon_e6"] = 179999999
assert(tor.location_allowed("outside", "0", "-179999999"))
tor.config["geo_lat_e6"] = 90000000
tor.config["geo_lon_e6"] = 0
assert(tor.location_allowed("outside", "90000000", "180000000"))
tor.config["geo_lat_e6"] = 48000000
tor.config["geo_lon_e6"] = -114192002
tor.config["geo_radius_m"] = 19900000
assert(tor.location_allowed("outside", "-48818419", "64853073"))
tor.config["geo_lat_e6"] = -89999000
tor.config["geo_lon_e6"] = -2508584
tor.config["geo_radius_m"] = 20000000
assert(!tor.location_allowed("outside", "89865027", "-58113237"))
assert(tor.location_allowed("outside", "-89999000", "-2508584"))
tor.config["geo_radius_m"] = 1
tor.config["geo_lat_e6"] = 48000000
tor.config["geo_lon_e6"] = 11000000
webserver.headers = {"Host": "outside", "Authorization": "Bearer CN=Test"}
tor.api_status()
var context = json.load(webserver.body)["request_context"]
assert(context["host"] == "outside" && context["authorization"] == "CN=Test" && !context["host_bypass"])
webserver.headers["Authorization"] = "Basic secret"
tor.api_status()
assert(json.load(webserver.body)["request_context"]["authorization"] == nil)
webserver.args["config_token"] = tor.config_token
webserver.routes["/tor159/action2"]()
assert(webserver.status == 403 && tasmota.switched == 1)
webserver.args["client_latitude_e6"] = "48000000"
webserver.args["client_longitude_e6"] = "11000000"
webserver.routes["/tor159/action2"]()
assert(webserver.status == 200 && tasmota.switched == 2)
tasmota.powers[0] = false
webserver.args = {"action": "open", "mode": "real_live", "mode_token": tor.mode_token, "config_token": tor.config_token}
webserver.headers["Host"] = "192.0.2.101"
webserver.routes["/tor159/action2"]()
assert(webserver.status == 200 && tasmota.switched == 3)
tasmota.powers[0] = false
webserver.headers["Host"] = "outside"
webserver.args["action"] = "stop"
webserver.routes["/tor159/action2"]()
assert(webserver.status == 200 && tasmota.switched == 4)
tasmota.powers[2] = false
assert(tor.set_mode("offline") == "")

path.files["/tor.conf"] = "{}"
if path.exists("/tor_mapping.conf") path.files.remove("/tor_mapping.conf") end
var restored = TorController()
assert(restored.core.mode == "offline")
path.files["/tor.conf"] = "{\"startup_mode\":\"real_live\"}"
restored = TorController()
assert(restored.core.mode == "offline" && restored.config["startup_mode"] == "real_live")
path.files["/tor.conf"] = "{\"startup_mode\":\"invalid\"}"
restored = TorController()
assert(restored.core.mode == "offline" && restored.config_error != "")
assert(restored.set_mode("real_live") != "")
assert(restored.save_config("offline", "22", "22", "2200", "1000", true, true, "2", nil, nil, "15") == "")
assert(restored.config_error == "")
restored = TorController()
assert(restored.core.mode == "offline")
assert(restored.save_config("real_live", "10", "20", "0", "1000", false, true, "2", nil, nil, "15") == "")
assert(restored.core.done_ms == 2000)
restored = TorController()
assert(restored.core.mode == "offline" && restored.config["startup_mode"] == "real_live" && restored.config["open_duration_s"] == 10)
assert(restored.core.done_ms == 2000)
assert(restored.config["audio_default"] == false && restored.config["geo_default"] == true)
assert(restored.save_config("offline", "10x", "20", "0", "1000", true, true, "2", nil, nil, "15") != "")
assert(restored.config["startup_mode"] == "real_live")
config_write_fail = true
assert(restored.save_config("offline", "10", "20", "0", "1000", true, true, "2", nil, nil, "15") != "")
assert(restored.config["startup_mode"] == "real_live")
assert(json.load(path.files["/tor.conf"])["startup_mode"] == "real_live")
assert(!path.exists("/tor.conf.tmp"))
config_write_fail = false
path.files["/tor.conf"] = "{}"
assert(restored.save_config("offline", "10", "20", "0", "1000", true, true, "2", nil, nil, "15") != "")
assert(path.files["/tor.conf"] == "{}")
path.files["/tor.conf"] = "{\"open_duration_s\":1,\"close_duration_s\":1}"
var short_legacy = TorController()
assert(short_legacy.config_error == "" && short_legacy.config["endpoint_tolerance_s"] == 0)
path.files["/tor.conf"] = "{\"audio_default\":false}"
var config_api = TorController()
assert(!config_api.config["audio_default"] && config_api.config["geo_default"])
assert(config_api.config["geo_interval_s"] == 15)
webserver.headers["Authorization"] = "Bearer CN=Test"
webserver.args = {"expected_mode": "offline", "mode_token": config_api.mode_token,
  "config_token": config_api.config_token, "startup_mode": "offline",
  "open_duration_s": "10", "close_duration_s": "20", "final_tone_ms": "2200", "beep_interval_ms": "1000"}
webserver.routes["/tor159/config2"]()
assert(webserver.status == 200 && !config_api.config["audio_default"] && config_api.config["geo_default"])
webserver.args["config_token"] = config_api.config_token
webserver.args["geo_interval_s"] = "20"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 200 && config_api.status()["geo_interval_s"] == 20)
assert(json.load(path.files["/tor.conf"])["geo_interval_s"] == 20)
webserver.args["config_token"] = config_api.config_token
webserver.args["geo_interval_s"] = "61"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 409 && config_api.config["geo_interval_s"] == 20)
webserver.args.remove("geo_interval_s")
webserver.args["audio_default"] = "true"
webserver.args["geo_default"] = "false"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 200 && config_api.config["audio_default"] && !config_api.config["geo_default"])
webserver.args["config_token"] = config_api.config_token
webserver.args["geo_default"] = "invalid"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 409 && !config_api.config["geo_default"])
webserver.args["geo_default"] = "true"
webserver.args["endpoint_tolerance_s"] = "10"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 409)
webserver.args["endpoint_tolerance_s"] = "3"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 200 && config_api.core.tolerance_ms == 3000)
webserver.args["config_token"] = config_api.config_token
webserver.args["geo_lat_e6"] = "48000000"
webserver.args["geo_lon_e6"] = "11000000"
webserver.args["geo_lan_cidr"] = "192.0.2.0/24"
webserver.args["internal_hosts"] = "192.0.2.101;tor.local"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 409 && config_api.config["geo_radius_m"] == 1)
webserver.args["geo_radius_m"] = "100"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 200 && config_api.status()["geo_policy"]["lat_e6"] == 48000000 && config_api.config["internal_hosts"] == "192.0.2.101;tor.local")
assert(json.load(path.files["/tor.conf"])["internal_hosts"] == "192.0.2.101;tor.local")
webserver.args["config_token"] = config_api.config_token
webserver.args["geo_radius_m"] = ""
webserver.routes["/tor159/config2"]()
assert(webserver.status == 200 && config_api.config["geo_radius_m"] == 1)
webserver.args["config_token"] = config_api.config_token
webserver.args["geo_radius_m"] = "0"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 409 && config_api.config["geo_radius_m"] == 1)
webserver.args["geo_radius_m"] = "100"
webserver.args["internal_hosts"] = "host local"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 409 && config_api.config["internal_hosts"] == "192.0.2.101;tor.local")
webserver.args["internal_hosts"] = "192.0.2.101;tor.local"
webserver.args["geo_lan_cidr"] = "192.0.2.999/24"
webserver.routes["/tor159/config2"]()
assert(webserver.status == 409 && config_api.config["geo_lan_cidr"] == "192.0.2.0/24")
webserver.args["geo_lan_cidr"] = "192.0.2.0/24"
webserver.args["geo_lat_e6"] = ""
webserver.routes["/tor159/config2"]()
assert(webserver.status == 409 && config_api.config["geo_lat_e6"] == 48000000)
webserver.args = {"expected_mode": "offline", "mode_token": config_api.mode_token,
  "config_token": config_api.config_token, "startup_mode": "offline",
  "open_duration_s": "10", "close_duration_s": "20", "final_tone_ms": "2200", "beep_interval_ms": "1000"}
webserver.routes["/tor159/config2"]()
assert(webserver.status == 200 && config_api.config["geo_lat_e6"] == 48000000 && config_api.config["geo_lan_cidr"] == "192.0.2.0/24" && config_api.config["internal_hosts"] == "192.0.2.101;tor.local")
assert(config_api.config["geo_interval_s"] == 20)
var interval_restored = TorController()
assert(interval_restored.config_error == "" && interval_restored.config["geo_interval_s"] == 20)
path.files["/tor.conf"] = "{}"
var stop_test = TorController()
assert(stop_test.set_mode("real_live") == "")
stop_test.core.inputs = {"open": false, "close": false}
stop_test.core.update_sensors(0)
stop_test.core.inputs["open"] = true
stop_test.core.update_sensors(100)
assert(stop_test.command("stop", stop_test.core.mode, stop_test.mode_token) == "")
stop_test.core.inputs["open"] = false
stop_test.core.update_sensors(22100)
assert(stop_test.core.endpoint == "unknown")
print("TorController tests passed")

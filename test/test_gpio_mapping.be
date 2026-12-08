import gpio
import json
import path
import mqtt

mapping_write_fail = false
mapping_read_fail = false
mapping_open_fail = false
class MockFile
  var filename
  def init(filename) self.filename = filename end
  def read()
    if mapping_read_fail && self.filename == "/tor_mapping.conf" raise "io_error", "read failed" end
    return path.files[self.filename]
  end
  def write(content)
    if mapping_write_fail raise "io_error", "write failed" end
    path.files[self.filename] = content
  end
  def close() end
end
def open(filename, mode)
  if mode == "w" && mapping_open_fail raise "io_error", "open failed" end
  if mode == "w" path.files[filename] = "" end
  return MockFile(filename)
end

class MockTasmota
  var pins
  var powers
  var switched
  var messages
  var fail_gpio
  var fail_power
  def init()
    self.pins = {"GPIO32": {"Switch4": 1}, "GPIO4": {"Switch3": 1}, "GPIO15": {"Switch1": 1}, "GPIO14": {"Switch2": 1}, "GPIO33": {"Relay_i1": 1}, "GPIO5": {"Relay_i2": 1}, "GPIO2": {"Relay_i3": 1}}
    self.powers = [false, false, false]
    self.switched = 0
    self.messages = []
    self.fail_gpio = false
    self.fail_power = false
  end
  def millis() return 0 end
  def rtc() return {"utc": 1700000000, "local": 1700000000} end
  def add_driver(driver) end
  def is_network_up() return true end
  def get_power(relay)
    if self.fail_power raise "io_error", "power unavailable" end
    return self.powers[relay]
  end
  def set_power(relay, value)
    self.switched += 1
    self.powers[relay] = value
    return true
  end
  def cmd(name, parse)
    if name == "GPIO"
      if self.fail_gpio raise "io_error", "GPIO unavailable" end
      return self.pins
    end
    return {name: {"Set": 5}}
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
def test_simulation_startup()
  for mode : ["simulation_auto", "simulation_manual", "offline"]
    path.files["/tor.conf"] = json.dump({"startup_mode": mode})
    var started = TorController()
    assert(started.core.mode == mode && tasmota.switched == 0)
  end
  path.files.remove("/tor.conf")
end
test_simulation_startup()
var original = tasmota.pins
var mapping = tor.current_mapping()
assert(tor.mapping_valid(mapping))
assert(mapping["open"]["pin"] == 32 && mapping["close"]["pin"] == 4)
assert(mapping["power1"]["pin"] == 33 && mapping["power1"]["role"] == "Relay_i1")

tasmota.pins = {}
assert(tor.set_mode("real_live") != "")
tasmota.pins = {"GPIO32": {"Switch4": 1}, "GPIO4": {"Switch3": 1}, "GPIO15": {"Switch1": 1}, "GPIO14": {"Switch2": 1}, "GPIO33": {"Relay1": 1, "Relay_i1": 1}, "GPIO5": {"Relay_i2": 1}, "GPIO2": {"Relay_i3": 1}}
assert(tor.set_mode("real_live") != "")
tasmota.pins = {"GPIO32": {"Switch4": 1, "Switch3": 1}, "GPIO15": {"Switch1": 1}, "GPIO14": {"Switch2": 1}, "GPIO33": {"Relay1": 1}, "GPIO5": {"Relay2": 1}, "GPIO2": {"Relay3": 1}}
assert(tor.set_mode("real_live") != "")
tasmota.pins = original
tasmota.fail_power = true
assert(tor.set_mode("real_live") != "")
tasmota.fail_power = false
assert(tor.set_mode("real_live") == "")
tor.config["mqtt_mode"] = "readonly"
tor.every_100ms()
tor.every_second()
assert(tasmota.messages[-1]["payload"] == "Online")
tasmota.pins = {"GPIO32": {"Switch4": 1}, "GPIO4": {"Switch3": 1}, "GPIO15": {"Switch1": 1}, "GPIO14": {"Switch2": 1}, "GPIO33": {"Relay1": 1}, "GPIO5": {"Relay_i2": 1}, "GPIO2": {"Relay_i3": 1}}
assert(tor.command("stop", tor.core.mode, tor.mode_token) != "")
assert(tor.mapping_fault && tasmota.switched == 0)
tor.every_second()
assert(tasmota.messages[-1]["payload"] == "Offline")
tasmota.pins = original
assert(tor.command("open", tor.core.mode, tor.mode_token) != "")
assert(tor.command("stop", tor.core.mode, tor.mode_token) != "")
assert(tor.set_mode("offline") != "")
gpio.levels[32] = 0
assert(tor.set_mode_checked("offline", true) != "")
gpio.levels[32] = 1
tasmota.powers[0] = true
assert(tor.set_mode_checked("offline", true) != "")
tasmota.powers[0] = false
assert(tor.set_mode_checked("offline", true) == "")
assert(tor.set_mode("real_live") == "")
tasmota.fail_gpio = true
assert(tor.command("open", tor.core.mode, tor.mode_token) != "")
assert(tor.mapping_fault && tasmota.switched == 0)
tasmota.fail_gpio = false

def test_persistence(original)
  path.files["/tor.conf"] = "{\"startup_mode\":\"real_live\"}"
  var restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.mapping_fault && restarted.config["startup_mode"] == "real_live")
  assert(restarted.command("open", restarted.core.mode, restarted.mode_token) != "" && tasmota.switched == 0)
  assert(restarted.set_mode("real_live") != "")
  assert(restarted.set_mode_checked("offline", true) == "")
  assert(restarted.set_mode("real_live") == "")
  restarted = TorController()
  assert(restarted.core.mode == "real_live" && !restarted.mapping_fault && tasmota.switched == 0)
  tasmota.powers[1] = true
  var active_restart = TorController()
  assert(active_restart.core.mode == "offline" && active_restart.status()["error"] != "")
  tasmota.powers[1] = false
  tasmota.fail_power = true
  active_restart = TorController()
  assert(active_restart.core.mode == "offline")
  tasmota.fail_power = false
  tasmota.pins = {"GPIO32": {"Switch4": 1}, "GPIO4": {"Switch3": 1}, "GPIO15": {"Switch1": 1}, "GPIO14": {"Switch2": 1}, "GPIO33": {"Relay1": 1}, "GPIO5": {"Relay_i2": 1}, "GPIO2": {"Relay_i3": 1}}
  restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.mapping_fault)
  tasmota.pins = original
  restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.mapping_fault)
  assert(restarted.set_mode_checked("offline", true) == "")
  assert(restarted.set_mode("real_live") == "")
  mapping_read_fail = true
  restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.mapping_fault && restarted.status()["error"] != "")
  mapping_read_fail = false
  path.files["/tor_mapping.conf.tmp"] = "partial"
  restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.mapping_fault)
  path.files.remove("/tor_mapping.conf.tmp")
  path.files["/tor_mapping.conf.old"] = "backup"
  restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.mapping_fault)
  path.files.remove("/tor_mapping.conf.old")
  var valid_approval = path.files["/tor_mapping.conf"]
  path.files["/tor_mapping.conf"] = "invalid"
  restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.mapping_fault)
  path.files["/tor_mapping.conf"] = valid_approval
  path.files.remove("/tor_mapping.conf")
  restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.status()["error"] != "")
  mapping_write_fail = true
  assert(restarted.set_mode("real_live") != "" && restarted.core.mode == "offline")
  mapping_write_fail = false
  path.files.remove("/tor_mapping.conf.tmp")
  assert(restarted.set_mode("real_live") == "")
  mapping_open_fail = true
  path.fail_remove = "/tor_mapping.conf"
  tasmota.pins = {}
  assert(restarted.command("stop", restarted.core.mode, restarted.mode_token) != "")
  assert(restarted.mapping_fault)
  mapping_open_fail = false
  path.fail_remove = nil
  tasmota.pins = original
  restarted = TorController()
  assert(restarted.core.mode == "real_live")
  path.fail_rename = "/tor_mapping.conf"
  tasmota.pins = {}
  assert(restarted.command("stop", restarted.core.mode, restarted.mode_token) != "")
  assert(restarted.mapping_fault && tasmota.switched == 0)
  path.fail_rename = nil
  tasmota.pins = original
  restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.mapping_fault)
  path.files["/tor.conf"] = "{\"startup_mode\":\"simulation_auto\"}"
  restarted = TorController()
  assert(restarted.core.mode == "offline" && restarted.config["startup_mode"] == "simulation_auto")
end
test_persistence(original)
print("GPIO mapping tests passed")

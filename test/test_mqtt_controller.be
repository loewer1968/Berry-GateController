import webserver
import json
import path
import mqtt

class MockTasmota
  var messages
  def init() self.messages = [] end
  def millis() return 0 end
  def rtc() return {"utc": 1700000000, "local": 1700000000} end
  def add_driver(driver) end
  def is_network_up() return true end
  def publish(topic, payload, retained) self.messages.push({"topic": topic, "payload": payload, "retained": retained}) end
end

class MockFile
  var filename
  def init(filename) self.filename = filename end
  def read() return path.files[self.filename] end
  def write(content) path.files[self.filename] = content end
  def close() end
end

def open(filename, mode)
  if mode == "w" path.files[filename] = "" end
  return MockFile(filename)
end

tasmota = MockTasmota()
TorCore = nil
TorController = nil
tor_countdown = nil
path.files["/tor.conf"] = "{}"
path.files["/setup_access.conf"] = "Bearer CN=Test"
webserver.headers["Authorization"] = "Bearer CN=Test"
compile("tor_core.be", "file")()
compile("tor_countdown.be", "file")()

var tor = tor_countdown
assert(tor.config["mqtt_mode"] == "off" && tor.status()["mqtt_topic"] == "/home/GateController")
assert(tor.status()["mqtt_topic_auto"])
tor.mqtt_discovery()
tor.mqtt_publish_status()
tor.publish_availability(false)
assert(tor.set_mode("simulation_auto") == "")
assert(tor.command("open", tor.core.mode, tor.mode_token) == "")
tor.every_second()
assert(size(tasmota.messages) == 0)
assert(tor.set_mode("offline") == "")

webserver.args = {"expected_mode": "offline", "mode_token": tor.mode_token,
  "config_token": tor.config_token, "startup_mode": "offline",
  "open_duration_s": "10", "close_duration_s": "20", "final_tone_ms": "2200", "beep_interval_ms": "1000",
  "mqtt_mode": "readonly"}
tor.api_config()
assert(webserver.status == 409 && tor.config["mqtt_mode"] == "off")
webserver.args["mqtt_device"] = "GateA"
webserver.args["mqtt_topic"] = "invalid/#"
tor.api_config()
assert(webserver.status == 409 && tor.config["mqtt_mode"] == "off")
webserver.args["mqtt_topic"] = ""
webserver.args["mqtt_device"] = "invalid device"
tor.api_config()
assert(webserver.status == 409 && tor.config["mqtt_mode"] == "off")
webserver.args["mqtt_device"] = "GateA"
tor.api_config()
assert(webserver.status == 200 && tor.mqtt_prefix() == "/home/GateA")
assert(json.load(path.files["/tor.conf"])["mqtt_mode"] == "readonly")

var discovery_start = size(tasmota.messages)
tor.every_second()
assert(tasmota.messages[discovery_start]["topic"] == "/home/GateA/LWT")
assert(tasmota.messages[discovery_start + 1]["topic"] == "homeassistant/sensor/GateA_tor_action/config")
var discovery_payload = json.load(tasmota.messages[discovery_start + 1]["payload"])
assert(discovery_payload["state_topic"] == "/home/GateA/tor_status" && discovery_payload["availability_topic"] == "/home/GateA/LWT")
assert(tasmota.messages[discovery_start + 2]["topic"] == "homeassistant/sensor/GateA_tor_source/config")
assert(tasmota.messages[discovery_start + 3]["topic"] == "homeassistant/sensor/GateA_tor_mode/config")
assert(json.load(tasmota.messages[discovery_start + 2]["payload"])["value_template"] == "{{ value_json.source }}")
assert(json.load(tasmota.messages[discovery_start + 3]["payload"])["value_template"] == "{{ value_json.mode }}")
assert(tor.set_mode("simulation_auto") == "")
tor.every_second()
var status_message = tasmota.messages[-2]
assert(status_message["topic"] == "/home/GateA/tor_status")
var mqtt_payload = json.load(status_message["payload"])
assert(!mqtt_payload.contains("mode_token") && !mqtt_payload.contains("config_token") && !mqtt_payload.contains("geo_policy"))
assert(mqtt_payload["source"] == "simulation" && mqtt_payload["mode"] == "simulation_auto" && mqtt_payload["state"] == "IDLE")
assert(tasmota.messages[-1]["topic"] == "/home/GateA/LWT" && tasmota.messages[-1]["payload"] == "Online")
assert(tor.command("open", tor.core.mode, tor.mode_token) == "")
tor.every_second()
mqtt_payload = json.load(tasmota.messages[-1]["payload"])
assert(mqtt_payload["state"] == "OPEN" && mqtt_payload["mot_auf"] == "ON" && mqtt_payload["source"] == "simulation")
assert(tor.set_mode("simulation_manual") == "")
assert(tor.core.set_input("close", true, 0))
tor.every_second()
mqtt_payload = json.load(tasmota.messages[-2]["payload"])
assert(mqtt_payload["source"] == "simulation" && mqtt_payload["mode"] == "simulation_manual" && mqtt_payload["mot_zu"] == "ON")
assert(tor.core.set_input("open", true, 0))
tor.every_second()
assert(tasmota.messages[-1]["topic"] == "/home/GateA/LWT" && tasmota.messages[-1]["payload"] == "Offline")
assert(tor.set_mode("offline") == "")
var before_offline = size(tasmota.messages)
tor.every_second()
assert(size(tasmota.messages) == before_offline)

webserver.args["mode_token"] = tor.mode_token
webserver.args["config_token"] = tor.config_token
webserver.args["mqtt_mode"] = "readwrite"
webserver.args["mqtt_topic"] = "custom/gate"
tor.api_config()
assert(webserver.status == 200 && tor.mqtt_prefix() == "custom/gate" && !tor.status()["mqtt_topic_auto"])
assert(tor.set_mode("simulation_auto") == "")
tor.every_second()
status_message = tasmota.messages[-2]
assert(status_message["topic"] == "custom/gate/tor_status" && json.load(status_message["payload"])["source"] == "simulation")
var restored = TorController()
assert(restored.config["mqtt_mode"] == "readwrite" && restored.mqtt_prefix() == "custom/gate")
assert(tor.set_mode("offline") == "")
webserver.args["mode_token"] = tor.mode_token
webserver.args["config_token"] = tor.config_token
webserver.args["mqtt_mode"] = "off"
tor.api_config()
assert(webserver.status == 200 && tor.config["mqtt_mode"] == "off")
assert(tasmota.messages[-1]["topic"] == "custom/gate/LWT" && tasmota.messages[-1]["payload"] == "Offline")
var off_count = size(tasmota.messages)
tor.every_second()
assert(size(tasmota.messages) == off_count)

print("MQTT controller tests passed")

import webserver
import json
import gpio
import path
import crypto
import mqtt
import string

class TorController
  var core
  var config
  var config_error
  var pins
  var live_mapping
  var mapping_fault
  var startup_warning
  var sensor_error
  var availability
  var config_source
  var config_exists
  var mode_token
  var config_token
  var mqtt_was_connected
  var history
  var event_sequence
  var poll_epoch
  var poll_revision
  var poll_signature

  def defaults()
    return {
      "device_name": "Torsteuerung GEUNI 24",
      "device_id": "wt32_tor_geuni24",
      "mqtt_mode": "off",
      "mqtt_device": "GateController",
      "mqtt_topic": "",
      "startup_mode": "offline",
      "open_duration_s": 22,
      "close_duration_s": 22,
      "final_tone_ms": 2200,
      "beep_interval_ms": 1000,
      "endpoint_tolerance_s": 2,
      "audio_default": true,
      "geo_default": true,
      "geo_interval_s": 15,
      "geo_radius_m": 1,
      "geo_lat_e6": nil,
      "geo_lon_e6": nil,
      "geo_lat_tolerance_e6": nil,
      "geo_lon_tolerance_e6": nil,
      "geo_lat_text": nil,
      "geo_lon_text": nil,
      "geo_lat_tolerance_text": nil,
      "geo_lon_tolerance_text": nil,
      "geo_lan_cidr": "192.0.2.0/24",
      "internal_hosts": ""
    }
  end

  def valid_mode(mode)
    return mode == "offline" || mode == "simulation_manual" || mode == "simulation_auto" || mode == "real_live"
  end

  def valid_mqtt_device(device)
    if type(device) != "string" || size(device) == 0 || size(device) > 64 return false end
    for i : 0..size(device)-1
      if string.find("abcdefghijklmnopqrstuvwxyz0123456789_-", string.tolower(device[i])) < 0 return false end
    end
    return true
  end

  def valid_mqtt_topic(topic)
    if type(topic) != "string" || size(topic) > 200 return false end
    if topic == "" return true end
    if topic[-1] == "/" return false end
    for i : 0..size(topic)-1
      if string.find("abcdefghijklmnopqrstuvwxyz0123456789_-/.", string.tolower(topic[i])) < 0 return false end
    end
    return true
  end

  def mqtt_prefix()
    return self.config["mqtt_topic"] == "" ? "/home/" + self.config["mqtt_device"] : self.config["mqtt_topic"]
  end

  def valid_cidr(cidr)
    if type(cidr) != "string" return false end
    try
      var parts = string.split(cidr, "/")
      if size(parts) != 2 return false end
      var prefix = int(parts[1])
      if str(prefix) != parts[1] || prefix < 0 || prefix > 32 return false end
      var octets = string.split(parts[0], ".")
      if size(octets) != 4 return false end
      for octet : octets
        var value = int(octet)
        if str(value) != octet || value < 0 || value > 255 return false end
      end
      return true
    except .. as error, message
      return false
    end
  end

  def valid_internal_hosts(hosts)
    if type(hosts) != "string" || size(hosts) > 512 return false end
    if hosts == "" return true end
    for host : string.split(hosts, ";")
      if size(host) == 0 return false end
      var index = 0
      while index < size(host)
        if string.find("abcdefghijklmnopqrstuvwxyz0123456789.-:[]", string.tolower(host[index])) < 0 return false end
        index += 1
      end
    end
    return true
  end

  def is_internal_host(host)
    if type(host) != "string" || host == "" || self.config["internal_hosts"] == "" return false end
    var match = string.tolower(host)
    for allowed : string.split(self.config["internal_hosts"], ";")
      if match == string.tolower(allowed) return true end
    end
    return false
  end

  def geo_sine(value)
    # Tasmota math.sin loses meter-scale precision; arguments stay within +/- pi/2.
    var squared = value * value
    return value * (1.0 + squared * (-0.1666666666666667 + squared * (0.008333333333333333 + squared * (-0.0001984126984126984 + squared * (0.0000027557319223985893 + squared * (-0.00000002505210838544172 + squared * 0.00000000016059043836821613))))))
  end

  def location_allowed(host, lat_text, lon_text)
    if self.is_internal_host(host) return true end
    var ref_lat = self.config["geo_lat_e6"]
    var ref_lon = self.config["geo_lon_e6"]
    if ref_lat == nil || ref_lon == nil return false end
    try
      var lat = int(lat_text)
      var lon = int(lon_text)
      if str(lat) != lat_text || str(lon) != lon_text || lat < -90000000 || lat > 90000000 || lon < -180000000 || lon > 180000000 return false end
      var radius = self.config["geo_radius_m"]
      var use_antipode = radius > 10007543
      if use_antipode
        ref_lat = -ref_lat
        ref_lon = ref_lon > 0 ? ref_lon - 180000000 : ref_lon + 180000000
      end
      var radians = 0.000000017453292519943295
      var sin_lat = self.geo_sine((lat - ref_lat) * radians / 2)
      var delta_lon = lon - ref_lon
      if delta_lon > 180000000 delta_lon -= 360000000
      elif delta_lon < -180000000 delta_lon += 360000000 end
      var sin_lon = self.geo_sine(delta_lon * radians / 2)
      var abs_ref_lat = ref_lat < 0 ? -ref_lat : ref_lat
      var abs_lat = lat < 0 ? -lat : lat
      var cos_ref = self.geo_sine((90000000 - abs_ref_lat) * radians)
      var cos_lat = self.geo_sine((90000000 - abs_lat) * radians)
      var a = sin_lat * sin_lat + cos_ref * cos_lat * sin_lon * sin_lon
      # Comparing the antipodal distance avoids loss of precision near a half-circumference.
      var limit_m = use_antipode ? (20015086 - radius) + 0.796020572 : radius
      var limit = self.geo_sine(limit_m / 12742000.0)
      if use_antipode return a >= limit * limit end
      return a <= limit * limit
    except .. as error, message
      return false
    end
  end

  def decimal_e6(text, limit, allow_negative)
    if type(text) != "string" || size(text) == 0 || size(text) > 96 return nil end
    var index = 0
    var negative = text[0] == "-"
    if negative
      if !allow_negative return nil end
      index = 1
    end
    var whole = 0
    var fraction = 0
    var whole_digits = 0
    var fraction_digits = 0
    var decimal = false
    var extra = -1
    var tail = false
    var nonzero_fraction = false
    while index < size(text)
      var char = text[index]
      if char == "." && !decimal
        decimal = true
      else
        if string.find("0123456789", char) < 0 return nil end
        var digit = int(char)
        if !decimal
          whole = whole * 10 + digit
          whole_digits += 1
          if whole > limit return nil end
        else
          fraction_digits += 1
          if digit != 0 nonzero_fraction = true end
          if fraction_digits <= 6
            fraction = fraction * 10 + digit
          elif extra < 0
            extra = digit
          elif digit != 0
            tail = true
          end
        end
      end
      index += 1
    end
    if whole_digits == 0 && fraction_digits == 0 return nil end
    if decimal && fraction_digits == 0 return nil end
    if whole == limit && nonzero_fraction return nil end
    while fraction_digits < 6
      fraction *= 10
      fraction_digits += 1
    end
    var value = whole * 1000000 + fraction
    if extra > 5 || (extra == 5 && (!negative || tail)) value += 1 end
    return negative ? -value : value
  end

  def valid_geo_text(config)
    var specs = [
      ["geo_lat_text", "geo_lat_e6", 90, true],
      ["geo_lon_text", "geo_lon_e6", 180, true],
      ["geo_lat_tolerance_text", "geo_lat_tolerance_e6", 90, false],
      ["geo_lon_tolerance_text", "geo_lon_tolerance_e6", 180, false]
    ]
    for spec : specs
      var text = config[spec[0]]
      if text != nil && (config[spec[1]] == nil || self.decimal_e6(text, spec[2], spec[3]) != config[spec[1]]) return false end
    end
    return true
  end

  def validate(config)
    if !isinstance(config, map) return false end
    if type(config["device_name"]) != "string" || size(config["device_name"]) == 0 return false end
    if type(config["device_id"]) != "string" || size(config["device_id"]) == 0 return false end
    if config["mqtt_mode"] != "off" && config["mqtt_mode"] != "readonly" && config["mqtt_mode"] != "readwrite" return false end
    if !self.valid_mqtt_device(config["mqtt_device"]) || !self.valid_mqtt_topic(config["mqtt_topic"]) return false end
    if !self.valid_mode(config["startup_mode"]) return false end
    for key : ["open_duration_s", "close_duration_s"]
      if type(config[key]) != "int" || config[key] < 1 || config[key] > 120 return false end
    end
    if type(config["final_tone_ms"]) != "int" || config["final_tone_ms"] < 0 || config["final_tone_ms"] > 10000 return false end
    if type(config["beep_interval_ms"]) != "int" || config["beep_interval_ms"] < 100 || config["beep_interval_ms"] > 10000 return false end
    if type(config["endpoint_tolerance_s"]) != "int" || config["endpoint_tolerance_s"] < 0 || config["endpoint_tolerance_s"] > 10 || config["endpoint_tolerance_s"] >= config["open_duration_s"] || config["endpoint_tolerance_s"] >= config["close_duration_s"] return false end
    if type(config["audio_default"]) != "bool" || type(config["geo_default"]) != "bool" return false end
    if type(config["geo_interval_s"]) != "int" || config["geo_interval_s"] < 1 || config["geo_interval_s"] > 60 return false end
    if type(config["geo_radius_m"]) != "int" || config["geo_radius_m"] < 1 || config["geo_radius_m"] > 20000000 return false end
    if !self.valid_cidr(config["geo_lan_cidr"]) return false end
    if !self.valid_internal_hosts(config["internal_hosts"]) return false end
    if !self.valid_geo_text(config) return false end
    var lat = config["geo_lat_e6"]
    var lon = config["geo_lon_e6"]
    var lat_tol = config["geo_lat_tolerance_e6"]
    var lon_tol = config["geo_lon_tolerance_e6"]
    if lat != nil || lon != nil
      if type(lat) != "int" || type(lon) != "int" return false end
      if lat < -90000000 || lat > 90000000 || lon < -180000000 || lon > 180000000 return false end
    end
    if lat_tol != nil && (type(lat_tol) != "int" || lat_tol < 0 || lat_tol > 90000000) return false end
    if lon_tol != nil && (type(lon_tol) != "int" || lon_tol < 0 || lon_tol > 180000000) return false end
    return true
  end

  def init()
    self.config = self.defaults()
    self.config_error = ""
    self.pins = nil
    self.live_mapping = nil
    self.mapping_fault = false
    self.startup_warning = ""
    self.sensor_error = ""
    self.availability = nil
    self.mqtt_was_connected = false
    self.history = []
    self.event_sequence = 0
    self.poll_epoch = crypto.random(16).tohex()
    self.poll_revision = 0
    self.poll_signature = nil
    self.config_source = ""
    self.mode_token = crypto.random(16).tohex()
    self.config_token = crypto.random(16).tohex()
    self.config_exists = path.exists("/tor.conf")
    if self.config_exists
      try
        var content = self.read_file("/tor.conf")
        self.config_source = content
        var stored = json.load(content)
        if !isinstance(stored, map) raise "config_error", "Konfiguration ist kein Objekt" end
        var candidate = self.defaults()
        for key : candidate.keys()
          if stored.contains(key) candidate[key] = stored[key] end
        end
        if !stored.contains("endpoint_tolerance_s") && type(candidate["open_duration_s"]) == "int" && type(candidate["close_duration_s"]) == "int"
          var shortest = candidate["open_duration_s"] < candidate["close_duration_s"] ? candidate["open_duration_s"] : candidate["close_duration_s"]
          if shortest > 0 && shortest <= candidate["endpoint_tolerance_s"] candidate["endpoint_tolerance_s"] = shortest - 1 end
        end

        if !self.validate(candidate) raise "config_error", "Ungueltige Konfiguration" end
        self.config = candidate
      except .. as error, message
        self.config_error = str(error) + ": " + str(message)
        print("[Tor] Konfigurationsfehler, offline: " + self.config_error)
      end
    end
    var done_ms = self.config["final_tone_ms"] < 2000 ? 2000 : self.config["final_tone_ms"]
    self.core = TorCore(self.config["open_duration_s"] * 1000, self.config["close_duration_s"] * 1000, done_ms, self.config["endpoint_tolerance_s"] * 1000)
    var startup = "offline"
    var approval = self.load_mapping()
    if approval != nil && approval["fault"]
      self.mapping_fault = true
      self.live_mapping = approval["mapping"]
    end
    if self.config["startup_mode"] == "real_live" && self.config_error == "" && !self.mapping_fault
      if approval == nil
        self.startup_warning = "Keine gespeicherte GPIO-Freigabe; Real Live manuell aktivieren"
      else
        self.live_mapping = approval["mapping"]
        var current = self.current_mapping()
        if !self.mapping_equal(self.live_mapping, current)
          self.latch_mapping_fault()
        elif !self.relays_inactive()
          self.startup_warning = "Relais aktiv oder Status unbekannt; Real Live gesperrt"
        elif !self.mapping_equal(self.live_mapping, self.current_mapping())
          self.latch_mapping_fault()
        else
          self.pins = current
          startup = "real_live"
        end
      end
    elif self.config_error == "" && !self.mapping_fault && (self.config["startup_mode"] == "simulation_auto" || self.config["startup_mode"] == "simulation_manual")
      startup = self.config["startup_mode"]
    end
    if self.startup_warning != "" print("[Tor] " + self.startup_warning) end
    self.core.set_mode(startup)
    self.record_event("mode", "", "", "")
    tasmota.add_driver(self)
    if tasmota.is_network_up() self.web_add_handler() end
    if mqtt.connected()
      self.mqtt_was_connected = true
      self.mqtt_discovery()
    end
  end

  def read_file(filename)
    var file = open(filename, "r")
    try
      var content = file.read()
      file.close()
      return content
    except .. as error, message
      file.close()
      raise error, message
    end
  end

  def write_file(filename, content)
    var file = open(filename, "w")
    try
      file.write(content)
      file.close()
    except .. as error, message
      file.close()
      raise error, message
    end
  end

  def persist_config(content)
    var filename = "/tor.conf"
    var temporary = "/tor.conf.tmp"
    var backup = "/tor.conf.old"
    var exists = path.exists(filename)
    if exists != self.config_exists || (exists && self.read_file(filename) != self.config_source)
      raise "config_conflict", "Konfiguration extern geaendert"
    end
    if path.exists(temporary) || path.exists(backup)
      raise "config_error", "Temporaere Datei oder Sicherung existiert bereits"
    end
    var moved = false
    try
      self.write_file(temporary, content)
      if self.read_file(temporary) != content raise "config_error", "Schreibpruefung fehlgeschlagen" end
      if exists
        if !path.rename(filename, backup) raise "config_error", "Sicherung fehlgeschlagen" end
        moved = true
      end
      if !path.rename(temporary, filename) raise "config_error", "Aktivierung fehlgeschlagen" end
      if moved && !path.remove(backup) print("[Tor] Warnung: Sicherung verblieben: " + backup) end
    except .. as error, message
      if moved && !path.exists(filename) && !path.rename(backup, filename)
        raise "config_error", "Wiederherstellung fehlgeschlagen: " + backup
      end
      if path.exists(temporary) && !path.remove(temporary)
        print("[Tor] Warnung: temporaere Konfiguration verblieben: " + temporary)
      end
      raise error, message
    end
    self.config_exists = true
    self.config_source = content
  end

  def role_binding(pins, roles)
    if !isinstance(pins, map) return nil end
    var found = nil
    for name : pins.keys()
      var assigned = pins[name]
      if type(name) != "string" || !isinstance(assigned, map) return nil end
      for role : roles
        if assigned.contains(role)
          if found != nil || size(name) <= 4 || name[0..3] != "GPIO" return nil end
          try
            var pin_number = int(name[4..-1])
            if pin_number < 0 || str(pin_number) != name[4..-1] return nil end
            found = {"pin": pin_number, "role": role}
          except .. as error, message
            return nil
          end
        end
      end
    end
    return found
  end

  def resolve_mapping(pins)
    var mapping = {
      "open": self.role_binding(pins, ["Switch4"]),
      "close": self.role_binding(pins, ["Switch3"]),
      "warning": self.role_binding(pins, ["Switch1"]),
      "light": self.role_binding(pins, ["Switch2"])
    }
    for relay_number : 1..3
      var suffix = str(relay_number)
      mapping["power" + suffix] = self.role_binding(pins, ["Relay" + suffix, "Relay_i" + suffix])
    end
    return mapping
  end

  def mapping_valid(mapping)
    if !isinstance(mapping, map) return false end
    var seen = {}
    for key : ["open", "close", "warning", "light", "power1", "power2", "power3"]
      if !isinstance(mapping[key], map) return false end
      var pin = str(mapping[key]["pin"])
      if seen.contains(pin) return false end
      seen[pin] = true
    end
    return true
  end

  def mapping_equal(left, right)
    if !self.mapping_valid(left) || !self.mapping_valid(right) return false end
    for key : ["open", "close", "warning", "light", "power1", "power2", "power3"]
      if left[key]["pin"] != right[key]["pin"] || left[key]["role"] != right[key]["role"] return false end
    end
    return true
  end

  def current_mapping()
    try
      return self.resolve_mapping(tasmota.cmd("GPIO", true))
    except .. as error, message
      print("[Tor] GPIO-Zuordnung nicht verfuegbar: " + str(error) + ": " + str(message))
      return nil
    end
  end

  def load_mapping()
    try
      if path.exists("/tor_mapping.conf.tmp") || path.exists("/tor_mapping.conf.old")
        raise "mapping_error", "Unvollstaendige GPIO-Speicherung"
      end
      if !path.exists("/tor_mapping.conf") return nil end
      var stored = json.load(self.read_file("/tor_mapping.conf"))
      if !isinstance(stored, map) || type(stored["fault"]) != "bool" || !self.mapping_valid(stored["mapping"])
        raise "mapping_error", "Ungueltige GPIO-Freigabe"
      end
      return stored
    except .. as error, message
      self.startup_warning = "GPIO-Freigabe nicht lesbar; Dateisystem pruefen"
      print("[Tor] GPIO-Freigabe nicht lesbar: " + str(error) + ": " + str(message))
      return {"mapping": nil, "fault": true}
    end
  end

  def persist_mapping(mapping, fault)
    var filename = "/tor_mapping.conf"
    var temporary = "/tor_mapping.conf.tmp"
    var backup = "/tor_mapping.conf.old"
    if path.exists(temporary) || path.exists(backup) raise "mapping_error", "GPIO-Dateireste zuerst pruefen" end
    var content = json.dump({"mapping": mapping, "fault": fault})
    self.write_file(temporary, content)
    if self.read_file(temporary) != content raise "mapping_error", "GPIO-Schreibpruefung fehlgeschlagen" end
    if path.exists(filename) && !path.rename(filename, backup) raise "mapping_error", "GPIO-Sicherung fehlgeschlagen" end
    if !path.rename(temporary, filename) raise "mapping_error", "GPIO-Aktivierung fehlgeschlagen" end
    if path.exists(backup) && !path.remove(backup) raise "mapping_error", "GPIO-Sicherung verblieben" end
  end

  def latch_mapping_fault()
    if !self.mapping_fault
      print("[Tor] GPIO-Zuordnung geaendert oder nicht verfuegbar; Real Live gesperrt")
      self.mapping_fault = true
      try
        self.persist_mapping(self.live_mapping, true)
      except .. as error, message
        print("[Tor] GPIO-Fehler konnte nicht gespeichert werden: " + str(error) + ": " + str(message))
        try
          if path.exists("/tor_mapping.conf") && !path.remove("/tor_mapping.conf")
            print("[Tor] KRITISCH: Alte GPIO-Freigabe konnte nicht entfernt werden")
          end
        except .. as remove_error, remove_message
          print("[Tor] KRITISCH: Alte GPIO-Freigabe konnte nicht entfernt werden: " + str(remove_error))
        end
      end
    end
    self.pins = nil
  end

  def check_live_mapping()
    var mapping = self.current_mapping()
    if self.mapping_fault || !self.mapping_equal(self.live_mapping, mapping)
      self.latch_mapping_fault()
      return false
    end
    self.pins = mapping
    return true
  end

  def read_input(binding)
    if !isinstance(binding, map) return nil end
    var pin = binding["pin"]
    var level = gpio.digital_read(pin)
    if level == 0 return true end
    if level == 1 return false end
    return nil
  end

  def read_real()
    var mapping = self.current_mapping()
    return self.read_inputs(mapping)
  end

  def read_inputs(pins)
    var inputs = {"open": nil, "close": nil, "warning": nil, "light": nil}
    try
      if !isinstance(pins, map) return inputs end
      inputs["open"] = self.read_input(pins["open"])
      inputs["close"] = self.read_input(pins["close"])
      inputs["warning"] = self.read_input(pins["warning"])
      inputs["light"] = self.read_input(pins["light"])
    except .. as error, message
      var current_error = str(error) + ": " + str(message)
      if current_error != self.sensor_error print("[Tor] Sensorfehler: " + current_error) end
      self.sensor_error = current_error
      return {"open": nil, "close": nil, "warning": nil, "light": nil}
    end
    self.sensor_error = ""
    return inputs
  end

  def relays_inactive()
    try
      for relay : 0..2
        if tasmota.get_power(relay) != false return false end
      end
    except .. as error, message
      print("[Tor] Relaisstatus nicht verfuegbar: " + str(error))
      return false
    end
    return true
  end

  def set_mode(mode)
    return self.set_mode_checked(mode, false)
  end

  def set_mode_checked(mode, recovery)
    if !self.valid_mode(mode) return "Ungueltige Betriebsart" end
    if self.config_error != "" return "Konfiguration zuerst korrigieren" end
    if self.core.mode == "real_live" && mode != self.core.mode
      self.check_live_mapping()
    end
    if self.mapping_fault
      if mode != "offline" || !recovery return "GPIO-Fehler: Verdrahtung pruefen und Offline ausdruecklich bestaetigen" end
      var current = self.current_mapping()
      if !self.mapping_valid(current) return "GPIO-Zuordnung fehlt oder ist mehrdeutig" end
      var inputs = self.read_inputs(current)
      if inputs["open"] != false || inputs["close"] != false || !self.relays_inactive()
        return "Wechsel gesperrt: Motor oder Relais aktiv bzw. Status unbekannt"
      end
    elif mode == self.core.mode
      return ""
    elif self.core.mode == "real_live"
      var current = self.current_mapping()
      if !self.mapping_equal(self.live_mapping, current)
        self.latch_mapping_fault()
        return "GPIO-Zuordnung geaendert; Offline bestaetigen"
      end
      var inputs = self.read_inputs(current)
      if inputs["open"] != false || inputs["close"] != false || !self.relays_inactive()
        return "Wechsel gesperrt: Motor oder Relais aktiv bzw. Status unbekannt"
      end
    end
    var next_mapping = nil
    if mode == "real_live"
      next_mapping = self.current_mapping()
      if !self.mapping_valid(next_mapping) return "GPIO-Zuordnung fehlt oder ist mehrdeutig" end
      if !self.relays_inactive() return "Relais aktiv oder Status unbekannt" end
    end
    var token = crypto.random(16).tohex()
    if mode == "real_live"
      try
        self.persist_mapping(next_mapping, false)
      except .. as error, message
        print("[Tor] GPIO-Freigabe konnte nicht gespeichert werden: " + str(error) + ": " + str(message))
        return "GPIO-Freigabe konnte nicht gespeichert werden; Real Live gesperrt"
      end
      if !self.mapping_equal(next_mapping, self.current_mapping())
        self.live_mapping = next_mapping
        self.latch_mapping_fault()
        return "GPIO-Zuordnung geaendert; Offline bestaetigen"
      end
      if !self.relays_inactive() return "Relais aktiv oder Status unbekannt" end
    end
    self.core.set_mode(mode)
    self.record_event("mode", "", "", "")
    self.mode_token = token
    self.pins = next_mapping
    self.live_mapping = next_mapping
    self.mapping_fault = false
    self.startup_warning = ""
    self.publish_availability(false)
    return ""
  end

  def command(action, expected_mode, mode_token)
    if action != "open" && action != "close" && action != "stop" return "Unbekannte Aktion" end
    if expected_mode != self.core.mode || mode_token != self.mode_token
      return "Betriebsart geaendert; Status aktualisieren"
    end
    if self.core.mode == "simulation_auto"
      if !self.core.action(action) return "Simulierte Aktion nicht moeglich" end
      self.record_event("command", action, "", "")
      return ""
    end
    if self.core.mode != "real_live" || self.config_error != ""
      return "Aktion in dieser Betriebsart gesperrt"
    end
    if !self.check_live_mapping() return "GPIO-Zuordnung geaendert oder nicht verfuegbar; Befehl gesperrt" end
    if action != "stop"
      var inputs = self.read_inputs(self.pins)
      if type(inputs["open"]) != "bool" || type(inputs["close"]) != "bool" || (inputs["open"] && inputs["close"])
        return "Motorsignale ungueltig oder widerspruechlich"
      end
      if !self.relays_inactive() return "Relais aktiv oder Status unbekannt" end
    end
    var relay = action == "open" ? 0 : action == "close" ? 1 : 2
    var name = "PulseTime" + str(relay + 1)
    var pulse = tasmota.cmd(name, true)
    if pulse == nil || !pulse.contains(name) || pulse[name]["Set"] != 5
      return "Pulszeit ist nicht auf 500 ms eingestellt"
    end
    if !self.check_live_mapping() return "GPIO-Zuordnung geaendert oder nicht verfuegbar; Befehl gesperrt" end
    if self.core.mode != "real_live" || expected_mode != self.core.mode || mode_token != self.mode_token
      return "Betriebsart geaendert; Befehl gesperrt"
    end
    if tasmota.set_power(relay, true) == nil return "Relais nicht verfuegbar" end
    if action == "stop"
      self.core.can_estimate = false
      self.core.endpoint = "unknown"
    end
    self.record_event("command", action, "", "")
    return ""
  end

  def record_event(kind, action, previous, error)
    var time = nil
    try
      var rtc = tasmota.rtc()
      if isinstance(rtc, map) && type(rtc["utc"]) == "int" && rtc["utc"] >= 1609459200 && type(rtc["local"]) == "int"
        var seconds = rtc["local"] % 86400
        time = string.format("%02d:%02d:%02d", seconds / 3600, (seconds / 60) % 60, seconds % 60)
      end
    except .. as clock_error, message
      print("[Tor] Uhrzeit nicht verfuegbar: " + str(clock_error) + ": " + str(message))
    end
    self.event_sequence += 1
    self.history.push({"id": self.event_sequence, "kind": kind, "action": action, "state": self.core.state, "previous": previous, "mode": self.core.mode, "error": error, "endpoint": self.core.endpoint, "time": time})
    if size(self.history) > 5 self.history.remove(0) end
  end

  def record_state(previous, previous_error)
    if previous == "DONE" && self.core.state == "IDLE" && previous_error == self.core.error return end
    if self.core.state != previous || self.core.error != previous_error
      self.record_event("state", "", previous, self.core.error)
    end
  end

  def save_config(startup, opening, closing, tone, interval, audio_default, geo_default, tolerance, policy, mqtt_config, geo_interval)
    if self.core.state == "OPEN" || self.core.state == "CLOSE"
      return "Konfiguration waehrend eines Laufs gesperrt"
    end
    var candidate = self.defaults()
    candidate["device_name"] = self.config["device_name"]
    candidate["device_id"] = self.config["device_id"]
    for key : ["mqtt_mode", "mqtt_device", "mqtt_topic"]
      candidate[key] = mqtt_config == nil ? self.config[key] : mqtt_config[key]
    end
    candidate["startup_mode"] = startup
    candidate["audio_default"] = audio_default
    candidate["geo_default"] = geo_default
    for key : ["geo_lat_e6", "geo_lon_e6", "geo_lat_tolerance_e6", "geo_lon_tolerance_e6", "geo_lat_text", "geo_lon_text", "geo_lat_tolerance_text", "geo_lon_tolerance_text", "geo_radius_m", "geo_lan_cidr", "internal_hosts"]
      candidate[key] = self.config[key]
    end
    var new_token = nil
    var mqtt_changed = false
    try
      candidate["open_duration_s"] = int(opening)
      candidate["close_duration_s"] = int(closing)
      candidate["final_tone_ms"] = int(tone)
      candidate["beep_interval_ms"] = int(interval)
      candidate["endpoint_tolerance_s"] = int(tolerance)
      candidate["geo_interval_s"] = int(geo_interval)
      if policy != nil
        for key : ["geo_lat_e6", "geo_lon_e6"]
          var text = policy[key]
          candidate[key] = text == "" ? nil : int(text)
          if text != "" && str(candidate[key]) != text return "Ungueltige Standortwerte" end
        end
        for key : ["geo_lat_text", "geo_lon_text"]
          candidate[key] = policy.contains(key) && policy[key] != "" ? policy[key] : nil
        end
        var radius = policy["geo_radius_m"]
        candidate["geo_radius_m"] = radius == "" ? 1 : int(radius)
        if radius != "" && str(candidate["geo_radius_m"]) != radius return "Ungueltiger Standort-Radius" end
        candidate["geo_lan_cidr"] = policy["geo_lan_cidr"]
        if policy.contains("internal_hosts") candidate["internal_hosts"] = policy["internal_hosts"] end
      end
      if str(candidate["open_duration_s"]) != opening || str(candidate["close_duration_s"]) != closing || str(candidate["final_tone_ms"]) != tone || str(candidate["beep_interval_ms"]) != interval || str(candidate["endpoint_tolerance_s"]) != tolerance || str(candidate["geo_interval_s"]) != geo_interval
        return "Konfiguration erwartet ganze Zahlen"
      end
      if !self.validate(candidate) return "Ungueltige Konfigurationswerte" end
      new_token = crypto.random(16).tohex()
      mqtt_changed = candidate["mqtt_mode"] != self.config["mqtt_mode"] || candidate["mqtt_device"] != self.config["mqtt_device"] || candidate["mqtt_topic"] != self.config["mqtt_topic"]
      if mqtt_changed && self.config["mqtt_mode"] != "off"
        if mqtt.connected()
          self.publish_availability(false)
        else
          print("[Tor] MQTT offline: Alte Availability kann nicht aktualisiert werden")
        end
      end
      self.persist_config(json.dump(candidate))
    except .. as error, message
      print("[Tor] Konfiguration konnte nicht gespeichert werden: " + str(error) + ": " + str(message))
      return "Konfiguration konnte nicht gespeichert werden"
    end
    self.config = candidate
    if mqtt_changed
      self.availability = nil
      self.mqtt_was_connected = false
    end
    self.config_token = new_token
    self.config_error = ""
    self.core.open_ms = candidate["open_duration_s"] * 1000
    self.core.close_ms = candidate["close_duration_s"] * 1000
    self.core.done_ms = candidate["final_tone_ms"] < 2000 ? 2000 : candidate["final_tone_ms"]
    self.core.tolerance_ms = candidate["endpoint_tolerance_s"] * 1000
    return ""
  end

  def every_100ms()
    var previous = self.core.state
    var previous_error = self.core.error
    var now = tasmota.millis()
    if self.core.mode == "real_live"
      self.core.inputs = self.read_inputs(self.pins)
      self.core.update_sensors(now)
    end
    self.core.tick(now)
    self.record_state(previous, previous_error)
  end

  def every_second()
    var connected = mqtt.connected()
    if connected && !self.mqtt_was_connected
      self.availability = nil
      self.mqtt_discovery()
    elif !connected && self.mqtt_was_connected
      self.availability = nil
    end
    self.mqtt_was_connected = connected
    if self.core.mode == "real_live"
      self.check_live_mapping()
    else
      self.pins = nil
    end
    if self.core.mode != "offline" self.mqtt_publish_status() end
  end

  def status()
    var source = self.core.mode == "real_live" ? "real" : self.core.mode == "offline" ? "unavailable" : "simulation"
    var color = self.core.state == "DONE" ? "green" : self.core.state == "ERROR" ? "amber" : (self.core.state == "OPEN" || self.core.state == "CLOSE") ? "blink_red" : "gray"
    return {
      "mode": self.core.mode,
      "mode_token": self.mode_token,
      "config_token": self.config_token,
      "startup_mode": self.config["startup_mode"],
      "source": source,
      "state": self.core.state,
      "error": self.config_error != "" ? self.config_error : self.startup_warning != "" ? self.startup_warning : self.mapping_fault ? "GPIO-Zuordnung geaendert oder nicht verfuegbar; Real Live gesperrt" : self.core.error,
      "mapping_fault": self.mapping_fault,
      "inputs": self.core.inputs,
      "remaining_ms": self.core.remaining_ms,
      "countdown_s": (self.core.remaining_ms + 999) / 1000,
      "ui_color": color,
      "sim_position": self.core.mode == "simulation_auto" ? self.core.position : nil,
      "endpoint": self.core.endpoint,
      "open_duration_s": self.config["open_duration_s"],
      "close_duration_s": self.config["close_duration_s"],
      "final_tone_ms": self.config["final_tone_ms"],
      "beep_interval_ms": self.config["beep_interval_ms"],
      "endpoint_tolerance_s": self.config["endpoint_tolerance_s"],
      "audio_default": self.config["audio_default"],
      "geo_default": self.config["geo_default"],
      "geo_interval_s": self.config["geo_interval_s"],
      "mqtt_mode": self.config["mqtt_mode"],
      "mqtt_device": self.config["mqtt_device"],
      "mqtt_topic": self.mqtt_prefix(),
      "mqtt_topic_auto": self.config["mqtt_topic"] == "",
      "geo_policy": {
        "lat_e6": self.config["geo_lat_e6"], "lon_e6": self.config["geo_lon_e6"],
        "lat_tolerance_e6": self.config["geo_lat_tolerance_e6"], "lon_tolerance_e6": self.config["geo_lon_tolerance_e6"],
        "radius_m": self.config["geo_radius_m"],
        "lat_text": self.config["geo_lat_text"], "lon_text": self.config["geo_lon_text"],
        "lat_tolerance_text": self.config["geo_lat_tolerance_text"], "lon_tolerance_text": self.config["geo_lon_tolerance_text"],
        "lan_cidr": self.config["geo_lan_cidr"], "internal_hosts": self.config["internal_hosts"]
      },
      "history": self.history
    }
  end

  def web_add_handler()
    webserver.on("/tor159/status.json", def() self.api_status() end, webserver.HTTP_GET)
    webserver.on("/tor159/setup/status.json", def() self.api_setup_status() end, webserver.HTTP_GET)
    webserver.on("/tor159/mode", def() self.api_mode() end, webserver.HTTP_POST)
    webserver.on("/tor159/sensors", def() self.api_sensor() end, webserver.HTTP_POST)
    webserver.on("/tor159/config", def() self.api_config() end, webserver.HTTP_POST)
  end

  def response(error)
    webserver.content_open(error == "" ? 200 : 409, "application/json")
    webserver.content_send(json.dump({"ok": error == "", "message": error == "" ? "OK" : error, "status": self.status()}))
    webserver.content_close()
  end

  def setup_proxy_entry(authorization)
    if type(authorization) != "string" || size(authorization) < 13 || size(authorization) > 76 || authorization[0..11] != "Bearer User=" return "" end
    var index = 12
    while index < size(authorization)
      if string.find("abcdefghijklmnopqrstuvwxyz0123456789._-", string.tolower(authorization[index])) < 0 return "" end
      index += 1
    end
    return authorization
  end

  def require_setup_access(json_response)
    var authorization = webserver.header("Authorization")
    var allowed = false
    if type(authorization) == "string" && size(authorization) > 0 && size(authorization) <= 1024 && string.tolower(authorization) != "bearer "
      try
        if path.exists("/setup_access.conf")
          var content = self.read_file("/setup_access.conf")
          if type(content) == "string" && size(content) <= 8192
            for entry : string.split(content, "\n")
              if size(entry) > 0 && entry[-1] == "\r" entry = size(entry) == 1 ? "" : entry[0..-2] end
              if entry != "" && entry == authorization
                allowed = true
                break
              end
            end
          end
        end
      except .. as error, message
        print("[Tor] Setup-Zugangsliste nicht lesbar: " + str(error))
      end
    end
    if allowed return true end
    var description = type(authorization) == "string" && authorization != "" ? "[maskiert]" : "[nicht vorhanden]"
    var reason = "Auth: " + description + " hat keine Berechtigung"
    webserver.content_open(403, json_response ? "application/json" : "text/plain; charset=utf-8")
    webserver.content_send(json_response ? json.dump({"ok": false, "message": reason}) : reason)
    webserver.content_close()
    return false
  end

  def api_setup_status()
    if !webserver.check_privileged_access() || !self.require_setup_access(true) return end
    var relays = []
    var mapping = self.current_mapping()
    var sensor_pins = {}
    for key : ["open", "close", "warning", "light"]
      sensor_pins[key] = mapping != nil && mapping[key] != nil ? mapping[key]["pin"] : nil
    end
    var relay_pins = []
    var relay_roles = []
    for relay : 0..2
      var key = "power" + str(relay + 1)
      relay_pins.push(mapping != nil && mapping[key] != nil ? mapping[key]["pin"] : nil)
      relay_roles.push(mapping != nil && mapping[key] != nil ? mapping[key]["role"] : nil)
      var power = nil
      try
        power = tasmota.get_power(relay)
      except .. as error, message
        print("[Tor] Relaisstatus nicht verfuegbar: " + str(error))
      end
      if type(power) != "bool" power = nil end
      relays.push(power)
    end
    var data = {"relays": relays, "sensor_pins": sensor_pins, "relay_pins": relay_pins, "relay_roles": relay_roles}
    if webserver.has_arg("nonce")
      var nonce = webserver.arg("nonce")
      if size(nonce) == 0 || size(nonce) > 64
        webserver.content_open(400, "application/json")
        webserver.content_send(json.dump({"ok": false, "message": "Ungueltige Statusanfrage"}))
        webserver.content_close()
        return
      end
      data["nonce"] = nonce
    end
    webserver.content_open(200, "application/json")
    webserver.content_send(json.dump(data))
    webserver.content_close()
  end

  def api_status()
    if !webserver.check_privileged_access() return end
    var host = webserver.header("Host")
    var authorization = webserver.header("Authorization")
    var identity = nil
    if type(authorization) == "string" && size(authorization) > 7 && string.tolower(authorization[0..6]) == "bearer "
      identity = authorization[7..-1]
    end
    var data = self.status()
    var headers = []
    if host != nil headers.push({"name": "Host", "value": host}) end
    if authorization != nil headers.push({"name": "Authorization", "value": "[maskiert]"}) end
    data["request_context"] = {"host": host, "authorization": identity, "host_bypass": self.is_internal_host(host), "headers": headers}
    if webserver.arg("adaptive") == "1"
      var nonce = webserver.arg("nonce")
      if size(nonce) == 0 || size(nonce) > 64
        webserver.content_open(400, "application/json")
        webserver.content_send(json.dump({"ok": false, "message": "Ungueltige Statusanfrage"}))
        webserver.content_close()
        return
      end
      var remaining = data["remaining_ms"]
      var countdown = data["countdown_s"]
      var position = data["sim_position"]
      data.remove("remaining_ms")
      data.remove("countdown_s")
      data.remove("sim_position")
      var signature = json.dump(data)
      data["remaining_ms"] = remaining
      data["countdown_s"] = countdown
      data["sim_position"] = position
      if signature != self.poll_signature
        self.poll_signature = signature
        if self.poll_revision >= 2147483646
          self.poll_epoch = crypto.random(16).tohex()
          self.poll_revision = 0
        end
        self.poll_revision += 1
      end
      var revision = self.poll_epoch + "-" + str(self.poll_revision)
      var unchanged = webserver.arg("version") == revision
      var moving = data["state"] == "OPEN" || data["state"] == "CLOSE"
      if unchanged && moving
        data = {"partial": true, "version": revision, "nonce": nonce,
                "mode": data["mode"], "mode_token": data["mode_token"], "config_token": data["config_token"],
                "source": data["source"], "state": data["state"], "error": data["error"],
                "mapping_fault": data["mapping_fault"], "endpoint": data["endpoint"],
                "countdown_s": countdown, "remaining_ms": remaining, "sim_position": position}
      elif unchanged
        data = {"unchanged": true, "version": revision, "nonce": nonce}
      else
        data["version"] = revision
        data["nonce"] = nonce
      end
    end
    webserver.content_open(200, "application/json")
    webserver.content_send(json.dump(data))
    webserver.content_close()
  end

  def api_mode()
    if !webserver.check_privileged_access() return end
    if !self.require_setup_access(true) return end
    if !self.current_request()
      self.response("Betriebsart geaendert; Status aktualisieren")
      return
    end
    self.response(self.set_mode_checked(webserver.arg("mode"), webserver.arg("mapping_ack") == "1"))
  end

  def current_request()
    return webserver.arg("expected_mode") == self.core.mode && webserver.arg("mode_token") == self.mode_token
  end

  def api_sensor()
    if !webserver.check_privileged_access() return end
    if !self.require_setup_access(true) return end
    if !self.current_request()
      self.response("Betriebsart geaendert; Status aktualisieren")
      return
    end
    var value = webserver.arg("value")
    if value != "true" && value != "false"
      self.response("Ungueltiger Sensorwert")
      return
    end
    var previous = self.core.state
    var previous_error = self.core.error
    if !self.core.set_input(webserver.arg("name"), value == "true", tasmota.millis())
      self.response("Sensorsetzung nicht erlaubt")
      return
    end
    self.record_state(previous, previous_error)
    self.response("")
  end

  def api_config()
    if !webserver.check_privileged_access() return end
    if !self.require_setup_access(true) return end
    if !self.current_request() || webserver.arg("config_token") != self.config_token
      self.response("Modus oder Konfiguration geaendert; Seite neu laden")
      return
    end
    var audio = self.config["audio_default"]
    var geo = self.config["geo_default"]
    for key : ["audio_default", "geo_default"]
      if webserver.has_arg(key)
        var value = webserver.arg(key)
        if value != "true" && value != "false"
          self.response("Ungueltige Browser-Standardwerte")
          return
        end
        if key == "audio_default" audio = value == "true" else geo = value == "true" end
      end
    end
    var tolerance = webserver.has_arg("endpoint_tolerance_s") ? webserver.arg("endpoint_tolerance_s") : str(self.config["endpoint_tolerance_s"])
    var geo_interval = webserver.has_arg("geo_interval_s") ? webserver.arg("geo_interval_s") : str(self.config["geo_interval_s"])
    var policy = nil
    var keys = ["geo_lat_e6", "geo_lon_e6", "geo_radius_m", "geo_lan_cidr"]
    var policy_count = 0
    for key : keys
      if webserver.has_arg(key) policy_count += 1 end
    end
    var text_keys = ["geo_lat_text", "geo_lon_text"]
    var text_count = 0
    for key : text_keys
      if webserver.has_arg(key) text_count += 1 end
    end
    if policy_count == 0 && (webserver.has_arg("internal_hosts") || text_count != 0)
      self.response("Standortkonfiguration unvollstaendig")
      return
    end
    if policy_count != 0
      if policy_count != size(keys)
        self.response("Standortkonfiguration unvollstaendig")
        return
      end
      policy = {}
      for key : keys policy[key] = webserver.arg(key) end
      if text_count != 0 && text_count != size(text_keys)
        self.response("Standortkonfiguration unvollstaendig")
        return
      end
      if text_count != 0
        for key : text_keys policy[key] = webserver.arg(key) end
      end
      if webserver.has_arg("internal_hosts") policy["internal_hosts"] = webserver.arg("internal_hosts") end
    end
    var mqtt_config = nil
    var mqtt_keys = ["mqtt_mode", "mqtt_device", "mqtt_topic"]
    var mqtt_count = 0
    for key : mqtt_keys
      if webserver.has_arg(key) mqtt_count += 1 end
    end
    if mqtt_count != 0
      if mqtt_count != size(mqtt_keys)
        self.response("MQTT-Konfiguration unvollstaendig")
        return
      end
      mqtt_config = {}
      for key : mqtt_keys mqtt_config[key] = webserver.arg(key) end
    end
    self.response(self.save_config(webserver.arg("startup_mode"), webserver.arg("open_duration_s"), webserver.arg("close_duration_s"), webserver.arg("final_tone_ms"), webserver.arg("beep_interval_ms"), audio, geo, tolerance, policy, mqtt_config, geo_interval))
  end

  def publish_availability(online)
    if self.config["mqtt_mode"] == "off" || !mqtt.connected() return end
    if self.availability == online return end
    var prefix = self.mqtt_prefix()
    tasmota.publish(prefix + "/LWT", online ? "Online" : "Offline", true)
    self.availability = online
  end

  def mqtt_discovery()
    if self.config["mqtt_mode"] == "off" || !mqtt.connected() return end
    var device_id = self.config["mqtt_device"]
    var prefix = self.mqtt_prefix()
    self.publish_availability(false)
    var items = [
      {"id": "tor_action", "name": "Aktion", "platform": "sensor", "field": "state"},
      {"id": "tor_source", "name": "Quelle", "platform": "sensor", "field": "source"},
      {"id": "tor_mode", "name": "Betriebsart", "platform": "sensor", "field": "mode"},
      {"id": "tor_countdown", "name": "Countdown", "platform": "sensor", "field": "countdown_s"},
      {"id": "tor_ui_color", "name": "UI Farbe", "platform": "sensor", "field": "ui_color"},
      {"id": "mot_auf", "name": "Motor Auf", "platform": "binary_sensor", "field": "mot_auf"},
      {"id": "mot_zu", "name": "Motor Zu", "platform": "binary_sensor", "field": "mot_zu"},
      {"id": "warnlicht", "name": "Warnlicht", "platform": "binary_sensor", "field": "warn"},
      {"id": "tor_aktiv", "name": "Tor aktiv", "platform": "binary_sensor", "field": "aktiv"}
    ]
    for item : items
      var payload = {
        "name": item["name"],
        "object_id": item["id"],
        "state_topic": prefix + "/tor_status",
        "availability_topic": prefix + "/LWT",
        "value_template": "{{ value_json." + item["field"] + " }}"
      }
      if item["id"] == "tor_countdown" payload["unit_of_measurement"] = "s" end
      tasmota.publish("homeassistant/" + item["platform"] + "/" + device_id + "_" + item["id"] + "/config", json.dump(payload), true)
    end
  end

  def mqtt_publish_status()
    if self.config["mqtt_mode"] == "off" || !mqtt.connected() return end
    if self.mapping_fault
      self.publish_availability(false)
      return
    end
    var payload = self.status()
    payload.remove("mode_token")
    payload.remove("mapping_fault")
    payload.remove("config_token")
    payload.remove("mqtt_mode")
    payload.remove("mqtt_device")
    payload.remove("mqtt_topic")
    payload.remove("mqtt_topic_auto")
    payload.remove("history")
    payload.remove("audio_default")
    payload.remove("geo_default")
    payload.remove("geo_interval_s")
    payload.remove("endpoint")
    payload.remove("endpoint_tolerance_s")
    payload.remove("geo_policy")
    var inputs = self.core.inputs
    if type(inputs["open"]) != "bool" || type(inputs["close"]) != "bool" || type(inputs["warning"]) != "bool" || type(inputs["light"]) != "bool" || (inputs["open"] && inputs["close"])
      self.publish_availability(false)
      return
    end
    payload["mot_auf"] = inputs["open"] == nil ? "unavailable" : inputs["open"] ? "ON" : "OFF"
    payload["mot_zu"] = inputs["close"] == nil ? "unavailable" : inputs["close"] ? "ON" : "OFF"
    payload["warn"] = inputs["warning"] == nil ? "unavailable" : inputs["warning"] ? "ON" : "OFF"
    payload["aktiv"] = self.core.state == "OPEN" || self.core.state == "CLOSE" ? "ON" : "OFF"
    tasmota.publish(self.mqtt_prefix() + "/tor_status", json.dump(payload), false)
    self.publish_availability(true)
  end
end

tor_countdown = TorController()

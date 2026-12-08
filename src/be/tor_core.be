class TorCore
  var mode
  var inputs
  var state
  var remaining_ms
  var open_ms
  var close_ms
  var done_ms
  var done_elapsed
  var position
  var run_start_position
  var run_duration
  var last_ms
  var error
  var tolerance_ms
  var run_start_ms
  var observed_idle
  var can_estimate
  var endpoint

  def init(open_ms, close_ms, done_ms, tolerance_ms)
    self.open_ms = open_ms
    self.close_ms = close_ms
    self.done_ms = done_ms
    self.mode = "offline"
    self.inputs = {"open": nil, "close": nil, "warning": nil, "light": nil}
    self.state = "IDLE"
    self.remaining_ms = 0
    self.done_elapsed = 0
    self.position = nil
    self.run_start_position = 0
    self.run_duration = 0
    self.last_ms = nil
    self.error = ""
    self.tolerance_ms = tolerance_ms
    self.run_start_ms = nil
    self.observed_idle = false
    self.can_estimate = false
    self.endpoint = "unknown"
  end

  def set_mode(mode)
    if mode != "offline" && mode != "simulation_manual" && mode != "simulation_auto" && mode != "real_live"
      return false
    end
    self.mode = mode
    self.state = "IDLE"
    self.remaining_ms = 0
    self.done_elapsed = 0
    self.last_ms = nil
    self.error = ""
    self.run_start_ms = nil
    self.observed_idle = false
    self.can_estimate = false
    self.endpoint = "unknown"
    self.position = nil
    if mode == "simulation_auto"
      self.position = 0
      self.inputs = {"open": false, "close": false, "warning": false, "light": false}
    elif mode == "simulation_manual"
      self.inputs = {"open": false, "close": false, "warning": false, "light": false}
    else
      self.inputs = {"open": nil, "close": nil, "warning": nil, "light": nil}
    end
    return true
  end

  def set_input(name, value, now_ms)
    if self.mode != "simulation_manual" || !self.inputs.contains(name) || type(value) != "bool"
      return false
    end
    self.inputs[name] = value
    self.update_sensors(now_ms)
    return true
  end

  def update_sensors(now_ms)
    if self.mode != "real_live" && self.mode != "simulation_manual" return end
    var opening = self.inputs["open"]
    var closing = self.inputs["close"]
    if type(opening) != "bool" || type(closing) != "bool"
      self.state = "ERROR"
      self.remaining_ms = 0
      self.error = "Motorsignal nicht verfuegbar"
      self.endpoint = "unknown"
      self.can_estimate = false
      self.observed_idle = false
    elif opening && closing
      self.state = "ERROR"
      self.remaining_ms = 0
      self.error = "Widerspruechliche Motorsignale"
      self.endpoint = "unknown"
      self.can_estimate = false
      self.observed_idle = false
    elif !opening && !closing
      if self.mode == "real_live" && (self.state == "OPEN" || self.state == "CLOSE") && self.can_estimate && self.run_start_ms != nil
        var elapsed = (now_ms - self.run_start_ms) & 0x7fffffff
        var duration = self.state == "OPEN" ? self.open_ms : self.close_ms
        if elapsed >= duration - self.tolerance_ms && elapsed <= duration + self.tolerance_ms
          self.endpoint = self.state == "OPEN" ? "open" : "closed"
        end
      end
      self.state = "IDLE"
      self.remaining_ms = 0
      self.error = ""
      self.run_start_ms = nil
      self.can_estimate = false
      self.observed_idle = true
    elif self.state != "ERROR"
      var desired = opening ? "OPEN" : "CLOSE"
      if self.state != desired
        self.can_estimate = self.mode == "real_live" && self.observed_idle
        self.observed_idle = false
        self.run_start_ms = now_ms
        self.endpoint = "unknown"
        self.state = desired
        self.remaining_ms = opening ? self.open_ms : self.close_ms
        self.last_ms = now_ms
      end
    end
  end

  def action(action)
    if self.mode != "simulation_auto" return false end
    if action == "stop"
      self.inputs["open"] = false
      self.inputs["close"] = false
      self.inputs["warning"] = false
      self.state = "IDLE"
      self.remaining_ms = 0
      return true
    end
    if action != "open" && action != "close" return false end
    var distance = action == "open" ? 10000 - self.position : self.position
    if distance == 0 return false end
    self.run_start_position = self.position
    self.run_duration = (distance * (action == "open" ? self.open_ms : self.close_ms) + 9999) / 10000
    self.remaining_ms = self.run_duration
    self.inputs["open"] = action == "open"
    self.inputs["close"] = action == "close"
    self.inputs["warning"] = true
    self.state = action == "open" ? "OPEN" : "CLOSE"
    self.last_ms = nil
    self.error = ""
    return true
  end

  def tick(now_ms)
    if self.last_ms == nil
      self.last_ms = now_ms
      return
    end
    var elapsed = (now_ms - self.last_ms) & 0x7fffffff
    self.last_ms = now_ms
    if self.state == "DONE"
      self.done_elapsed += elapsed
      if self.done_elapsed >= self.done_ms
        self.state = "IDLE"
        self.done_elapsed = 0
      end
      return
    end
    if self.state != "OPEN" && self.state != "CLOSE" return end
    self.remaining_ms -= elapsed
    if self.remaining_ms < 0 self.remaining_ms = 0 end
    if self.mode == "simulation_auto"
      var travelled = self.run_duration - self.remaining_ms
      var target = self.state == "OPEN" ? 10000 : 0
      var distance = target - self.run_start_position
      self.position = self.run_start_position + (distance * travelled) / self.run_duration
      if self.remaining_ms == 0
        self.position = target
        self.inputs["open"] = false
        self.inputs["close"] = false
        self.inputs["warning"] = false
        self.state = "DONE"
        self.done_elapsed = 0
      end
    elif self.mode == "real_live" && self.run_start_ms != nil && ((now_ms - self.run_start_ms) & 0x7fffffff) > (self.state == "OPEN" ? self.open_ms : self.close_ms) + self.tolerance_ms
      self.state = "ERROR"
      self.error = "Laufzeit abgelaufen; Endlage nicht bestaetigt"
      self.endpoint = "unknown"
      self.can_estimate = false
    elif self.mode == "simulation_manual" && self.remaining_ms == 0
      self.state = "ERROR"
      self.error = "Laufzeit abgelaufen; Endlage nicht bestaetigt"
    end
  end
end

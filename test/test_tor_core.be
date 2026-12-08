TorCore = nil
compile("tor_core.be", "file")()

var tor = TorCore(20000, 30000, 2000, 2000)
assert(tor.mode == "offline" && tor.inputs["open"] == nil)
assert(!tor.action("open"))
assert(!tor.set_mode("invalid") && tor.mode == "offline")
assert(tor.set_mode("simulation_manual"))
assert(!tor.action("open"))
assert(tor.set_input("open", true, 100))
assert(tor.state == "OPEN" && tor.remaining_ms == 20000)
tor.tick(100)
tor.tick(1100)
assert(tor.remaining_ms == 19000)
assert(tor.set_input("close", true, 1100))
assert(tor.state == "ERROR" && tor.remaining_ms == 0)
assert(tor.set_input("open", false, 1100))
assert(tor.state == "ERROR")
assert(tor.set_input("close", false, 1100))
assert(tor.state == "IDLE")
assert(tor.set_input("close", true, 1200))
tor.tick(1200)
tor.tick(31200)
assert(tor.state == "ERROR")

assert(tor.set_mode("simulation_auto"))
assert(tor.position == 0 && !tor.action("close"))
assert(tor.action("open"))
tor.tick(1000)
tor.tick(11000)
assert(tor.position == 5000 && tor.remaining_ms == 10000)
assert(tor.action("stop") && tor.position == 5000)
assert(tor.action("close") && tor.remaining_ms == 15000)
tor.tick(12000)
tor.tick(19500)
assert(tor.position == 2500 && tor.remaining_ms == 7500)
assert(tor.action("open") && tor.remaining_ms == 15000)
tor.tick(20000)
tor.tick(35000)
assert(tor.position == 10000 && tor.state == "DONE")
tor.tick(37000)
assert(tor.state == "IDLE")

assert(tor.set_mode("real_live"))
tor.update_sensors(0)
assert(tor.state == "ERROR" && tor.inputs["open"] == nil)
tor.inputs = {"open": false, "close": false, "warning": nil, "light": nil}
tor.update_sensors(0)
assert(tor.state == "IDLE")
tor.inputs["open"] = true
tor.update_sensors(1000)
assert(tor.state == "OPEN")
tor.tick(1000)
tor.tick(23001)
assert(tor.state == "ERROR")

def real_run(elapsed, first_active)
  var gate = TorCore(20000, 30000, 2000, 2000)
  gate.set_mode("real_live")
  gate.inputs = {"open": first_active, "close": false}
  gate.update_sensors(0)
  if !first_active
    gate.inputs["open"] = true
    gate.update_sensors(100)
  end
  gate.tick(100)
  gate.inputs["open"] = false
  gate.update_sensors(100 + elapsed)
  return gate
end
assert(real_run(17999, false).endpoint == "unknown")
assert(real_run(18000, false).endpoint == "open")
assert(real_run(22000, false).endpoint == "open")
assert(real_run(22001, false).endpoint == "unknown")
assert(real_run(20000, true).endpoint == "unknown")
var reverse = TorCore(20000, 30000, 2000, 2000)
reverse.set_mode("real_live")
reverse.inputs = {"open": false, "close": false}
reverse.update_sensors(0)
reverse.inputs["open"] = true
reverse.update_sensors(100)
reverse.inputs["open"] = false
reverse.inputs["close"] = true
reverse.update_sensors(1000)
reverse.inputs["close"] = false
reverse.update_sensors(31000)
assert(reverse.endpoint == "unknown")
var overrun = TorCore(20000, 30000, 2000, 2000)
overrun.set_mode("real_live")
overrun.inputs = {"open": false, "close": false}
overrun.update_sensors(0)
overrun.inputs["open"] = true
overrun.update_sensors(100)
overrun.tick(22100)
assert(overrun.state == "OPEN" && overrun.remaining_ms == 0)
overrun.tick(22101)
assert(overrun.state == "ERROR" && overrun.endpoint == "unknown")
overrun.inputs["open"] = false
overrun.update_sensors(22200)
assert(overrun.state == "IDLE" && overrun.endpoint == "unknown")
var interrupted = TorCore(20000, 30000, 2000, 2000)
interrupted.set_mode("real_live")
interrupted.inputs = {"open": false, "close": false}
interrupted.update_sensors(0)
interrupted.inputs["close"] = true
interrupted.update_sensors(100)
interrupted.can_estimate = false
interrupted.inputs["close"] = false
interrupted.update_sensors(30100)
assert(interrupted.endpoint == "unknown")
interrupted.inputs["close"] = true
interrupted.update_sensors(40000)
interrupted.inputs["close"] = false
interrupted.update_sensors(68000)
assert(interrupted.endpoint == "closed")
print("TorCore tests passed")

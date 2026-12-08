import json
import webserver

class TorStatus
  def init()
    tasmota.add_driver(self)
    if tasmota.is_network_up() self.web_add_handler() end
  end

  def web_add_handler()
    webserver.on("/tor159/status", def() self.status() end, webserver.HTTP_GET)
  end

  def status()
    if !webserver.check_privileged_access() return end
    var snapshot = tor_countdown.status()
    webserver.content_open(200, "application/json")
    webserver.content_send(json.dump({"inputs": snapshot["inputs"], "mode": snapshot["mode"], "source": snapshot["source"]}))
    webserver.content_close()
  end
end

tor_status = TorStatus()

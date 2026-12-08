import webserver
import json

class TorWeb
  def init()
    tasmota.add_driver(self)
    if tasmota.is_network_up() self.web_add_handler() end
  end

  def web_add_handler()
    webserver.on("/tor159/", def() self.page() end, webserver.HTTP_GET)
    webserver.on("/tor159/simulation", def() self.simulation_page() end, webserver.HTTP_GET)
    webserver.on("/tor159/action", def() self.action() end, webserver.HTTP_POST)
    webserver.on("/tor159/manifest.webmanifest", def() self.send_file("/tor/manifest.webmanifest", "application/manifest+json") end, webserver.HTTP_GET)
  end

  def web_add_main_button()
    webserver.content_send("<p><a href='/tor159/'><button>Torsteuerung</button></a></p>")
    webserver.content_send("<p><a href='/tor159/simulation'><button>Simulation</button></a></p>")
  end

  def send_page(filename)
    self.send_file(filename, "text/html; charset=utf-8")
  end

  def send_file(filename, mime)
    if !webserver.check_privileged_access() return end
    var file = open(filename, "r")
    webserver.content_open(200, mime)
    while true
      var chunk = file.read(512)
      if size(chunk) == 0 break end
      webserver.content_send(chunk)
    end
    file.close()
    webserver.content_close()
  end

  def page()
    self.send_page("/tor/index.html")
  end

  def simulation_page()
    if !webserver.check_privileged_access() return end
    var entry = tor_countdown.setup_proxy_entry(webserver.header("Authorization"))
    if entry != "" print("[Tor] Setup-Freigabezeile (Proxy): " + entry) end
    if !tor_countdown.require_setup_access(false) return end
    self.send_page("/tor/simulation.html")
  end

  def action()
    if !webserver.check_privileged_access() return end
    if webserver.arg("preview") == "1" && !tor_countdown.require_setup_access(true) return end
    var seen = {}
    var index = 0
    while index < webserver.arg_size()
      var key = webserver.arg_name(index)
      if seen.contains(key)
        self.response(400, "Doppelte Formularfelder nicht erlaubt")
        return
      end
      seen[key] = true
      index += 1
    end
    if webserver.arg("preview") == "1" && webserver.arg("mode") != "simulation_auto"
      tor_countdown.record_event("rejected", webserver.arg("action"), "", "Vorschau nur in automatischer Simulation steuerbar")
      self.response(409, "Vorschau nur in automatischer Simulation steuerbar")
      return
    end
    if tor_countdown.core.mode == "real_live" && webserver.arg("action") != "stop" && webserver.arg("config_token") != tor_countdown.config_token
      tor_countdown.record_event("rejected", webserver.arg("action"), "", "Konfiguration geaendert; Status aktualisieren")
      self.response(409, "Konfiguration geaendert; Status aktualisieren")
      return
    end
    if tor_countdown.core.mode == "real_live" && webserver.arg("action") != "stop" && !tor_countdown.location_allowed(webserver.header("Host"), webserver.arg("client_latitude_e6"), webserver.arg("client_longitude_e6"))
      tor_countdown.record_event("rejected", webserver.arg("action"), "", "Standort ausserhalb oder nicht verfuegbar")
      self.response(403, "Standort ausserhalb oder nicht verfuegbar")
      return
    end
    var error = tor_countdown.command(webserver.arg("action"), webserver.arg("mode"), webserver.arg("mode_token"))
    if error != "" tor_countdown.record_event("rejected", webserver.arg("action"), "", error) end
    self.response(error == "" ? 200 : 409, error == "" ? "Befehl angenommen" : error)
  end

  def response(status, message)
    webserver.content_open(status, "application/json")
    webserver.content_send(json.dump({"ok":status == 200, "message":message}))
    webserver.content_close()
  end
end

tor_web = TorWeb()

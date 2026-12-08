print("[Tor] Lade Module")

for filename : ["/tor/tor_core.be", "/tor/tor_countdown.be", "/tor/tor.be", "/tor/status.be"]
  try
    load(filename)
    print("[Tor] Geladen: " + filename)
  except .. as error, message
    print("[Tor] Fehler beim Laden von " + filename + ": " + str(error) + " - " + str(message))
  end
end

# Offene Punkte

Stand: 08.12.2026. Die Torsteuerung ist ein Prototyp und nicht für den
realen Torbetrieb freigegeben. Den Antrieb physisch getrennt lassen.

## Sicherheit und Stabilität

- [ ] Berry-Speicherfehler untersuchen und beheben: Am 08.12.2026 traten
  wiederholt `MEMORY ALLOCATION FAILED` bei Statusabfragen auf. Ursache,
  Speicherverbrauch und Verhalten unter längerem Betrieb prüfen.
- [ ] Den gespeicherten `InstrFetchProhibited` untersuchen und das
  Neustart- und Relaisverhalten fachkundig prüfen.
- [ ] STOPP-Verhalten verbessern: Ein vorgemerkter STOPP kann bei einer
  unbeantworteten Anfrage unbegrenzt warten; bei fehlendem Status oder
  Mapping-Fehler ist Software-STOPP gesperrt. Die Lösung darf keinen
  verspäteten Fahrbefehl nach STOPP auslösen und ersetzt keinen Not-Halt.
- [ ] Verzögerung zwischen UI-Aktion und Relais messen und deren Ursache
  eingrenzen, auch über HTTPS/Proxy. Die GPS-Änderung ist dafür noch nicht
  auf dem tatsächlichen Zugriffsweg geprüft.

## Funktionen und Oberfläche

- [ ] **Versionsprüfung Browser/Backend:** Versionsabweichungen erkennen
  und die Browserseite automatisch neu laden, damit zusammenpassende
  Versionen verwendet werden. Cache, Service Worker und PWA berücksichtigen;
  Reload-Schleifen vermeiden und das sichere Verhalten während einer Fahrt
  oder eines laufenden Befehls vor der Umsetzung festlegen.
- [ ] **Optische Optimierungen:** Gestaltung und mobile Darstellung der
  Torsteuerung und Konfigurationsseite verbessern; konkrete Änderungen und
  Prioritäten noch festlegen.

## Integration und Validierung

- [ ] HTTPS-/Proxy-Zugriff, Authentifizierung und Netzwerkabschottung
  Ende zu Ende prüfen; direkte Tasmota- und MQTT-Steuerwege berücksichtigen.
- [ ] GPS-Aktualisierung, Toleranzprüfung und Verhalten bei veralteter
  Position auf dem tatsächlich verwendeten Mobilgerät testen.
- [ ] Android-PWA-Installation und Cache-/Service-Worker-Verhalten auf
  einem echten Gerät prüfen.
- [ ] MQTT- und Home-Assistant-Integration am Broker prüfen; Auswirkungen
  simulierter Werte auf gemeinsame Topics und Automationen berücksichtigen.
- [ ] Verhalten bei extern gestarteter Fahrt und die begrenzte
  Ereignishistorie prüfen: Im Ruhezustand wird eine Fahrt möglicherweise
  erst bei der nächsten Statusabfrage sichtbar.

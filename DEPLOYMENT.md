# Deployment über Tasmota-Manager MCP

**Stand 09.12.2026, Slider-Layout:** Nur `src/web/index.html` wurde auf
Gerät 101 übertragen; die vorherige Datei wurde gesichert. UFS-Rücklesen
und HTTP-Ausgabe stimmten byteweise mit der lokalen Datei überein. Nach einem
kurzen Verbindungstimeout vor dem Upload war das Gerät wieder erreichbar.
Es gab keinen Neustart und keine Fahr- oder Relaisbefehle. Die Steuerung
meldete `simulation_auto`, `IDLE`, Radius 10 m und drei Relais `OFF`.
Darstellung und Bedienung über den tatsächlichen HTTPS-Proxy wurden nicht
geprüft; Antrieb getrennt lassen.

**Stand 09.12.2026, Meter-Radius deployt:** Nach Angabe des Nutzers sind die
Neustarts geklärt; Einzelheiten wurden nicht mitgeteilt. Controller und beide
Oberflächen wurden auf Gerät 101 übertragen und nach vollständigem ESP-Neustart
byteweise rückgelesen. Die HTTP-Ausgabe beider Seiten stimmt mit den lokalen
Dateien überein. Das Gerät meldete `simulation_auto`, `IDLE`, Radius 1 m und
drei Relais `OFF`. Die direkte Radiusprüfung auf dem ESP akzeptierte den
Mittelpunkt und ca. 0,89 m Abstand und lehnte ca. 1,11 m ab. Es wurden keine
Fahr- oder Relaisbefehle ausgeführt. Bootdatei, Konfiguration, GPIO-Freigabe
und Zugangsliste waren unmittelbar nach dem Deployment unverändert. Bei einer
späteren Kontrolle war `tor.conf` verändert und das Gerät meldete 10 m Radius;
die Änderung wurde nicht zurückgesetzt. GPS über HTTPS und Real Live wurden
nicht geprüft; Antrieb getrennt lassen.

**Stand 09.12.2026, erster Meter-Radius-Versuch abgebrochen:** Beim Gerätetest lieferte
`math.sin` nahe null ungenaue Werte, sodass die Radiusprüfung falsche
Ergebnisse zeigte. Die drei betroffenen Dateien wurden aus der Sicherung
wiederhergestellt und nach ESP-Neustart byteweise geprüft. Die korrigierte
Berechnung war damals nur lokal getestet. Während weiterer Testversuche stieg der
Neustartzähler von 59 auf 63; `StatusSTK` meldete `DebugException`. Die
Ursache war zu diesem Zeitpunkt nicht geklärt. Zuletzt meldete die Steuerung `simulation_auto`,
`IDLE` und alle drei Relais `OFF`. Bootdatei, Konfiguration, GPIO-Freigabe
und Zugangsliste stimmten mit der Sicherung überein.

**Stand 09.12.2026, Timeout-Seite:** Nur `src/web/index.html` wurde auf
Gerät 101 nach `/tor/index.html` übertragen; die vorherige Gerätedatei wurde
vorher gesichert und mit dem UFS-Inhalt verglichen. Upload und HTTP-Ausgabe
wurden byteweise überprüft. Der Manager konnte sein lokales Quellverzeichnis
nicht lesen; für den Upload wurde daher der lokale Tasmota-Client verwendet.
Es gab keinen Neustart und keine Tor- oder Relaisbefehle. Anschließend meldete
die Steuerung `real_live`, `IDLE`, ohne Mapping-Fehler. GPS-Watch und
Pull-to-Refresh über den tatsächlichen HTTPS-Proxy wurden nicht getestet.
Antrieb physisch getrennt lassen; Real Live ist nicht freigegeben.

**Stand 08.12.2026, GPS-Aktualisierung:** Controller und beide Webseiten
wurden auf Gerät 101 übertragen und byteweise rückgelesen. Der Controller
wurde im Wartungsmodus auf dem Gerät kompiliert; der ursprüngliche
Bootloader wurde wiederhergestellt. Nach Berry-Neustart meldete die
Steuerung `real_live`, `IDLE`, MQTT der Tor-Anwendung `off`, drei Relais
`OFF` und das GPS-Standardintervall von 15 Sekunden. Konfiguration und
Zugangsliste blieben unverändert. Es wurden keine Fahrbefehle oder
Relaisaktionen ausgeführt; GPS über HTTPS/Proxy und die tatsächliche
Relaislatenz bleiben ungeprüft. Der Antrieb bleibt getrennt.

**Stand 08.12.2026:** Adaptives Status-Polling und das manuelle
Aktualisierungssymbol wurden auf Gerät 101 übertragen. Der Controller wurde
im Wartungsmodus auf dem Gerät kompiliert; alle drei Dateien wurden
rückgelesen. Nach dem Berry-Neustart startete `simulation_auto`, MQTT der
Tor-Anwendung war `off` und alle drei Relais meldeten `OFF`. Der
unveränderte Status lieferte HTTP 200 mit einem Marker von 82 Bytes. Eine
simulierte Fahrt lieferte den Teilstatus mit 351 Bytes und wurde wieder
gestoppt; keine realen Relaisaktionen durchgeführt. Bootloader,
Konfiguration und Zugangsliste blieben unverändert. Der Service Worker der
tatsächlich genutzten Domain und sein Cache sind separat zu prüfen.

Ein altes Gerät mit der neuen Oberfläche liefert keine Anfragekennung; die
Oberfläche sperrt dann die Bedienung. Vor einem späteren Deployment
Gerätekompilierung und Speicherbedarf prüfen, den Antrieb physisch trennen
und den Neustart beaufsichtigen.

**Stand 08.12.2026:** Präzisere GEO-Eingabe, automatischer Simulationsstart,
mobile Darstellung, zweizeilige Countdown-Anzeige und PWA-Manifest wurden
auf Gerät 101 übertragen und rückgelesen. Beide geänderten Berry-Dateien
wurden auf dem Gerät im Wartungsmodus kompiliert. Nach Berry-Neustart startete
die Steuerung mit gespeicherter GPIO-Freigabe in `real_live`, `IDLE`; MQTT der
Tor-Anwendung war `off` und alle drei Relais meldeten `OFF`. Bootdatei,
Konfiguration und Zugangsliste blieben unverändert. Keine Fahrbefehle oder
Relaisaktionen durchgeführt. Die Android-Installation und
HTTPS-Proxy-Weiterleitung wurden nicht getestet. Der Antrieb bleibt getrennt.

**Stand 07.12.2026:** Schieberegler, Countdown-STOPP, Fahrfarben und
GEO-Distanz sowie die Ausgabe der Proxy-Freigabezeile wurden auf Gerät 101
übertragen. Beide Berry-Dateien wurden auf dem Gerät kompiliert und alle
drei Dateien nach dem Upload rückgelesen. Nach Berry-Neustart wurden
`offline`, `IDLE`, MQTT der Tor-Anwendung `off` und drei Relais `OFF` lesend
bestätigt. Die ausgelieferte Hauptseite stimmt byteweise mit der lokalen
Datei überein; Setup wurde direkt ohne Identität abgewiesen und mit einer
vorhandenen Freigabe geöffnet. Die NPM-Basic-Auth-Vorlage wurde nicht
eingerichtet oder Ende-zu-Ende getestet. Der direkte Gerätezugriff war vom
Deployment-Rechner aus möglich; eine Beschränkung auf den Proxy ist damit
nicht belegt. Keine Realfahrten oder Relaisaktionen durchgeführt.

**Stand 07.12.2026:** Der Controller für die automatische Real-Live-Wiederaufnahme
und die Modusseite wurden auf Gerät 101 übertragen und rückgelesen. Der
Controller wurde auf dem Gerät kompiliert und nach beaufsichtigtem
Berry-Neustart geladen. Ohne gespeicherte GPIO-Freigabe blieb die Steuerung
wie vorgesehen `offline`; MQTT der Tor-Anwendung war `off` und alle drei
Relais meldeten `OFF`. Die Gerätekonfiguration blieb unverändert.

Vor der ersten automatischen Wiederaufnahme muss Real Live manuell aktiviert
werden, damit die GPIO-Freigabe gespeichert wird. Die automatische
Wiederaufnahme selbst wurde auf dem Gerät nicht getestet. Der frühere
`InstrFetchProhibited`, die tatsächliche Verdrahtung und der mTLS-Proxy
bleiben ungeklärt beziehungsweise ungeprüft. Der Antrieb bleibt getrennt.
Die Grenzen der Speicherung stehen in der [Projektübersicht](./README.md).

**Stand 07.12.2026:** Die MQTT-Konfiguration wurde auf dem Gerät übertragen
und nach einem Berry-Neustart lesend geprüft. Standardmäßig ist MQTT für die
Tor-Anwendung `off`; die gespeicherte Gerätekonfiguration blieb unverändert.
Die Veröffentlichung von Simulationswerten auf denselben MQTT-Topics wurde
ebenfalls übertragen; sie wurde bisher nur lokal mit Stubs, nicht mit dem
Broker oder Home Assistant getestet. Bei aktiviertem MQTT können simulierte
Werte bestehende Automationen auslösen.

**Stand 07.12.2026, 12:15:** Zugangsschutz und lesende Relaisanzeige wurden
auf Gerät 101 übertragen und nach Berry-Neustart geladen. Ohne Zugangsliste
werden die Simulationsseite und Setup-APIs mit HTTP 403 abgewiesen; dies
wurde geprüft. `/setup_access.conf` war nicht vorhanden, der erlaubte Zugriff
über den Proxy wurde daher nicht getestet. Zugangsliste und Proxy-Abschottung
gemäß [README](./README.md) und [Nginx](./nginx.md) einrichten und testen.
Der Stand war `simulation_auto`, `IDLE`, MQTT `off`, alle drei Relais `OFF`.

**Prototyp:** Vor einem Neustart oder Deployment die ungeklärte Ursache des
`InstrFetchProhibited` untersuchen und das Neustart- und Relaisverhalten
fachkundig prüfen. Antrieb getrennt lassen; Real Live nicht verwenden.
Direkte Tasmota-Befehle, MQTT, Regeln und andere Treiber können die
Anwendungssperre umgehen.

## Lokale Dateien und Geräteziele

Das lokale Berry-Quellverzeichnis des Tasmota Managers muss die unten
aufgeführten relativen Pfade bereitstellen; ggf. sein konfiguriertes
Quellverzeichnis auf die Projektwurzel setzen. Mit `ufs_mkdir` `/tor` auf dem
Gerät anlegen, sofern nötig, und mit `ufs_upload` übertragen:

| Lokal ab Projektwurzel | Gerät |
| --- | --- |
| `src/be/tor_core.be` | `/tor/tor_core.be` |
| `src/be/tor_countdown.be` | `/tor/tor_countdown.be` |
| `src/be/tor.be` | `/tor/tor.be` |
| `src/be/status.be` | `/tor/status.be` |
| `src/web/index.html` | `/tor/index.html` |
| `src/web/manifest.webmanifest` | `/tor/manifest.webmanifest` |
| `src/web/simulation.html` | `/tor/simulation.html` |
| `src/be/autoexec.be` | `/autoexec.be` |

Bestehende Dateien vor Überschreiben sichern; der MCP verlangt dafür
`confirm_overwrite=true` und prüft Uploads durch Rücklesen. Bootloader erst
nach erfolgreicher Übertragung aller anderen Dateien hochladen. Bei Bedarf
den Manager neu konfigurieren, falls er nur Dateien aus einem bestimmten
Quellverzeichnis hochlädt.

Nach Klärung des Neustartfehlers und separater Freigabe den Neustart planen
und Konsolenmeldungen kontrollieren. `/tor159/`, `/tor159/simulation`,
`/tor159/status` und `/tor159/status.json` sind lesende Endpunkte.
Simulationen und Sperren ausschließlich mit getrenntem Antrieb prüfen.
`POST /tor159/action` kann im Real-Live-Modus Relais schalten.

`/tor.conf` ist eine lokale Gerätekonfiguration und gehört nicht ins
Repository. `/tor_mapping.conf` und gegebenenfalls
`.tmp`/`.old` sind gerätelokale Dateien und gehören nicht ins Repository.
MQTT-Reconnect,
Browser-End-to-End, Netzwerkisolation und tatsächlicher mTLS-Zugriff sind
gesondert zu prüfen. Das eigene Availability-Topic ist kein echtes LWT.

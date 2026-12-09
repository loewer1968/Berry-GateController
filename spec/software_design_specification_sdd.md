# Software Design Specification (SDD): Torlauf-Countdown, MQTT Discovery, `tor.conf` & Test-Mockup

> **Auf Gerät 101 deployt:** Gespeicherte Simulationsmodi werden
> beim Neustart wiederhergestellt, sofern keine Konfigurations- oder
> GPIO-Fehlerverriegelung vorliegt. Real Live behält seine bestehenden
> Freigabeprüfungen. Vollständige GEO-Eingaben werden zusätzlich als Text
> gespeichert; die Standortprüfung vergleicht Mikrograd-Koordinaten mit einem
> Radius in Metern (bei älteren Konfigurationen standardmäßig 1 m). Einzelheiten
> und Grenzen stehen in der [Projektübersicht](../README.md).

> **Deployment 07.12.2026:** Ein gespeichertes `real_live` kann
> nach Neustart bei unveränderter freigegebener GPIO-Zuordnung und
> ausgeschalteten Relais wiederhergestellt werden. Ohne Freigabe wurde der
> Offline-Start auf Gerät 101 geprüft; die automatische Wiederaufnahme nicht.
> Die Fehlerverriegelung und ihre Dateisystemgrenze sind in der
> [Projektübersicht](../README.md) beschrieben.

> **Deployment 07.12.2026:** Sensor- und Relais-GPIOs werden
> über Tasmota-Rollen ermittelt und im Real-Live-Modus überwacht. Bei
> fehlender, mehrdeutiger oder veränderter Zuordnung werden alle Befehle
> einschließlich Software-STOPP gesperrt, ohne den Antrieb physisch zu
> stoppen. Offline-Start ohne Freigabe und GPIO-Zuordnung wurden auf Gerät 101
> lesend geprüft; reale Schaltvorgänge nicht. Die Neustartregel oben ersetzt
> ältere abweichende Aussagen unten. Grenzen und Rollen stehen in der
> [Projektübersicht](../README.md).

> **MQTT-Konfiguration:** `off` ist Standard, `readonly` aktiviert die
> bestehende Veröffentlichung, `readwrite` nimmt vorerst keine Befehle an.
> Gerätekennung und Basis-Topic sind konfigurierbar; MQTT und Home Assistant
> sind nicht am Gerät getestet. Details und Einschränkungen stehen in der
> [Projektübersicht](../README.md#mqtt-und-home-assistant).
> Auch beide Simulationsarten veröffentlichen auf denselben Topics und
> HA-Entitäten wie Real Live; `source` und `mode` kennzeichnen die Herkunft.
> Betroffene Automationen während der Simulation deaktivieren.

> **Stand 06.12.2026:** Die bisherige Version ist auf Gerät 101 übertragen, aber
> **nicht freigegeben.** Beim abschließenden Browsertest startete das Gerät mit
> `InstrFetchProhibited` unerwartet neu; die Ursache ist noch ungeklärt.
> Der Antrieb bleibt physisch getrennt, Real Live darf nicht verwendet werden.
> Der MQTT-Wiederverbindungsfix ist übertragen, aber auf dem Gerät noch
> nicht bezüglich Wiederverbindung validiert.
> Die folgenden Ergänzungen sind für die Änderungen maßgeblich und ersetzen
> bei Widersprüchen die bisherigen Abschnitte darunter. Der ältere Berry-Code
> ist ein historischer Entwurf, keine validierte Referenzimplementierung.
> Der reale Torbetrieb ist nicht freigegeben.

> **Neue Oberflächenänderung:** Die getrennten Seiten, Browser-Audio und die
> vorbereitete Proxy-Schnittstelle wurden auf Gerät 101 übertragen; die Seiten
> und der Offline-Status wurden lesend geprüft. Ein echter Browser- und
> Audio-End-to-End-Test auf dem Gerät steht noch aus. Der HTTPS-Proxy ist
> nicht eingerichtet; Client-IP und Standort können daher im aktuellen
> HTTP-Betrieb nicht zuverlässig angezeigt werden.
>
> **Deployment 06.12.2026:** Gerätestandards und Browser-Cookies für Ton und
> Standort, der gemeinsame Fünf-Ereignis-Verlauf und die untere Sperrmeldung
> sind auf Gerät 101 übertragen. Dateien wurden rückgelesen, Module geladen
> und die Seiten sowie der Status lesend geprüft. Der gespeicherte Startmodus
> `simulation_auto` blieb erhalten; alle drei Relais waren nach der Aktivierung
> aus. Die Stabilitäts- und Browser-End-to-End-Prüfung am Gerät bleibt offen.
>
> **Deployment:** Farbanzeige, Gerätezeit im Verlauf, Audio-Umschalter und
> konfigurierbare Endlagenschätzung sind auf Gerät 101 übertragen. Die Module
> wurden kompiliert und geladen, die Dateien rückgelesen sowie Seiten und
> Status lesend geprüft. Ein Gerätetest der neuen Funktionen und Real Live
> stehen aus.

## Deployment: GPIO, Tor159-Pfade und Standortregel

**Deployment 06.12.2026:** Die Geo-Ausnahme verwendet ausschließlich eine
semikolongetrennte Liste exakter interner Host-Header, nicht mehr die
Client-IP. Berry prüft den Host bzw. die Standortkoordinaten vor einem
Real-Live-Fahrbefehl. Die Fußzeile zeigt Host und Bearer-Inhalt ohne Präfix.
Host und Browser-GPS sind manipulierbar; mTLS und Netzisolation bleiben
notwendig. Ein Host allein ist keine Authentifizierung. Die bisherige
Client-IP-Regel in den historischen Abschnitten unten ist damit überholt.
Eine lokale Geräteinstallation hat einen internen Host gespeichert. Die
Auswertung wurde ohne Relaisaktion geprüft; der Zugriff über den tatsächlichen
NPM mit Client-Zertifikat ist noch nicht geprüft.

Statt separater `client-info`-Calls ergänzt Berry den vorhandenen Statusabruf
um Host, Bearer-Inhalt und verfügbare maskierte Request-Header.
Die Simulationsseite zeigt die
Header; mTLS wird in NPM geprüft, nicht in Berry. `Host` und `Authorization`
wurden auf Gerät 101 lesend bestätigt. Einrichtung und Einschränkungen stehen im
[Nginx-Setup](../nginx.md).

Die Geräteänderungen wurden am 06.12.2026 übertragen und lesend geprüft;
Das frühere optionale Gateway liegt im lokalen Archiv; Netzwerkisolation ist
nicht nachgewiesen.
GPIO4 ist Motor ZU (`Switch3`), GPIO14 Zugangsbeleuchtung
(`Switch2`); GPIO32 Motor AUF (`Switch4`) und GPIO15 Warnlicht (`Switch1`)
bleiben unverändert. Die Rollen von GPIO4 und GPIO14 wurden auf Gerät 101
lesend bestätigt; die tatsächliche Verdrahtung ist damit nicht bewiesen.

Die Torseite liegt unter `/tor159/`, die Simulations- und Konfigurationsseite
unter `/tor159/simulation`. Weitere Routen sind `/tor159/action`,
`/tor159/status`, `/tor159/status.json`, `/tor159/mode`, `/tor159/sensors`
und `/tor159/config`.
Die alten Tor-Webrouten entfallen nach Deployment; das UFS-Verzeichnis `/tor`
und die Tasmota-Homepage bleiben unverändert.

Lokal speichert die Konfiguration die Referenzkoordinaten als ganzzahlige
Mikrograd, einen Radius in ganzen Metern und interne Hosts in `tor.conf`.
Die Standortwerte und die Hostliste sind standardmäßig leer; ohne gespeicherten
Radius gilt 1 m. Frühere Grad-Toleranzen werden nicht für die Prüfung verwendet.
Im
Real-Live-Modus blockiert Berry Öffnen und Schließen, wenn der Host nicht
gelistet und der vom Browser übermittelte Standort außerhalb des Radius oder
nicht verfügbar ist. Modus- und
Konfigurationstoken werden vor dem Fahrbefehl geprüft. Stopp benötigt keinen
Standort. Browser-GPS ist manipulierbar; Software-Stopp ersetzt keinen
Not-Halt. Einzelheiten und Voraussetzungen: [Nginx-Setup](../nginx.md).

Lokale Berry-, Gateway- und Browser-Mocktests ersetzen weder eine
Inbetriebnahmeprüfung noch eine Sicherheitsfreigabe. Docker/Nginx, Netzwerk-
isolation und ein NPM-/mTLS-End-to-End-Test sind offen; der ungeklärte
Neustart bleibt bestehen. Nach Deployment waren `simulation_auto`, `IDLE`
und alle drei Relais AUS.

## Änderung: gemeinsame Torseite und Betriebsarten

Die folgenden älteren Änderungsbeschreibungen verwenden teilweise die vor
Tor159 gültigen URLs und GPIO-Zuordnungen. Bei Widersprüchen gilt der
Abschnitt „Deployment: GPIO, Tor159-Pfade und Standortregel“ oben.

### Ziel und aktueller Stand

Die Torsteuerung und der Countdown sollen auf einer gemeinsamen Seite unter
`/tor` erscheinen. Direkt **unter der Zeile mit Öffnen, Schließen und Stopp**
steht der Countdown mit Torposition; Sensorstatus steht auf der
Simulations- und Konfigurationsseite. Eine
separate Simulationsseite dient der Auswahl und Konfiguration der Betriebsart.
Die Torseite hat keine Navigationsbuttons und keine Modusauswahl; eine
Sicherheitskennzeichnung unterscheidet dennoch Simulation und Real Live. Der
Countdown wertet die ausgewählte Sensorquelle aus. Die
GPIO-Beschriftungen für Motor AUF und Licht entsprechen dem Status-Backend.
Die gesamte Funktion ist wegen des unerwarteten Neustarts nicht freigegeben.

### Betriebsarten

Die aktive Betriebsart ist serverseitig verbindlich und auf beiden Seiten
anhand einer Sicherheitskennzeichnung erkennbar. Standard bei fehlender
Konfiguration ist **offline**. Der
Startmodus kann explizit in `/tor.conf` definiert werden. Fehlende, ungültige
oder nicht lesbare Moduswerte dürfen nicht zu realer Ansteuerung führen; der
Fehler wird angezeigt bzw. protokolliert und der wirksame Modus ist offline.
Ein Wechsel auf der Simulationsseite ändert zunächst den aktuellen Modus;
das dauerhafte Speichern des Startmodus erfolgt ausdrücklich und getrennt.

| Modus | Sensorquelle | Verhalten der Torbuttons | Relais |
| --- | --- | --- | --- |
| `offline` | Keine laufende Sensor- oder Simulationsauswertung; Werte als nicht verfügbar kennzeichnen | Öffnen, Schließen und Stopp gesperrt; Fehler bei direkter Anfrage | Keine Schaltbefehle |
| `simulation_manual` | Manuell gesetzte virtuelle Sensorsignale | Torbefehle werden abgelehnt | Keine Schaltbefehle |
| `simulation_auto` | Automatisch erzeugte virtuelle Sensorsignale | Starten/stoppen die simulierte Bewegung | Keine Schaltbefehle |
| `real_live` | Physische Sensoren, sofern verfügbar und geprüft | Vorhandene Befehlsverarbeitung mit Sicherheits- und Pulszeitprüfung | Nur in diesem Modus nach erfolgreicher Prüfung |

**Offline** bedeutet hier: keine Torbewegung, keine Simulation und keine
Ansteuerung oder regelmäßige Auswertung realer Eingänge. Konfigurationsseite,
Moduswechsel und lesbarer Status bleiben verfügbar; eine Statusanzeige darf
keinen stillstehenden oder geschlossenen physischen Zustand behaupten.
Netzwerk- und Tasmota-Grundfunktionen sind davon nicht betroffen.

### Simulationsseite

- `/tor-simulation` zeigt links Simulation und Konfiguration sowie daneben
  die Torsteuerung als iframe in Handygröße; auf schmalen Displays untereinander.
  Die Vorschautasten sind ausschließlich in `simulation_auto` aktiviert.
  Entsprechend markierte Vorschau-Befehle werden zusätzlich serverseitig
  außerhalb dieses Modus abgewiesen. Die reguläre Torseite bleibt separat.
- Der Sensorstatus mit GPIO-Beschriftungen und Fehlermeldungen steht auf der
  Simulations- und Konfigurationsseite; Fehler bleiben auch auf der Torseite
  sichtbar.
- Die Tasmota-Startseite verlinkt auf Torsteuerung und Simulationsseite.
- Auswahl zwischen Offline, Simulation manuell, Simulation automatisch und
  Real Live; aktueller und gespeicherter Startmodus werden unterscheidbar
  angezeigt. Eine fehlerhafte Umstellung muss sichtbar abgelehnt werden.
- **Manuell:** Separate Bedienung für Motor AUF, Motor ZU, Warnlicht und
  Zugangsbeleuchtung. Die virtuellen Signale wirken auf dieselbe
  Countdown-Logik wie die Eingänge im Real-Live-Modus, jedoch niemals auf
  physische Ausgänge. Gegenläufige Motorsignale müssen als Fehler erkennbar
  sein. Fehlende/ungültige Signale sind nicht automatisch „inaktiv“.
- **Automatisch:** Beim Eintritt beginnt die virtuelle Torposition bei
  „geschlossen“; diese Annahme gilt ausschließlich für die Simulation.
  Öffnen und Schließen auf der gemeinsamen Torseite starten die virtuelle
  Bewegung und erzeugen passende virtuelle Motorsignale. Der Countdown folgt
  den konfigurierten Laufzeiten; bei Erreichen der simulierten Endlage endet
  die Bewegung. Stopp unterbricht die Simulation. Angaben zur virtuellen
  Position sind ausdrücklich als simuliert zu kennzeichnen.
- Laufzeiten und weitere bestehende Konfigurationswerte bleiben einstellbar;
  Eingaben werden validiert und nur nach explizitem Speichern persistiert.
- Die Simulation ist serverseitiger gemeinsamer Zustand, nicht nur eine
  Browser-Attrappe: Mehrere Clients sehen dieselbe Betriebsart und dieselben
  simulierten Signale. Ein Seitenwechsel oder Browser-Reload startet oder
  stoppt keine Bewegung.

### Status, Countdown und Sicherheitsgrenzen

- Die gemeinsamen Eingangs- und Countdown-Zustände enthalten die Betriebsart
  und kennzeichnen die Quelle als real, simuliert oder nicht verfügbar.
  Physische Endlagen dürfen ohne geeignete Rückmeldung nicht aus Zeit oder
  Motorsignal als sicher abgeleitet werden. Simulierte Endlagen gelten nur
  innerhalb der automatischen Simulation.
- Nach einem simulierten Stopp bleibt die Zwischenposition erhalten.
  Gegenrichtung ist möglich; die Laufzeit wird proportional zur verbleibenden
  Strecke berechnet. Warnlicht ist während der simulierten Bewegung aktiv,
  Zugangsbeleuchtung bleibt unverändert.
- Countdown und Anzeige verwenden die gerade gültige Sensorquelle. Ein
  widersprüchliches oder nicht verfügbares Signal darf keinen erfolgreichen
  Abschluss vortäuschen. Fehler und Kommunikationsausfall sind sichtbar.
- Das Countdownfeld blinkt beim Öffnen hellgrün und beim Schließen hellblau;
  eine simulierte oder geschätzte offene Endlage erscheint grün, eine
  geschlossene blau. Fehler und unbekannter Status erscheinen rot. Reale
  Endlagen sind ausdrücklich als **geschätzt**, nicht als bestätigt markiert.
  Sie werden nur aus einem beobachteten Motorstart nach zuvor inaktiven
  Signalen und einem Motorstopp innerhalb der Laufzeit ± Toleranz abgeleitet.
  Start bei bereits laufendem Motor, Richtungswechsel ohne Stillstand, Stopp
  durch die Tor-API, ungültige Signale und Motorstopp außerhalb des Fensters
  liefern keine Schätzung. Die Laufzeitüberwachung meldet nach Ablauf des
  oberen Toleranzwerts einen Fehler; sie löst keinen physischen Stopp aus.
  Zeitmessung und GPIO-Abfrage erfolgen ungefähr im 100-ms-Takt.
- Während eines beobachteten Laufs gibt die Torseite ein kurzes Piepen im
  konfigurierten Intervall aus, beim beobachteten Übergang zu `DONE` einen
  mindestens 2000 ms langen Abschlusston. Bei Fehler, Stopp oder Ausfall
  verstummt der Ton. Der Browser kann eine explizite Aktivierung verlangen;
  ein gesperrter oder nicht unterstützter Ton wird angezeigt.
  Browser-Audio ist kein Sicherheits- oder Warnsystem und kann durch
  Hintergrund-Tabs oder Netzwerkausfall aussetzen. Nur automatische
  Simulation erzeugt derzeit einen bestätigten `DONE`-Zustand.
- Der Zustand `DONE` bleibt in Simulation mindestens 2000 ms aktiv, auch
  wenn eine ältere Konfiguration weniger vorgibt. Die simulierte Endlage
  bleibt anschließend sichtbar, bis sie sich ändert.
- Eine kleine Seitenfußzeile zeigt Client-IP und Geo-Position. Die Torposition
  steht im Countdownfeld und wird nicht mit der Geo-Position verwechselt.
  Standort wird nur nach ausdrücklicher Browserfreigabe ermittelt und nicht
  an den Server gesendet; ohne sicheren Kontext oder bei Ablehnung erscheint
  ein Hinweis. Die IP stammt nicht aus dem Hostnamen.
- Unter dem Countdown stehen genau fünf Ereigniszeilen, neueste zuerst;
  ungenutzte Zeilen enthalten „–“. Der gemeinsame, auf fünf Einträge
  begrenzte Verlauf enthält Moduswechsel, angenommene und abgelehnte
  Torbefehle sowie Zustands- und Fehleränderungen. Er liegt nur im
  Gerätespeicher und geht bei einem Berry-Neustart verloren. Simulation und
  reale Motorsignale werden unterscheidbar beschriftet; reale Endlagen werden
  nur als Schätzung angezeigt. Die erste Spalte zeigt die Gerätezeit
  `HH:MM:SS` zum Ereigniszeitpunkt, bei ungültiger Geräteuhr „–“.
  Das Ende der Abschlussanzeige erzeugt keinen zusätzlichen Eintrag.
  Bei Verbindungsausfall bleibt der letzte Verlauf sichtbar und wird als
  nicht aktuell gekennzeichnet.
- Die Sicherheitskennzeichnung und die Meldung „Status nicht verfügbar –
  Torbefehle gesperrt.“ stehen unten vor der Fußzeile. Bei Statusausfall
  sind die Torbuttons gesperrt.
- Die Relais-Sperre wird **auf dem Gerät** vor jedem Schaltbefehl geprüft,
  nicht nur durch deaktivierte Browserbuttons. Auch direkte oder veraltete
  Anfragen an diese Tor-API dürfen sie nicht umgehen. Tasmota-eigene Befehle,
  MQTT, Regeln oder andere Treiber werden durch diese Sperre nicht blockiert
  und müssen unabhängig abgesichert werden. Moduswechsel und
  Befehlsverarbeitung müssen gegen zeitgleiche oder bereits laufende Anfragen
  abgesichert sein.
- Ein Moduswechsel darf keinen realen Befehl auslösen oder als physischer
  Stopp ausgegeben werden. Behandlung einer realen Fahrt bei Wechsel und
  Umgang mit bereits aktiven Relais sind vor Implementierung zu klären.
- Der Software-Stopp ersetzt keinen Not-Halt und keine Sicherheitseinrichtung.
  Die elektrische Prüfung und die Absicherung des Tors bleiben unabhängig
  von dieser Anwendung erforderlich. Privilegierter Zugriff allein ist ohne
  Tasmota-Webpasswort kein Schutz im erreichbaren Netzwerk.

### Konfiguration und Schnittstellen

```json
{
  "device_name": "Torsteuerung GEUNI 24",
  "device_id": "wt32_tor_geuni24",
  "startup_mode": "offline",
  "open_duration_s": 22,
  "close_duration_s": 22,
  "final_tone_ms": 2200,
  "beep_interval_ms": 1000,
  "endpoint_tolerance_s": 2,
  "audio_default": true,
  "geo_default": true
}
```

`startup_mode` darf nur einen der vier Werte aus der Tabelle enthalten. Auch
bei einem bereits vorhandenen `/tor.conf` ohne dieses Feld gilt offline. Bei
ungültiger Konfiguration nicht automatisch überschreiben: Fehler sichtbar
machen und offline bleiben. Die Wiederherstellung von
`real_live` ist im Hinweis am Anfang beschrieben.

`audio_default` und `geo_default` sind geräteweite Boolean-Standardwerte und
stehen bei fehlenden Feldern auf `true`. Sie werden über die Konfigurationsseite
explizit in `/tor.conf` gespeichert; alte Konfigurations-POSTs ohne diese
Felder behalten die bisherigen Werte. Die Auswahl „An“ oder „Aus“ auf der
Simulationsseite überschreibt den jeweiligen Gerätestandard für diesen
Browser durch die Cookies `tor_audio` und `tor_geo` (`on`/`off`, ein Jahr,
`Path=/`, `SameSite=Lax`, bei HTTPS `Secure`). „Gerätestandard“ entfernt das
jeweilige Cookie. Der Browser kann Cookies, Audio oder Standort blockieren;
dies wird angezeigt. Standortfreigabe und HTTPS bleiben erforderlich.
Die Präferenzen und der Verlauf werden nicht über MQTT veröffentlicht.
Der Tonbutton auf der Torseite schaltet die Browserpräferenz um und speichert
sie im selben Cookie; die Browserauswahl auf der Simulationsseite folgt dem
Cookie. Eine Browser-Audiofreigabe kann trotzdem erforderlich sein.

`endpoint_tolerance_s` ist eine ganze Zahl von 0 bis 10 Sekunden und muss
kleiner als beide Laufzeiten sein. Der Standard beträgt 2 Sekunden; bei
älteren Konfigurationen ohne das Feld mit einer Laufzeit von höchstens zwei
Sekunden wird der Standard auf die kürzere Laufzeit minus eine Sekunde
begrenzt. Alte Konfigurations-POSTs ohne das Feld behalten den aktuellen
Wert und werden abgelehnt, falls dieser zu neuen Laufzeiten nicht passt.

`/tor` und der Kompatibilitätspfad `/tor/countdown.html` liefern dieselbe
Oberfläche; `/tor-simulation` liefert die Simulationsseite.
`/tor/status` und `/tor-status.json` liefern den gemeinsamen
Zustand mit Modus und Quelle. POST-Anfragen verwenden Formularfelder und sind
privilegiert: `/tor` für Aktionen, `/tor-mode` für Moduswechsel,
`/tor-sensors` für manuelle Sensoren und `/tor-config` zum Speichern.
Modus-Token verhindern veraltete Befehle und Moduswechsel; zusätzlich verhindert
ein Konfigurations-Token das Überschreiben zwischen zwei Clients. Alte
`/tor-sim`-Aufrufe und Torbefehle ohne Modus-Token werden abgelehnt.

Die Vorschau übermittelt zusätzlich `preview=1`; dieser Parameter schützt die
Vorschau vor versehentlichen echten Befehlen, ist aber keine Zugriffskontrolle.
Der spätere HTTPS-Reverse-Proxy muss unter derselben Origin
`GET /tor-client-info` mit JSON `{"client_ip":"..."}` bereitstellen und die
IP aus der tatsächlich verbundenen Gegenstelle bestimmen; ungeprüfte
Client-Header dürfen dafür nicht vertraut werden. Der Proxy muss ebenso wie
der Gerätezugriff geeignet geschützt werden. Ohne Proxy meldet die Oberfläche
die IP als nicht verfügbar; Proxy-Software und Zertifikat sind noch offen.

Für einen Torbefehl sind `action`, `mode` und `mode_token` aus dem letzten
Status erforderlich. Für Moduswechsel und Sensoränderungen heißen die
Quellmodus-Felder `expected_mode` und `mode_token`; Konfigurationsänderungen
benötigen zusätzlich `config_token`. Fehler werden als HTTP 409 mit
`ok: false` beantwortet. Die Tokens schützen vor veraltetem Zustand, nicht
vor unbefugtem Zugriff.

Die GPIO-Zuordnung wird im Real-Live-Modus etwa einmal pro Sekunde geprüft;
die Eingänge werden anhand der letzten Zuordnung im 100-ms-Hook eingelesen.
Vor realen Fahrbefehlen und beim Verlassen von Real Live wird die Zuordnung
erneut geprüft. Verlassen von Real Live wird bei aktiven bzw. unbekannten
Motorsignalen oder Relais verweigert und löst keinen Stopp aus.

Simulationszustände werden mit `source: simulation` auf denselben MQTT-Topics
und Discovery-Entitäten wie reale Werte veröffentlicht. Im Offline-Modus
werden die Discovery-Entitäten auf Offline gesetzt.
Das eigene Availability-Topic ist **kein echtes Broker-Last-Will** und kann
bei einem unerwarteten Verbindungsabbruch veraltet sein. Home Assistant und
der MQTT-Wiederverbindungsfix sind auf dem Gerät noch nicht validiert.

### Umsetzungs- und Prüfstand

| Schritt | Aufgabe | Ergebnis / Prüfung |
| --- | --- | --- |
| 1 | Reviewpunkte und Sicherheitsverhalten festlegen | Freigegebene Modusübergänge und API-Verträge; kein reales Tor testen |
| 2 | Einen serverseitigen Modus- und Sensorzustand für `tor.be`, `status.be` und `tor_countdown.be` schaffen | Ein gemeinsamer, validierter Zustand; unbekannte Werte bleiben unbekannt |
| 3 | Alle Relaispfade serverseitig auf `real_live` begrenzen; Konfiguration und Startmodus behandeln | Fehlender/ungültiger Modus und direkte Anfragen bleiben gesperrt; bestehende Pulszeitprüfung bleibt erhalten |
| 4 | Manuelle Sensorbedienung und automatische Simulation implementieren | Kein physischer Ausgang in beiden Simulationen; Zustandsübergänge nachvollziehbar |
| 5 | Countdown mit der jeweiligen Sensorquelle verbinden und UI bauen | Countdown und Position direkt unter Buttons; Sensorstatus auf der Simulationsseite |
| 6 | API- und UI-Tests mit isolierten bzw. simulierten Ausgängen, zwei Clients und Neustartfällen | Nachfolgende Abnahmekriterien erfüllen; keine unkontrollierten Relaisbefehle |
| 7 | Über Tasmota-Manager MCP sichern, hochladen und prüfen | Neue Dateien rückgelesen, Module geladen und Seiten lesend geprüft; Stabilitätsprüfung wegen Geräteabsturz offen |

**Abnahmekriterien:**

1. Ohne gültigen konfigurierten Startmodus ist nach Neustart offline aktiv;
   direkte Öffnen-/Schließen-/Stopp-Anfragen schalten keine Relais.
2. Beide Simulationsmodi, auch bei parallelen Clients und Moduswechseln,
   erzeugen keine realen Relaisbefehle. Manuelle Sensoränderungen erscheinen
   im Status und beeinflussen den Countdown gemäß freigegebenem Regelwerk.
3. Auto-Simulation startet geschlossen: Öffnen zählt mit konfigurierter
   Laufzeit bis zur simulierten offenen Endlage, Schließen entsprechend bis
   zur geschlossenen; Stopp unterbricht. Reload und Seitenwechsel ändern den
   Lauf nicht.
4. Nur Real Live kann nach gültiger Autorisierung und intakter Pulszeitprüfung
   einen realen Befehl auslösen. Tests verwenden dafür zunächst einen
   isolierten Ausgang bzw. Test-Doubles, keinen angeschlossenen Antrieb.
5. Fehlende Sensoren, widersprüchliche Signale, ungültige Konfiguration und
   Kommunikationsfehler sind sichtbar; kein grüner Erfolg oder behauptete
   physische Endlage allein durch Ablauf eines Timers.
6. Die Torseite zeigt Buttons, direkt darunter den Countdown mit Torposition,
   sowie Client-IP und Geo-Position in der Seitenfußzeile. Die Simulationsseite
   zeigt Sensorsignale mit richtigen GPIO-Bezeichnungen; Sicherheitskennzeichnung
   und Datenquelle stimmen bei allen Clients überein.
7. Vorschau-Befehle schalten niemals reale Relais; Ton- und Standortfreigabe,
   Fehlerfälle und die Proxy-IP-Schnittstelle sind getrennt zu prüfen.

### Prüfungen und offene Punkte

- Die neue Oberfläche wurde lokal gegen Test-Doubles geprüft, einschließlich
  Vorschau-Sperre, Ton-Timing, IP-Fallback und Standortanzeige. Ein echter
  HTTPS-Proxy, reale Standortfreigabe und ein Browser- und Audiotest auf Gerät
  101 bleiben offen.
- Deployment vom 06.12.2026: Berry-Module dateibasiert kompiliert, Uploads
  rückgelesen, Module nach Neustart geladen; Seiten und Offline-Modus lesend
  geprüft, Relais AUS. Eine textbasierte Kompilierung war zuvor wegen
  Speicherallokation fehlgeschlagen.
- Lokale Berry-Tests mit Relais-Test-Doubles und Gerätetests in Offline sowie
  beiden Simulationsmodi bestanden; auch Konfigurationsspeicherung und
  Berry-Neustart wurden dabei geprüft. Die Testkonfiguration wurde entfernt.
- Beim späteren Browsertest trat ein ungeklärter Neustart mit
  `InstrFetchProhibited` auf. Die Browsertestsequenz blieb unvollständig;
  nach dem Neustart wurden Offline und drei ausgeschaltete Relais abgelesen.
- Vor Freigabe: Absturzursache und Verhalten von Web-Handlern bei `BrRestart`
  untersuchen, MQTT-Reconnect sowie Neustart-/Mehrclient-Stabilität prüfen.
- Real-Live-Schalten, reale Verdrahtung, Sicherheitskreise, Audio und
  Home-Assistant-Integration sind nicht validiert. Ein Software-Stopp ist
  kein Not-Halt. Der Offline-Start wurde nach einem Berry-Neustart lesend
  geprüft; reale Schaltvorgänge wurden nicht getestet.

---

## Historischer Entwurf (nicht als Implementierungs- oder Sicherheitsnachweis)

| Metadaten | Wert |
| :--- | :--- |
| **System / Hardware** | LIFE GEUNI 24 Torsteuerung + WT32-ETH01 (Tasmota Berry) + LTV-847 / Counter + Web-UI / Home Assistant |
| **Aktualisierungsraten** | Sensor- & Lauflogik: **100 ms** (`every_100ms()`) · UI-Darstellung: **1000 ms (1 s)** |
| **Konfiguration** | `tor.conf` im Tasmota-Dateisystem |
| **UI-Ansichten** | Screen 1: Full-Width-Countdown & Status · Screen 2: Simulation, Laufzeit & Fehler-Inject |
| **Fußzeile** | Client-IP + Geo-Position (klein) |

---

## 1. Ziel & Funktionsumfang

Das System berechnet die verbleibende Laufzeit des Tors auf Basis der in `tor.conf` hinterlegten Soll-Laufzeiten und den **Motor-AUF- / Motor-ZU-Sensoren** (ergänzt durch *Tor fährt* und *Warnlicht* sowie Impuls-Counter).

- **UI (Screen 1):** Ein großes Banner über **100 % der Breite** zeigt oben die laufende Aktion und darunter den Countdown, aktualisiert sich **alle 1 Sekunde (`1000 ms`)**, lässt den Hintergrund während des Laufs **rot blinken**, schaltet am Ende auf **Grün** und gibt während des Laufs ein **Piepen** sowie am Ende einen **finalen Ton von mindestens `2000 ms` (`>= 2 s`)** aus.
- **MQTT / Home Assistant:** Beim Start wird eine **MQTT Auto-Discovery-Konfiguration** (`retain: true`) für alle relevanten Items veröffentlicht; Updates werden ereignisgesteuert sowie während aktiver Läufe im 1-s-Takt gesendet.
- **Konfiguration (`tor.conf`):** Enthält mindestens `device_name` (für MQTT Discovery) und die Soll-Laufzeiten des Tors als Basis für die Countdown-Berechnung.
- **Test-Mockup (Screen 1 & Screen 2):** Ermöglicht das Testen und Reviewen des UIs ohne angeschlossene Torsteuerung; Screen 2 erlaubt das Anpassen der simulierten Torlaufzeit und das Simulieren von Fehlern.
- **Fußzeile:** Zeigt klein **Client-IP** und **Geo-Position** an.

---

## 2. Konfigurationsdatei `tor.conf` (Tasmota)

Datei `tor.conf` im Tasmota-Dateisystem:

```json
{
  "device_name": "Torsteuerung GEUNI 24",
  "device_id": "wt32_tor_geuni24",
  "open_duration_s": 22,
  "close_duration_s": 22,
  "final_tone_ms": 2200,
  "beep_interval_ms": 1000
}
```

- `device_name`: Wird als Gerätename in den Home-Assistant-MQTT-Discovery-Payloads verwendet.
- `open_duration_s` / `close_duration_s`: Basis-Laufzeiten in Sekunden für die Countdown-Berechnung (`ms = s * 1000`).
- Bei fehlender oder unvollständiger `tor.conf` greift der Berry-Treiber auf Standardwerte zurück und erzeugt bei Bedarf eine Standarddatei.

---

## 3. Zustandsmaschine, Timing & Audio

- **100-ms-Schleife (`every_100ms()`):**
  - Wertet *Motor AUF*, *Motor ZU*, *Warnlicht* und *Tor fährt* aus.
  - Startet den Countdown bei aktivem *Motor AUF* (`OPEN`) oder *Motor ZU* (`CLOSE`) mit `open_duration_s * 1000` bzw. `close_duration_s * 1000`.
  - Reduziert `remaining_ms` in 100-ms-Schritten; bei `<= 100 ms` wechselt der Zustand regulär auf `DONE` (`remaining_ms = 0`, `final_tone_ms >= 2000`).
  - Bei vorzeitigem Wegfall der Motorsignale, gleichzeitiger Ansteuerung beider Richtungen oder Fehler-Blinkcode wechselt der Zustand auf `ERROR` bzw. `IDLE` (kein grüner Abschluss-Status, kein `>= 2 s` Abschlusston).
- **1-Sekunden-UI-Takt (`1000 ms`):**
  - Aktualisiert Aktion, Countdown-Sekunden, Hintergrundfarbe und Audio-Signale jede Sekunde.
  - Während `OPEN` / `CLOSE`: Hintergrund **blinkt rot**, kurzes **Lauf-Piepen**.
  - Bei `DONE`: Hintergrund **grün**, **finaler Ton `>= 2000 ms`**.

---

## 4. MQTT Auto-Discovery & Status-Updates (Home Assistant)

- **Discovery-Prefix:** `homeassistant`
- **Availability-Topic:** `tele/<device_id>/LWT` (`Online` / `Offline`, `retain: true`)
- **State-Topic:** `tele/<device_id>/tor_status`
- **Discovery-Topics (`retain: true`):** `homeassistant/<platform>/<device_id>/<object_id>/config` mit gemeinsamem `device`-Block (`name` aus `tor.conf` -> `device_name`).
- **Enthaltene Items:**
  - Sensoren: `tor_action`, `tor_state`, `tor_countdown` (`s`), `tor_remaining_ms` (`ms`), `tor_ui_color` (`blink_red`, `green`, `amber`, `neutral`), `tor_audio_mode` (`silent`, `beep_run`, `final_tone_2s`), `tor_final_tone_ms` (`>= 2000`), `tor_counter`.
  - Binärsensoren: `mot_auf`, `mot_zu`, `warnlicht`, `tor_aktiv` (`ON` / `OFF`).
- **Update-Verhalten:** Sofort bei Zustands-/Sensoränderung, alle `1000 ms` während `OPEN`/`CLOSE` sowie einmalig bei `DONE`.

---

## 5. Test-Mockup (2 Screens) & Fußzeile

- **Navigation:** Umschalten zwischen **Screen 1** und **Screen 2** bei im Hintergrund weiterlaufendem Timer.
- **Screen 1 (Live / Countdown):** Full-Width-Feld (`100 %` Breite) mit **Aktion** oben und **Countdown** darunter, `1000 ms` Aktualisierung, rotem Blinken während des Laufs, Grün am Ende, Lauf-Piepen und finalem Ton `>= 2 s`.
- **Screen 2 (Simulation & Laufzeit):**
  - Einstellen und Anwenden der simulierten Torlaufzeit (`open_duration_s`, `close_duration_s`, optional Speichern in `tor.conf`).
  - Simulieren von Aktionen (`Start AUF`, `Start ZU`, `STOP`, `Counter +1`, `Reset`) und Fehlern (z. B. `3x Blinken / Hindernis`, `Motorsignal-Ausfall`, `Gegenläufige Signale`).
- **Fußzeile (klein):** Zeigt dezent **Client-IP** und **Geo-Position** (mit sauberem Fallback bei fehlender Standortfreigabe).

---

## 6. Berry-Referenzimplementierung (`autoexec.be`)

```berry
import json
import webserver
import mqtt

class TorController : Driver
  var cfg
  var state
  var remaining_ms
  var tick_100ms
  var final_tone_ms
  var sim_mode
  var sim_mot_auf
  var sim_mot_zu
  var sim_warn
  var sim_aktiv
  var sim_counter
  var last_sig
  var last_pub_ms
  var discovered

  def init()
    self.cfg = {
      "device_name": "Torsteuerung GEUNI 24",
      "device_id": "wt32_tor_geuni24",
      "open_duration_s": 22,
      "close_duration_s": 22,
      "final_tone_ms": 2200,
      "beep_interval_ms": 1000
    }
    self.load_conf()
    self.state = "IDLE"
    self.remaining_ms = 0
    self.tick_100ms = 0
    self.final_tone_ms = 0
    self.sim_mode = false
    self.sim_mot_auf = false
    self.sim_mot_zu = false
    self.sim_warn = false
    self.sim_aktiv = false
    self.sim_counter = 0
    self.last_sig = ""
    self.last_pub_ms = 0
    self.discovered = false
  end

  def load_conf()
    try
      var f = open("tor.conf", "r")
      var raw = f.read()
      f.close()
      var parsed = json.load(raw)
      if type(parsed) == "instance"
        for k : parsed.keys()
          self.cfg[k] = parsed[k]
        end
      end
    except ..
      self.save_conf()
    end
  end

  def save_conf()
    try
      var f = open("tor.conf", "w")
      f.write(json.dump(self.cfg))
      f.close()
    except ..
    end
  end

  def start_run(dir_state)
    self.state = dir_state
    var dur_s = (dir_state == "OPEN") ? self.cfg["open_duration_s"] : self.cfg["close_duration_s"]
    self.remaining_ms = int(dur_s) * 1000
    self.final_tone_ms = 0
  end

  def every_100ms()
    self.tick_100ms += 1

    var mot_auf = false
    var mot_zu = false
    var warn = false
    var aktiv = false

    if self.sim_mode
      mot_auf = self.sim_mot_auf
      mot_zu = self.sim_mot_zu
      warn = self.sim_warn
      aktiv = self.sim_aktiv
    else
      var sw = tasmota.get_switches()
      mot_auf = (size(sw) > 0) ? (sw[0] == 1) : false
      mot_zu  = (size(sw) > 1) ? (sw[1] == 1) : false
      warn    = (size(sw) > 2) ? (sw[2] == 1) : false
      aktiv   = (size(sw) > 3) ? (sw[3] == 1) : false
    end

    if mot_auf && mot_zu
      self.state = "ERROR"
      self.remaining_ms = 0
    elif mot_auf
      if self.state != "OPEN"
        self.start_run("OPEN")
      end
    elif mot_zu
      if self.state != "CLOSE"
        self.start_run("CLOSE")
      end
    else
      if self.state == "OPEN" || self.state == "CLOSE"
        self.state = warn ? "ERROR" : "IDLE"
        self.remaining_ms = 0
      end
    end

    var beep = false
    if self.state == "OPEN" || self.state == "CLOSE"
      if self.remaining_ms > 100
        self.remaining_ms -= 100
        if self.tick_100ms % 10 == 0
          beep = true
        end
      else
        self.remaining_ms = 0
        self.state = "DONE"
        var ft = int(self.cfg["final_tone_ms"])
        self.final_tone_ms = (ft >= 2000) ? ft : 2200
        if self.sim_mode
          self.sim_mot_auf = false
          self.sim_mot_zu = false
        end
      end
    end

    var sig = f"{self.state}|{mot_auf}|{mot_zu}|{warn}|{aktiv}|{self.final_tone_ms}|{self.sim_counter}"
    var now_ms = tasmota.millis()
    var active_1s_due = ((self.state == "OPEN" || self.state == "CLOSE") && (now_ms - self.last_pub_ms >= 1000))

    if sig != self.last_sig || active_1s_due
      self.last_sig = sig
      self.last_pub_ms = now_ms
      if mqtt.connected() && !self.discovered
        self.publish_discovery()
      end
      if mqtt.connected()
        self.publish_status(mot_auf, mot_zu, warn, aktiv, beep)
      end
      if self.final_tone_ms > 0
        self.final_tone_ms = 0
      end
    end
  end

  def publish_discovery()
    var base = str(self.cfg["device_id"])
    var dname = str(self.cfg["device_name"])
    var dev = {
      "identifiers": [base],
      "name": dname,
      "manufacturer": "LIFE / Tasmota Berry",
      "model": "WT32-ETH01 + LTV-847"
    }
    var st_topic = f"tele/{base}/tor_status"
    var av_topic = f"tele/{base}/LWT"

    var items = [
      ["tor_action", "Tor Aktion", "action", nil, "mdi:gate"],
      ["tor_countdown", "Tor Countdown", "countdown_s", "s", "mdi:timer-sand"],
      ["tor_ui_color", "Tor UI Farbe", "ui_color", nil, "mdi:palette"],
      ["tor_audio_mode", "Tor Audio Modus", "audio_mode", nil, "mdi:volume-high"]
    ]
    for it : items
      var payload = {
        "name": it[1],
        "unique_id": f"{base}_{it[0]}",
        "state_topic": st_topic,
        "value_template": "{{ value_json." + it[2] + " }}",
        "availability_topic": av_topic,
        "payload_available": "Online",
        "payload_not_available": "Offline",
        "icon": it[4],
        "device": dev
      }
      if it[3] != nil payload["unit_of_measurement"] = it[3] end
      mqtt.publish(f"homeassistant/sensor/{base}/{it[0]}/config", json.dump(payload), true)
    end
    mqtt.publish(av_topic, "Online", true)
    self.discovered = true
  end

  def build_payload(mot_auf, mot_zu, warn, aktiv, beep)
    var action = "BEREIT"
    var ui_color = "neutral"
    var audio_mode = "silent"

    if self.state == "OPEN"
      action = "TOR ÖFFNET"
      ui_color = "blink_red"
      audio_mode = beep ? "beep_run" : "silent"
    elif self.state == "CLOSE"
      action = "TOR SCHLIESST"
      ui_color = "blink_red"
      audio_mode = beep ? "beep_run" : "silent"
    elif self.state == "DONE"
      action = "LAUF BEENDET"
      ui_color = "green"
      audio_mode = "final_tone_2s"
    elif self.state == "ERROR"
      action = "FEHLER / GESTOPPT"
      ui_color = "amber"
    end

    return {
      "device_name": self.cfg["device_name"],
      "state": self.state,
      "action": action,
      "countdown_s": (self.remaining_ms + 999) / 1000,
      "remaining_ms": self.remaining_ms,
      "open_duration_s": self.cfg["open_duration_s"],
      "close_duration_s": self.cfg["close_duration_s"],
      "ui_color": ui_color,
      "audio_mode": audio_mode,
      "final_tone_ms": self.final_tone_ms,
      "beep_pulse": beep,
      "sim_mode": self.sim_mode,
      "mot_auf": mot_auf ? "ON" : "OFF",
      "mot_zu": mot_zu ? "ON" : "OFF",
      "warn": warn ? "ON" : "OFF",
      "aktiv": aktiv ? "ON" : "OFF",
      "counter": self.sim_counter
    }
  end

  def publish_status(mot_auf, mot_zu, warn, aktiv, beep)
    var base = str(self.cfg["device_id"])
    mqtt.publish(f"tele/{base}/tor_status", json.dump(self.build_payload(mot_auf, mot_zu, warn, aktiv, beep)), false)
  end

  def handle_status()
    if !webserver.check_privileged_access() return nil end
    var out = self.build_payload(self.sim_mot_auf, self.sim_mot_zu, self.sim_warn, self.sim_aktiv, false)
    webserver.content_send_header("Access-Control-Allow-Origin", "*")
    webserver.content_start("json")
    webserver.content_send(json.dump(out))
    webserver.content_stop()
  end

  def handle_sim()
    if !webserver.check_privileged_access() return nil end
    var raw = webserver.arg("plain")
    if raw != ""
      var req = json.load(raw)
      if type(req) == "instance"
        if req.contains("sim_mode") self.sim_mode = bool(req["sim_mode"]) end
        if req.contains("open_duration_s") self.cfg["open_duration_s"] = int(req["open_duration_s"]) end
        if req.contains("close_duration_s") self.cfg["close_duration_s"] = int(req["close_duration_s"]) end
        if req.contains("save_conf") && bool(req["save_conf"]) self.save_conf() end

        var cmd = req.contains("cmd") ? str(req["cmd"]) : ""
        if cmd == "open"
          self.sim_mode = true
          self.sim_warn = false
          self.sim_mot_auf = true
          self.sim_mot_zu = false
          self.sim_aktiv = true
          self.start_run("OPEN")
        elif cmd == "close"
          self.sim_mode = true
          self.sim_warn = false
          self.sim_mot_auf = false
          self.sim_mot_zu = true
          self.sim_aktiv = true
          self.start_run("CLOSE")
        elif cmd == "stop"
          self.sim_mot_auf = false
          self.sim_mot_zu = false
          self.state = "IDLE"
          self.remaining_ms = 0
        elif cmd == "error_3x"
          self.sim_mode = true
          self.sim_warn = true
          self.sim_mot_auf = false
          self.sim_mot_zu = false
          self.state = "ERROR"
          self.remaining_ms = 0
        elif cmd == "reset"
          self.sim_warn = false
          self.sim_mot_auf = false
          self.sim_mot_zu = false
          self.sim_aktiv = false
          self.state = "IDLE"
          self.remaining_ms = 0
        elif cmd == "pulse"
          self.sim_counter += 1
        end
      end
    end
    self.handle_status()
  end

  def web_add_handler()
    webserver.on("/tor-status.json", / -> self.handle_status(), webserver.HTTP_GET)
    webserver.on("/tor-sim", / -> self.handle_sim(), webserver.HTTP_POST)
  end
end

var tor_ctrl = TorController()
tasmota.add_driver(tor_ctrl)
```
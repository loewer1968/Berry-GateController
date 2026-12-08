# Torsteuerung

> **Historisches Dokument:** Frühere URLs, GPIO- und Relaisangaben unten
> können überholt sein. Die aktuelle Spezifikation und der Code haben Vorrang;
> Angaben zur Verdrahtung sind nicht für den Betrieb freigegeben.

> **Deployment 06.12.2026:** `/tor159/*`, Motor ZU an GPIO4 und
> Zugangsbeleuchtung an GPIO14 sowie die Host-Ausnahme sind übertragen und
> lesend geprüft. Host-Header und Browser-GPS sind manipulierbar; NPM/mTLS und
> Netzwerkisolation sind noch nicht nachgewiesen. Einrichtung:
> [Nginx-Setup](../nginx.md).
> Ältere URL- und GPIO-Angaben unten beschreiben den bisherigen Stand.

> **Aktueller Stand:** Die Zusammenlegung von Steuerung und Countdown sowie
> die vier Betriebsarten sind in
> [software_design_specification_sdd.md](./software_design_specification_sdd.md)
> beschrieben. Sie wurden implementiert und übertragen, sind aber nach einem
> ungeklärten Geräteneustart nicht freigegeben. Der MQTT-Wiederverbindungsfix
> ist übertragen, aber nicht am Gerät validiert. Ältere Planungsabschnitte unten sind überholt. Den Antrieb
> getrennt lassen und Real Live nicht verwenden.
> Getrennte Tor- und Simulationsseiten, Audio und die vorbereitete
> Proxy-Schnittstelle sind übertragen; HTTPS-Proxy und Browser-End-to-End-Test
> auf dem Gerät sind offen.
> Ton-/Standort-Gerätestandards und Browser-Cookies, der gemeinsame Verlauf
> und die untere Sperrmeldung sind übertragen und lesend geprüft. Der
> gespeicherte Startmodus ist `simulation_auto`.
> Die neuere Farbanzeige, Gerätezeit, der Audio-Umschalter und die
> Endlagenschätzung sind übertragen und lesend geprüft; ein Funktionstest
> am Gerät steht aus.

- ESP: WT32-ETH01
- Webseite: `/tor`, Link im Tasmota-Hauptmenue
- Relais 1: Oeffnen, Relais 2: Schliessen, Relais 3: Stopp
- Pro Aktion wird nur eingeschaltet; Tasmota schaltet nach 500 ms ab.
- Die Webseite lehnt Befehle ab, wenn die zugehoerige Pulszeit nicht 5 ist.
- `tor.be` registriert GET und POST fuer `/tor`; `index.html` ist die Oberflaeche.
- `/autoexec.be` im Dateisystem-Hauptverzeichnis laedt `/tor/tor_core.be`,
  `/tor/tor_countdown.be`, `/tor/tor.be` und `/tor/status.be` beim Start.
- Der Zugriff verwendet die Tasmota-Webberechtigung. Ohne Web-Passwort ist das
  Geraet im erreichbaren Netzwerk nicht gegen fremde Bedienung geschuetzt.
- Eine physische Torposition ist nicht bekannt; die angezeigte virtuelle
  Position gilt nur in automatischer Simulation. Die Seite ersetzt keine
  Sicherheitseinrichtung.

## Anschluss an die Torsteuerung

Quelle: Herstellerhandbuch GEUNI24, Seite 5 (nicht im Repository). Klemme 6 ist gemeinsam.
Voraussetzung sind potentialfreie Relaiskontakte:

| Funktion | Steuerung | Relaiskontakt |
| --- | --- | --- |
| R1 Oeffnen | 6-8 | COM-NO, schliesst fuer 500 ms |
| R2 Schliessen | 6-9 | COM-NO, schliesst fuer 500 ms |
| R3 Stopp | 6-7 | COM-NC, oeffnet fuer 500 ms |

Der Stopp-Eingang ist ein NC-Eingang: Einen vorhandenen Stopp- oder
Sicherheitskreis nicht ueberbruecken oder ersetzen. Ein zusaetzlicher
Relaiskontakt muss gegebenenfalls in Reihe eingebunden werden. Der
Software-Stopp ersetzt keinen Not-Halt. Die Kontakte des vorhandenen
Relaismoduls und die Verdrahtung muessen vor dem Anschluss geprueft werden.
Eine Bruecke zwischen 8 und 9 aktiviert laut Anleitung die Fussgaengerfunktion
und deaktiviert die getrennten Befehle Oeffnen und Schliessen.

## Torstatus

- Klemme 12-16 ist ein 24-V-DC-Kontrolllichtausgang. Laut Anleitung zeigt er
  Tor offen und kopiert auch die Blinkfunktion; er liefert daher keine
  eindeutige Rueckmeldung aller Torpositionen.
- Diesen Ausgang nur ueber einen geeigneten galvanisch getrennten 24-V-Eingang
  erfassen. Niemals 24 V direkt an einen ESP-GPIO anschliessen.
- Fuer die Endlagen bieten sich zwei separate potentialfreie Sensoren fuer
  "ganz offen" und "ganz geschlossen" an. Zwischenstellungen sind damit
  zunaechst unbekannt.
- Die Anzeige liest die folgenden aktiven LOW-Signale direkt und prueft vor
  jeder Abfrage die GPIO-Zuordnung. Abweichende Zuordnungen werden als nicht
  verfuegbar angezeigt. Die Zuordnung der Signale zu den GPIOs wurde vom
  Benutzer bestaetigt; die physische Funktion ist noch nicht erprobt.

| Signal | GPIO | Aktuelle Tasmota-Zuordnung |
| --- | --- | --- |
| Motor-AUF-Signal | 32 | Switch4 |
| Motor-ZU-Signal | 14 | Switch2 |
| Warnlicht | 15 | Switch1 |
| Zugangsbeleuchtung | 4 | Switch3 |

- GPIO4 und GPIO32 wurden gegenueber dem urspruenglichen Verdrahtungsplan getauscht.
  GPIO4 ist nun Zugangsbeleuchtung (Switch3), GPIO32 ist Motor-AUF (Switch4).
  Keine GPIO- oder Switch-Einstellungen wurden durch die Anzeige geaendert.
- SetOption114 war bei der Pruefung ON. Die Entkopplung der Switches von den
  Relais und die Sicherheitskreise sind vor Inbetriebnahme zu pruefen.
- Ein aktives Beleuchtungssignal beweist keine Fahrt; es kann nachlaufen. Ein
  blinkendes Warnlicht wird nur als Momentaufnahme, nicht als Fehlercode
  ausgewertet. Gleichzeitige Motor-Signale sind widerspruechlich; die Endlage
  ist in jedem Fall unbekannt.
- GPIO35 ist als Counter1 eingerichtet. Der Zaehler stieg bei der Pruefung
  sehr schnell an; Signal, Pull-up und Verdrahtung pruefen, bevor der Wert
  verwendet wird.
- Der Verdrahtungsplan beschreibt R3 abweichend als Impuls an 6-10. Hier gilt
  nach Bestaetigung des Benutzers weiterhin Stopp mit NC-Kontakt an 6-7.

Anschluss, Inbetriebnahme und die vorhandenen Sicherheitskreise durch eine
Elektrofachkraft pruefen lassen.

---

# Implementierungsplan: Torlauf-Countdown, MQTT Discovery & Web-UI (SDD)

Basierend auf `software_design_specification_sdd.md` wird das System um folgende
Komponenten erweitert:

## Ziele
1. **Torlauf-Countdown-Anzeige:** Full-Width-Banner mit Aktion & Live-Countdown
   (1 s Takt), rotes Blinken während Lauf, Grün am Ende, optionale Audio-Signale
2. **MQTT Home Assistant Integration:** Auto-Discovery + Status-Updates
   (ereignisgesteuert + 1 s Takt während Lauf)
3. **Konfigurationsdatei `tor.conf`:** Speicherung von Laufzeiten und Geräte-Metadaten
4. **Simulationsmodus (Test-UI):** 2-Screen-Interface für Laufzeiten-Anpassung und
   Fehler-Simulation ohne angeschlossene Torsteuerung

## Architektur

| Komponente | Datei | Aufgabe |
| --- | --- | --- |
| Berry Controller | `tor_countdown.be` | 100 ms Schleife, Zustandsmaschine, MQTT-Pub., Konfig-I/O |
| Webserver-Handler | `tor_countdown.be` (enthalten) | GET `/tor-status.json`, POST `/tor-sim` |
| HTML/CSS/JS UI | `countdown.html` | Screen 1 (Live), Screen 2 (Simulation), Fußzeile (IP + Geo) |
| Konfiguration | `tor.conf` (Tasmota-FS) | JSON: device_name, open_duration_s, close_duration_s, etc. |
| Boot-Loader | `/autoexec.be` | Laedt `tor_countdown.be` zusätzlich zu `tor.be` und `status.be` |

## 1. Datei-Struktur & Verzeichnis

```
/tor/
  ├── tor.be               (bestehend: Schaltbefehle & Index-HTML)
  ├── status.be            (bestehend: Sensor-Lesegerät GPIO4/14/15/32)
  ├── tor_countdown.be     (NEU: Countdown-Logik, MQTT, Konfig)
  ├── countdown.html       (NEU: 2-Screen-UI + Fußzeile)
  ├── index.html           (bestehend: Steuerungstasten)
  ├── autoexec.be          (bestehend: Boot-Loader)
  └── sd.md                (dieses Dokument)

Tasmota-FS (Root):
  └── tor.conf             (NEU: JSON-Konfiguration, persistent)
  └── autoexec.be          (Haupt-Autoload: laedt tor.be, status.be, tor_countdown.be)
```

## 2. Zustandsmaschine (100 ms Schleife)

```
┌─────────┐
│  IDLE   │ ← Motor-Signale beide inaktiv oder Error-Status
└────┬────┘
     │ Motor AUF (GPIO32) aktiv
     ├─→ START_RUN("OPEN") → remaining_ms = open_duration_s * 1000
     │
     ├─→ OPEN (countdown läuft)
     │   ├─ remaining_ms -= 100 ms
     │   ├─ Bei remaining_ms <= 100 ms: remaining_ms = 0 → DONE
     │   └─ Alle 1000 ms: MQTT-Update + UI-Refresh
     │
     ├─→ DONE (Lauf erfolgreich beendet)
     │   ├─ final_tone_ms >= 2000 ms (Abschlusston)
     │   ├─ Einmalig MQTT-Update
     │   └─ Nach UI-Darstellung → IDLE
     │
     └─→ Bei Motor-Signal-Ausfall, Gegenlauf oder Fehler: ERROR → IDLE

Ähnlich für "CLOSE" (Motor ZU / GPIO14) und ERROR-Zustände.
```

## 3. MQTT Topics & Discovery (Home Assistant)

**Base-Topic:** `tele/<device_id>/` (aus `tor.conf`)  
**Discovery-Prefix:** `homeassistant`  
**Availability:** `tele/<device_id>/LWT` (`Online` / `Offline`, retain)  
**Main Status:** `tele/<device_id>/tor_status` (JSON)

### Discovery-Items (retain=true):

| Item | Typ | Object-ID | JSON-Feld | Unit | Icon |
| --- | --- | --- | --- | --- | --- |
| Aktion | Sensor | `tor_action` | `action` | — | `mdi:gate` |
| Countdown | Sensor | `tor_countdown` | `countdown_s` | `s` | `mdi:timer-sand` |
| UI-Farbe | Sensor | `tor_ui_color` | `ui_color` | — | `mdi:palette` |
| Audio-Modus | Sensor | `tor_audio_mode` | `audio_mode` | — | `mdi:volume-high` |
| Motor AUF | Binary | `mot_auf` | `mot_auf` | — | `mdi:gate-open` |
| Motor ZU | Binary | `mot_zu` | `mot_zu` | — | `mdi:gate` |
| Warnlicht | Binary | `warnlicht` | `warn` | — | `mdi:alert-circle` |
| Tor fährt | Binary | `tor_aktiv` | `aktiv` | — | `mdi:motion-sensor` |

**Status-Payload Beispiel:**
```json
{
  "device_name": "Torsteuerung GEUNI 24",
  "state": "OPEN",
  "action": "TOR ÖFFNET",
  "countdown_s": 18,
  "remaining_ms": 18245,
  "open_duration_s": 22,
  "close_duration_s": 22,
  "ui_color": "blink_red",
  "audio_mode": "beep_run",
  "final_tone_ms": 0,
  "beep_pulse": true,
  "sim_mode": false,
  "mot_auf": "ON",
  "mot_zu": "OFF",
  "warn": "OFF",
  "aktiv": "ON",
  "counter": 7667931
}
```

## 4. Konfigurationsdatei `tor.conf` (JSON)

Speicherort: **Tasmota-Dateisystem-Root** (`/tor.conf`)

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

**Verhalten bei fehlender/unvollständiger Datei:**
- Berry-Treiber nutzt Standardwerte (siehe oben)
- Bei `save_conf`-Request in Simulation oder Start: Datei wird geschrieben

## 5. Web-API & UI

### Endpoints

1. **GET `/tor/countdown.html`**  
   Liefert die HTML-Seite mit 2-Screen-Interface

2. **GET `/tor-status.json`**  
   Liest aktuellen Status (mit Prüfung privilegierter Zugriff)
   ```json
   { "state": "OPEN", "countdown_s": 15, "ui_color": "blink_red", ... }
   ```

3. **POST `/tor-sim`**  
   Simulationsmodus-API (privilegierter Zugriff erforderlich)
   ```json
   {
     "sim_mode": true,
     "open_duration_s": 20,
     "close_duration_s": 20,
     "save_conf": false,
     "cmd": "open" | "close" | "stop" | "error_3x" | "reset" | "pulse"
   }
   ```

### UI-Struktur (countdown.html)

**Screen 1: Live-Countdown & Status**
- Full-Width Banner: Aktion (oben), Countdown in Sekunden (unten)
- Hintergrundfarbe: neutral (grau) → blink_red während Lauf → green am Ende
- Lauf-Piepen: Alle 1000 ms bei aktiver Fahrt
- Abschlusston: >= 2000 ms bei erfolgreicher Beendigung
- Automatische Aktualisierung: 1000 ms Polling von `/tor-status.json`

**Screen 2: Simulationsmodus & Laufzeiten**
- Input-Felder: open_duration_s, close_duration_s, final_tone_ms
- Buttons: Speichern, Start Oeffnen, Start Schliessen, Stop, Reset
- Fehler-Simulation: 3x Blinken (Hindernis), Motorsignal-Ausfall, Gegenlauf
- Impuls-Counter: +1 Button
- Hintergrund-Timer läuft während Navigation weiterlaufen

**Fußzeile (beide Screens)**
- Dezente Anzeige: Client-IP (via fetch → response-Header oder Server-Env)
- Geo-Position: Optional (mit Fallback bei Verweigering)

## 6. Implementierungs-Phasen

| Phase | Aufgaben | Dateien |
| --- | --- | --- |
| 1 | `tor_countdown.be` schreiben: Zustandsmaschine, MQTT, Konfig-I/O | `tor_countdown.be` |
| 2 | `countdown.html` schreiben: 2-Screen-UI, CSS-Animation, JS-Polling | `countdown.html` |
| 3 | `/autoexec.be` aktualisieren: Boot `tor_countdown.be` zusätzlich | `/autoexec.be` |
| 4 | Integration testen: Lokale Simulation, MQTT-Output, UI-Responsive | — |
| 5 | Physischer Test: Mit echtem Motor & Sensor-Signalen | — |
| 6 | Home Assistant Integrationstest: Discovery, Automatisierung | — |

## 7. Prüfpunkte (Nicht-funktionale Anforderungen)

✓ Reaktionszeit 100 ms Schleife einhalten  
✓ MQTT-Publishes nur bei Änderung oder 1-s-Takt  
✓ UI-Responsive auf Mobil & Desktop  
✓ Audio-Signale (Browser-API / Web Audio API)  
✓ Fehlertoleranz bei fehlender MQTT-Verbindung  
✓ Fallback auf Standardwerte bei ungültigem `tor.conf`  
✓ Privilegierte Zugriffe (webserver.check_privileged_access())  
✓ Physische Sicherheit: Software-Stop ersetzt Not-Halt nicht  

---

**Historischer Planungsstatus:** Die nachfolgenden Aussagen sind nicht als
Abnahme oder Nachweis der Vollständigkeit zu verstehen.

## 📦 Lieferumfang

| Datei | Größe | Zweck | Status |
| --- | --- | --- | --- |
| `tor_countdown.be` | 10.5 KB | Zustandsmaschine, MQTT, Konfig | ✅ Phase 1 |
| `countdown.html` | 18.3 KB | 2-Screen Web-UI | ✅ Phase 2 |
| `autoexec.be` | 0.07 KB | Boot-Loader (updated) | ✅ Phase 3 |

## 📚 Dokumentation (NEU)

| Datei | Zweck |
| --- | --- |
| `README.md` | Projekt-Übersicht |
| `DEPLOYMENT.md` | Upload & Boot-Anleitung |
| `TESTING.md` | Validierungs-Checkliste |
| `PHASE_1-3_SUMMARY.md` | Detaillierte Übersicht |
| `ACCEPTANCE_CHECKLIST.md` | Abnahme-Checkliste |

## ✨ Highlights der Implementierung

⚠️ **SDD-Konformität:** nicht vollständig implementiert oder geprüft  
⚠️ **Produktionsreife:** nicht nachgewiesen  
✅ **Zero-Abhängigkeiten:** Nur Tasmota standard-APIs  
✅ **Testbar:** Simulationsmodus für Tests ohne Hardware  
✅ **MQTT-Integration:** Auto-Discovery für Home Assistant  
✅ **Responsive UI:** Mobil & Desktop optimiert  

## 🎯 Nächste Schritte (Phase 4+)

**Phase 4:** Integrationstests (siehe [Tests](../TESTING.md))
**Phase 5:** Physischer Test mit echtem Motor & Sensoren
**Phase 6:** Home Assistant Integration & Produktiv-Validierung

---

Die historische Abnahme-Checkliste ist keine Grundlage für eine Freigabe.

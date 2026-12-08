# Torsteuerung LIFE GEUNI 24 – Verdrahtung, Schaltplan & Tasmota-Config (`WT32-ETH01` + `LTV-847`)

> **Historischer Entwurf:** GPIO- und Relaisangaben unten widersprechen dem
> aktuellen Code und sind nicht validiert. Nicht als Verdrahtungsanleitung
> verwenden. Antrieb getrennt lassen; aktuelle Zuordnung und Sicherheitskreis
> vor einer etwaigen Inbetriebnahme fachkundig und unabhängig prüfen.

> **⚠️ SICHERHEITSHINWEIS:** Arbeiten an der Torsteuerung (`LIFE GEUNI 24`) und Netzspannung (`230 V`) nur spannungsfrei durchführen. Die `24 V DC`-Leitungen der Torsteuerung strikt von den `3,3 V`-Pins und Seitenschienen des `WT32-ETH01` trennen!

## 1. Pinbelegung am `WT32-ETH01` (4 Sensoren, 3 Relais, 1 Counter)

*(Ansicht: Draufsicht auf die Platine, **RJ45-Ethernet-Buchse zeigt nach oben** – steckt die RJ45-Buchse auf dem Breadboard nach unten, drehen sich alle Positionen um 180°).*

| Funktion / Tasmota-Rolle | GPIO | Position am `WT32-ETH01` (RJ45 oben) | Elektrische Eigenschaft / Hinweis | 
| ----- | ----- | ----- | ----- | 
| **Sensor 1 (`Switch1`)** – Motor AUF | **IO04** | Rechte Stiftleiste, 12. von oben (2. von unten) | Ein-/Ausgang, interner Pull-Up (\~45 kΩ) | 
| **Sensor 2 (`Switch2`)** – Motor ZU | **IO14** | Rechte Stiftleiste, 10. von oben | Ein-/Ausgang, interner Pull-Up (\~45 kΩ) | 
| **Sensor 3 (`Switch3`)** – Warnlicht | **IO15** | Rechte Stiftleiste, 9. von oben | Ein-/Ausgang, interner Pull-Up *(Boot-Pin: beim Start nicht fest auf GND ziehen)* | 
| **Sensor 4 (`Switch4`)** – Tor fährt | **IO32** (`CFG`) | Rechte Stiftleiste, 6. von oben | Ein-/Ausgang, interner Pull-Up *(Ersatz für `IO17`)* | 
| **Relais 1 (`Relay1`)** – def. AUF (Kl. 6/8) | **IO33** (`485_EN`) | Rechte Stiftleiste, 5. von oben | Ein-/Ausgang | 
| **Relais 2 (`Relay2`)** – def. ZU (Kl. 6/9) | **IO05** | Rechte Stiftleiste, 8. von oben | Ein-/Ausgang *(Boot-Pin: beim Start nicht auf LOW ziehen)* | 
| **Relais 3 (`Relay3`)** – Impuls (Kl. 6/10) | **IO02** | Rechte Stiftleiste, 13. von oben (ganz unten rechts) | Ein-/Ausgang *(Boot-Pin: beim Start/Flashen nicht auf HIGH ziehen)* | 
| **Counter 1 (`Counter1`)** – Impulszähler | **IO35** | Rechte Stiftleiste, 4. von oben | **Nur Eingang (Input-Only)** – **kein** interner Pull-Up → **externer 10 kΩ Pull-Up an 3,3V nötig** | 

## 2. Verdrahtungstabelle für das Breakout- / Breadboard

*(Grundaufbau: `LTV-847` sitzt oben über dem Mittelsteg in den Reihen `1–8` (`e1–e8` / `f1–f8`, Kerbe oben links auf `e1`); `WT32-ETH01` sitzt unten auf den Reihen `17–30` mit freien äußeren Spalten `a` links und `j` rechts. Exakte Pin-Reihen `a`/`j` am `WT32-ETH01` vor dem Einschalten an der Platinenbeschriftung gegenprüfen).*

| Verbindung / Funktion | Von (Koordinate / Quelle) | Nach (Koordinate / Ziel) | Bauteil / Hinweis | 
| ----- | ----- | ----- | ----- | 
| **GND links auf Schiene** | `a18` (`WT32 GND`) | Linke blaue `-`-Schiene | Stromversorgung | 
| **GND links auf rechts** | Linke blaue `-`-Schiene | Rechte blaue `-`-Schiene | Drahtbrücke | 
| **3,3V links auf Schiene** | `a19` (`WT32 3V3`) | Linke rote `+`-Schiene | Stromversorgung | 
| **3,3V links auf rechts** | Linke rote `+`-Schiene | Rechte rote `+`-Schiene | Drahtbrücke | 
| **LTV Emitter 1 → GND** | `j2` (`LTV Pin 15`) | Rechte blaue `-`-Schiene | Kanal 1 (Motor AUF) | 
| **LTV Emitter 2 → GND** | `j4` (`LTV Pin 13`) | Rechte blaue `-`-Schiene | Kanal 2 (Motor ZU) | 
| **LTV Emitter 3 → GND** | `j6` (`LTV Pin 11`) | Rechte blaue `-`-Schiene | Kanal 3 (Warnlicht) | 
| **LTV Emitter 4 → GND** | `j8` (`LTV Pin 9`) | Rechte blaue `-`-Schiene | Kanal 4 (Tor fährt) | 
| **Sensor 1 (Motor AUF)** | `h1` (`LTV Pin 16`) | `j27` (`WT32 IO04`) | `Switch1` (interner Pull-Up) | 
| **Sensor 2 (Motor ZU)** | `h3` (`LTV Pin 14`) | `j26` (`WT32 IO14`) | `Switch2` (interner Pull-Up) | 
| **Sensor 3 (Warnlicht)** | `h5` (`LTV Pin 12`) | `j25` (`WT32 IO15`) | `Switch3` (Boot-Pin beachten) | 
| **Sensor 4 (Tor fährt)** | `h7` (`LTV Pin 10`) | `j24` (`WT32 IO32`) | `Switch4` (Ersatz für `IO17`) | 
| **Counter Pull-Up (+3,3V)** | `a11` | Linke rote `+`-Schiene | Widerstand `10 kΩ` | 
| **Counter Signal → WT32** | `b11` | `a28` (`WT32 IO35`) | `Counter1` (Input-Only) | 
| **Counter Sensor Signal** | Sensor-Signaldraht | `c11` | Reed / Open-Collector | 
| **Counter Sensor GND** | Sensor-GND-Draht | Linke blaue `-`-Schiene | Masse | 
| **Relais-Modul Versorgung +** | Linke rote `+`-Schiene *(oder 5V)* | Relais-Modul `VCC` / `DC+` | Spannung passend zum Relaismodul | 
| **Relais-Modul Versorgung -** | Linke blaue `-`-Schiene | Relais-Modul `GND` / `DC-` | Gemeinsame Masse | 
| **Relais 1 (def. AUF)** | `j23` (`WT32 IO33`) | Relais-Modul `IN1` | Schaltet `COM` (Kl. 6) ↔ `NO1` (Kl. 8) | 
| **Relais 2 (def. ZU)** | `j21` (`WT32 IO05`) | Relais-Modul `IN2` | Schaltet `COM` (Kl. 6) ↔ `NO2` (Kl. 9) | 
| **Relais 3 (Impuls)** | `j28` (`WT32 IO02`) | Relais-Modul `IN3` | Schaltet `COM` (Kl. 6) ↔ `NO3` (Kl. 10) | 
| **Schutzdiode D1 (24V)** | `d1` (Kathodenring) | `d2` | Diode `1N4148` | 
| **Schutzdiode D2 (24V)** | `d3` (Kathodenring) | `d4` | Diode `1N4148` | 
| **Schutzdiode D3 (24V)** | `d5` (Kathodenring) | `d6` | Diode `1N4148` | 
| **Schutzdiode D4 (24V)** | `d7` (Kathodenring) | `d8` | Diode `1N4148` | 
| **Vorwiderstand R1** | `a10` | `c1` | Widerstand `2,2 kΩ` | 
| **Vorwiderstand R2** | `a12` | `c3` | Widerstand `2,2 kΩ` | 
| **Vorwiderstand R3** | `a13` | `c5` | Widerstand `2,2 kΩ` | 
| **Vorwiderstand R4** | `a14` | `c7` | Widerstand `2,2 kΩ` | 
| **Steuerung Kl. 36 (Motor 1 +)** | `b10` (und Brücke `c10` → `b4`) | `LIFE GEUNI 24` Kl. 36 | `24 V`-Eingang | 
| **Steuerung Kl. 35 (Motor 1 -)** | `b12` (und Brücke `c12` → `b2`) | `LIFE GEUNI 24` Kl. 35 | `24 V`-Eingang | 
| **Steuerung Kl. 16 (+24V COM)** | `b13` (und Brücke `c13` → `b14`) | `LIFE GEUNI 24` Kl. 16 | Gemeinsames `+24 V` | 
| **Steuerung Kl. 14 (Blinklicht -)** | `b6` | `LIFE GEUNI 24` Kl. 14 | `24 V`-Eingang | 
| **Steuerung Kl. 15 (Beleuchtung -)** | `b8` | `LIFE GEUNI 24` Kl. 15 | `24 V`-Eingang | 

## 3. Schaltpläne

### A) Eingangsseite (`LIFE GEUNI 24` → `LTV-847` Optokoppler, `24 V DC`)

```
TORSTEUERUNG (24V DC)                                     LTV-847 (Eingang)
===========================================================================

--- KANAL 1: MOTOR AUF (Polarität + an 36, - an 35) ---
Klemme 36 (Motor 1 +) ──[ R1: 2.2kΩ ]──┬───────► Pin 1 (Anode 1)
                                        │
                                      [D1] 1N4148 (Kathodenring an Pin 1)
                                        │
Klemme 35 (Motor 1 -) ──────────────────┴───────► Pin 2 (Kathode 1)


--- KANAL 2: MOTOR ZU (Polarität + an 35, - an 36) ---
Klemme 35 (Motor 1 -) ──[ R2: 2.2kΩ ]──┬───────► Pin 3 (Anode 2)
                                        │
                                      [D2] 1N4148 (Kathodenring an Pin 3)
                                        │
Klemme 36 (Motor 1 +) ──────────────────┴───────► Pin 4 (Kathode 2)


--- KANAL 3: WARNLICHT / BLINKLEUCHTE ---
Klemme 16 (+24V COM)  ──[ R3: 2.2kΩ ]──┬───────► Pin 5 (Anode 3)
                                        │
                                      [D3] 1N4148 (Kathodenring an Pin 5)
                                        │
Klemme 14 (Blinkl. -) ──────────────────┴───────► Pin 6 (Kathode 3)


--- KANAL 4: TOR FÄHRT (Zugangsbeleuchtung) ---
Klemme 16 (+24V COM)  ──[ R4: 2.2kΩ ]──┬───────► Pin 7 (Anode 4)
                                        │
                                      [D4] 1N4148 (Kathodenring an Pin 7)
                                        │
Klemme 15 (Bel. -)    ──────────────────┴───────► Pin 8 (Kathode 4)
```

### B) Logikseite (`LTV-847` + Counter → `WT32-ETH01`, `3,3 V`)

```
LTV-847 (Ausgang)                                         WT32-ETH01 (3.3V)
===========================================================================

Pin 16 (Collector 1) ──────────────────────────► IO04 (Switch1: Motor AUF)
Pin 15 (Emitter 1)   ──┐
                       │
Pin 14 (Collector 2) ──┼───────────────────────► IO14 (Switch2: Motor ZU)
Pin 13 (Emitter 2)   ──┤
                       │
Pin 12 (Collector 3) ──┼───────────────────────► IO15 (Switch3: Warnlicht)
Pin 11 (Emitter 3)   ──┤
                       │
Pin 10 (Collector 4) ──┼───────────────────────► IO32 (Switch4: Tor fährt)
Pin 9  (Emitter 4)   ──┴───────────────────────► GND


--- COUNTER 1 (einziger externer Pull-Up auf dem Board) ---
3V3 (WT32-ETH01) ────[ 10 kΩ ]────┬────────────► IO35 (Counter1)
                                  │
Counter-Sensor (Signal) ──────────┘
Counter-Sensor (GND)    ───────────────────────► GND
```

### C) Ausgangsseite (`WT32-ETH01` → 3-Kanal-Relais → `LIFE GEUNI 24` Steuerklemmen)

```
WT32-ETH01             3-Kanal Relaismodul         LIFE GEUNI 24 (Steuerung)
============================================================================

IO33 (Relay1) ───────► IN1  [ COM1 ──o/ o── NO1 ] ──► Klemme 8 (def. AUF)
IO05 (Relay2) ───────► IN2  [ COM2 ──o/ o── NO2 ] ──► Klemme 9 (def. ZU)
IO02 (Relay3) ───────► IN3  [ COM3 ──o/ o── NO3 ] ──► Klemme 10 (Impuls)
                               │   │   │
                               └───┴───┴────────────► Klemme 6 (COM Gemeinsam)
```

## 4. Zustandsmatrix für Tasmota / Berry-Auswertung

*(Da die Optokoppler gegen `GND` ziehen, entspricht ein aktives 24V-Signal dem logischen Zustand `0` / `LOW` bzw. bei `Switch_i` dem Zustand `ON` / `1`.)*

| Motor AUF (`IO04`) | Motor ZU (`IO14`) | Warnlicht (`IO15`) | Tor fährt (`IO32`) | Zustand des Tors | 
| ----- | ----- | ----- | ----- | ----- | 
| **Aktiv (`LOW`)** | Inaktiv (`HIGH`) | Blinkt langsam | **Aktiv (`LOW`)** | Tor **öffnet** gerade | 
| Inaktiv (`HIGH`) | **Aktiv (`LOW`)** | Blinkt schnell | **Aktiv (`LOW`)** | Tor **schließt** gerade | 
| Inaktiv (`HIGH`) | Inaktiv (`HIGH`) | Aus | **Aktiv (`LOW`)** | Tor steht (30 s Nachlaufzeit aktiv) | 
| Inaktiv (`HIGH`) | Inaktiv (`HIGH`) | **3× Blinken + Pause** | Aktiv oder Inaktiv | **FEHLER** (Lichtschranke / Hindernis / Stop) | 
| Inaktiv (`HIGH`) | Inaktiv (`HIGH`) | Aus | Inaktiv (`HIGH`) | **Ruhezustand** (Tor steht) | 

---

## 5. Tasmota-Konfiguration (`WT32-ETH01`)

### A) Tasmota-Template (inkl. Ethernet PHY + aller 8 I/Os)

Dieses Template setzt die Ethernet-Pins des `WT32-ETH01` sowie `Switch1–4`, `Relay1–3` und `Counter1` direkt in einem Schritt. Einfach in der **Tasmota-Konsole** eingeben:

```tasmota
Backlog Template {"NAME":"WT32-ETH01-Tor","GPIO":[1,1,226,1,160,225,0,0,0,0,0,0,1,1,161,162,5600,1,5536,5568,0,0,5472,5504,0,0,0,0,163,224,1,352,1,0,0,0],"FLAG":0,"BASE":1}; Module 0
```

*(Hinweis: Falls dein Relais-Board **Low-Level-Trigger** nutzt und beim Einschalten kurz anzieht, im Template statt `Relay` (`224, 225, 226`) entsprechend `Relay_i` (`256, 257, 258`) wählen.)*

#### Pin-Zuordnung im Template zur Kontrolle:
* **IO02:** `Relay3` (`226`) – Impuls Start AUF/ZU (Kl. 6/10)
* **IO04:** `Switch1` (`160`) – Motor AUF
* **IO05:** `Relay2` (`225`) – definiert ZU (Kl. 6/9)
* **IO14:** `Switch2` (`161`) – Motor ZU
* **IO15:** `Switch3` (`162`) – Warnlicht / Blinkleuchte
* **IO16:** `ETH POWER` (`5600`) – Ethernet 50 MHz Takt-Freigabe
* **IO18:** `ETH MDIO` (`5536`) – Ethernet PHY
* **IO19:** `ETH TXD0` (`5568`) – Ethernet PHY
* **IO21:** `ETH TXEN` (`5472`) – Ethernet PHY *(je nach Tasmota-Build automatisch durch LAN8720 belegt)*
* **IO22:** `ETH TXD1` (`5504`) – Ethernet PHY
* **IO23:** `ETH MDC` (`5536`) – Ethernet PHY
* **IO32:** `Switch4` (`163`) – Tor fährt / Zugangsbeleuchtung
* **IO33:** `Relay1` (`224`) – definiert AUF (Kl. 6/8)
* **IO35:** `Counter1` (`352`) – Impulszähler

---

### B) Konsolen-Setup (Taster-Impulse, Switch-Modi & Counter)

Nach dem Neustart des Templates folgenden `Backlog`-Befehl in der Tasmota-Konsole ausführen, damit die Relais **nicht** von den Switches geschaltet werden und nur als kurze **0,5-Sekunden-Tastimpulse** (`PulseTime`) arbeiten:

```tasmota
Backlog SwitchMode1 1; SwitchMode2 1; SwitchMode3 1; SwitchMode4 1; SetOption114 1; PulseTime1 5; PulseTime2 5; PulseTime3 5; CounterType1 0; CounterDebounce1 50; WebButton1 Tor AUF; WebButton2 Tor ZU; WebButton3 Tor Impuls
```

#### Erklärung der Parameter:
* **`SwitchMode1..4 1`:** Follow-Modus (`LOW` am GPIO = `ON`, `HIGH` am GPIO = `OFF`) – interner Pull-Up ist aktiv.
* **`SetOption114 1`:** Entkoppelt alle Switches von den Relais (verhindert, dass ein Sensorsignal versehentlich ein Relais schaltet; Switches senden nur MQTT-/Berry-Events).
* **`PulseTime1..3 5`:** Setzt jedes Relais nach `0,5 s` (Wert `1–111` = `0,1 s` Schritte → `5 = 0,5 s`) automatisch wieder auf `OFF` (simuliert Tasterdruck an Klemme 6/8, 6/9 und 6/10).
* **`CounterType1 0` & `CounterDebounce1 50`:** Zählt fallende Flanken an `IO35` mit `50 ms` Entprellzeit (für Reed-Kontakt / Endschalter / Impulsgeber).

---

### C) Berry-Skript (`autoexec.be`) zur Zustandserkennung

In Tasmota unter **Consoles → Manage File System** eine Datei namens `autoexec.be` anlegen und folgenden Code speichern. Das Skript wertet `IO04`, `IO14`, `IO15` und `IO32` alle `50 ms` aus (inklusive Blinkfrequenz-Erkennung für langsames Öffnen, schnelles Schließen und 3× Error-Blinken) und publiziert den Klartext-Status via MQTT (`tele/<topic>/TOR`):

```berry
# autoexec.be - Zustandserkennung LIFE GEUNI 24 (WT32-ETH01 + LTV-847)
import gpio
import string
import json

class TorMonitor
  var pin_auf
  var pin_zu
  var pin_warn
  var pin_faehrt
  var last_warn
  var edge_times
  var state
  var last_pub_state

  def init()
    self.pin_auf = 4      # IO04: Switch1 (Active LOW)
    self.pin_zu = 14      # IO14: Switch2 (Active LOW)
    self.pin_warn = 15    # IO15: Switch3 (Active LOW)
    self.pin_faehrt = 32  # IO32: Switch4 (Active LOW)

    self.last_warn = 1
    self.edge_times = []
    self.state = "INIT"
    self.last_pub_state = ""

    tasmota.add_driver(self)
  end

  def publish_state(new_state, count)
    if new_state != self.last_pub_state
      self.last_pub_state = new_state
      var topic = tasmota.cmd("Status 6", true)
      var payload = string.format('{"TorState":"%s","Counter":%d}', new_state, count)
      tasmota.publish("tele/" + tasmota.get_option(0) + "/TOR", payload, true)
      print("TOR:", payload)
    end
  end

  def every_50ms()
    var now = tasmota.millis()
    # Active-LOW Signale invertieren (1 = aktiv / 24V liegt an)
    var auf = (gpio.digital_read(self.pin_auf) == 0) ? 1 : 0
    var zu = (gpio.digital_read(self.pin_zu) == 0) ? 1 : 0
    var warn = (gpio.digital_read(self.pin_warn) == 0) ? 1 : 0
    var faehrt = (gpio.digital_read(self.pin_faehrt) == 0) ? 1 : 0

    # Steigende Flanken des Warnlichts erfassen (für 3x Error-Blinkcode)
    if warn == 1 && self.last_warn == 0
      self.edge_times.push(now)
    end
    self.last_warn = warn

    # Nur Flanken der letzten 4 Sekunden behalten
    while size(self.edge_times) > 0 && (now - self.edge_times[0]) > 4000
      self.edge_times.remove(0)
    end

    # Zustand bestimmen
    if auf == 1 && zu == 0
      self.state = "OEFFNET"
    elif zu == 1 && auf == 0
      self.state = "SCHLIESST"
    elif size(self.edge_times) >= 3 && auf == 0 && zu == 0
      # 3x kurzes Blinken ohne Motorlauf = Fehler (Lichtschranke / Hindernis)
      self.state = "ERROR"
    elif faehrt == 1
      self.state = "NACHLAUF_30S"
    else
      self.state = "BEREIT"
    end

    var sensors = json.load(tasmota.read_sensors())
    var cnt = 0
    if sensors != nil && sensors.contains("COUNTER")
      cnt = sensors["COUNTER"]["C1"]
    end

    self.publish_state(self.state, cnt)
  end
end

tor_mon = TorMonitor()
```
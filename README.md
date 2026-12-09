# Berry-GateController

> **Warnung: Nutzung ausschließlich auf eigene Gefahr.** Dieses Projekt ist
> ein ungeprüfter Prototyp und nicht für den realen Torbetrieb freigegeben.
> Fehlfunktionen können Personen gefährden und Sachschäden verursachen.
> Den Antrieb physisch getrennt lassen; Software ersetzt weder Not-Halt
> noch fachkundige Prüfung der Sicherheitsfunktionen.
>
> [Warnbild: eingeklemmtes Fahrzeug](./images/tor-warnung.png)

Prototyp einer Torsteuerung mit Berry für Tasmota auf einem WT32-ETH01,
inklusive Simulation, Countdown, Sensoranzeige und MQTT Discovery.

**Nicht für realen Torbetrieb freigegeben.** Ein Geräteneustart mit
`InstrFetchProhibited` ist ungeklärt; Antrieb physisch getrennt lassen und
Real Live nicht verwenden. Verdrahtung, Sicherheitskreis, Neustartverhalten,
Browser- und MQTT-Integration sind nicht ausreichend geprüft.

**Auf Gerät 101 deployt:** Die Standortfreigabe verwendet einen
kreisförmigen Radius in Metern statt des bisherigen Rechtecks. Bestehende
Konfigurationen ohne Radius erhalten 1 m; die bisherigen Grad-Toleranzen
werden nicht mehr zur Freigabe verwendet. Controller und beide Webseiten
wurden zusammen aktualisiert. Das kann bestehende Standortfreigaben ändern;
Real Live nicht verwenden.
Bei Fließkommazahlen einfacher Genauigkeit, wie lokal simuliert, können
unmittelbar an der Radiusgrenze Controller und Browser unterschiedlich
entscheiden. Hinzu kommen GPS-Messfehler und die Rundung auf Mikrograd.
Die Standortprüfung ist daher kein präziser oder sicherer physischer Schutz.

## Projektstruktur

- `src/be/`: Berry-Module und Bootloader.
- `src/web/`: Tor- und Simulationsoberfläche.
- `test/`: lokale Berry-Tests.
- `spec/`: Entwurf und historische Spezifikationen; Warnhinweise beachten.
- `zGitIgrnore/`: lokale historische Dateien, nicht für Git vorgesehen.

Gerätepfade bleiben `/autoexec.be`, `/tor/*` und `/tor.conf`; HTTP-Routen
beginnen mit `/tor159/`. Lokales Layout und Gerätesystem sind verschieden.
Der veraltete, nicht zur Freigabe verwendete Standardwert `geo_lan_cidr` ist
ein reserviertes Beispielnetz; vorhandene Gerätekonfigurationen bleiben
unverändert.
Details: [Deployment](./DEPLOYMENT.md), [Tests](./TESTING.md),
[Spezifikation](./spec/software_design_specification_sdd.md),
[Nginx/mTLS](./nginx.md).

## Zugang zur Simulations- und Konfigurationsseite

Auf Gerät 101 deployt; der direkte Zugriff mit einer gültigen Zugangsliste
ist geprüft, der Zugriff über den tatsächlichen mTLS-Proxy noch nicht. Die Datei
`/setup_access.conf` enthält pro Zeile einen vollständigen, exakt
passenden `Authorization`-Header, etwa `Bearer CN=Beispiel`. LF und CRLF
werden unterstützt; Groß-/Kleinschreibung und Leerzeichen müssen ansonsten
genau übereinstimmen. Fehlt die Datei, ist sie nicht lesbar oder enthält sie
keinen passenden nichtleeren Eintrag, wird der Zugriff verweigert. Maximal
8192 Bytes für die Datei und 1024 Bytes für den Header; `Bearer ` ohne Inhalt
wird nicht akzeptiert. Abweisungen maskieren vorhandene Headerwerte.

Geschützt sind die Simulationsseite, die Vorschau-Aktion, die Setup-Status-
Abfrage und die APIs für Modus, Sensoren und Konfiguration. Die allgemeine
Torsteuerung, ihre Status-API und ihre normalen Simulationsaktionen bleiben
unabhängig davon erreichbar; der Vorschau-Parameter ist kein Sicherheitsmerkmal.
Der Schutz ersetzt weder Tasmotas eigene Zugangskontrolle noch die Abschottung
des Geräts und seiner Dateiverwaltung: Ein direkter Client kann den Header
fälschen. Der vertrauenswürdige Proxy muss ihn überschreiben und direkter
Zugriff auf Tasmota, MQTT und andere Steuerwege muss gesperrt sein.
`/setup_access.conf` enthält potenziell vertrauliche Identitäten und gehört
nicht ins Repository; die Git-Ausschlussliste schützt keine bereits
verfolgten Dateien.

**Stand 07.12.2026:** Die Berry- und Oberflächenänderungen sind auf Gerät 101
deployt. Die NPM-Vorlage in [Nginx](./nginx.md) ist noch nicht eingerichtet
oder Ende-zu-Ende getestet. Sie fordert für Setup Basic Auth über HTTPS an und gibt eine
Benutzerkennung statt des Passworts an Berry weiter. Für eine passend
formatierte Kennung protokolliert Berry beim Aufruf der Simulationsseite
die mögliche Freigabezeile `Bearer User=<benutzer>` – auch wenn diese noch
nicht in der Allowlist steht. Der Eintrag ist erst nach Prüfung manuell
hinzuzufügen. Das Log belegt nicht, dass die Anfrage über NPM kam; die
Netzabschottung ist zwingend. Bestehende `Bearer CN=...`-Einträge bleiben
unverändert nutzbar.

Die Torseite verwendet Schieberegler: Erst nach Bewegung über die
Hälfte und Loslassen wird ein Befehl gesendet. Mit Tastatur den Regler über
die Hälfte stellen und mit Enter oder Leertaste bestätigen. Ab der Schwelle
ist der Regler grün; nach Bestätigung bleibt er bei einer Fahrt bis zu deren
Abschluss grün. Bei Fehler oder fehlendem Status erlischt die Anzeige. Die
Regler stehen direkt über der Fußzeile; bei wenig Platz ist der obere
Statusbereich separat scrollbar. Während einer
Fahrt sendet das rote Countdown-Feld durch Anklicken einen STOPP. Es zeigt
den Stopp-Hinweis über den drei Spalten Status, Restzeit und Position; wenn bereits
ein anderer Befehl läuft, wird STOPP vorgemerkt und danach gesendet. Bei
ausbleibender Antwort kann dies unbegrenzt dauern. Bei Mapping-Fehlern und
fehlendem Status bleibt Software-STOPP gesperrt; er ersetzt keinen Not-Halt.
Das Schieben verhindert nur versehentliche Bedienung dieser Oberfläche;
direkte API- und Tasmota-Befehle werden dadurch nicht verhindert.
Der Seitenhintergrund signalisiert AUF grün und ZU blau. Die GEO-Entfernung
ist die Distanz zum Referenzpunkt; ihre Farbe folgt dem Toleranzradius.
Auf der Simulations- und Konfigurationsseite zeigt ein GPS-Watch die aktuelle
Position und die Entfernung zum eingegebenen Ziel. Die Farbe wechselt bei
über 50 % des Radius von Grün zu Gelb und außerhalb des Radius zu Rot.
Die aktuellen Koordinaten werden nur per Button in die Eingabefelder
übernommen; gespeichert werden sie erst mit der Konfiguration. Die
Browser-Standorteinstellung und Standortfreigabe gelten weiterhin.

**Seit 08.12.2026 auf Gerät 101 deployt:** Die Torseite fragt den Status im
Ruhezustand alle fünf Sekunden und während einer Fahrt jede Sekunde ab.
Unveränderte Ruhezustände liefern einen kleinen HTTP-200-Marker, laufende
Fahrten einen Teilstatus; bei Zustands- oder Konfigurationsänderungen folgt
der vollständige Status. Die Simulationsseite aktualisiert zusätzlich ihre
geschützten Relais- und GPIO-Daten alle fünf Sekunden. Jede offene Seite
einschließlich der Vorschau fragt separat ab.
Das Aktualisierungssymbol neben dem Tonschalter fordert den Status sofort an,
ohne die Seite neu zu laden.

Nach drei Minuten ohne Bedienung pausiert die Torseite einschließlich ihrer
Vorschau: Statusabfragen und Bedienung werden gestoppt. Der ganzseitige
Hinweis fordert zum Neuladen auf, beispielsweise durch Herunterziehen oder den
angezeigten Button. Der Timeout-Zähler rechts in der Fußzeile zeigt die
verbleibende Zeit und pausiert die Seite beim Anklicken sofort. Falls GPS
aktiviert und ein Ziel bekannt ist, verfolgt
der Browser die Position mit `watchPosition` und zeigt oben die Entfernung
zum zuletzt geladenen Ziel. Grün bedeutet innerhalb, Rot außerhalb des
Toleranzradius. Ohne gültige aktuelle Position oder
Toleranzdaten bleibt der Hintergrund neutral. Die gespeicherte Toleranz kann
veraltet sein; der Browser fragt im Timeout keinen neuen Status vom Gerät ab.
Die Torsteuerung selbst wird dadurch nicht angehalten; ein bereits gesendeter
Befehl kann weiterlaufen. Ein vorgemerkter Software-Stopp wird nach dem
Timeout nicht mehr gesendet.

Die Statusabfragen überlappen nicht regulär; vor einem Befehl wird eine
laufende Statusabfrage abgebrochen. Bei Zeitüberschreitung oder einer nicht
zur Anfrage passenden Antwort werden die Bedienelemente gesperrt. Die
Anfragekennung erkennt auch eine unverändert aus einem Service Worker
ausgelieferte alte Statusantwort; sie ersetzt keine Prüfung des Service
Workers oder der Zugriffskontrolle. Eine extern gestartete Fahrt wird im
Ruhezustand erst beim nächsten Statusabruf erkannt, normalerweise nach bis
zu fünf Sekunden. Kurze Ereignisse werden über den begrenzten Verlauf
nachgeführt; mehr als fünf zwischenzeitliche Ereignisse können verloren
gehen.

**Seit 08.12.2026 auf Gerät 101 deployt:** GPS wird beim Öffnen und anschließend
im konfigurierbaren Intervall aktualisiert (Standard 15 Sekunden, 1–60).
Während einer erkannten AUF-/ZU-Fahrt pausiert die Aktualisierung. Bei
fehlendem, außerhalb liegendem oder fehlgeschlagenem GPS erscheint vor der
Fußzeile „GPS reload“; während einer Fahrt ist der Button gesperrt. Bei
Aktualisierungsfehlern gilt die letzte Position höchstens 60 Sekunden;
danach sperrt die Oberfläche AUF/ZU, STOPP bleibt ohne GPS möglich. Für
einen Fahrbefehl wird keine neue GPS-Abfrage gestartet; die vorhandene
Position und ihr Alter werden verwendet und die Koordinaten weiterhin am
Gerät gegen das Toleranzfenster geprüft. Der Browser kann Position und Alter
manipulieren; dies ist keine unabhängige Sicherheitsprüfung. Die bestehende
Host-Ausnahme bleibt bestehen. Eine extern gestartete Fahrt wird eventuell
erst bei der nächsten Statusabfrage erkannt.
Das GPS-Verhalten über den tatsächlichen HTTPS-Proxy und die Relaislatenz
wurden nach dem Deployment nicht getestet.

**Seit 08.12.2026 auf Gerät 101 deployt:** Gespeicherte Simulationsmodi werden
nach Neustart wiederhergestellt, sofern keine GPIO-Fehlerverriegelung oder
ungültige Konfiguration vorliegt. Die automatische Simulation beginnt mit
einer simulierten geschlossenen Position; sie beschreibt nicht die physische
Torposition. Die Prüfungen für Real Live bleiben bestehen. Bei aktiviertem
MQTT können automatisch veröffentlichte Simulationswerte die gemeinsamen
Home-Assistant-Automationen auslösen.

GEO-Eingaben werden zusätzlich als Dezimaltext mit bis zu 96 Zeichen
gespeichert und wieder angezeigt; alte Konfigurationen bleiben lesbar.
Die bestehende Standortverriegelung arbeitet weiterhin mit auf Mikrograd
gerundeten Werten. Die mobile Hauptseite bietet ein PWA-Manifest; für die
Android-Installation ist ein vertrauenswürdiger HTTPS-Zugang erforderlich.
Sie puffert keine Befehle und ist nicht für Offline-Steuerung ausgelegt.
Eine Installation auf einem echten Android-Gerät wurde noch nicht getestet.

Die folgende GPIO-Änderung ist auf Gerät 101 deployt und lesend geprüft.
Die Sensoren werden über Tasmotas Rollen `Switch4` (Motor AUF), `Switch3`
(Motor ZU), `Switch1` (Warnlicht) und `Switch2` (Licht) gefunden; die
Eingänge sind aktiv-low. Die Simulationsseite zeigt auch die GPIOs der
Rollen `Relay1`–`Relay3` bzw. `Relay_i1`–`Relay_i3` und den Power-Status.
Die angenommene Zuordnung dieser Rollen zu `Power1`–`Power3` und die
tatsächliche Verdrahtung müssen unabhängig geprüft werden; der Power-Status
ist keine Kontaktprüfung. GPIOs werden in Tasmota geändert, nicht hier.

Fehlende, doppelte oder veränderte Zuordnungen verriegeln Real Live. Dabei
sind auch Software-STOPP-Befehle gesperrt; ein laufender Antrieb wird nicht
automatisch gestoppt. Erst nach Prüfung, ausdrücklicher Bestätigung und bei
inaktiven Motorsignalen sowie ausgeschalteten Relais ist der Wechsel nach
Offline möglich. Die Neustartregel ist auf Gerät 101 deployt; die automatische
Wiederaufnahme wurde dort noch nicht getestet. Ist `real_live` als Startmodus
gespeichert, startet Real Live nur mit einer
zuvor manuell freigegebenen, unveränderten GPIO-Zuordnung und bei drei
ausgeschalteten Relais. Der Neustart selbst sendet keinen Relaisbefehl.
Ohne Freigabe, bei Abweichung, Dateifehlern oder unbekanntem Relaisstatus
bleibt die Anwendung offline. Die oben beschriebene Änderung zum automatischen
Simulationsstart ist auf Gerät 101 noch nicht deployt.

Die Freigabe und eine erkannte GPIO-Störung werden in `/tor_mapping.conf`
gespeichert. Nach einer Störung ist eine ausdrückliche Bestätigung auf der
auch in Real Live erreichbaren Modus-Seite erforderlich. Verbliebene
`/tor_mapping.conf.tmp` oder `.old` blockieren die Freigabe und müssen
fachkundig geprüft werden. **Grenze:** Wenn bei einer Störung das Schreiben
und das Entfernen der alten Freigabe gleichzeitig fehlschlagen, kann nach
einem Neustart eine alte Freigabe wieder wirksam sein. Der externe
Torcontroller, seine Sicherheitseinrichtungen und die Verdrahtung sind
unabhängig zu prüfen. Zwischen Prüfung und Relaisaktion bleibt
ein zeitliches Restrisiko; Kabeländerungen sind nicht erkennbar. Tasmotas
eigene Steuerwege werden nicht verriegelt. Es gibt keinen
Inbetriebnahmemodus, keine Pin-Konfiguration und keinen Relaistest.

## MQTT und Home Assistant

**MQTT und Home Assistant sind nicht am Gerät getestet.** In der
Konfigurationsseite ist MQTT standardmäßig `off`; damit veröffentlicht die
Tor-Anwendung keine MQTT-Nachrichten. Tasmotas eigene MQTT-Funktionen sind
davon unabhängig und können gegebenenfalls Relais direkt schalten; sie müssen
separat abgesichert werden. `readonly` aktiviert Discovery und Statusveröffentlichung;
`readwrite` verhält sich derzeit genauso und nimmt keine Befehle an.
Statusdaten werden auch in beiden Simulationsarten veröffentlicht; im
Offline-Modus bleibt die Availability offline. Real Live ist weiterhin
nicht freigegeben.

**Simulation und Realbetrieb verwenden dieselben Topics und HA-Entitäten.**
Die Statusnutzlast enthält `source` (`simulation` oder `real`) und den
genauen `mode`; Discovery stellt dafür zusätzliche Sensoren bereit.
Simulierte Werte können bestehende Automationen auslösen. Entsprechende
Automationen vor der Simulation deaktivieren; die getrennten HA-Sensoren
werden nicht atomar aktualisiert.

Der MQTT-Gerätename ist standardmäßig `GateController`; das Basis-Topic ist
automatisch `/home/<device>` oder frei konfigurierbar. Status und Availability
verwenden die Suffixe `/tor_status` und `/LWT`; Discovery verwendet
`homeassistant/...`. Gerätenamen müssen pro Installation eindeutig sein.
Gerätenamen dürfen Buchstaben, Ziffern, `_` und `-` enthalten; Topics
zusätzlich `/` und `.`, aber keine Wildcards oder abschließenden `/`.
Beim Deaktivieren oder Ändern wird bei bestehender MQTT-Verbindung das alte
Availability-Topic auf `Offline` gesetzt. Bereits gespeicherte Discovery-
Nachrichten werden nicht gelöscht; insbesondere nach einem Broker-Ausfall
können alte HA-Einträge oder Availability-Werte bestehen bleiben. Das
Availability-Topic ist kein echtes Broker-LWT.

## Sicherheit und Datenschutz

Die Host-Ausnahme und Browser-GPS sind manipulierbar und keine
Authentifizierung. mTLS endet gegebenenfalls am Proxy; direkter Zugriff auf
Tasmota und MQTT muss unabhängig abgesichert werden. Die
Oberfläche kann den Inhalt eines Bearer-Headers anzeigen: keine echten
Zugangstokens dafür verwenden und Zertifikatsinformationen schützen.
Die Fußzeile zeigt die vom Browser gelieferten Standortkoordinaten ohne
zusätzliche Rundung; daraus folgt keine höhere Messgenauigkeit. Für die
Standortprüfung werden Koordinaten weiterhin auf Mikrograd gerundet.
Software ersetzt weder Not-Halt noch fachkundige Prüfung.

Vor Veröffentlichung lokale Dateien und Git-Staging erneut auf Zugangsdaten,
Positionen, interne Adressen, personenbezogene Daten und Rechte Dritter
prüfen. Die Git-Ausschlussliste schützt weder bereits verfolgte Dateien noch
die Git-Historie. Herstellerdokumentation wird nicht mitgeliefert.

## Lizenz

Eigene Projektdateien stehen unter [MIT](./LICENSE). Tasmota, Berry und
andere externe Komponenten unterliegen ihren jeweiligen eigenen Lizenzen;
die Projektlizenz ändert diese nicht. Herstellerunterlagen sind nicht umfasst.

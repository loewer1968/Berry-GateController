# Nginx Proxy Manager: Basic Auth für Tor159

## Setup-Zugang mit Basic Auth

Für den Setup-Zugang kann NPM Basic Auth über HTTPS verwenden. Die unten
gezeigte Konfiguration ist eine Vorlage, **nicht auf dem laufenden NPM
eingerichtet oder Ende-zu-Ende getestet**. Das Gerät muss netzseitig
ausschließlich vom vertrauenswürdigen Proxy erreichbar sein; andernfalls
kann ein direkter Client die weitergegebene Identität fälschen.

Voraussetzung ist eine für Nginx lesbare htpasswd-Datei mit den für Setup
berechtigten Benutzern. Benutzernamen für diese Funktion dürfen nur
`A–Z`, `a–z`, `0–9`, `.`, `_` und `-` enthalten und höchstens 64 Zeichen
lang sein. Zugangsdaten nicht in die Konfiguration, Logs oder das Repository
schreiben. Basic Auth ausschließlich über HTTPS einsetzen.

In der **tatsächlich für `/tor159/` zuständigen Location** die vorhandenen
Authentifizierungs- und Authorization-Direktiven passend ersetzen, nicht
eine zweite Location anlegen:

```nginx
set $tor_setup_realm off;
set $tor_setup_identity "";
if ($uri ~ "^/tor159/(simulation|setup/status[.]json|mode|sensors|config)$") {
    set $tor_setup_realm "Tor159 Setup";
    set $tor_setup_identity "Bearer User=$remote_user";
}
if ($arg_preview = "1") {
    set $tor_setup_realm "Tor159 Setup";
    set $tor_setup_identity "Bearer User=$remote_user";
}
auth_basic $tor_setup_realm;
auth_basic_user_file /pfad/zur/htpasswd;
proxy_set_header Host $host;
proxy_set_header Authorization $tor_setup_identity;
```

Diese Location muss wie bisher an Tasmota weiterleiten. NPM überschreibt
den eingehenden Authorization-Header auch bei ungeschützten Anfragen mit
einem leeren Wert; nur bei durch Basic Auth geschützten Anfragen wird die
Benutzerkennung an Berry weitergegeben. Die Vorschau verwendet die
Query-Option `preview=1` auch beim Aktionsaufruf. Berry prüft zusätzlich
die bestehende Allowlist und gibt beim Aufruf der Simulationsseite für
eine gültig formatierte Proxy-Kennung die Freigabezeile
`Bearer User=<benutzer>` im Berry-Log aus. Diese Zeile kann nach manueller
Prüfung in `/setup_access.conf` eingetragen werden. Die Ausgabe beweist
allein nicht, dass die Anfrage über den vertrauenswürdigen Proxy kam.

NPMs erzeugte Location und Access-List-Direktiven vor der Übernahme prüfen,
`nginx -t` ausführen und danach fehlende, falsche und gültige Zugangsdaten
sowie sämtliche Setup- und Vorschau-APIs testen. Der direkte Gerätezugang
muss für unbefugte Clients scheitern. Diese Variante setzt voraus, dass
Tasmota kein eigenes Webpasswort über denselben Header verlangt. Der Zugang
zum Gerät, MQTT und sonstigen Steuerwegen muss separat abgesichert sein.

## Alternative: mTLS

Nginx Proxy Manager (NPM) beendet HTTPS und prüft das Client-Zertifikat;
danach leitet er die Anfrage direkt an Tasmota weiter. Das Beispiel setzt
einen bestehenden HTTPS-Proxy-Host und ein gültiges Serverzertifikat voraus.

Im Server-Kontext des Proxy-Hosts, z. B. unter **Advanced**, die
vertrauenswürdige Client-CA konfigurieren und den Zertifikats-Subject in
`Authorization` abbilden:

```nginx
ssl_client_certificate /pfad/zur/client-ca.pem;
ssl_verify_client on;
ssl_verify_depth 2;

set $mtls_auth "";
if ($ssl_client_verify = "SUCCESS") {
    set $mtls_auth "Bearer $ssl_client_s_dn";
}
```

In der tatsächlich für `/tor159/` zuständigen Location:

```nginx
location /tor159/ {
    proxy_pass http://192.0.2.10;
    proxy_set_header Host $host;
    proxy_set_header Authorization $mtls_auth;
}
```

`192.0.2.10` ist eine reservierte Beispieladresse und durch die Geräteadresse
zu ersetzen. Keine doppelte Location anlegen; falls NPM bereits eine erzeugt,
die Header dort setzen. Die Location muss `Authorization` selbst setzen:
`proxy_set_header` wird nicht einzeln aus dem Server-Kontext vererbt, sobald
die Location eigene `proxy_set_header`-Direktiven enthält. NPM-Konfiguration
mit `nginx -t` im NPM-Container prüfen und über NPM anwenden.

Mit gültigem Zertifikat `/tor159/status.json` über HTTPS abrufen; ohne gültiges
Zertifikat muss der Zugriff scheitern. Die Konfiguration wurde nicht mit dem
tatsächlichen NPM-/mTLS-Weg getestet.

## Einschränkungen und Sicherheit

- Berry hat nur begrenzten Zugriff auf HTTP-Header. Auf der verwendeten
  Firmware waren `Host` und `Authorization` lesbar; andere eigene Header
  waren nicht zuverlässig verfügbar. Die Simulationsseite zeigt nur die
  verfügbaren Header.
- Nginx überschreibt den eingehenden `Authorization`-Header. Der Subject ist
  **kein Bearer-Zugangstoken**, sondern eine von Nginx übermittelte Identität.
  Diese wird auf der Torseite angezeigt und kann personenbezogene Daten
  enthalten. Keine echten Bearer-Tokens für diese Anzeige verwenden.
- Das Überschreiben kann Tasmota-Webpasswort/Basic-Authentifizierung
  beeinflussen; die Tasmota-Berechtigung separat mit der tatsächlichen
  Konfiguration testen. Für die Simulationsseite ist eine exakte
  Header-Allowlist auf Gerät 101 deployt, siehe [README](./README.md); der
  erlaubte Zugriff über den tatsächlichen Proxy ist noch nicht geprüft.
- `ssl_verify_client on` erzwingt ein gültiges Client-Zertifikat; `optional`
  lässt Clients ohne Zertifikat zu. Tasmota und andere Steuerwege gegen
  direkten unbefugten Zugriff absichern, damit Header nicht am Proxy vorbei
  vorgetäuscht werden können.
- Host-Ausnahme und Browser-GPS sind manipulierbar und keine
  Zugriffskontrolle. Der `Host`-Vergleich umfasst gegebenenfalls den Port;
  `$host` übermittelt normalerweise keinen Port. Antrieb getrennt lassen und
  Real Live nicht verwenden: Der Geräteneustart ist ungeklärt.

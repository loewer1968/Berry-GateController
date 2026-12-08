# Lokale Tests

Die Tests benötigen eine lokal installierte Berry-CLI und Node.js, verwenden
Stubs und schalten keine Hardware. Im PowerShell-Terminal ab
der Projektwurzel:

```powershell
Push-Location .\src\be
try {
  berry -g ..\..\test\test_tor_core.be
  berry -g -m ..\..\test\stubs ..\..\test\test_tor_controller.be
  berry -g -m ..\..\test\stubs ..\..\test\test_gpio_mapping.be
  berry -g -m ..\..\test\stubs ..\..\test\test_mqtt_controller.be
} finally {
  Pop-Location
}
node --test .\test\geo_display.test.js .\test\mqtt_config.test.js
```

`berry` muss im `PATH` liegen; andernfalls den vollständigen Pfad zur
ausführbaren Datei verwenden. Die Berry-Tests laden ihre Module relativ zum
Arbeitsverzeichnis `src/be`.

Diese Tests ersetzen keine Geräte-, Browser-, mTLS-, Netzwerk-, MQTT- oder
Sicherheitsprüfung. Den Antrieb für Gerätetests getrennt lassen und Real Live
nicht verwenden; Hinweise in [Deployment](./DEPLOYMENT.md) beachten.

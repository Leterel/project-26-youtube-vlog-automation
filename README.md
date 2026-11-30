# Project 26 - YouTube Vlog Automation

## Zweck

Lokale KI-gestuetzte Verarbeitung und zeitgesteuerte
Veroeffentlichung eigener YouTube-Videos.

## Infrastruktur

- Windows / PowerShell 7
- Python 3.12
- NVIDIA RTX 3080 / CUDA
- FFmpeg
- OpenAI Whisper Turbo
- Ollama / Qwen3:8b
- YouTube Data API v3
- Google OAuth 2.0

## Verbindlicher Workflow

### 1. Vorbereitung

Neue MP4-Dateien in INPUT ablegen.

ACHTUNG: Ollama serve und Ollama list pruefen.
Der Vorschau-Preflight prueft Ollama und Qwen3:8b
und startet den Server bei Bedarf automatisch.

Google OAuth pruefen. Bei Bedarf:

    python scripts/oauth_test.py

Google OAuth bleibt External / Testing.
Refresh Tokens laufen nach sieben Tagen ab.
Keine App- oder Domainverifizierung vorgesehen.

### 2. Verpflichtende Vorschau

    .\VORSCHAU.bat

Die Vorschau verarbeitet alle neuen Videos:

- SHA-256-Pruefsummen
- Duplikaterkennung
- Whisper Turbo CUDA
- TXT-Transkripte
- Englische Videotitel
- Englische Videobeschreibungen
- Exakt 15 unterschiedliche Hashtags
- Voraussichtliche Veroeffentlichungstermine
- Vorschauprotokoll

Keine YouTube-Uploads in dieser Phase.

Metadaten und Termine anschliessend kontrollieren.

### 3. Upload

    .\START_MONITORED.ps1

Alternativ:

    .\START.bat

Eine erfolgreiche Vorschau ist erforderlich.
Videos und Metadaten werden erneut validiert.
Die Freigabe erfolgt durch Eingabe von UPLOAD.

Keine erneute Whisper- oder Ollama-Verarbeitung.

Veroeffentlichungen werden taeglich geplant.
Zeitzone: Europe/Berlin.
Termine werden mit dem aktuellen Kanalstatus abgeglichen.

### 4. Live-Monitoring

Der gemeinsame Launcher startet automatisch
ein separates PowerShell-Monitorfenster.

Anzeige:

- Gesamtfortschritt
- Anzahl erledigter Videos
- Aktuelles Video
- Verarbeitungsphase
- Startzeit und Laufzeit
- Geschaetzte Restlaufzeit und Endzeit
- Uploadfortschritt pro Datei
- Durchschnittliche Uploadrate in Mbps
- Uebertragene GiB
- GPU-Auslastung, VRAM und Temperatur
- Fehlerzaehler
- Live-Protokoll
- Pipeline-Exitcode

Die Uploadwerte basieren auf API-Fortschrittsmeldungen.
ETA-Werte sind Schaetzungen.
Whisper und Ollama liefern hier keinen exakten
prozentualen Einzelfortschritt.

### 5. Abschlusskontrolle

YouTube Studio kontrollieren:

- Alle erwarteten Videos vorhanden
- Verarbeitung erfolgreich
- Metadaten korrekt
- Veroeffentlichungstermine korrekt
- Keine unerwarteten Sichtbarkeitsbeschraenkungen

Ein erfolgreicher API-Upload garantiert nicht
die spaetere oeffentliche Veroeffentlichung.

### 6. Cleanup

    .\CLEANUP.ps1

Nur nach erfolgreicher Abschlusskontrolle.

Die Bereinigung erfordert eine ausdrueckliche Bestaetigung.
INPUT und persistenter Upload-Status bleiben erhalten.

Remove-Item verwendet keinen Papierkorb.
YouTube ersetzt kein verlustfreies Original-Backup.

## Projektstruktur

    config/
    INPUT/
    TRANSCRIPTS/
    METADATA/
    DONE/
    logs/
    scripts/
        pipeline.py
        oauth_test.py
        find_last_scheduled.py
        monitor.ps1
        launch.ps1
    VORSCHAU.bat
    START.bat
    START_MONITORED.ps1
    CLEANUP.ps1
    README.md

## Sicherheit

- Keine parallelen Pipeline-Instanzen.
- Keine automatischen Loeschungen.
- Keine Zugangsdaten auf GitHub.
- Keine privaten Transkripte oder Videos auf GitHub.
- Kein RUSH-Modus.
- Vorschau ist verpflichtend.
- Originalvideos bleiben unveraendert.

## Projektstatus 29.11.2026

- 41 neue MP4-Dateien.
- 52,74 GiB.
- OAuth erneuert.
- Letzter bekannter Termin: 05.04.2027.
- Erwarteter neuer Zeitraum: 06.04.2027 bis 16.05.2027,
  sofern alle 41 Videos neu sind.
- Python- und Monitoring-Syntax geprueft.
- Vollstaendiger praktischer Test noch ausstehend.

## Repository

https://github.com/Leterel/project-26-youtube-vlog-automation

Eigenstaendig und getrennt von Projekt 15 und Projekt 16.

## Bekannte Einschraenkungen und spaetere Verbesserungen

Status: 29.11.2026
Prioritaet: Niedrig / nicht betriebsblockierend

Die aktuelle Version bleibt fuer den produktiven Betrieb
unveraendert. Folgende Verbesserungen werden zurueckgestellt:

- Ein einziges Windows-Terminal-Fenster mit PowerShell 7.6.
- Tab 1: Ollama Serve mit Serverprotokoll.
- Tab 2: Pipeline und integriertes Live-TUI.
- Keine zusaetzlichen klassischen CMD- oder PowerShell-Fenster.
- Zusammenfuehrung von Launcher und Live-Monitoring.
- Sichtbarer SHA-256-Fortschritt inklusive Dateiname,
  gelesener Datenmenge, Prozent und ETA.
- Verbesserte Darstellung von GPU-Auslastung, VRAM,
  Temperatur, Uploadrate und Gesamtfortschritt.
- Eindeutige Abschlussanzeige mit finaler Laufzeit
  und tatsaechlichem Endzeitpunkt.

Aktuell startet der Launcher ein separates PowerShell-
Monitorfenster. Die initiale SHA-256-Pruefung aller
Quelldateien besitzt keine eigene Fortschrittsanzeige.

Der Preflight und der automatische Monitorstart wurden
am 29.11.2026 erfolgreich praktisch beobachtet.
Der vollstaendige Vorschau- und Uploadtest steht noch aus.

Diese Einschraenkungen erfordern keinen Abbruch der
laufenden Vorschau und keine sofortige Codeaenderung.

Der verbindliche Betriebsablauf bleibt:

1. Vorschau und Kontrolle.
2. Upload und Kontrolle.
3. Bereinigung nach ausdruecklicher Freigabe.

Keine weiteren Entwicklungsarbeiten fuer den aktuellen Batch,
sofern keine betriebsrelevanten Fehler auftreten.


## Update 30.11.2026: Integriertes Terminal und UTF-8

Die erfolgreiche Vorschau des aktuellen Batches wurde
mit 41/41 Videos, 0 Fehlern und Exitcode 0 abgeschlossen.

- INPUT: 41 MP4 / 52.74 GiB.
- Erster Durchlauf: 18 Minuten 54 Sekunden, ein Fehler.
- Wiederholung mit UTF-8: 1 Minute 55 Sekunden, null Fehler.
- Geplante Veroeffentlichungen: 06.04.2027 bis 16.05.2027.
- Ursache des ersten Fehlers: Windows CP1252 / UnicodeEncodeError.
- PYTHONUTF8 und PYTHONIOENCODING sind dauerhaft integriert.

### Terminal-Aufbau

Ein Windows-Terminal-Fenster mit PowerShell 7.6:

- Tab 1: ollama serve (nur fuer Vorschau erforderlich).
- Tab 2: VORSCHAU.bat oder START_MONITORED.ps1.
- Pipeline arbeitet ohne separates Konsolenfenster.
- Live-TUI verwendet das aktuelle Terminal.
- Ollama wird nicht mehr in einer zusaetzlichen Konsole
  automatisch gestartet. Bei Bedarf manuell starten.

### Monitoring

- Gesamtfortschritt und Videoanzahl.
- Initialer SHA256-Fortschritt mit GiB, Prozent und ETA.
- GPU-Auslastung, VRAM und Temperatur.
- Uploadfortschritt, durchschnittliche Mbps und Datenmenge.
- Startzeit, Laufzeit, geschaetztes Ende und Abschlusszeit.
- Aktuelle Datei, Phase, Termin und Live-Log.

ETA bleibt eine Schaetzung. Die zweite SHA256-Pruefung
pro Video besitzt keine eigene Byte-Fortschrittsanzeige.

### Sicherheit und Teststatus

Die bestehende Vorschau und ihre Metadaten bleiben erhalten.
Upload erfordert weiterhin eine ausdrueckliche UPLOAD-Freigabe
und die Pruefung des Vorschau-Manifests.

Der UTF-8-Fix wurde praktisch erfolgreich getestet.
Der neue integrierte Launcher und das neue TUI muessen
noch praktisch getestet werden. Syntaxpruefungen allein
ersetzen keinen Laufzeittest.

Keine automatische Loeschung der Originalvideos.


## Hotfix 30.11.2026: Int64 im Live-TUI

Beim ersten produktiven Upload des integrierten TUI
trat ein Int32-Ueberlauf in Math.Max auf.

- Batch: 41 MP4 / 52.74 GiB.
- Datenmenge: 56.623.682.150 Bytes.
- Ursache: automatische Auswahl der Int32-Ueberladung.
- Loesung: explizite Int64-Typisierung beider Argumente.
- Betroffene Datei: scripts/monitor.ps1.
- Pipeline und Uploadlogik blieben unveraendert.
- Der laufende Uploadprozess wurde nicht neu gestartet.
- Der korrigierte Monitor wurde erneut verbunden.
- Live-TUI und Uploadfortschritt funktionieren.
- Beobachtete Uploadrate: 20.63 Mbps.
- Vollstaendiger Uploadabschluss noch ausstehend.

Der urspruengliche Launcher wurde durch den Monitorfehler
vorzeitig beendet. Deshalb muss der finale Uploadstatus
anhand des Logs und YouTube Studio kontrolliert werden.

Keine erneute Vorschau erforderlich.
Keine automatische Loeschung der Originalvideos.


## Produktiver Abschluss 30.11.2026

Der vollstaendige Batch wurde erfolgreich verarbeitet.

- INPUT: 41 MP4 / 52.74 GiB.
- Vorschau: 41/41, 0 Fehler.
- Upload: 41/41, 0 Fehler.
- Uploaddauer: ca. 5 Stunden 49 Minuten.
- Beobachtete Uploadrate: ca. 22 Mbps.
- Veroeffentlichungen: 06.04.2027 bis 16.05.2027.
- Rhythmus: taeglich um 00:00 Uhr, Europe/Berlin.
- Keine erneute Vorschau oder Uploadwiederholung notwendig.

### Abschluss-Hotfix

- Prozesshandle fuer den Monitor wird explizit geoeffnet.
- Fehlende ExitTime wird defensiv behandelt.
- Fehlender ExitCode wird nicht als Erfolg interpretiert.
- HASH_FILE wird nicht mehr als regulaere Videodatei erkannt.
- TUI-Fehler unterbrechen nicht die laufende Upload-Pipeline.
- Launcher wartet bei TUI-Fehlern auf das Prozessende.
- Int64-Fix bleibt erhalten.

### Optionaler Auto-Shutdown

Beim Start des Uploads wird optional Auto-Shutdown angeboten.
Standard: deaktiviert.

Bei Aktivierung erfolgt der Shutdown nur nach:

1. Beendigung des Python-Prozesses.
2. Exitcode 0.
3. Vollstaendig verarbeitetem Batch.
4. Null protokollierten Uploadfehlern.
5. Regulaerer Abschlussmeldung.

Windows-Shutdown: shutdown.exe /s /f /t 60

Der Parameter /f erlaubt den Shutdown bei gesperrtem Windows.
Ungespeicherte Dokumente koennen verloren gehen.

Abbruch innerhalb der Wartezeit: shutdown.exe /a

Bei Uploadfehlern bleibt der Rechner eingeschaltet.
Keine automatische Loeschung von Batch-Daten.

### Bereinigung

Nach Kontrolle in YouTube Studio koennen Originalvideos,
Transkripte, Metadaten, Logs, DONE-Inhalte und das
Vorschau-Manifest entfernt werden.

Aktive Skripte, OAuth-Konfiguration, SHA256-Uploadstatus
und Dokumentation bleiben erhalten.

Originalvideos werden nicht automatisch geloescht.
YouTube ist kein verlustfreies Originalvideo-Backup.

### Validierungsstatus

Der produktive Upload wurde erfolgreich abgeschlossen.
Der nachtraegliche TUI-Abschluss-Hotfix und die dauerhaft
integrierte Shutdown-Option werden statisch geprueft.
Ein erneuter produktiver Test erfolgt beim naechsten Batch.

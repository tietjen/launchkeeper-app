# Funktionsreferenz

Jede Funktion nach Bereich: **wo** sie steckt, **was** sie tut, **wo ihre Grenze** ist. Zum
Nachschlagen — zum Lernen ist das [Handbuch](handbuch/) da, zum Verstehen
[Wie LaunchKeeper gebaut ist](architektur.md).

Zwei Begriffe kommen oft vor: Die **Hintergrundaufgaben** (Background Task Management, kurz BTM)
sind die Liste, in der macOS Anmeldeobjekte und Hintergrunddienste von Apps führt. Der **Abzug**
ist die von `sfltool dumpbtm` gelesene Liste der Hintergrundaufgaben.

- [Fenster und Ansichten](#fenster-und-ansichten)
- [Übersicht](#übersicht)
- [Inventar und Detailspalte](#inventar-und-detailspalte)
- [Aktionen](#aktionen)
- [Warteschlange](#warteschlange)
- [Beobachtung und Mitteilungen](#beobachtung-und-mitteilungen)
- [Hilfsprogramm](#hilfsprogramm)
- [Quarantäne](#quarantäne)
- [Einstellungen](#einstellungen)
- [Hilfe und Einführung](#hilfe-und-einführung)
- [Tastenkürzel](#tastenkürzel)
- [Grenzen und feste Werte](#grenzen-und-feste-werte)
- [Was LaunchKeeper nicht tut](#was-launchkeeper-nicht-tut)

## Fenster und Ansichten

| Was | Wo | Grenze |
|---|---|---|
| **Hauptfenster** | — | Es gibt **ein** Hauptfenster (seit 1.1.0). Öffnen aus der Menüleiste, einer Mitteilung oder dem Hilfe-Menü holt es nach vorne, auch aus dem Dock. Mindestgröße 980 × 560. Seit 1.6 öffnet es sich mit der *Übersicht* (vorher mit „Alle Einträge“). |
| **Seitenleiste** | links | ganz oben *Übersicht* (seit 1.6), dann die Abschnitte *Inventar* (Alle Einträge, Neu seit letztem Blick — seit 1.6, nur solange etwas neu ist —, Verwaist), *Kategorien*, *Ansichten* (Hintergrund, Pakete, Apps — seit 1.7 —, App-Reste, Quarantäne, Beobachtung) und *Stapelverarbeitung* (Warteschlange, Verlauf). Die Zahlen folgen „Apple ausblenden“, nicht der Suche — sie bleiben beim Tippen stehen. |
| **Kategorien** | Seitenleiste | nur Kategorien mit Einträgen: Hintergrunddienste (launchd), Anmeldeobjekte & Hintergrund, App-Erweiterungen, System- und Kernel-Erweiterungen, Privilegierte Hilfsprogramme, Geplante Aufgaben, Veraltete Autostarts, Shell-Startdateien, Plug-in-Ordner, Netzwerk, Profile / MDM, Datenschutz (TCC). „Geplante Aufgaben“ zeigt zusätzlich launchd-Dienste mit Zeitplan. Die Kommandozeile nennt dieselben Kategorien englisch. |
| **Inventartabelle** | Mitte | Spalten: Häkchen, Symbole (höchstens drei), Name, Kategorie, Herkunft, Signatur, Pfad. Alle außer Häkchen und Symbolen sortierbar; Standard: Name aufsteigend. Die Auswahl hängt am stabilen Schlüssel und übersteht ein Neueinlesen. |
| **Suche** | Symbolleiste, nur bei Inventar-Ansichten | durchsucht Name, Label, Schlüssel, Pfad, Programm, Bundle-ID, Team und App; Groß- und Kleinschreibung egal |
| **Apple ausblenden** | Symbolleiste | Standard **an**. Springt man zu einem Apple-Eintrag (Beobachtung, Mitteilung, „Im Inventar zeigen“), schaltet es sich aus. |
| **Basis- / Expertenmodus** | Symbolleiste, *Darstellung › Expertenmodus* (⌥⌘E) | wird gemerkt; gilt für die Detailspalte des Inventars |
| **Neu einlesen** | Symbolleiste, *Darstellung* (⌘R) | nimmt den Abzug der Hintergrundaufgaben dieser Sitzung wieder; gesperrt, solange eingelesen wird |
| **Vollständig neu einlesen** | *Darstellung* (⇧⌘R) | fragt auch die Hintergrundaufgaben (`sfltool dumpbtm`) neu ab — das erste Mal nach längerer Ruhe kann Minuten dauern |
| **Statusleiste** | unten, schwebend | erscheint nur während des Einlesens (mit Fortschrittstext) oder bei unvollständigem Inventar — dann nennt sie die Quellen, die nicht geantwortet haben |
| **Übersicht** (seit 1.6) | Seitenleiste, erster Eintrag | die Startseite — siehe [Übersicht](#übersicht) |
| **Hintergrund** | Seitenleiste › Ansichten | dieselbe Liste wie *Systemeinstellungen › Allgemein › Anmeldeobjekte & Erweiterungen*: „Beim Anmelden öffnen“, dann je App oder Entwickler eine Zeile mit Schalter (an, aus, gemischt, App, –). Ein oranges Zeichen markiert Komponenten, die per launchd aus sind — in den Systemeinstellungen unsichtbar. Einträge ohne Entwicklerangabe stehen in einem eigenen Abschnitt. |
| **Pakete** | Seitenleiste › Ansichten | Installationsbelege (`pkgutil`): Paket, Version, Installiert, Dateien, Fehlen, Einträge. „Nur mit fehlenden Dateien“ zeigt nur Pakete, von denen etwas fehlt. |
| **Apps** (seit 1.7) | Seitenleiste › Ansichten | jede App aus `/Applications` und `~/Applications` (Kit 0.17), gelesen beim ersten Öffnen mit Signatur (Team, App-Gruppen; rund 1 s) — nur lesend, ohne Häkchen und ohne Aktionen. Zeile: Symbol, Name, Bundle-ID (bei gleichem Namen auch der Pfad), Zahl der Einträge, die im Namen der App starten. Suche in Name, Bundle-ID, Team, Pfad; „Nur Apps, die etwas starten“; „Apps neu lesen“. Darunter „Nicht in den Programmordnern“ (Bundle woanders oder „fehlt“) und „Ohne App“. Die Einträge folgen „Apple ausblenden“ und jedem neuen Einlesen. Detailspalte: Bundle-ID, Version, Team, Ort; **Startet automatisch** (Eintrag, Kategorie, Grund, sicher/wahrscheinlich, „Im Inventar zeigen“); **Gehört zur App** in den Stufen Sicher · Wahrscheinlich · Unklar mit Art und Regel je Zeile und den Hinweisen „Enthält vermutlich deine Daten“ (nie zum Entfernen vorgeschlagen), „Mit Vorbehalt“, „Liegt in einem Systemordner“. Das Protokoll einer App entsteht, wenn sie gewählt wird, und gilt bis „Apps neu lesen“. Dokumente, Schreibtisch, Downloads, Bilder, Musik, Filme, Öffentlich, iCloud Drive, Cloud-Speicher, `/Volumes` und `/Users/Shared` stehen nie darin. In Container schaut die App nur mit Festplattenvollzugriff. |
| **Updates anderer Apps** (seit 1.10) | Ansicht *Apps*: Symbolleiste **Nach Updates suchen**, **Nur Apps mit Update**; Detailspalte, Abschnitt *Update* | Kit 0.20 (`UpdateChecker`, wie `launchkeeper updates`). Quellen: Sparkle-Feed im Bundle, Beleg des Mac App Store, Homebrew-Cask; Vorrang Store > Feed > Cask. Lokale Fakten (Quelle, gefragte Adresse) werden beim Öffnen der Ansicht gelesen, **ohne Netz**; gefragt wird **nur auf Klick**, beim ersten Mal nach einer Rückfrage, die Zahl der Apps und die Adressen nennt. Ergebnis: Zeile mit **Update**, Zusammenfassung über der Liste, Abschnitt *Update* mit installierter → angebotener Version, Quelle, Weg zum Update (App selbst · App Store · `brew upgrade --cask …` zum Kopieren), Datum, Link zu den Neuerungen (nur HTTPS) und **Vorprüfung** (bestanden · nicht prüfbar mit Gründen · App Store prüft selbst). Die Suche lädt nichts herunter und ersetzt nichts. Ergebnisse gelten bis zum Beenden; eine Antwort zählt nur, solange alle lokalen Fakten der App dieselben sind (Pfad, Kennung, Version, Build, Feed, Cask-Version). Übersicht: Kachel **Updates** unter *Zu tun*, nur nach einer Prüfung mit Treffern |
| **App aktualisieren** (seit 1.11) | Ansicht *Apps*: Detailspalte, Abschnitt *Update*, **Aktualisieren…**; Ansicht *Quarantäne*: **Alte Version zurückholen…** | Kit 0.21 (`AppUpdateInstaller`, wie `launchkeeper update`). Angeboten bei Sparkle mit bestandener Vorprüfung und bei Homebrew mit bekanntem Cask; nie für App-Store-Apps und nie für LaunchKeeper selbst. Dialog erklärt erst; **Nur prüfen** (Sparkle) lädt, prüft, verwirft; **Aktualisieren** ersetzt nur, wenn alles besteht (Ed25519 gegen den Schlüssel der installierten App, gleiche Kennung, neuere Version, gültige Signatur, gleicher Hersteller, notarisiert), atomarer Tausch, alte Version in die Quarantäne. Ein Lauf zur Zeit, nicht während die Warteschlange läuft; der Dialog lässt sich während eines Laufs nicht schließen. Homebrew: `brew upgrade --cask`, kein Rückweg. Zurückholen: erst Plan, dann Tausch; der Eintrag hält danach die neuere Version und lässt sich löschen |
| **App-Protokoll im Hintergrund** (seit 1.8) | Einstellungen › App-Protokoll; Ansicht *Apps* | Schalter „Protokoll im Hintergrund führen“ (Standard: aus) meldet den Dienst `LaunchKeeperAgent` bei macOS an (Anmeldeobjekt von LaunchKeeper). Er läuft ab der Anmeldung, auch ohne offene App, als Benutzer, ohne Schnittstelle. Abgleich beim Start, wenn in einem Ordner der Regeln ein Name dazukommt oder verschwindet, und alle 6 Stunden. Schreibt `~/Library/Application Support/launchkeeper/ledger` (je App eine Datei). In *Apps*: „Im Protokoll seit“, je Zeile „Schon da, als die App ins Protokoll kam“ · „Seit die App neu dazukam“ · „Später dazugekommen — zuerst gesehen …“, Abschnitt „Gelöscht, mit Resten“ (Apps ohne Bundle, von denen noch etwas existiert; Detail: letzte Version, früherer Ort, bemerkt am, vorhandene Einträge). Zustand in den Einstellungen: aus · läuft · eingeschaltet, noch keine Rückmeldung · wartet auf Freigabe · läuft noch in der älteren Version (dann „Dienst neu starten“; beim Start der App automatisch). Dasselbe Protokoll wie `launchkeeper ledger`. |
| **Beobachtung bei geschlossener App** (seit 1.9) | Einstellungen › Beobachtung bei geschlossener App; Ansicht *Beobachtung* | Schalter „Auch beobachten, wenn LaunchKeeper geschlossen ist“ (Standard: aus; braucht den Dienst aus „App-Protokoll“). Der Dienst hält den Vergleichsstand auf der Platte, prüft bei Änderungen an Autostart-Stellen (5 s Ruhe, höchstens einmal je Minute), alle 30 Minuten und nach jeder Anmeldung. Meldet Neues/Geändertes als Mitteilung von LaunchKeeper (Klick öffnet den Eintrag; mehr als drei Änderungen = eine Sammelmitteilung). Läuft die Beobachtung der App, meldet nur die App. Ohne Hintergrundaufgaben von macOS (Touch ID), ohne Signaturprüfung, ohne Zugriff auf deine Ordner. Zustand: Einstellungen und Zeile „Bei geschlossener App: …“ in der Ansicht Beobachtung. |
| **App-Reste** | Seitenleiste › Ansichten | lädt beim ersten Öffnen (rund 30 s: LaunchServices, Spotlight, App-Ordner) — nie von selbst; bis dahin zeigt die Übersicht unter *Zustand* die Kachel „App-Reste“ mit „?“ (seit 1.6). Zeigt nur Apps, die **nachweislich** weg sind; „Auch vorhandene/unklare zeigen“ zeigt alle Urteile. „Neu prüfen“ sucht nur die Reste erneut, nicht das Inventar. |
| **Quarantäne** | Seitenleiste › Ansichten | beide Quarantänen in einer Liste — siehe [Quarantäne](#quarantäne). Detailspalte je Eintrag (seit 1.2.1). |
| **Beobachtung** | Seitenleiste › Ansichten | die Zahl zählt neue und geänderte Einträge, die LaunchKeeper nicht selbst verursacht hat |
| **Warteschlange** | Seitenleiste › Stapelverarbeitung | die Zahl zählt offene Einträge |
| **Verlauf** (seit 1.4) | Seitenleiste › Stapelverarbeitung | was wirklich ausgeführt wurde — App, Hilfsprogramm, Terminal — nach Tagen; Auswahlfelder Zeitraum (7/30/90 Tage, 12 Monate, Alles), Aktion, Ergebnis (ausgeführt · fehlgeschlagen · verweigert); Detailspalte mit Meldung, „In der Quarantäne zeigen“, „Im Inventar zeigen“; „Neu laden“ |
| **Nach Updates suchen …** | Menü *LaunchKeeper* | nur in der installierten App (einem Bundle mit Update-Feed); in einer Entwicklerversion ausgegraut |

## Übersicht

Seit 1.6. Die Startseite: der erste Eintrag der Seitenleiste; das Fenster öffnet sich mit ihr.

| Was | Wo | Grenze |
|---|---|---|
| **Kachel** | Abschnitte *Zu tun* und *Zustand* | Titel, eine Zahl oder ein Wort, ein Satz dazu. Ein Klick öffnet die Liste hinter der Zahl (oder die Einstellungen); Kacheln ohne Ziel lassen sich nicht anklicken. Orange = ansehen, rot = Problem, grün = in Ordnung. Die Übersicht ändert nichts. |
| **Zu tun** | oberer Abschnitt | eine Kachel nur, wenn etwas dahintersteckt, in dieser Reihenfolge: **Inventar unvollständig** (nennt die Quellen, ohne Ziel) · **Neu seit letztem Blick** (→ Liste „Neu seit letztem Blick“) · **Verwaist** (→ „Verwaist“) · **Aufträge mit Problem** (in der Warteschlange fehlgeschlagen oder abgelehnt → Warteschlange) · **Aufträge offen** (noch nicht ausgeführt, auch „Von Hand“ und noch nicht abgehakt → Warteschlange) · **Quarantäne: fällig** (Anzahl, Frist in Tagen, Größe sobald gemessen → Quarantäne) · **App-Reste** (erst nach der Prüfung, und nur wenn gelöschte Apps Dateien zurückgelassen haben → App-Reste) · **Hilfsprogramm** (wartet auf Freigabe, oder es läuft noch eine alte Version → Einstellungen). Ein nie eingerichtetes Hilfsprogramm ist kein „Zu tun“. |
| **Nichts zu tun** | Abschnitt *Zu tun* | wenn keine Kachel zutrifft: „Keine neuen Einträge, nichts Verwaistes, keine offenen Aufträge, nichts Fälliges in der Quarantäne.“ Während des ersten Einlesens stattdessen „Das Inventar wird eingelesen …“ |
| **Zustand** | unterer Abschnitt | immer: **Inventar** (Zahl der Einträge — folgt „Apple ausblenden“ —, zuletzt eingelesen → Alle Einträge) · **Quarantäne** (Einträge, Größe → Quarantäne) · **Beobachtung** (an / aus, bemerkte Änderungen, die nicht von LaunchKeeper stammen → Beobachtung) · **App-Reste** nur, solange nicht geprüft (nächste Zeile) · **Hilfsprogramm** (aus · wartet auf Freigabe · muss neu gestartet werden · bereit mit Version → Einstellungen) · **App-Protokoll** (seit 1.8: aus · läuft, zuletzt abgeglichen · wartet auf Freigabe · ältere Version · meldet sich nicht → Einstellungen, läuft der Dienst: Apps) · **Festplattenvollzugriff** (erteilt · nicht erteilt · ? → Einstellungen) |
| **App-Reste: noch nicht geprüft** | Kachel *App-Reste* unter *Zustand* | solange die Prüfung der App-Reste nicht gelaufen ist: „?“ und „Noch nicht geprüft. Ein Klick öffnet die Ansicht und prüft, welche gelöschten Apps Dateien zurückgelassen haben — das dauert etwa eine halbe Minute.“ Die Prüfung startet **nicht** von selbst — erst mit dem Öffnen der Ansicht. Danach verschwindet die Kachel; unter *Zu tun* erscheint „App-Reste“ nur, wenn etwas gefunden wurde. |
| **Rechte Spalte** | neben der Übersicht | **Neu seit letztem Blick**: die neuen Einträge mit Name und Kategorie, höchstens **12**, darunter „Alle N anzeigen“; ein Klick zeigt den Eintrag im Inventar. „Als gesehen markieren“, „Zuletzt als gesehen markiert“ mit Zeitpunkt; ohne Neues „Nichts Neues.“ |
| **Neu seit letztem Blick** | Kachel, Seitenleiste › Inventar, rechte Spalte der Übersicht | Einträge, die seit dem letzten „Als gesehen markieren“ dazugekommen sind. Die Zeile der Seitenleiste erscheint nur, solange etwas neu ist; die Liste ist ein Ausschnitt des Inventars (dieselbe Tabelle, Detailspalte, Häkchen). Das erste Einlesen nach der Installation von 1.6 setzt nur den Ausgangspunkt — nichts ist dann neu. Vergleicht Einlesen mit Einlesen, braucht also die Beobachtung nicht. Nur neue Einträge, keine geänderten oder verschwundenen; auch Einträge, die LaunchKeeper selbst wiederherstellt. Die Zahl folgt „Apple ausblenden“. Netzwerkdienste (Einträge, die es nur gibt, solange ihr Programm läuft) werden, einmal gesehen, nicht bei jedem Neustart des Programms wieder neu. Nach einem unvollständigen Einlesen werden die Einträge der Quelle, die nicht geantwortet hat, später nicht als neu gemeldet. |
| **Als gesehen markieren** | Symbolleiste der Übersicht (solange etwas neu ist) und der Liste „Neu seit letztem Blick“, rechte Spalte der Übersicht | „Neu seit letztem Blick“ beginnt wieder bei null. An den Einträgen ändert das **nichts**. Neue Einträge, die „Apple ausblenden“ gerade verbirgt, bleiben neu — die hast du nicht gesehen. |
| **Speichern** | automatisch | `~/Library/Application Support/de.paranoidsecurity.LaunchKeeper/seen.json`: nur die Schlüssel der gesehenen Einträge und der Zeitpunkt; nur für dich lesbar angelegt (0600, Ordner 0700), wird nie gesendet. Fehlt die Datei oder ist sie unlesbar, setzt das nächste vollständige Einlesen einen neuen Ausgangspunkt. |

## Inventar und Detailspalte

### Die Symbole in der Liste

| Symbol | Bedeutet | Grenze |
|---|---|---|
| ⚠︎ orange | **Verwaist** — die Quelle fehlt nachweislich | — |
| Blatt, grau | **Rest** — nur noch ein Eintrag der Hintergrundaufgaben | ersetzt „Verwaist“, wenn beides zutrifft; macOS räumt solche Einträge selbst auf |
| Signatur, rot | **Nicht signiert** | — |
| Auge, gelb | **Ansehen empfohlen** | ein Prüfhinweis, **kein** Schadsoftware-Urteil |
| Pause, grau | **Deaktiviert** | launchd-Override, pluginkit-Wahl, auskommentierte cron-Zeile … |
| Play, grün | **Läuft** gerade | — |

### Die Prüfhinweise

| Hinweis (Kern) | In der App |
|---|---|
| `third-party-plist-runs-system-binary` | fremder Eintrag startet ein macOS-Programm |
| `shell-interpreter-service` | startet eine Shell oder einen Interpreter |
| `unsigned-executable` | Programm ist nicht (oder nur ad hoc) signiert |
| `temp-or-hidden-path` | Programm liegt in einem temporären oder versteckten Ordner |
| `user-writable-daemon-binary` | Systemdienst, dessen Programm ohne Administratorrechte geändert werden kann |
| `downloads-executable` | Programm wird direkt aus „Downloads“ gestartet |

### Detailspalte

| Was | Wo | Grenze |
|---|---|---|
| **Basismodus** | rechts, Standard | Ampel (Unauffällig · Rest · Ansehen empfohlen · Verwaist), ein Satz in Klartext, die Fakten (läuft, signiert von, aus Paket …) und die **Nächsten Schritte**. „Alle Details anzeigen“ klappt die Expertenabschnitte für diesen einen Eintrag auf. |
| **Expertenmodus** | ⌥⌘E | Identität und Zustand, Dateien (mit „Im Finder zeigen“), Befund, Herkunft & Signatur, Steuerung (Stufe, Aktionen, Mechanismus, Grund), Quellen, alle Metadaten |
| **Signatur gründlich prüfen** | Expertenmodus › Herkunft & Signatur | auf Knopfdruck, nicht beim Einlesen: `codesign --verify --strict`, Gatekeeper, Hardened Runtime, Zertifikatskette, SHA-256 |
| **Nächste Schritte** | Basismodus | nur, was die Prüfung erlaubt: Entfernen · Deaktivieren (umkehrbar) · Wieder aktivieren · In die Quarantäne verschieben · Hash für VirusTotal kopieren · Im Finder zeigen · „Hier nicht steuerbar“ mit Grund. Ein Schloss markiert Schritte mit Administratorrechten. |
| **Ausführen…** | an einem nächsten Schritt | öffnet das Plan-Blatt (siehe [Aktionen](#aktionen)) |
| **Befehl kopieren** | an einem nächsten Schritt ohne App-Aktion | der `launchkeeper`-Befehl ohne `--apply` — im Terminal zeigt er erst den Plan |
| **Hash für VirusTotal kopieren** | nächster Schritt | nur für Programmcode (Mach-O oder Hauptprogramm eines Bundles); nicht für Konfigurationsdateien und nicht für Apples Plattformpfade (`/System`, `/usr`, `/bin`, `/sbin`). Kein Netz: der Hash landet nur in der Zwischenablage. |
| **Markierte Zeilen** | Häkchen in jeder Ansicht | oben auf der Detailspalte das **Auswahlfeld** („N markiert“), darunter weiter die Erklärung der angeklickten Zeile (Trenner verschiebbar, seit 1.1.2) |
| **In der Warteschlange: …** | Detailspalte | steht der Eintrag in der Warteschlange, nennt ein Hinweis die Aktion; „Herausnehmen“ nimmt ihn wieder heraus |

## Aktionen

Jede Aktion läuft über dasselbe Blatt: **Plan** (Probelauf, nichts ändert sich) → **Ausführen**
(zweiter Klick) → **überprüftes Ergebnis**.

| Was | Wo | Grenze |
|---|---|---|
| **Deaktivieren** | Nächste Schritte, Warteschlange | nur für aktive Einträge; umkehrbar mit Aktivieren |
| **Wieder aktivieren** | Nächste Schritte, Warteschlange | nur für deaktivierte Einträge |
| **Entfernen** | Nächste Schritte, Warteschlange | nur, wenn die Prüfung es erlaubt — bei launchd-Einträgen nur für **verwaiste**. Ein Rest geht in die Quarantäne; eine verwaiste Startdatei wird gelöscht, vorher wird eine Sicherung angelegt. |
| **In die Quarantäne verschieben** | Nächste Schritte (nach „Deaktivieren“), Warteschlange | für funktionierende Einträge: erst deaktiviert, dann wandert die Startdatei in die Quarantäne. Das Programm selbst bleibt. |
| **Reste in die Quarantäne verschieben** | App-Reste | nie über das Hilfsprogramm (die Prüfung „App ist weg“ braucht LaunchServices des Benutzers); bräuchte der Plan Administratorrechte, zeigt das Blatt den Terminal-Befehl. Daten in `~/Library/Containers` (und `Group Containers`) brauchen den **Festplattenvollzugriff** für LaunchKeeper — ohne ihn verweigert macOS das Verschieben, und der Lauf hält beim ersten verweigerten Schritt an. Hat er nichts verschoben, bleibt seit Kit 0.13.1 kein leerer Quarantäne-Eintrag zurück. |
| **Aus der Quarantäne wiederherstellen** | Quarantäne, Warteschlange | siehe [Quarantäne](#quarantäne) |
| **Endgültig löschen** | Quarantäne › Detailspalte; seit 1.6 auch Warteschlange | die einzige Aktion ohne Rückweg — siehe [Quarantäne](#quarantäne) |
| **Paket deinstallieren** | Pakete › Detailspalte, Warteschlange | braucht **immer** Administratorrechte. Nimmt nur Dateien, die noch unverändert vom Paket stammen; veränderte und geteilte bleiben. Alles geht in die Quarantäne des Hilfsprogramms. |
| **Beleg entfernen** | Pakete, wenn keine eigene Datei mehr da ist | vergisst den Installationsbeleg; eine Kopie bleibt in der Quarantäne |
| **Plan-Blatt** | nach „Ausführen…“ | jeder Schritt in Worten, darunter der Befehl; Hinweise des Kerns und der Rückweg. Während Plan und Ausführung lässt es sich nicht abbrechen. Warum „Ausführen“ fehlt, steht immer sichtbar unter dem Plan. |
| **Vorab-Prüfung** (seit 1.3) | Plan-Blatt, Warteschlange | prüft jeden Schritt, ohne etwas zu ändern: Datei noch da, verschiebbar, gesperrt (Schutzattribut), Daten einer anderen App ohne Festplattenvollzugriff, Dienst noch geladen. Befund steht unter dem Schritt (rot sperrt, orange ist ein Hinweis). Sieht nur, was sich ohne Eingriff feststellen lässt; was das Hilfsprogramm darf, prüft es selbst noch einmal. |
| **So nicht ausführbar** (seit 1.3) | Plan-Blatt | bei einem roten Befund: „Ausführen“ gesperrt, Erklärung, **Festplattenvollzugriff öffnen** (wenn das die Ursache ist), **Erneut prüfen**. Kein Schritt läuft, kein Quarantäne-Eintrag entsteht. |
| **Ausführen (Touch ID)** | Plan-Blatt | erscheint, wenn der Plan Schritte mit Administratorrechten hat und das Hilfsprogramm eingerichtet, erlaubt und in der Version dieser App ist |
| **Ohne Hilfsprogramm** | Plan-Blatt | Knopf „Hilfsprogramm einrichten“ bzw. „In den Systemeinstellungen erlauben“, „Einstellungen öffnen“ und der Terminal-Befehl mit `--apply` zum Kopieren |
| **Veraltetes Hilfsprogramm** | Plan-Blatt | „Hilfsprogramm neu starten“; bis dahin schickt die App ihm nichts |
| **Hilfsprogramm hat nichts ausgeführt** | Ergebnis | „Neu starten und erneut versuchen“ rechnet danach den Plan neu |
| **Nicht vollständig** | Ergebnis | seit 1.2.1 mit Erklärung, wenn die Ursache bekannt ist; verweigert macOS den Zugriff auf `~/Library/Containers`, dazu **Festplattenvollzugriff öffnen** |
| **Während die Warteschlange läuft** | Plan-Blatt | „Ausführen“ ist gesperrt, bis der Lauf vorbei ist |
| **Protokoll** | — | eigene Aktionen der App: `~/Library/Logs/launchkeeper/operations.log` (dieselbe Datei wie die Kommandozeile); Aktionen des Hilfsprogramms: `/Library/Logs/launchkeeper/operations.log` |

Was Administratorrechte braucht, entscheidet derselbe Kern wie im Terminal: Systemdienste
(launchd-Domäne `system`), Startdateien unter `/Library/`, systemweite Anmelde-Skripte, die
Firewall, Quarantäne-Reste außerhalb deines Benutzerordners und jede Paket-Deinstallation.
App-Erweiterungen (pluginkit) und deine crontab brauchen keine.

## Warteschlange

| Was | Wo | Grenze |
|---|---|---|
| **Markieren** | Häkchen in Inventar, Hintergrund, Pakete, App-Reste, Quarantäne | Häkchen sind je Ansicht getrennt und überstehen den Wechsel zwischen Ansichten. Eine Hintergrund-Zeile steht für ihre Komponenten. |
| **Alle ankreuzen (n)** (seit 1.6) | Symbolleiste jeder Ansicht mit Häkchen (Listen des Inventars, Hintergrund, Pakete, App-Reste); in der Quarantäne seit 1.13 in der Aktionsleiste über der Liste; ⇧⌘A | kreuzt alle Zeilen an, die die Ansicht **gerade zeigt** (Filter und Suche grenzen ein), die sich ankreuzen lassen und noch nicht in der Warteschlange stehen; n zählt, was noch offen ist, bei 0 gesperrt. In *App-Reste* nur Apps, die wirklich weg sind — auch mit „Auch vorhandene/unklare zeigen“. Führt nichts aus — die rechte Spalte bietet danach die passenden Aktionen an; „Markierung aufheben“ nimmt die Häkchen weg. |
| **Zur Warteschlange hinzufügen** | rechte Spalte, sobald etwas markiert ist | ein Knopf je möglicher Aktion mit „n von m“ — nur die Einträge, zu denen die Aktion passt. Danach verschwinden die verwendeten Häkchen. |
| **Als „Von Hand“ in die Warteschlange** | rechte Spalte | für markierte Einträge ohne automatische Aktion; **nie** für Apples eigene |
| **Eingereihte Zeilen** | in jeder Ansicht | statt des Häkchens ein Warteschlangen-Symbol (blau offen, grün erledigt, orange abgelehnt oder fehlgeschlagen); ein Klick nimmt die Zeile heraus. Eine Hintergrund-Zeile mit nur einem Teil ihrer Komponenten zeigt „x/y“. |
| **Ein Ziel, ein Eintrag** | — | ein Eintrag steht nie zweimal in der Warteschlange; erneutes Hinzufügen ersetzt die Aktion |
| **Abschnitte** | Liste | seit 1.2.1: **Offen**, **Fehlgeschlagen oder abgelehnt**, **Erledigt**, **Von Hand** (vorher ein Abschnitt „Automatisch“); leere fehlen |
| **Grund in der Zeile** | Zeile | „fehlgeschlagen: …“/„abgelehnt: …“ mit kurzem Grund in Worten, wenn bekannt („macOS verweigert den Zugriff — Festplattenvollzugriff fehlt“, „nichts mehr zu tun“), sonst die Meldung des Kerns |
| **Fehlgeschlagen oder abgelehnt** | Fuß des Abschnitts | sagt, dass diese Einträge nicht oder nicht ganz ausgeführt sind, und nennt die häufige Ursache (Festplattenvollzugriff), wenn sie vorliegt. Knöpfe **Festplattenvollzugriff öffnen** (nur dann), **Erneut versuchen** (fehlgeschlagene und abgelehnte zurück auf offen; „Alle ausführen“ versucht sie dann noch einmal), **Aus der Liste nehmen** (nichts wird ausgeführt) |
| **Detail eines fehlgeschlagenen Eintrags** | rechte Spalte | Abschnitt **Fehlgeschlagen** bzw. **Abgelehnt**: Erklärung, die unveränderte **Meldung**, **Festplattenvollzugriff öffnen** / **Erneut versuchen** / **Aus der Liste nehmen** — auch nach einem Neustart (das Ergebnis des Laufs wird nicht gespeichert, der Stand schon) |
| **Aktion wechseln** | Zeile in der Warteschlange | unter den Aktionen, die der Eintrag anbietet; der Plan wird neu geprüft |
| **Plan prüfen** | unten | rechnet alle offenen Einträge in **einem** Durchgang durch — ein Einlesen für alle Deaktivieren/Aktivieren/Entfernen. Abgelehnte und fehlgeschlagene werden neu geprüft. |
| **Alle ausführen** | unten, ↩ | prüft offene Pläne zuerst. Dann alle Einträge mit Administratorrechten in **einem** Aufruf des Hilfsprogramms mit **einer** Touch-ID-Abfrage, die die Anzahl nennt — danach die übrigen. Ein Fehler hält die anderen nicht an. Stehen Aufträge „Endgültig löschen“ an, kommt vorher eine Rückfrage (nächste Zeile). |
| **Rückfrage vor endgültigem Löschen** (seit 1.6) | nach „Alle ausführen“ | nur, wenn offene Aufträge „Endgültig löschen“ dabei sind: „Mehrere Aufträge löschen endgültig“ / „1 Auftrag löscht endgültig“; der Text nennt die Einträge beim Namen — „Endgültig aus der Quarantäne gelöscht wird: … Das lässt sich nicht wiederherstellen. Die übrigen Aufträge laufen wie gewohnt mit.“ —, bis zu **8** Namen, danach „und N weitere“. Erst **Alle ausführen** in der Rückfrage startet den Lauf — ↩ auf „Alle ausführen“ löscht also nie ungefragt. Gelöscht wird genau das Bestätigte: Ein Auftrag „Endgültig löschen“, der für diesen Lauf nicht bestätigt wurde, wird abgelehnt („nicht bestätigt — endgültiges Löschen läuft nur nach deiner Bestätigung“). Die Bestätigung gilt für einen Lauf — ein früher abgelehnter oder fehlgeschlagener Auftrag und eine nach einem Neustart geladene Warteschlange werden wieder abgefragt. |
| **Touch ID abgebrochen** | — | kommen alle Administrator-Einträge als „nicht autorisiert“ zurück, laufen auch die übrigen nicht: „nicht ausgeführt — Anmeldung abgebrochen“ |
| **Ohne Hilfsprogramm** | — | Einträge mit Administratorrechten werden mit Grund abgelehnt; die übrigen laufen |
| **Anhalten** | unten, während des Laufs | nach dem laufenden Eintrag; der Rest wird als „nicht ausgeführt“ gemeldet. Gilt auch für den Teil im Hilfsprogramm. |
| **Reihenfolge** | — | zuerst alle Schritte mit Administratorrechten, dann die übrigen; innerhalb davon Entfernen, Deaktivieren und Aktivieren vor Wiederherstellen und Deinstallieren. Ein Eintrag bekommt je Lauf nur eine Aktion. |
| **Hinweis auf Überschneidungen** | Zeile | steht ein Paket zur Deinstallation an und zugleich ein Eintrag aus diesem Paket, sagt die Zeile, dass dessen Aktion überflüssig wird |
| **Rückwege hinzufügen (n)** | unten, nach einem Lauf | nur für Einträge, die **in dieser Sitzung** erledigt wurden: Deaktivieren ↔ Aktivieren, und Wiederherstellen für alles, was in die Quarantäne ging; für „Endgültig löschen“ gibt es keinen |
| **Von Hand** | eigener Abschnitt | Anleitung und ein Knopf zur richtigen Stelle der Systemeinstellungen. Abgehakt wird von selbst, wenn ein **vollständiges** Einlesen den Eintrag nicht mehr findet oder ein beim Einreihen aktiver Eintrag jetzt aus ist; bei unvollständigem Einlesen zählt nur „aus“. |
| **Jetzt prüfen** | Abschnitt *Von Hand* | liest frisch ein, auch die Schalter der Hintergrundaufgaben, die ⌘R aus dem Zwischenspeicher nimmt |
| **Netzwerkdienste** | Abschnitt *Von Hand* | werden **nie** von selbst abgehakt — ein beendetes Programm verschwindet auch aus der Liste; abhaken (und wieder öffnen) tust du selbst |
| **Leeren** | unten | mit Rückfrage; nichts wird ausgeführt, Ausgeführtes bleibt ausgeführt |
| **Erledigte entfernen** | unten | nimmt erfolgreiche und abgehakte Einträge heraus; offene, abgelehnte und fehlgeschlagene bleiben |
| **Speichern** | automatisch | `~/Library/Application Support/de.paranoidsecurity.LaunchKeeper/queue.json`, nur für dich lesbar (0600, Ordner 0700). Gespeichert werden Einträge und Zustände, nicht die Pläne; ein unterbrochener Lauf steht nach dem Start wieder auf „offen“. |
| **Unlesbare Einträge** | Hinweis oben | ein Eintrag, den diese Version nicht lesen kann (etwa von einer neueren), fällt allein weg. Die Datei bleibt unverändert als `queue-unreadable-<Datum>.json` daneben; lässt sich diese Kopie nicht anlegen, speichert LaunchKeeper die Warteschlange bis zum nächsten Start nicht. |

## Beobachtung und Mitteilungen

| Was | Wo | Grenze |
|---|---|---|
| **Beobachtung ein/aus** | Ansicht *Beobachtung* (Schalter oben), Einstellungen › Beobachtung, Menüleiste („Beobachtung ausschalten“) | die Einstellung wirkt auch ohne offenes Fenster; beim Einschalten fragt macOS einmal nach der Erlaubnis für Mitteilungen |
| **Sofort** | — | Schreibt jemand an eine Autostart-Stelle (LaunchAgents/-Daemons, PrivilegedHelperTools, StartupItems, SystemExtensions, paths.d, Programme-Ordner, loginwindow, crontab, Shell-Startdateien …), liest LaunchKeeper nach **5 s** Ruhe neu ein — mit dem gespeicherten Abzug der Hintergrundaufgaben |
| **Regelmäßig** | — | alle **10 Minuten** ein vollständiger Vergleich. Mit Hilfsprogramm immer mit frischem Abzug der Hintergrundaufgaben; ohne höchstens alle **6 Stunden** (macOS fragt dafür nach Touch ID — auch ein abgebrochener Dialog zählt) |
| **Vergleich** | — | gegen das letzte **vollständige** Inventar; ein unvollständiges wird nie verglichen („Letzte Prüfung unvollständig, nicht verglichen“). Apples eigene Einträge und reine Laufzustände (läuft, geladen) zählen nicht. |
| **Eigene Änderungen** | Liste | was LaunchKeeper selbst geändert hat (auch bis **30 s** nach einer Aktion), steht mit „durch LaunchKeeper“ da und wird **nie** gemeldet |
| **Liste** | Ansicht *Beobachtung* | neueste zuerst, höchstens **200**; „Liste leeren“ leert nur die Anzeige, nicht die Protokolldatei. Beim Start liest die App die letzten Einträge aus dem Protokoll. |
| **Protokoll** | — | `~/Library/Logs/launchkeeper/watch.log` — dieselben JSON-Zeilen wie `launchkeeper watch` |
| **Detail eines Eintrags** | rechte Spalte | Kategorie, Pfad, Kennung, geänderte Felder, wann und warum bemerkt, was aus der Mitteilung wurde; „Im Inventar zeigen“ |
| **Mitteilung** | macOS | nur für **neue** und **geänderte** Einträge, nicht für eigene und nicht für Entfernungen. Ein Klick öffnet den Eintrag (oder die Beobachtung, wenn er weg ist). |
| **Was aus der Mitteilung wurde** | Detail › Bemerkt › Mitteilung | nur Messbares: nicht gesendet und warum, von macOS abgelehnt (mit Fehler), übergeben und in der Mitteilungszentrale oder nicht, freigegeben, während LaunchKeeper vorne war, angeklickt. Gilt für diese Sitzung, höchstens **200** Einträge. |
| **Menüleiste** | Auge, solange die Beobachtung an ist | Zustand, die letzten **5** fremden Änderungen, „LaunchKeeper öffnen“, „Beobachtung ausschalten“, „LaunchKeeper beenden“ |
| **Bei der Anmeldung starten** | Einstellungen › Beobachtung | über `SMAppService.mainApp`; LaunchKeeper öffnet dann sein Fenster und beobachtet weiter, wenn du es schließt |
| **Ausschalten** | — | vergisst den Ausgangsstand; das nächste Einschalten nimmt einen neuen |

## Hilfsprogramm

| Was | Wo | Grenze |
|---|---|---|
| **Einrichten** | Einstellungen (⌘,) › Hilfsprogramm für Administratorrechte, oder im Plan-Blatt | danach in *Systemeinstellungen › Allgemein › Anmeldeobjekte & Erweiterungen* erlauben, dann „Neu prüfen“. LaunchKeeper richtet es nie von selbst ein. |
| **Zustand** | Einstellungen | eingerichtet und erlaubt · wartet auf deine Freigabe · nicht eingerichtet · nicht gefunden (App nicht aus ihrem Bundle gestartet); dazu die Version |
| **Entfernen** | Einstellungen | Administrator-Aktionen gehen danach nicht mehr; Einlesen fragt wieder selbst nach den Hintergrundaufgaben |
| **Hilfsprogramm neu starten** | Einstellungen, Plan-Blatt | erscheint, wenn eine andere Version als die der App läuft; bis dahin schickt die App ihm nichts |
| **Touch ID / Passwort** | macOS-Dialog | bei **jeder** Ausführung neu, ohne Schonfrist; die Warteschlange fragt einmal je Lauf und nennt die Anzahl; „Fällige löschen…“ (seit 1.5) fragt einmal für alle fälligen Einträge der Quarantäne des Systems |
| **Was es ausführt** | — | Deaktivieren, Aktivieren, Entfernen, In die Quarantäne verschieben für systemweite Einträge — Startdateien entfernt und sichert es nur in `/Library/LaunchAgents` und `/Library/LaunchDaemons`; Wiederherstellen und endgültig Löschen nur eigener Quarantäne-Einträge; Paket-Deinstallation |
| **Was es ablehnt** | — | Einträge eines Benutzers (Benutzer-Domäne, App-Erweiterungen, Dateien im Benutzerordner) — die ändert die App selbst ohne Administratorrechte; Verschieben aus Orten, die Nicht-Administratoren ändern können (`/Users`, temporäre Ordner, `/Volumes`, `/opt/homebrew`, jeder Ordner auf dem Weg, der nicht root gehört oder für alle schreibbar ist) |
| **Werkzeuge** | — | nur `launchctl`, `rm`, `cp`, `mv`, `mkdir`, `defaults`, `pkgutil`, `cksum` und `socketfilterfw`, an festen Pfaden; jeder andere Schritt wird abgelehnt |
| **Hintergrundaufgaben lesen** | bei jedem frischen Einlesen | als root, ohne Touch ID; gibt nur die systemweiten Abschnitte und deine eigenen zurück, nie die anderer Benutzer |
| **Größe der Quarantäne melden** (seit 1.5, Hilfsprogramm 0.3.0) | Ansicht *Quarantäne* | nur lesend, ohne Touch ID; nur für seine eigene Quarantäne, folgt keinem Verweis; zurück kommen nur Zahlen (Name des Eintrags → Bytes, Zahl der Dateien, ob vollständig), keine Pfade und keine Dateinamen. Die App kann keinen Pfad nennen. Höchstens 30 Sekunden je Messung. |
| **Updates** | — | kommt mit der App; beendet sich nach **60 s** Leerlauf, launchd startet beim nächsten Aufruf die neue Version |
| **Ablage** | — | Quarantäne, Sicherungen und Konfigurationskopien unter `/Library/Application Support/launchkeeper` (nur root schreibt dort); Protokoll unter `/Library/Logs/launchkeeper` |

## Quarantäne

| Was | Wo | Grenze |
|---|---|---|
| **Zwei Quarantänen** | Ansicht *Quarantäne* | deine eigene (`~/Library/Application Support/launchkeeper/quarantine`, dieselbe wie die der Kommandozeile) und die des Hilfsprogramms (`/Library/Application Support/launchkeeper/quarantine`, gehört root) — in einer Liste, neueste zuerst |
| **Liste mit Auswahl** | Liste | seit 1.2.1 wie die anderen Ansichten: ein Klick zeigt den Eintrag in der Detailspalte, nichts wird aufgeklappt |
| **Zeile** | Liste | Häkchen (siehe *Markieren*), Titel (Paket, Bundle-ID der App oder Eintrag), darunter die Art („App-Reste“, „Paket deinstalliert“, „Eintrag entfernt“), rechts Zustand, Größe (seit 1.5) und Datum |
| **Größe** (seit 1.5) | Zeile (zwischen Zustand und Datum), Einleitung, Detailspalte | der Platz, der auf der Festplatte für den ganzen Ordner des Eintrags belegt ist (verschobene Dateien, Belegkopien, Manifest) — das, was „Endgültig löschen“ höchstens freigibt; Dateien, die sich Blöcke teilen, zählen voll. „…“ solange gemessen wird; keine Größe bei leeren und wiederhergestellten Einträgen. In der Einleitung die Summe: „N Einträge belegen“ / „1 Eintrag belegt“. „mind. 3 MB“ = Untergrenze, ein Teil ließ sich nicht lesen — nur in der Quarantäne des Systems; dort fragt die App das Hilfsprogramm nach den genauen Größen, ohne brauchbares Hilfsprogramm bleibt die Untergrenze. Gemessen wird im Hintergrund bei jeder Änderung der Liste, wenn sich der Zustand eines Eintrags ändert (etwa nach dem Wiederherstellen), nach einem Lauf der Warteschlange und bei „Neu laden“; Verweisen folgt die Messung nie. Das Hilfsprogramm misst höchstens 30 Sekunden; was es nicht erreicht, bleibt „mind.“. Eine Antwort des Hilfsprogramms, die selbst nur eine Untergrenze ist, ersetzt die Zählung der App nicht. |
| **Fällig** (seit 1.5) | Liste, oberster Abschnitt | **Fällig — älter als N Tage (Größe)**: Einträge, die älter sind als die Frist und noch Dateien enthalten — nur dort, in keinem anderen Abschnitt. Nur ein Vorschlag: Wegen ihres Alters wird nie etwas von selbst gelöscht. Nicht fällig: Einträge, die noch als laufender Vorgang markiert sind (`planned`), wiederhergestellte, leere und solche ohne lesbares Datum. Detailspalte in Orange: „Älter als N Tage — zum Löschen vorgeschlagen. Von selbst wird nichts gelöscht.“ Frist: Einstellungen › Quarantäne |
| **Abschnitte** | Liste | nach dem, was der Eintrag **jetzt** enthält — von der Festplatte gelesen, nicht aus dem Status im Manifest: **In der Quarantäne** (alle Pfade da), **Unvollständig — nur ein Teil kam an** („N von M Pfaden“), **Leer — nichts verschoben** (mit Erklärung darunter), **Wiederhergestellt** |
| **Detailspalte** | rechte Spalte | Titel, **Art**, **Zustand**, **Angelegt** (seit 1.5 mit dem Alter: „· 104 Tage alt“), **Größe** (seit 1.5), **Ablage** („deine Quarantäne“ / „Quarantäne des Systems (Hilfsprogramm)“), Erklärung des Zustands; **Pfade** mit einem Symbol je Pfad (in der Quarantäne oder nicht) und „Paketbeleg vergessen“, wenn ein Beleg dabei ist; **Begründung** (die Belege, etwa warum die App als gelöscht gilt) |
| **Wiederherstellen…** | Detailspalte | öffnet das Plan-Blatt; fehlt bei leeren und wiederhergestellten Einträgen. Einträge des Hilfsprogramms gehen über das Hilfsprogramm (Touch ID), deine eigenen mit Dateien im Benutzerordner ohne Administratorrechte. |
| **Nur im Terminal** | Detailspalte | ein Eintrag **deiner** Quarantäne, der Dateien außerhalb deines Benutzerordners zurücklegen müsste (von der Kommandozeile oder einer älteren Version): „Befehl kopieren“ gibt `launchkeeper quarantine restore <name> --apply` (seit 1.2.2 mit `--apply` und einem Satz, warum es hier keinen Knopf gibt) |
| **Was das Hilfsprogramm zurücklegt** | — | nur Einträge, die es selbst angelegt hat, nach Prüfung von Besitz und Bedeutung: jede Datei genau an ihren Ursprung, nie nach `/System`, nie in deinen Benutzerordner, nie an Orte, die Benutzer ändern können |
| **Im Finder zeigen** | Detailspalte | den Ordner des Eintrags |
| **Endgültig löschen…** | Detailspalte | seit 1.2; öffnet das Plan-Blatt: ein Schritt `rm -rf -- <Ordner des Eintrags>`, die Zahl der Pfade, roter Hinweis „Nicht wiederherstellbar …“. Ausführen mit **Endgültig löschen** bzw. „Endgültig löschen (Touch ID)“ — nur per Klick, nie mit ↩. Einträge des Hilfsprogramms löscht das Hilfsprogramm (nur eigene, Touch ID jedes Mal); deine eigenen, die dir durch und durch gehören, die App ohne Administratorrechte; deine mit Dateien, die nur root löschen darf, nur das Terminal (`launchkeeper quarantine purge <name> --apply`). Am einzelnen Eintrag; auch bei wiederhergestellten Einträgen. Mehrere auf einmal: nächste Zeile |
| **Endgültig löschen** (mehrere, seit 1.6) | rechte Spalte bei angekreuzten Einträgen, unter „Zur Warteschlange hinzufügen“ | neben „Aus der Quarantäne wiederherstellen“; legt je Eintrag einen Auftrag in die Warteschlange. Einträge, die nur das Terminal löschen kann, bleiben draußen — der Zähler zeigt „n von m“; gezählt wird nur, was noch ein Häkchen haben kann (ein inzwischen wiederhergestellter Eintrag fällt heraus). Darunter „Endgültig löschen hat keinen Rückweg. Die Warteschlange fragt vor dem Ausführen noch einmal nach.“ Gelöscht wird erst im Lauf der Warteschlange, nach deren Rückfrage; Einträge der Quarantäne des Systems über das Hilfsprogramm mit der einen Touch-ID-Abfrage des Laufs. Ergänzt „Fällige löschen…“, das nur fällige Einträge direkt löscht. |
| **Fällige löschen… (n)** (seit 1.5) | Aktionsleiste über der Liste (seit 1.13, vorher Symbolleiste) | nur, wenn etwas fällig ist; n zählt nur, was sich so löschen lässt. Gesperrt, solange die Warteschlange läuft. Rückfrage „N fällige Einträge endgültig löschen?“ / „1 fälligen Eintrag endgültig löschen?“ mit, je nachdem: „Das gibt bis zu X frei.“ (fehlt, solange nicht gemessen ist) · „Die Dateien sind danach weg — ohne Rückweg.“ · „Für die Quarantäne des Systems (N) fragt macOS einmal nach Touch ID oder Passwort.“ · „Nicht dabei (N): Einträge in der Quarantäne des Systems — das Hilfsprogramm ist nicht eingerichtet oder nicht aktuell.“ · „Nicht dabei (N): Einträge, die nur root löschen darf — die gehen einzeln im Terminal.“; ausgeführt wird erst mit **Endgültig löschen**. Die Rückfrage gilt für genau die Einträge, die beim Klick fällig waren; was beim Bestätigen nicht mehr fällig oder nicht mehr da ist, wird übersprungen — die Menge kann nur kleiner werden. „Bis zu“: belegter Platz; teilen sich Dateien Blöcke, wird weniger frei. Deine eigenen Einträge löscht die App selbst, nacheinander, ohne Touch ID; die des Systems gehen als **ein** Stapel an das Hilfsprogramm — eine Abfrage für alle („LaunchKeeper möchte N Einträge der Quarantäne endgültig löschen.“). Je Eintrag dasselbe wie „Endgültig löschen…“: dieselben Prüfungen, eine Zeile im Protokoll, ein Eintrag im Verlauf. Danach „N Einträge endgültig gelöscht. Bis zu X frei.“ / „1 Eintrag endgültig gelöscht. …“ oder „N von M Einträgen endgültig gelöscht.“ mit jedem gebliebenen Eintrag und der Begründung des Kerns (blieb eine Löschung mittendrin stehen, auch mit dem Hinweis, wo der Rest liegt — er steht nicht mehr in der Ansicht); „N waren inzwischen nicht mehr fällig oder nicht mehr da und sind geblieben.“ / „Nichts gelöscht — die Einträge sind inzwischen nicht mehr fällig oder nicht mehr da.“; bei abgebrochener Anmeldung „Die Anmeldung wurde abgebrochen — die Einträge des Systems sind geblieben.“ |
| **Nicht dabei** (seit 1.5) | Abschnitt „Fällig“, Rückfrage | eigene Einträge, die nur root löschen darf: bleiben unter „Fällig“, zählen nicht am Knopf; unter dem Abschnitt „N davon darf nur root löschen: Diese gehen einzeln im Terminal — „Endgültig löschen…“ in der Detailspalte nennt den Befehl.“ (erst bekannt, wenn die Größen gemessen sind). Einträge des Systems ohne eingerichtetes, aktuelles Hilfsprogramm: werden gar nicht versucht; sind nur solche fällig, öffnet sich keine Rückfrage, stattdessen „Die fälligen Einträge liegen in der Quarantäne des Systems. Dafür muss das Hilfsprogramm eingerichtet und aktuell sein (Einstellungen › Hilfsprogramm).“ |
| **Leere Einträge entfernen (n)** | Aktionsleiste über der Liste (seit 1.13, vorher Symbolleiste) | seit 1.2.1; nur, wenn **deine** Quarantäne leere Einträge hat. Mit Rückfrage; löscht nur Einträge ohne jede Datei (gescheiterte Versuche), unter deinem Namen, ohne Touch ID; danach „n leere Einträge entfernt.“ Leere Einträge der Quarantäne des Systems nicht in einem Zug — die einzeln mit **Endgültig löschen…** |
| **Markierte: Wiederherstellen (n) · Endgültig löschen (n) · Markierung aufheben** (seit 1.13) | Aktionsleiste über der Liste, zweite Zeile, nur mit Häkchen | n zählt, zu wie vielen der Markierten die Aktion passt: Wiederherstellen ohne Updates und ohne das, was nur im Terminal zurückgeht; Endgültig löschen ohne das, was nur root löschen darf; beide ohne das, was schon in der Warteschlange steht. Legt nur in die Warteschlange; die Häkchen der eingereihten Einträge gehen weg, die übrigen bleiben. Danach „n zur Warteschlange hinzugefügt“ mit **Warteschlange öffnen** |
| **Rechtsklick auf eine Zeile** (seit 1.13) | Liste | **Ankreuzen** / **Häkchen entfernen** · **Wiederherstellen — in die Warteschlange** · **Endgültig löschen — in die Warteschlange** (auf einer angekreuzten Zeile für alle Markierten, mit Anzahl; sonst nur für diese Zeile; ausgegraut, was nicht passt) · **Aus der Warteschlange nehmen** (statt der drei, wenn der Eintrag dort steht) · **Im Finder zeigen** · **Alle ankreuzen (n)** |
| **Neu laden** | Symbolleiste | liest die Einträge neu und misst ihre Größe (seit 1.5), etwa nach Änderungen im Terminal |
| **Markieren** | Häkchen | nur bei Einträgen, die sich in der App wiederherstellen lassen — nicht bei leeren, wiederhergestellten und „Nur im Terminal“. „Alle ankreuzen (n)“ (seit 1.6, ⇧⌘A) kreuzt alle diese an, soweit sie noch nicht in der Warteschlange stehen. |

## Einstellungen

Einstellungen (⌘,) haben sieben Abschnitte:

| Abschnitt | Inhalt |
|---|---|
| **Hilfsprogramm für Administratorrechte** | Zustand, Version, Einrichten / In den Systemeinstellungen erlauben / Entfernen, Neu prüfen, Neu starten bei veralteter Version |
| **Festplattenvollzugriff** (seit 1.3) | Zustand (erteilt · nicht erteilt · nicht feststellbar), „In den Systemeinstellungen öffnen“, „Neu prüfen“. Nur Anzeige und Wegweiser — die Freigabe gibst du in den Systemeinstellungen; LaunchKeeper fragt beim Start nicht danach. |
| **Beobachtung** | „Neue Autostart-Einträge beobachten“, „Mitteilung bei neuen oder geänderten Einträgen“ (Standard **an**), „Mitteilungen laut macOS“ (erlaubt · nicht erlaubt · noch nicht gefragt · erlaubt, aber ohne Banner), „Test-Mitteilung senden“, „Erlaubnis anfragen“ (nur solange unentschieden), „Mitteilungseinstellungen öffnen“, der Hinweis zu Bannern bei Bildschirmfreigabe, „Bei der Anmeldung starten“ |
| **Verlauf** (seit 1.4) | „Aufbewahren“: 3, 6, 12 (Standard) oder 24 Monate oder unbegrenzt; „Im Finder zeigen“. Ältere Monate werden als Ganzes gelöscht; verkürzen fragt vorher, wenn dabei etwas gelöscht würde. |
| **Quarantäne** (seit 1.5) | „Zum Löschen vorschlagen“: nach 30, 60, 90 (Standard), 180 oder 365 Tagen oder nie. Ältere Einträge mit Dateien stehen in der Ansicht *Quarantäne* unter „Fällig“; „nie“ schaltet den Vorschlag ab. LaunchKeeper löscht nichts von selbst. Dieselbe Einstellung wie `launchkeeper quarantine list --suggest-after-days N` (0 = nie); abgelegt in `~/Library/Application Support/launchkeeper/quarantine-settings.json`. |
| **Hilfe** | „Einführung beim Start zeigen“ (Standard **an**), „Einführung jetzt zeigen“, „Hilfe öffnen“ |
| **Updates** | Version und Build, „Automatisch nach Updates suchen“, „Jetzt nach Updates suchen“ — nur in der installierten App |

## Hilfe und Einführung

| Was | Wo | Grenze |
|---|---|---|
| **LaunchKeeper-Hilfe** | *Hilfe* (⌘?), Einstellungen › Hilfe | eigenes Fenster, **10** Kapitel (Überblick, Das Inventar, Die Ansichten, Aktionen und Sicherheit, Das Hilfsprogramm, Die Warteschlange, Beobachtung und Mitteilungen, Tastenkürzel, Kommandozeile, Häufige Fragen), Suche über alle Texte; jedes Kapitel verlinkt den passenden Teil der Dokumentation — „Tastenkürzel“ den Abschnitt [Tastenkürzel](#tastenkürzel) dieser Referenz, die übrigen ein Kapitel des Handbuchs |
| **Handbuch öffnen …** | *Hilfe* | dieses Handbuch auf GitHub — deutsch oder englisch, wie die Oberfläche; ebenso „Im Handbuch weiterlesen“ in jedem Hilfekapitel |
| **Einführung** | beim ersten Start, *Hilfe › Einführung zeigen*, Einstellungen › Hilfe | **10** Schritte: 7 als Karte am Fenster (Seitenleiste, Liste, Detailspalte, Symbolleiste, Ansichten, Beobachtung, Warteschlange), Willkommen, Hilfsprogramm und Ende als Blatt. Sie öffnet ausgeblendete Spalten und rollt die Seitenleiste zur passenden Zeile; erscheint eine Karte nach **1 s** nicht, kommt der Schritt als Blatt. Startet von selbst einmal je Sitzung, abschaltbar in der Einführung („Beim Start zeigen“) und in den Einstellungen. |
| **Sprache** | — | Oberfläche, Hilfe und der Touch-ID-Dialog des Hilfsprogramms auf Deutsch oder Englisch nach Systemsprache, sonst Englisch. Die Kategorien heißen deutsch (die Kommandozeile nennt sie englisch). Meldungen des Kerns (Pläne, Ablehnungsgründe) bleiben englisch, wie in der Kommandozeile. |

## Tastenkürzel

| | |
|---|---|
| ⌘R | Neu einlesen (gespeicherter Abzug der Hintergrundaufgaben) |
| ⇧⌘R | Vollständig neu einlesen, auch die Hintergrundaufgaben |
| ⇧⌘A | Alle Zeilen der Ansicht ankreuzen (seit 1.6) |
| ⌥⌘E | Basis- oder Expertenmodus |
| ⌘, | Einstellungen |
| ⌘? | LaunchKeeper-Hilfe |
| ↩ | im Plan-Blatt: Ausführen (nicht bei **Endgültig löschen**) · in der Warteschlange: Alle ausführen (vor Aufträgen „Endgültig löschen“ kommt erst die Rückfrage) |
| esc | im Plan-Blatt: Abbrechen |

## Grenzen und feste Werte

| | |
|---|---|
| Regelmäßiger Vergleich der Beobachtung | 600 s (10 Minuten) |
| Ruhezeit nach einer Dateiänderung | 5 s (dazu 2 s Bündelung durch FSEvents) |
| Frischer Abzug der Hintergrundaufgaben ohne Hilfsprogramm (Beobachtung) | höchstens alle 6 Stunden |
| Eigene Änderung nach Ende einer Aktion | 30 s |
| Liste der Beobachtung | 200 Einträge |
| Gemerkte Mitteilungs-Ergebnisse | 200, nur diese Sitzung |
| Einträge in der Menüleiste | 5 |
| `sfltool dumpbtm` beim Einlesen und im Hilfsprogramm | 150 s (Umgebungsvariable `LAUNCHKEEPER_BTM_TIMEOUT`) |
| Warten der App auf den Abzug des Hilfsprogramms | 200 s |
| Warten auf eine Aktion des Hilfsprogramms | 900 s; auf einen Lauf der Warteschlange 3 600 s |
| Versionsabfrage beim Hilfsprogramm | 5 s |
| Leerlauf, nach dem sich das Hilfsprogramm beendet | 60 s |
| Einträge je Lauf des Hilfsprogramms | 500 |
| Dialogtext eines Laufs | höchstens 200 Zeichen, muss bei mehr als einem Eintrag die Anzahl nennen |
| Ziel einer Anfrage | höchstens 1 024 Byte, keine Steuerzeichen, beginnt nicht mit „-“ |
| Anmeldeversuche im Touch-ID-/Passwort-Dialog | 3, keine Schonfrist |
| Systemweite Abschnitte der Hintergrundaufgaben | UIDs unter 500 |
| Prüfung der App-Reste | rund 30 s |
| Neue Einträge in der rechten Spalte der Übersicht | 12, darüber „Alle N anzeigen“ |
| Namen in der Rückfrage vor endgültigem Löschen (Warteschlange) | 8, danach „und N weitere“ |
| Einführung | 10 Schritte, 1 s bis zum Ersatz-Blatt |
| Hilfe | 10 Kapitel |

## Was LaunchKeeper nicht tut

- **Schalter, die macOS selbst verwaltet** — Anmeldeobjekte und Hintergrunddienste in den
  Hintergrundaufgaben, System- und Kernel-Erweiterungen, Konfigurationsprofile,
  Datenschutz-Freigaben, Programme, die Netzwerkverbindungen annehmen. Dafür gibt es „Von Hand“
  in der Warteschlange.
- **Einträge von Apple** (`com.apple.*`) und alles unter `/System` — nur lesen, auch mit
  Administratorrechten.
- **Endgültig löschen ohne deinen ausdrücklichen Klick** — am einzelnen Eintrag nach dem Plan
  und nie mit ↩; fällige Einträge (seit 1.5) gesammelt nur nach einer eigenen Rückfrage; in der
  Warteschlange (seit 1.6) nur nach einer Rückfrage vor dem Lauf. Wegen seines Alters wird nie
  etwas von selbst gelöscht.
- **Einträge ändern, weil du sie gesehen hast** — „Als gesehen markieren“ merkt sich nur, dass
  du hingesehen hast.
- **Etwas hochladen** — auch nicht zu VirusTotal. Ins Netz geht nur die Suche nach Updates.
- **Einträge anderer Benutzer zeigen** — das Hilfsprogramm gibt sie nicht heraus.
- **Befehle an das Hilfsprogramm schicken** — es nimmt nur „was mit welchem Eintrag“ und plant selbst.
